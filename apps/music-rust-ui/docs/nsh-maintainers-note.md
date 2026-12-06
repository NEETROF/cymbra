<!--
A note to send to nsh's maintainers (https://github.com/longbridge/nsh) before
the article goes out: four things measured, each with what I read in the source
and a question. Figures and method: ../PERF.md. The source references are to the
crates as published, version 0.8.0.
-->

# Animating a canvas at the screen's rate with nsh 0.8: four things I measured

I ported the player of a Flutter piano app to nsh 0.8.0 (macOS, iOS, Android,
one code base) and timed both, drawing the same scene: notes falling onto a
keyboard, each with a soft glow, redrawn on every frame. nsh starts sooner,
holds less memory on Apple's systems and costs a fifth of Flutter's processor
time on a view that stands still. One view goes the other way, and I would like
to understand whether I am holding it wrong.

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
| Android phone, frames a second of 120 | 109–118 | **56** | 106 | 93–107 |

With the halo taken out of both programs (the fair comparison, since the app
can do without it), the canvas is level with Flutter or ahead on a Mac, an
iPhone 15 Pro Max and the Android tablet, behind on the iPad in this one view
(45 % of a core against 34 %), and on the 120 Hz Android phone it still shows
97 to 99 frames a second where Flutter shows 115 to 120.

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
- On a 120 Hz Android phone, is there something a canvas of a hundred plain
  shapes can do to fit in 8.3 ms — or is replaying the ops in `CanvasPainter.java`
  the floor today?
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

## What I can send

The prototype, the scripts that drive and time the three programs, the raw
figures and the charts. A reduced case for point 1 is a canvas of a hundred
blurred rounded rectangles moved by one point per frame.

What is not measured: energy, an iPhone, a high-end Android phone. Frames are
counted where each framework says they began, not where they reached the glass.
