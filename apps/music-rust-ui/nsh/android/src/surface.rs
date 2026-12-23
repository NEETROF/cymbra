// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

//! The cascade on a surface of the app's own: a trial, behind `CYMBRA_SURFACE`
//! (see `PERF.md`).
//!
//! nsh's Android backend replays a canvas through Android's drawing calls on
//! the main thread, draws nothing for a GPU view, and reads a shader view's
//! picture back into memory. It also lets an app register a native component:
//! any `android.view.View`. This one is a `SurfaceView` — the view games and
//! video players draw into, whose surface the system composes by itself — and
//! a thread that draws the cascade onto that surface with wgpu, the way
//! `music_ui_nsh::gpu` does in nsh's GPU view on Apple's systems.
//!
//! The main thread leaves each frame's picture on the shared board and sets the
//! `frame` prop, which wakes the thread; nothing of the picture crosses Java.
//! While the music plays what it leaves is the game itself, and the thread
//! moves it on at every refresh of the screen: nsh's frames come one refresh
//! late now and then on Android (`PERF.md` says why), and the picture does not
//! wait for them.
//!
//! Android takes the surface away when the app leaves the screen and makes
//! another when it comes back. No Java is written here, so nothing calls the
//! thread when that happens: it asks, ten times a second and whenever a
//! picture could not be had, and starts again on the surface it finds.

use std::{
    ptr::NonNull,
    rc::Rc,
    sync::{
        Arc,
        atomic::{AtomicBool, Ordering},
    },
    thread::{self, JoinHandle},
    time::{Duration, Instant},
};

use jni::{JNIEnv, objects::GlobalRef, objects::JValue};
use music_ui_nsh::gpu::{Board, Painter, SURFACE, Sheet, wgpu};
use nsh_core::JsonValue;
use nsh_platform_android::{ComponentContext, Components, NativeComponent};
use raw_window_handle::{
    AndroidDisplayHandle, AndroidNdkWindowHandle, RawDisplayHandle, RawWindowHandle,
};

/// Registers the surface under the name the player asks for.
pub(crate) fn register(components: &Components) {
    components.register(
        SURFACE,
        Rc::new(|context| Box::new(Surface::new(context)) as Box<dyn NativeComponent>),
    );
}

/// The view, and the thread that draws onto its surface.
struct Surface {
    view: GlobalRef,
    stop: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
}

impl Surface {
    fn new(context: ComponentContext) -> Self {
        let (view, density) = context
            .with_env(|env| {
                let view = env.new_object(
                    "android/view/SurfaceView",
                    "(Landroid/content/Context;)V",
                    &[JValue::Object(context.android_context().as_obj())],
                )?;
                // The pixels to a point, to draw the marks at their size.
                let resources = env
                    .call_method(
                        context.android_context().as_obj(),
                        "getResources",
                        "()Landroid/content/res/Resources;",
                        &[],
                    )?
                    .l()?;
                let metrics = env
                    .call_method(
                        &resources,
                        "getDisplayMetrics",
                        "()Landroid/util/DisplayMetrics;",
                        &[],
                    )?
                    .l()?;
                let density = env.get_field(&metrics, "density", "F")?.f()?;
                Ok((env.new_global_ref(view)?, density))
            })
            .expect("a SurfaceView can be made");
        let stop = Arc::new(AtomicBool::new(false));
        let thread = thread::Builder::new()
            .name("cascade surface".into())
            .spawn({
                let (view, stop) = (view.clone(), stop.clone());
                move || {
                    if let Err(why) = draw(&context, &view, &stop, density) {
                        log::error!("cascade surface: {why}");
                    }
                }
            })
            .ok();
        Self { view, stop, thread }
    }
}

impl NativeComponent for Surface {
    fn view(&self) -> &GlobalRef {
        &self.view
    }

    fn set_prop(&mut self, _: &mut JNIEnv<'_>, _: &str, _: Option<&JsonValue>) {
        // `frame`: the board holds another listing.
        if let Some(thread) = &self.thread {
            thread.thread().unpark();
        }
    }

    fn destroy(&mut self, _: &mut JNIEnv<'_>) {
        self.stop.store(true, Ordering::Relaxed);
        if let Some(thread) = self.thread.take() {
            thread.thread().unpark();
            let _ = thread.join();
        }
    }
}

/// The native window behind the view's surface, held until dropped.
struct Window(NonNull<ndk_sys::ANativeWindow>);

