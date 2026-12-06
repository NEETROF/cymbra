<!--
A note for nsh's maintainers (https://github.com/longbridge/nsh): five things
measured, each with what I read in the source and a question. The article it
goes with is out:
https://dev.to/guillaume_fortin/native-shell-nsh-vs-flutter-my-piano-apps-player-rewritten-in-rust-and-timed-on-5-devices-a34
Figures and method: ../PERF.md. The source references are to the crates as
published, version 0.8.0.
-->

# Animating a canvas at the screen's rate with nsh 0.8: five things I measured

I ported the player of a Flutter piano app to nsh 0.8.0 (macOS, iOS, Android,
one code base) and timed both, drawing the same scene: notes falling onto a
keyboard, each with a soft glow, redrawn on every frame. nsh starts sooner,
holds less memory on Apple's systems and costs a fifth of Flutter's processor
time on a view that stands still. One view goes the other way, and I would like
to understand whether I am holding it wrong.

"Flutter" below is the app's own player built alone, the same scope as the
prototype.

Devices: MacBook Pro M2 Max (120 Hz), iPad Air 13" M2 (60 Hz), Galaxy Tab S6
Lite 2020 (60 Hz), Galaxy A53 5G (120 Hz). Release builds, 15-second runs driven
by a script. "Percent of a core" is the process's processor time over the run.

## 1. A blurred shadow in a `canvas`, redrawn every frame

