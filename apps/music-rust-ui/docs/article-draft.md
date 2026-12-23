---
title: "Native Shell (nsh) vs Flutter: my piano app's player rewritten in Rust and timed on 5 devices"
published: false
description: "The player of a Flutter piano app and its Rust prototype built with Native Shell (nsh), timed on a Mac, an iPad, an iPhone and two Android devices: processor, graphics processor, frames, memory."
tags: rust, flutter, performance, mobile
---

<!--
Draft for dev.to: this file pastes as it is (the block above is dev.to's front
matter; `published: false` keeps it a draft there). Figures and method:
../PERF.md.

The pictures are in docs/article/ and linked by their full address on this
branch of the repository, so that dev.to shows them as they are. The branch is
not meant to be merged: it must still exist when the article is read, do not
delete it. (Uploading each picture in dev.to's editor and pasting the address
it gives would free the article from the branch.)

- perf-*.png: the charts, from docs/perf-*.svg
  (`rsvg-convert -z 2 -b white docs/NAME.svg -o docs/article/NAME.png`).
- screens-*.png: both programs playing *Ode to Joy* on one iPad Air simulator,
  Flutter's player on the left, the prototype on the right.

dev.to takes tables, so any of PERF.md's can be pasted in beside a chart.

The two links to the repository at the end point at the same branch.

article-draft.fr.md is this text in French, sentence for sentence: a change to
one is to be carried into the other.

Updated on 2026-12-23 for nsh 0.10.1: the note under the introduction, the
section "Less than three weeks later", the conclusion and a sentence of the
limits. Everything else is as first published, on nsh 0.8.0, on purpose.
-->

I build a piano-learning app in Flutter. Notes fall onto a keyboard, a staff
scrolls under a cursor, an engraved page follows the music; a Rust engine parses
the scores and makes the sound. It works, it ships on phones, tablets and
desktops, and I had no reason to leave Flutter.

Then I tried [Native Shell](https://nsh.dev) (nsh), a young Rust GUI framework that drives each
platform's own views instead of painting everything itself. In a couple of days I had
a prototype of the app's two main screens — the library and the player — running
from one Rust code base on macOS, iOS and Android. The obvious next question was
the one every "should we rewrite it in X" conversation ends on: **is it faster?**

I measured it. Twice. The first answer was flattering and wrong. The second is
more interesting.

> **Update, 23 December 2026 — nsh 0.10.1.** This article was written on nsh
> 0.8.0. nsh's maintainers answered it with fixes for most of what it found,
> and I ran the five devices again on nsh 0.10.1. The story below is as first
> published; what changed is in "Less than three weeks later", near the end,
> and the conclusion is rewritten.

## What is compared

A prototype beside a product would say nothing: the app carries accounts,
purchases, feature flags, analytics and four languages; the prototype is a
library and a player. So the Flutter side is the app's own player built alone.
Not a rewrite — the same player, state and painters, with everything else
replaced by stand-ins that do nothing. Same frame code, a tenth of the product.
**Every "Flutter" figure below is that program.**

## The first answer: "half the CPU"

Same Mac, same window size, same piece, both built optimised, driven by a script
so nobody clicks. The prototype used **23 % of a core where Flutter used about
60 %**, with a third of the memory. Both drew every frame at 120 a second.

Half the CPU is the kind of number that ends up in a slide. It had a hole, and
I knew about it: **the prototype drew less.** The app puts a soft glow around
every falling note and every lit key. Mine had flat rectangles.

## Closing the hole

I ported the missing drawing to the prototype: the glows, the gradients, the
ring a judged key leaves behind, the score pill. Screenshot against screenshot,
they now show the same thing.

![The falling notes: Flutter on the left, the nsh prototype on the right](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/screens-cascade.png)
*The falling notes (Cascade). Flutter on the left, the Rust prototype on the
right, on the same iPad simulator.*

![The scrolling staff: Flutter on the left, the nsh prototype on the right](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/screens-staff.png)
*The scrolling staff.*

![The engraved page: Flutter on the left, the nsh prototype on the right](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/screens-partition.png)
*The engraved page (Partition).*

Then three devices instead of one — a MacBook Pro (M2 Max, 120 Hz), an iPad Air
13" (M2, 60 Hz) and a five-year-old mid-range Android tablet (Galaxy Tab S6
Lite) — and two pieces: a simple one (*Ode to Joy*) and a dense one (Debussy's
first *Arabesque*).