impl Window {
    fn size(&self) -> (u32, u32) {
        // SAFETY: the window is held, hence valid, for as long as `self` is.
        let (width, height) = unsafe {
            (
                ndk_sys::ANativeWindow_getWidth(self.0.as_ptr()),
                ndk_sys::ANativeWindow_getHeight(self.0.as_ptr()),
            )
        };
        (width.max(0) as u32, height.max(0) as u32)
    }
}

impl Drop for Window {
    fn drop(&mut self) {
        // SAFETY: gives back the reference `ANativeWindow_fromSurface` took.
        unsafe { ndk_sys::ANativeWindow_release(self.0.as_ptr()) }
    }
}

/// The native window behind the view's surface now, if it has one: Android
/// takes the surface away when the app leaves the screen and makes another
/// when it comes back.
fn held(context: &ComponentContext, view: &GlobalRef) -> Option<Window> {
    context
        .with_env(|env| {
            let holder = env
                .call_method(
                    view.as_obj(),
                    "getHolder",
                    "()Landroid/view/SurfaceHolder;",
                    &[],
                )?
                .l()?;
            let surface = env
                .call_method(&holder, "getSurface", "()Landroid/view/Surface;", &[])?
                .l()?;
            if surface.is_null() || !env.call_method(&surface, "isValid", "()Z", &[])?.z()? {
                return Ok(None);
            }
            // SAFETY: a live environment and a valid `Surface`; the two
            // crates name the same C types.
            let window = unsafe {
                ndk_sys::ANativeWindow_fromSurface(env.get_raw().cast(), surface.as_raw().cast())
            };
            Ok(NonNull::new(window).map(Window))
        })
        .ok()
        .flatten()
}

/// Waits for the view to have a surface, and takes its native window. `None`
/// once the view is gone.
fn window(context: &ComponentContext, view: &GlobalRef, stop: &AtomicBool) -> Option<Window> {
    while !stop.load(Ordering::Relaxed) {
        if let Some(window) = held(context, view) {
            return Some(window);
        }
        thread::sleep(Duration::from_millis(8));
    }
    None
}

/// How often the render thread asks Java whether the surface is still the
/// view's, while pictures come as they should.
const ASK_EVERY: Duration = Duration::from_millis(100);

/// A native window and what wgpu draws onto it.
struct Screen {
    // Declared first, dropped first: the window outlives what is made on it.
    surface: wgpu::Surface<'static>,
    window: Window,
}

impl Screen {
    fn new(instance: &wgpu::Instance, window: Window) -> Result<Self, String> {
        // SAFETY: the window outlives the surface (see the fields' order).
        let surface = unsafe {
            instance.create_surface_unsafe(wgpu::SurfaceTargetUnsafe::RawHandle {
                raw_display_handle: Some(RawDisplayHandle::Android(AndroidDisplayHandle::new())),
                raw_window_handle: RawWindowHandle::AndroidNdk(AndroidNdkWindowHandle::new(
                    window.0.cast(),
                )),
            })
        }
        .map_err(|why| format!("no surface: {why}"))?;
        Ok(Self { surface, window })
    }
}

