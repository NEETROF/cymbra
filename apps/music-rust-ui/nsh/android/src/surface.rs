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

/// Waits for the view to have a surface, and takes its native window. `None`
/// once the view is gone.
fn window(context: &ComponentContext, view: &GlobalRef, stop: &AtomicBool) -> Option<Window> {
    while !stop.load(Ordering::Relaxed) {
        let found = context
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
                    ndk_sys::ANativeWindow_fromSurface(
                        env.get_raw().cast(),
                        surface.as_raw().cast(),
                    )
                };
                Ok(NonNull::new(window))
            })
            .ok()
            .flatten();
        if let Some(window) = found {
            return Some(Window(window));
        }
        thread::sleep(Duration::from_millis(8));
    }
    None
}

/// The render thread: a picture for each listing the board gets, and one at
/// every refresh while what it holds moves by itself, until the view is gone.
fn draw(
    context: &ComponentContext,
    view: &GlobalRef,
    stop: &AtomicBool,
    density: f32,
) -> Result<(), String> {
    // Declared first, dropped last: after the wgpu surface made on it.
    let Some(window) = window(context, view, stop) else {
        return Ok(());
    };
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor {
        backends: wgpu::Backends::VULKAN | wgpu::Backends::GL,
        ..wgpu::InstanceDescriptor::new_without_display_handle()
    });
    // SAFETY: the window outlives the surface (see above).
    let surface = unsafe {
        instance.create_surface_unsafe(wgpu::SurfaceTargetUnsafe::RawHandle {
            raw_display_handle: Some(RawDisplayHandle::Android(AndroidDisplayHandle::new())),
            raw_window_handle: RawWindowHandle::AndroidNdk(AndroidNdkWindowHandle::new(
                window.0.cast(),
            )),
        })
    }
    .map_err(|why| format!("no surface: {why}"))?;
    let adapter = pollster::block_on(instance.request_adapter(&wgpu::RequestAdapterOptions {
        power_preference: wgpu::PowerPreference::HighPerformance,
        compatible_surface: Some(&surface),
        ..Default::default()
    }))
    .map_err(|why| format!("no adapter: {why}"))?;
    let (device, queue) =
        pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor::default()))
            .map_err(|why| format!("no device: {why}"))?;
    let (width, height) = window.size();
    let mut settings = surface
        .get_default_config(&adapter, width.max(1), height.max(1))
        .ok_or("the adapter cannot draw onto the surface")?;
    // The marks' colours are written as they are: no conversion on the way.
    let formats = surface.get_capabilities(&adapter).formats;
    if let Some(plain) = formats.iter().copied().find(|format| !format.is_srgb()) {
        settings.format = plain;
    }
    // One picture per refresh, each waited for.
    settings.present_mode = wgpu::PresentMode::Fifo;
    surface.configure(&device, &settings);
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
    while !stop.load(Ordering::Relaxed) {
        // A picture that moves by itself is drawn at every refresh (the
        // presentation below waits for it); one that stands still, once.
        let turn = board.turn();
        if !board.roll(Instant::now()) && turn == shown {
            thread::park_timeout(Duration::from_millis(4));
            continue;
        }
        shown = turn;
        let (width, height) = window.size();
        if width == 0 || height == 0 {
            continue;
        }
        if (width, height) != (settings.width, settings.height) {
            (settings.width, settings.height) = (width, height);
            surface.configure(&device, &settings);
        }
        let picture = match surface.get_current_texture() {
            wgpu::CurrentSurfaceTexture::Success(picture)
            | wgpu::CurrentSurfaceTexture::Suboptimal(picture) => picture,
            wgpu::CurrentSurfaceTexture::Outdated | wgpu::CurrentSurfaceTexture::Lost => {
                surface.configure(&device, &settings);
                continue;
            }
            _ => continue,
        };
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
        picture.present();
        music_ui_nsh::measure::drawn();
    }
    Ok(())
}