## Finding 1: on the Mac, Rust still wins — by less

![Processor time while playing, on the Mac](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-cpu-mac.png)

Drawing the same scene, the prototype's "half" became **about 70 %** of
Flutter's processor time in the views that move all the time (44 % of a core
against 62 %), and a fifth of it on the engraved page. A third of the memory,
60 ms sooner on screen. Nobody could tell the two windows apart by eye.

Had I stopped at the laptop, this would be an article about Rust being faster.

## Finding 2: on the iPad, it is the other way round — by a lot

![Processor time while playing, on the iPad](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-cpu-ipad.png)

Four times the pixels, and the falling-notes view goes to **162 % of a core for
the prototype against 34 % for Flutter**. Both still deliver 60 frames a second,
so the eye sees nothing. The battery does.

The simple piece costs *more* than the dense one. That was the clue: the cost
follows the area of the glows, not the number of notes.

## Finding 3: on a mid-range Android tablet, each one drops frames somewhere

![Processor time while playing, on the Android tablet](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-cpu-android.png)

![Frames a second on the Android tablet](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-fps-android.png)

This is the device that matters, and the one laptops and M-series iPads hide.
Both programs keep more than a core busy in every view. The prototype cannot
hold its falling notes (**46 frames a second**, a quarter of them late). Flutter
cannot hold its engraved page (**43 to 51**): it rebuilds that page on every
frame, and on a slow core the rebuild alone overruns the 16.7 ms it has.

The dense piece makes both worse. The prototype's falling notes drop to **39**.
Flutter's page drops to **23**, because one rebuild now takes 31 ms. The prototype's page, drawn once and scrolled, stays
at 59.

Then a newer phone, a 2022 Galaxy A53 with a 120 Hz screen, which asks for
twice the frames.

![Frames a second on the Android phone](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-fps-phone.png)

Same story, one octave up: Flutter's falling notes hold 107 to 118 frames a second of 120, the prototype's **one in
two** (56), and with the glows drawn as outlines it is back at 106. On the staff
the two are level on the simple piece and the prototype ahead on the dense one
(79 against 58). And the phone warms up: after ten minutes the system holds it
back and every figure drops by a tenth to a third, which is why the two were
run turn about.

Neither framework "is slow on Android". Each program has a view written in a
way the device does not forgive.

## The glow

![What the glow costs the prototype](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-halo.png)

I added a switch to draw no glow at all. On the iPad the prototype falls from
162 % to 45 %. Three quarters of its cost was one visual effect.

The reason is in how each side draws. Flutter hands the whole frame, blur
included, to the GPU. nsh's canvas — as far as its sources say; I did not
profile it — replays the drawing with Core Graphics on Apple's systems, on the
CPU. A blur there is arithmetic on every pixel it covers, sixty times a second,
and an iPad has a lot of pixels.

It is fixable from the app's side. Drawing each glow as six stacked outlines,
ever wider and fainter, instead of a blur, **halves the cost** (86 %) and is
hard to tell from the real thing around a note. On the iPad it does not close
the gap: even with no glow at all, the prototype costs more than Flutter does
with them (45 % against 34 %).

On the Android tablet the same trick does something else: the processor's time
does not move, and the falling notes go back to **60 frames a second** (58 on
the dense piece), with a third of the memory. There the blur was not slow
arithmetic, it was the one thing the device could not finish in time. With no
glow at all the tablet holds its 60 as well — one late frame in a run — for
about 115 % of a core instead of 175 %, and 105 MB instead of 500.