/// The render thread: a picture for each listing the board gets, and one at
/// every refresh while what it holds moves by itself, until the view is gone.
fn draw(
    context: &ComponentContext,
    view: &GlobalRef,
    stop: &AtomicBool,
    density: f32,
) -> Result<(), String> {
    // This thread asks Java about the surface again and again: attached once,
    // for good, rather than at each question.
    let machine = context
        .with_env(|env| env.get_java_vm())
        .map_err(|why| format!("no Java machine: {why}"))?;
    machine
        .attach_current_thread_permanently()
        .map_err(|why| format!("the thread cannot be attached: {why}"))?;

    let Some(window) = window(context, view, stop) else {
        return Ok(());
    };
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor {
        backends: wgpu::Backends::VULKAN | wgpu::Backends::GL,
        ..wgpu::InstanceDescriptor::new_without_display_handle()
    });
    let mut screen = Screen::new(&instance, window)?;
    let adapter = pollster::block_on(instance.request_adapter(&wgpu::RequestAdapterOptions {
        power_preference: wgpu::PowerPreference::HighPerformance,
        compatible_surface: Some(&screen.surface),
        ..Default::default()
    }))
    .map_err(|why| format!("no adapter: {why}"))?;
    // wgpu's own choice reserves the graphics memory 64 MB at a time, for the
    // half megabyte the marks take; some drivers charge the app the whole
    // block (a Mali-G68's does, a Mali-G72's does not).
    let (device, queue) = pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor {
        memory_hints: wgpu::MemoryHints::MemoryUsage,
        ..Default::default()
    }))
    .map_err(|why| format!("no device: {why}"))?;
    // A surface taken away between two checks is an error to note, not one to
    // end the thread on: wgpu's own handler panics, and the view then stays
    // black for good.
    device.on_uncaptured_error(Arc::new(|why| log::warn!("cascade surface: {why}")));
    let (width, height) = screen.window.size();
    let mut settings = screen
        .surface
        .get_default_config(&adapter, width.max(1), height.max(1))
        .ok_or("the adapter cannot draw onto the surface")?;
    // The marks' colours are written as they are: no conversion on the way.
    let formats = screen.surface.get_capabilities(&adapter).formats;
    if let Some(plain) = formats.iter().copied().find(|format| !format.is_srgb()) {
        settings.format = plain;
    }
    // One picture per refresh, each waited for.
    settings.present_mode = wgpu::PresentMode::Fifo;
    screen.surface.configure(&device, &settings);
    log::info!(
        "cascade surface: {} {:?}, {}x{} {:?}",
        adapter.get_info().name,
        adapter.get_info().backend,
        settings.width,
        settings.height,
        settings.format
    );

    let board = Board::shared();
    let mut painter = Painter::new(board.clone());
    let mut shown = 0;
    // When Java was last asked whether the surface is still the view's: ten
    // times a second, and at once when a picture could not be had.
    let mut asked = None::<Instant>;
    while !stop.load(Ordering::Relaxed) {
        if asked.is_none_or(|at| at.elapsed() >= ASK_EVERY) {
            // The surface the view has now. None: the app has left the screen,
            // and there is nothing to draw onto until it is back. Another: it
            // has come back, and what was made on the old one is void.
            match held(context, view) {
                Some(now) if now.0 == screen.window.0 => asked = Some(Instant::now()),
                Some(now) => {
                    screen = Screen::new(&instance, now)?;
                    (settings.width, settings.height) = (0, 0);
                    shown = 0;
                    asked = Some(Instant::now());
                }
                None => {
                    thread::park_timeout(ASK_EVERY);
                    continue;
                }
            }
        }
        // A picture that moves by itself is drawn at every refresh (the
        // presentation below waits for it); one that stands still, once.
        let turn = board.turn();
        if !board.roll(Instant::now()) && turn == shown {
            thread::park_timeout(Duration::from_millis(4));
            continue;
        }
        let (width, height) = screen.window.size();
        if width == 0 || height == 0 {
            thread::park_timeout(Duration::from_millis(4));
            continue;
        }
        // A new surface, or one whose size changed: the screen was turned.
        if (width, height) != (settings.width, settings.height) {
            (settings.width, settings.height) = (width, height);
            screen.surface.configure(&device, &settings);
        }
        let picture = match screen.surface.get_current_texture() {
            wgpu::CurrentSurfaceTexture::Success(picture)
            | wgpu::CurrentSurfaceTexture::Suboptimal(picture) => picture,
            wgpu::CurrentSurfaceTexture::Outdated | wgpu::CurrentSurfaceTexture::Lost => {
                // Set up again at the next turn, and only if the surface is
                // still the view's: setting up one Android has taken away is
                // an error.
                (settings.width, settings.height) = (0, 0);
                asked = None;
                thread::park_timeout(Duration::from_millis(4));
                continue;
            }
            _ => {
                asked = None;
                thread::park_timeout(Duration::from_millis(4));
                continue;
            }
        };
        shown = turn;
        let target = picture
            .texture
            .create_view(&wgpu::TextureViewDescriptor::default());
        let mut encoder = device.create_command_encoder(&wgpu::CommandEncoderDescriptor::default());
        painter.paint(
            &device,
            &queue,
            &mut encoder,
            &Sheet {
                target: &target,
                format: settings.format,
                size: (width as f32 / density, height as f32 / density),
                scale: density,
                // The marks start with the ground, which covers it all.
                ground: wgpu::Color::BLACK,
            },
        );
        queue.submit([encoder.finish()]);
        queue.present(picture);
        music_ui_nsh::measure::drawn();
    }
    Ok(())
}