The scene is a `canvas` whose draw closure emits from a few dozen to over a
hundred rounded rectangles per frame, each with a halo: a shadow of blur 16 to
24 points. To get the halo without the shape (Flutter's `MaskFilter.blur`), the
shape is filled 8192 points to the left of the canvas and its shadow is offset
back by as much:

```rust
p.save()
    .shadow(colour, px(sigma * 2.0), point(px(AWAY), px(0.0)))  // AWAY = 8192
    .translate(-AWAY, 0.0)
    .fill_color(white)
    .begin_path()
    /* the shape */
    .fill()
    .restore()
```

I have not measured a shadow left under its own shape, so that detour may be
part of the cost — on Android in particular.

| Falling notes, simple piece | Flutter | nsh, blurred | nsh, six outlines instead | nsh, no shadow |
|---|---|---|---|---|
| Mac, % of a core | 62 | 44 | 36 | 28 |
| iPad, % of a core | 34 | **162** | 86 | 45 |
| Android tablet, frames a second of 60 | 60 | **46–50** | 60 | 60 |
| Android tablet, memory in MB | 150–221 | 501–572 | 209 | 105–121 |
| Android phone, frames a second of 120 | 107–118 | **56** | 106 | 93–107 |

With the halo taken out of both programs (the fair comparison, since the app
can do without it), the canvas is level with Flutter or ahead on a Mac, an
iPhone 15 Pro Max and the Android tablet, behind on the iPad in this one view
(45 % of a core against 34 %), and on the 120 Hz Android phone it still shows
97 to 99 frames a second where Flutter shows 116 to 119 — which is point 5,
not the canvas.

What I read, without profiling: on Apple's systems the canvas ops are replayed
with Core Graphics (`nsh-platform-ios/src/canvas.rs`, the shadow state at
`CanvasOp::ShadowBlur`), so the blur is computed on the CPU for every pixel it
covers; on Android they are replayed in `CanvasPainter.java` with
`Paint.setShadowLayer`.

Questions:

- Is a canvas that changes on every frame a supported use, or is it meant for
  drawings that change now and then?
- Is there a cheaper way to ask for a blurred shape that I missed — a blur
  filter on a fill, a cached blurred shape that is only moved? Is the far
  offset above a bad idea on either backend?
- On Android, would a `BlurMaskFilter` or a `RenderEffect` do better than
  `setShadowLayer` here? The memory figure (500 MB against 105 without shadows)
  suggests one layer per shadowed shape.

## 2. A `gpu_view` shows two frames in three

The same scene drawn with `gpu_view` and `nsh-gpu` costs **16 % of a core on the
iPad** (Flutter: 34 %) — and shows 40 frames a second on a 60 Hz screen, 80 on a
120 Hz one. Exactly two in three, on both.

What I read: `const SLOTS: usize = 3` in `nsh-engine/src/shader_surfaces.rs`,
and a frame is skipped when no surface is free. With a local copy set to 4,
every frame arrives (19 % of a core on the iPad, 30 % on the Mac). 0.8.1 has the
same constant.

Question: is three a deliberate bound (memory?), and would four, or waiting for
a surface instead of skipping, be acceptable?

## 3. A `gpu_view` draws nothing on Android

`MountItem::GpuView { .. } => {}` in `nsh-platform-android/src/encode.rs`. Is
this planned? It is the device class where the canvas above needs it most.

What an app can do today, and what it gives: register its own native component
(`nsh_platform_android::components!`) whose view is an `android.view.SurfaceView`,
hand the surface's `ANativeWindow` to wgpu and draw from a thread of its own, the
element being `native(name).prop("frame", …)` with a number that changes at every
frame. The picture is right (Vulkan, on a Mali-G72): with the halos, 60 pictures a
second on the tablet for about 85 % of a core and 130 MB, where the canvas
gives 50 for 168 % and 551 MB, and Flutter 60 for about 150 %; on the 120 Hz
phone (Mali-G68) 118 to 119 for about 65 % of a core and 135 MB, where Flutter
gives 115 to 118 for 107 to 124 % and 155 to 160 MB. Getting them all took a detour, which is
point 5.

One thing I had to poll for: Android destroys the view's surface when the app
leaves the screen and makes another when it returns, and a `NativeComponent`
written in Rust has no `SurfaceHolder.Callback` to hear of it (nor the
activity's pause and resume). Is there a way for a component to be told, or to
ship a small Java class with the app?

And one I did not expect: with the activity stopped (the app on the home
screen), my loop on `next_frame()` kept turning, and the game with it, for half
a core. I now stop my own clock on `lifecycle() == Lifecycle::Background`. Is
it intended that frames keep coming there?

## 4. A `shader` view on Android is slower than the canvas

The same scene as one WGSL `shade` function, the notes passed as a uniform
array: same picture, **20 frames a second where the canvas gives 50** on the
tablet. At a quarter of the pixels it gives 36, at a sixteenth 48. The GPU is
busy about 30 % of the time.

What I read: `nsh-platform-android/src/shader.rs` renders off screen, reads the
frame back and hands the pixels to `NshView.shaderFrame`, which copies them into
a bitmap on the UI thread.

Questions:

- Is a path that keeps the frame on the GPU (a `SurfaceTexture` or a
  `SurfaceView` behind the view) planned for Android, as the shader surfaces do
  on Apple's systems?
- The 4096-byte limit on uniforms held 126 shapes at two `vec4f` each. Is a
  texture or a storage buffer as input something you would consider?

## 5. On Android, the request for the next frame waits behind a pending redraw

This one cost the most frames for the least reason, and I think it is one line.

An app task that loops on `next_frame().await` gets 48 to 49 frames a second on
the 60 Hz tablet whenever the frame itself is cheap to draw: the engraved page
that only moves a cursor, or the `SurfaceView` above. One frame in five is
missing, at any load, and the cores' clocks are the same as in a run that holds
60.

What the system's trace shows (`atrace gfx view sched`), on the frames that go
missing:

```
 0.00  main    Choreographer#doFrame
 0.05  main      animation          <- jsFrame: Native.frame, the engine thread wakes
 0.18  main      traversal
 0.35  main        Record View#draw()
 0.63  main          Choreographer#scheduleVsyncLocked   <- a view invalidates: a traversal is scheduled
 1.19  engine  the turn is over: requestJsFrame -> main.post(...)
16.47  main    Choreographer#doFrame
16.56  main      traversal          <- no `animation`: the frame callback was never posted
18.22  main    Choreographer#scheduleVsyncLocked          <- the posted request runs only now
33.21  main    Choreographer#doFrame
33.27  main      animation          <- one display frame late
```

What I read: `NshView.requestJsFrame` is
`main.post(() -> Choreographer.getInstance().postFrameCallback(jsFrame))`. A
`Handler.post` is a synchronous message, and `ViewRootImpl.scheduleTraversals`
puts a sync barrier on the main looper until the traversal has run, at the next
vsync. A request posted after the barrier therefore runs after that vsync, and
its callback fires on the one after. A canvas that takes a few milliseconds to
record hides it: the engine's turn ends, and posts, before the view invalidates.

With the message made asynchronous in a local copy —

```java
void requestJsFrame() {
    Message request = Message.obtain(main, () -> Choreographer.getInstance().postFrameCallback(jsFrame));
    request.setAsynchronous(true);
    main.sendMessage(request);
}
```

— everything that was losing frames for no load holds the screen's rate on the
tablet: the `SurfaceView` goes from 48.5–48.9 frames a second to 60.0–60.1, the
engraved page from 49–53 to 60.1. The canvases that held 60 still do, and the
one that is slow for its blur (point 1) stays at 50.

On the 120 Hz phone, same afternoon, two runs each, frames a second of 120:

| | nsh as published | with the change |
|---|---|---|
| Canvas of plain shapes (no shadow), simple piece | 97–104 | 119.4–119.7 |
| … dense piece | 94–95 | 115–118 |
| Scrolling staff (a canvas) | 87–97 | 118–119 |
| Engraved page | 62–85 | 108–117 |
| `SurfaceView` following `next_frame()` | 106–108 | 119.3–119.5 |

What the prototype does meanwhile, on nsh as published: the render thread is
handed the game's state rather than a list of marks, and moves the notes on by
itself at every refresh. 60 pictures a second, while `next_frame()` still comes
49 times.

Question: is there a reason for the request to be an ordinary message? (The same
may be worth a look for `requestFrames` callers on other threads, and for iOS,
which I did not trace.)

## What I can send

The prototype, the scripts that drive and time the three programs, the raw
figures and the charts. A reduced case for point 1 is a canvas of a hundred
blurred rounded rectangles moved by one point per frame.

What is not measured: energy, a high-end Android phone. Frames are counted
where each framework says they began, not where they reached the glass.