## Without the glow, on both sides

![Falling notes without the glow: processor time](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-nohalo-cascade-cpu.png)

![Falling notes without the glow: frames a second](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-nohalo-cascade-fps.png)

The glow is decoration. The app can live without it, so the honest next step
was to take it out of *both* programs — a switch in the three Flutter painters
that blur something, the same switch in the prototype — and run everything
again. Same picture on both sides, a plainer one. An iPhone 15 Pro Max joined
for this pass.

While the notes fall, on the simple piece:

| | Flutter | nsh prototype |
|---|---|---|
| Mac, 120 Hz | 57 % of a core, 120 fps | **30 %**, 120 fps |
| iPad, 60 Hz | **33 %**, 60 fps | 45 %, 60 fps |
| iPhone, 120 Hz | 49 %, 120 fps | 46 %, 120 fps |
| Android tablet, 60 Hz | 60 fps | 59–60 fps |
| Android phone, 120 Hz | **116–119 fps** | 97–99 fps (119–120 with one line of nsh changed, below) |

On Apple's three devices nobody drops a frame any more, in any view. The
prototype is ahead everywhere on the Mac, level on the iPhone, and behind in
exactly one view on the iPad. On the Android tablet the falling notes are level
at the screen's rate, and what still drops frames there is Flutter's: its staff
on the dense piece (48 frames a second against 58) and its engraved page (23
against 58). Only the 120 Hz Android phone still says no to the prototype: a
frame in five is late where notes fall, blur or no blur. I blamed the canvas
for that one. I was wrong, and only saw it later (the missing frame, below).

Two things I did not expect. Taking the glow out barely moves Flutter on Apple's
systems (62 % to 57 % on the Mac, 34 % to 33 % on the iPad) — it was the GPU's
work all along — but it does on Android, where Flutter's falling notes go from
150 % of a core to about 100 %. And on the iPhone every program, in every view,
lands between 46 and 51 % of a core, which looks like the system fitting the
core's clock to the load: a figure that cannot rank much.

So the canvas is not slow, and neither is the Rust behind it. One effect was, on
the path nsh takes to draw it — and it happened to be the effect this app was
made of.

## Then I gave nsh the GPU too

![The falling notes drawn by the GPU](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-gpu.png)

nsh has a second kind of view: one the app draws itself with wgpu, on a render
thread the framework runs. I rewrote the falling notes as one of those — every
note, glow and ring a rectangle handed to the GPU, a small shader working out
each pixel's distance to the shape's edge. Same picture, a couple of hundred
lines.

The processor's cost fell to **16 % of a core on the iPad**. From 162 %. Half of
Flutter's.

And the view showed **40 frames a second on a 60 Hz screen**. Exactly two in
three; 80 on the 120 Hz Mac. The main thread asked for every frame; a third
never came. The reason is in nsh's source: a GPU view cycles through three
surfaces and skips a frame when the window server has not let one go, which at
one frame per refresh happens every third time. I changed that one constant to
four in a local copy: every frame arrives, for 19 %. That is a fix for nsh to
make, not something an app can ship — and on Android, the device that needed it
most, nsh draws nothing for such a view yet.

So the Rust side *can* be the cheaper of the two, by a wide margin, once it
draws the way Flutter does. It just cannot do it smoothly today.

On Android I tried nsh's other door to the GPU, a *shader view*: one WGSL
function run for every pixel, with the notes handed to it as a list of numbers.
Same picture — at **20 frames a second where the plain canvas gave 50**.

![The falling notes as a shader view, on the Android tablet](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-shader-android.png)

The reason is again in the source: on Android the frame is rendered off screen,
read back into memory, copied into a bitmap and drawn like any picture. Shrink the view to a quarter of its pixels and it gives 36; to
a sixteenth, 48. The GPU was idle two thirds of the time. The work was the trip
back.

In Flutter, the naive code was fast. In nsh, the naive port of the same code
was not, and the fast one meant writing a shader and reading the framework's
source. That is a statement about where each framework puts the work, and how
old each one is — not about Rust and Dart.

## On Android, I drew on my own surface — and found a missing frame

![The falling notes on a surface of the app's own, Android tablet](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-surface-android.png)

![The falling notes on a surface of the app's own, Android phone](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-surface-phone.png)

The question I should have asked on the first day: can't I just get a canvas
and draw on it from Rust, like a texture in Flutter? On Android nsh does not
offer one. But it lets an app register a native view of its own, and Android
has exactly that view: a `SurfaceView`. Three hundred lines later,
the prototype hands that surface to wgpu and draws the falling notes with the
shader I had already written for the iPad.

Right picture, halos included, 80 % of a core where the canvas took 168 % — and
**48.5 frames a second**. Not 60. With halos, without halos, drawing nothing at
all: 48.5. My render thread needed 3 ms a frame and waited for nothing.

Android's own trace showed it. nsh wakes the app at each display frame and the
app asks for the next one — by an ordinary message to the main thread. When a
view has just asked to be redrawn, Android holds ordinary messages back until
that redraw has run. The request waits one refresh; the frame comes one refresh
late. One time in five, on this scene.

It is the cheap frames that lose. A canvas that takes four milliseconds to
replay asks for its redraw *after* the app has posted its request, and never
notices. That was the answer to a figure I had filed under "unexplained": the
engraved page, the lightest view of all, giving 52 frames a second on this
tablet — and 59 in a debuggable package, where Java runs slower.

The change is one method, in the Java half of nsh's Android backend:

```java
// nsh 0.8.0, NshView.java — as published
void requestJsFrame() {
    main.post(() -> Choreographer.getInstance().postFrameCallback(jsFrame));
}

// the local copy
void requestJsFrame() {
    Message request = Message.obtain(main, () -> Choreographer.getInstance().postFrameCallback(jsFrame));
    request.setAsynchronous(true);   // no longer held back behind a pending redraw
    main.sendMessage(request);
}
```

Nothing else touched, in a local copy of nsh, same devices, same afternoon:

| Frames a second | nsh as published | with the change |
|---|---|---|
| Tablet, 60 Hz — engraved page | 49–53 | 60 |
| … my surface, following nsh's frames | 48.5–48.9 | 60 |
| … falling notes on the canvas, with their glow | 50 | 51 |
| Phone, 120 Hz — falling notes on the canvas, no glow | 97–104 | 119–120 |
| … scrolling staff | 87–97 | 118–119 |
| … engraved page | 62–85 | 108–117 |

60 everywhere it was missing; the one row that does not move is the blur, which
was never a message. And the phone's plain canvas, which I had written off at
"a frame in five late", shows 119 to 120. It never was too slow for 8.3 ms. It
was waiting for a message.

That method is for nsh to ship. What an app can ship is not to depend on it. My
render thread used to be handed a list of rectangles at each of nsh's frames;
it now gets the game itself, and works out where the notes are at the instant
it draws (simplified):

```rust
// before: at each of nsh's frames, the app lists what to draw
board.show(&cascade_marks(&piano, size, &session));

// now: it leaves the game, and the render thread moves it on by the time passed
let left = session.clone();
board.play(move |since| {
    let mut session = left.clone();
    ahead(&mut session, since);
    cascade_marks(&piano, size, &session)
});
```

With that, on **nsh as published**, the falling notes with their glow on the
simple piece:

| | Flutter | nsh, canvas | nsh, my own surface |
|---|---|---|---|
| Tablet, 60 Hz — pictures a second | 60 | 50 | **60** |
| … processor, percent of a core | 147 | 168 | **85** |
| … memory | 150–170 MB | 550 MB | **130 MB** |
| Phone, 120 Hz — pictures a second | 115–118 | 40–54 | **118–119** |
| … processor, percent of a core | 107–124 | 140 | **63–69** |
| … memory | 155–160 MB | 480–530 MB | **135 MB** |

(Memory with the sound off on both sides; with it on, Flutter holds 220 MB on
the tablet.) On the dense piece Flutter falls to 89–99 pictures a second on the
phone for 135 % of a core; the surface stays at 118–119 for 65–74 %. One
reserve: on the phone 1 to 4 % of its pictures come late, none on the tablet.
And the game's logic still ticks 49 times a second underneath on the tablet; I
could not see it.

That phone figure for memory was 200 MB at first — more than Flutter. wgpu,
left to itself, reserves GPU memory 64 MB at a time: a desktop's habit, for the half megabyte my rectangles need. The
tablet's driver does not bill a block until it is used; the phone's bills all
of it at once. One line — `memory_hints: wgpu::MemoryHints::MemoryUsage` — and
65 MB were gone, for the same frames. Defaults are tuned for somebody's
machine; it is worth asking whose.

Owning the surface means owning its life, too. The first time I left the app
and came back, the notes' half of the screen was black for good: Android had
taken the surface away and made another, and my thread had died setting up the
old one. And on the home screen the prototype went on playing, for half a core:
nsh's frames keep coming in the background, where Flutter's clock stops. A few
lines each to fix. Flutter has dealt with both for years so that I never had to
know.

So the earlier sentence needs amending. On Android the Rust side can be the
cheaper of the two *and* smooth today — if the app brings its own surface,
its own shader and its own clock. That is a game engine's way of working, more
than a UI framework's.

## And what was the GPU doing all along?

![The GPU's load on the iPad](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-gpu-load.png)

A small CPU figure means little if the work moved next door, so I went back and
read the GPU's load too — with whatever each system would tell me: the driver's
per-process count on the Mac, a Metal System Trace on the iPad, two kernel
figures on the Samsung tablet. Three instruments, so the numbers compare
programs on one device, never devices.

On the iPad the answer is clean. While the notes fall:

- Flutter keeps the GPU busy **18 % of the time**, for a third of a core.
- The prototype's canvas keeps it busy **4 %** — only the system putting the
  finished picture on screen — for 1.6 cores.
- The prototype's GPU view keeps it busy **18 %**, for a sixth of a core, while
  showing two frames in three.

So Flutter's 34 % was never the whole bill, and nsh's 162 % was never a fair
picture of the work either: each had paid on a different processor. And
Flutter's GPU load is the same 17 to 18 % in all three views, even on a page
that barely changes: that is what redrawing a full-screen surface sixty times a
second costs, whatever is on it. The prototype's page costs 6 %.

On the Mac the prototype is lighter on both processors (a third of Flutter's
GPU time). On the Android tablet, where the system's canvas already draws with
the GPU, it is heavier on both: busy as often as Flutter or more, at twice the
clock speed.

One caution I had to learn: "busy 18 % of the time" is not "18 % loaded". A GPU
slows its clock when little is asked of it, and only the tablet told me its
clock.

## What stays true for the Rust side

- **Start-up**: 140 ms to the first screen on the iPad against 300. Flutter's
  floor is its engine: this is its player alone, the product already cut out.
- **Memory** on Apple's systems: a third to a half. (On Android it depends how
  the notes are drawn. With their glow on nsh's canvas: 550 MB against
  Flutter's 160 on the tablet. On a surface of the app's own: 130 MB there, and
  135 against 155–160 on the phone.)
- **Anything that mostly stands still**: the page view costs 10 % of a core
  where Flutter's costs 34 %.

## Four ways I measured the wrong thing first

Each of these produced clean, plausible numbers.

1. **A window behind another one costs less.** Launched from a shell, one app's
   window stayed in the background. My first comparison was a hidden window
   against a visible one.
2. **An app left running costs the next one.** One series never closed the
   Flutter program's windows. By the end, twenty of them were playing behind the others.
3. **A locked tablet keeps answering.** Behind its lock screen an app launches,
   "plays" and reports every frame on time, at a third of the CPU. Wonderful
   numbers.

4. **A 120 Hz iPhone shows 60 frames a second unless the app asks.** One key in
   `Info.plist`, which Flutter's template has and my hand-written one did not.
   The prototype's first iPhone series drew half the frames of Flutter's,
   for less CPU. Flattering, again.

One I feared and that mostly did not matter: the prototype's Android package was
still marked debuggable. Run for run against one that was not, on the phone, the
frames were the same and the CPU 5 % lower. On the tablet one view went the
other way — the engraved page gives 59 frames a second with the mark and 52
without. It took a system trace, much later, to see why (the missing frame,
above).

And the big one, which is not a bug: **the prototype that draws less looks
faster.** The 23 % was real. It just was not a measurement of the same thing.

## Less than three weeks later: nsh 0.10.1

I sent these findings to nsh's maintainers. Versions 0.9.0, 0.10.0 and 0.10.1
followed, and several of their changes quote the figures above:

| What I had found on nsh 0.8.0 | What nsh changed |
|---|---|
| A canvas's glow is blurred on the CPU at every frame | A shape's blurred shadow is blurred once, kept, and drawn again — on Apple's systems and on Android |
| A GPU view shows two frames in three | Four surfaces instead of three |
| On Android, the request for the next frame waits behind a redraw | It is sent past that barrier |
| On Android, a GPU view shows nothing | It shows |
| On Android, a shader view's picture is read back and copied | A shader that fills its view draws to a surface of its own |
| On Android, the app goes on playing in the background | Frames are parked while the window is hidden |

So I ran everything again. The prototype moved from nsh 0.8.0 to 0.10.1 with
two lines changed, neither of them in its drawing. On each of the five devices
three programs took turns in one session: Flutter's player, the prototype on
nsh 0.8.0 as I had left it, and the same prototype on nsh 0.10.1.

![The falling notes with their glow, on nsh 0.8.0 and on nsh 0.10.1](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-0101-cascade.png)

The falling notes with their glow, on the simple piece:

| | Flutter | nsh 0.8.0 | nsh 0.10.1 |
|---|---|---|---|
| Mac, 120 Hz | 60 % of a core | 47 % | **31 %** |
| iPad, 60 Hz | **35 %** | 158 % | 59 % |
| iPhone, 120 Hz | 55 %, 120 fps | 159 %, 102–108 fps | **47 %**, 120 fps |
| Android phone, 120 Hz | 107–120 fps | 39–52 fps | **118–120 fps** |
| Android tablet, 60 Hz | 60 fps | 20–47 fps | 58–59.5 fps |

**The blur is no longer the bill.** On the iPad the glow used to add 113 points
of a core to the falling notes; it now adds 14. On the iPhone the view costs
the same with its glow as without. On both Android devices the canvas holds the
screen's rate with its glow, in a quarter of the memory or less: about 100 MB
where it took about 500, and less than Flutter.

**The GPU view shows every frame**, with nsh as published: 120 of 120 on the
Mac and 60 of 60 on the iPad, for a quarter and a fifth of a core — under half
of Flutter's on the Mac, a little over half on the iPad. On the iPhone it shows
112 to 119 of 120. It now shows on Android too, where it turns out to be the
dearest way to draw this scene: a whole core.

**The missing frame is back.** The phone's canvas without any glow goes from
88 frames a second to 119–120, and the tablet's engraved page from 49 to 60 —
what my one-method change had given in a local copy.

![Frames a second on the Android phone, on nsh 0.8.0 and on nsh 0.10.1](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-0101-phone.png)

![Frames a second on the Android tablet, on nsh 0.8.0 and on nsh 0.10.1](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-0101-tablet.png)

**On Android it is now Flutter that drops frames.** On the phone, on the dense
piece, Flutter's falling notes show 61 to 81 frames a second and its staff 57;
the prototype's show 112 and 110. On the tablet Flutter's engraved page still
gives 49, and 22 on the dense piece; the prototype holds 58 to 60 in all three
views, on both pieces.

**My own surface is no longer needed.** It was the only way to 120 frames a
second on the phone. The plain canvas gets there now, for about the same
processor time, and keeps the GPU busy 22 % of the time where Flutter keeps it
busy 52 %. The surface, the shader and the clock of the section above are code
I could delete.

**What did not move.** The iPad's falling notes on the canvas still cost more
than Flutter's: 59 % of a core against 35 %, and 45 % against 34 % with no glow
at all. A canvas replayed on the CPU is still that; the GPU is busy 4 % of the
time under it. The GPU view is the answer there, at 20 %. Start-up and memory
are where they were, on the prototype's side. I did not try again leaving the
app and coming back.

**And a fifth way to measure the wrong thing.** Flutter's player holds the
screen in landscape. The prototype followed the way the device lay, and that
day the iPad and the iPhone lay in portrait: my first series compared a tall
window with a wide one. Clean, plausible numbers, once more. I threw them
away, held both in landscape and ran the two devices again.

## So, is it faster?

On nsh 0.8.0 it depended on the device, the view, and one blur. Without the
blur the prototype was level or ahead on four devices of five; the fifth, the
120 Hz Android phone, was losing its frames to a message that arrived late
inside the framework, not to the drawing. And only a surface of its own made
the prototype the cheaper of the two on Android, glow included — for code a UI
framework is supposed to spare me.

On nsh 0.10.1 the blur and the message are out of the answer. With the glow,
on the canvas, the prototype is level or ahead in every view on four devices of
five, and on the two Android devices it holds frames that Flutter drops. The
fifth is the iPad, where its falling notes still cost more than Flutter's — and
a little over half of Flutter's as a GPU view. It starts sooner and weighs less
on all five.

If I had to compress it: a framework that drives native views and rasterises
its canvas on the CPU starts quicker, weighs less, and is excellent at
interfaces that mostly stand still; a framework that owns a GPU renderer costs
more to load and then does not care how many pixels you animate. A player with
notes falling at 60 frames a second on a tablet is the second kind of problem.
The iPad still says so. The other four say how much of that gap a framework can
close in three weeks.

One thing no chart shows: I was very surprised by how easily these two screens
moved to nsh, and by how mature this very young framework already is — it is at
version 0.8.0. The two flaws I ran into in it come down to one constant and one
method. Both were fixed, and the blur with them, less than three weeks after I
wrote that sentence.

That said, I am not rewriting the app. I did learn where its own weak spot is — that page
view on Android — which no amount of looking at a MacBook would have shown me.

## Limits, stated once

Two days, a few runs of 15 seconds each, five devices — no high-end Android
phone — and on the dense piece two runs only. Frames are counted where each framework says
they began, not where they reached the glass. The GPU's load was read three
different ways on three systems, and as time busy, not work done. Nobody
measured the energy. The key-to-sound delay was not measured. nsh is at 0.8; what I say about its internals comes from reading its
source, not from a profiler. The GPU view was tried on the Mac and the iPad
only, and its frames are counted where the render thread encodes them; the
shader view on the tablet only. The app's own surface was never tried with the
screen turned off, split, or on a second display. The pass on nsh 0.10.1 is one
day and two rounds a device, with a warm phone; sign-in and going to the
background were not tried again on it.

The scripts, both programs, the figures and the charts are in
[the repository](https://github.com/NEETROF/cymbra/tree/philip/hopeful-fermat-a09528/apps/music-rust-ui); the full write-up, with every table and the
method, is [PERF.md](https://github.com/NEETROF/cymbra/blob/philip/hopeful-fermat-a09528/apps/music-rust-ui/PERF.md).
