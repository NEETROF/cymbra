# Speed — the nsh prototype beside the Flutter app's player (a measurement)

The trials before this one asked whether things can be done at all
([HUB.md](HUB.md), [SHOP.md](SHOP.md), [PUSH.md](PUSH.md)). This one asks **what
they cost to run**: two programs, built optimised, opening the same screens and
playing the same two pieces on a Mac, an iPad, an iPhone and two Android
devices.

| | |
|---|---|
| **Flutter** | the app's own player built alone ([`flutter/`](flutter/README.md)): the app cut down to what the prototype does and nothing else — its player, dialog, state and painters, with accounts, flags, purchases, Firebase, usage tracking and the rest replaced by stand-ins that do nothing. The tools call it the *twin* |
| **The nsh prototype** | the library and the player in Rust ([APP.md](APP.md)), drawing what the app draws — halos, gradients, the rings a judged key leaves, the score pill |

**The whole app is left out.** It was timed in the same runs and read as its
player in every view — the processor time while playing to the percent on the
Mac and the iPad, the same frames on Android, 2 to 15 % more memory — so its
figures said nothing more.

It was done in two passes. The first timed the prototype when it drew less than
the app; its figures are [kept below](#the-first-pass) because they read
differently now. This is the second pass: **the same scene on both sides, and a
Flutter program of the same scope.**

**Since then nsh has moved on.** Everything below was measured on nsh 0.8.0. On
2026-12-23 the five devices were measured again on nsh 0.10.1, which changes
what items 1 to 3, 6, 7 and 9 say: see
[Again, on nsh 0.10.1](#again-on-nsh-0101).

## What came out

1. **Drawing the same scene, who is ahead depends on the machine.** In the view
   where notes fall (Cascade) the prototype uses 44 % of a core against Flutter's
   62 % on the Mac, **162 % against 34 % on the iPad**, and on a 2020 Android
   tablet it is the one that drops frames (46 a second against 60, 39 on the
   dense piece).
2. **The halos are most of that.** Without them the prototype's Cascade falls
   from 162 % to 45 % on the iPad. Flutter asks its graphics processor for a
   blur; nsh's canvas has the processor compute it. Drawn as a few stacked
   outlines instead, they cost half (86 %).
3. **Drawn by the graphics processor, the prototype's Cascade is the cheapest of
   all — and nsh then shows two frames in three.** nsh has views an app draws
   itself with wgpu. The same Cascade as one of those costs 16 % of a core on
   the iPad (Flutter: 34 %) and 25 % on the Mac (Flutter: 62 %), but only 40
   pictures a second reach a 60 Hz screen, 80 a 120 Hz one. The cause is one
   constant in nsh; with it raised in a local copy, every frame is there, for
   19 % and 30 %. See [below](#the-cascade-on-the-graphics-processor). On
   Android nsh has no such view; its other way to the graphics processor, a
   shader view, shows the same picture at 20 frames a second where the canvas
   gives 50 ([below](#the-cascade-as-a-shader-view-on-android)). A view of the
   app's own does better: see 9.
4. **Read with the graphics processor's load, the picture changes on the iPad
   and not elsewhere.** There the prototype's canvas keeps it busy 4 % of the
   time and Flutter 18 %: Flutter's small processor figure is partly work done
   elsewhere. On the Mac the prototype is lighter on both processors; on the
   Android tablet it is heavier on both. See
   [below](#the-graphics-processors-load).
5. **Where little is redrawn, the prototype wins everywhere.** Its engraved page
   (Partition) costs 9 to 14 % of a core where Flutter's costs 34 to 54 % — and
   on the Android tablet it is Flutter that drops frames there (43 to 51 a
   second on the simple piece, 23 on the dense one). The prototype's own figure on
   the simple piece was 59 with a package marked debuggable and is 49 to 53
   without the mark — a frame request of nsh's that arrives late, not load
   (see 9); on the dense one it holds 58.
6. **On a 2022 Android phone with a 120 Hz screen, the same as on the tablet,
   at twice the frames.** Flutter's Cascade holds 107 to 118 frames a second
   of 120, the prototype's half of that; in the Staff view the two are level,
   and the prototype ahead on the dense piece. See
   [below](#on-an-android-phone).
7. **With the halos left out on both sides, the prototype is level or ahead on
   four devices of five.** Ahead in every view on the Mac (Cascade 27–32 % of a
   core against 56–57 %), level on an iPhone (46–49 % against 48–50 %) and on
   the Android tablet (60 frames a second each, where it gave 46–50 with
   halos), behind in the Cascade only on the iPad (45 % against 33 %). On the
   120 Hz Android phone it still drops a frame in five (97–99 a second against
   116–119) — a request of nsh's that arrives late, not the drawing (item 9).
   See [below](#without-halos-on-both-sides).
8. **Lighter and quicker on Apple's systems, not on Android.** A third to a half
   of the memory and a start-up 60 to 165 ms shorter on the Mac and the iPad;
   on the tablet the two start alike and the prototype's Cascade holds three
   times Flutter's memory.
9. **On Android, a surface of the app's own gives the prototype the graphics
   processor — halos included.** A native `SurfaceView` registered with nsh
   and drawn with wgpu shows the Cascade *with its halos* at 60 pictures a
   second on the tablet for 83–86 % of a core, where Flutter takes
   141–152 % and nsh's canvas 168 % for 50; and at 118–119 of 120 on the
   phone for 63–74 %, where Flutter takes 107–137 % and falls to
   89–99 pictures on the dense piece. On the way it showed why light views
   lost a frame in five on both devices: nsh asks for its next frame by a
   message Android holds back behind a pending redraw. One line in nsh cures
   it (the screen's rate everywhere it was tried, in a local copy — on the
   phone the canvas without halos goes from 97–104 frames a second to
   119–120); what the repository builds does without, the surface keeping
   time itself. See
   [below](#the-cascade-on-a-surface-of-its-own-on-android).

Read the [limits](#what-this-does-not-say) before quoting any of it.

## Again, on nsh 0.10.1

nsh 0.9.0 (2026-12-09), 0.10.0 and 0.10.1 (2026-12-18) came out after the rest
of this page was written. Several of their changes answer what it found, and
nsh's own descriptions of them quote these figures:

| What was found here, on 0.8.0 | What nsh changed | In |
|---|---|---|
| A canvas's halos are blurred by the processor on every frame (item 2) | On macOS and iOS the blurred shadow of a filled shape is blurred once into a small image, kept, and drawn again (longbridge/nsh#4750, #4788, #5647); a replayed drawing reuses its colours and draws rectangles as rectangles (#5053) | 0.9.0, 0.10.0 |
| The same on Android, where the halos also cost 300 MB | Blurred canvas shadows are drawn from kept masks (#5644); a drawing's paths are kept between replays (#4986, #6139) | 0.9.0, 0.10.0 |
| A GPU view shows two frames in three (item 3) | Four surfaces instead of three (#4307) | 0.9.0 |
| On Android the next frame is asked for by a message the system holds back (item 9) | Asked for past that barrier (#4741) | 0.9.0 |
| On Android the app goes on playing off screen | Frames are parked while the window is hidden (#4753) | 0.9.0 |
| On Android a shader view's picture is read back and copied on every frame | A shader that fills its view presents to a surface of its own (#4786) | 0.9.0 |
| On Android a GPU view shows nothing | GPU views' frames are shown (#5645) | 0.10.0 |

**What was done.** The prototype was moved from nsh 0.8.0 to 0.10.1 and
nothing of its drawing was touched: two lines changed (the wgpu nsh brings went
from 29 to 30: a vertex layout is now an `Option`, and the Android surface
hands its finished picture to the queue), and nsh's sign-in module, whose
latest release is built on nsh 0.9, is a copy beside the app with that one
requirement moved (`nsh/vendor/nsh-oauth2`). The GPU view, kept to Apple's
systems until then, was let through on Android. Then three programs took turns
on each device, the same day: Flutter's player (the builds of the earlier
pass), the prototype on nsh 0.8.0 as it was committed, and the prototype on
nsh 0.10.1. Two rounds, 15 seconds a cell. The columns below are this session's
own.

**All three were held in landscape.** Flutter's player asks for it on a phone
and on a tablet; the prototype follows the way the device is held, and the iPad
and the iPhone lay in portrait that day. A first series there compared a
portrait prototype with a landscape Flutter; it was thrown away, the
prototype's two builds were given landscape only (`IOS_ORIENTATION=landscape`,
`nsh/ios/bundle.sh`) and the series run again: 1590 × 1192 points for all
three on the iPad, 932 × 430 on the iPhone, 853 × 384 on the Android phone.
On the Android tablet the prototype's window is 1333 × 800 and Flutter's
1333 × 752, 48 points less of the height; why was not looked into.
The earlier pass has the iPad in landscape; how the iPhone lay then was not
written down.

![The Cascade with its halos, on nsh 0.8.0 and on nsh 0.10.1](docs/perf-0101-cascade.svg)

![The Staff with its halos, on nsh 0.8.0 and on nsh 0.10.1](docs/perf-0101-views.svg)

### On the Mac, the iPad and the iPhone

**With the halos**, percent of a core, Flutter / nsh 0.8.0 / nsh 0.10.1. Every
frame is on time unless said (120 a second on the Mac and the iPhone, 60 on
the iPad); Flutter has no Partition on a phone:

| | Cascade | Staff | Partition |
|---|---|---|---|
| Mac, *Ode to Joy* | 60–61 / 47 / **31** | 47–48 / 30–33 / **27–29** | 47 / 10–11 / 11 |
| Mac, *Arabesque* | 66 / 50–51 / **38–39** | 48–49 / 40 / **37** | 58–59 / 13 / 13–14 |
| iPad, *Ode to Joy* | 35 / 156–159 / **59** | 38 / 47 / **33–34** | 34 / 9–10 / 9–10 |
| iPad, *Arabesque* | 39 / 104–105 / **49–50** | 38 / 46 / **38** | 42 / 14 / 14 |
| iPhone, *Ode to Joy* | 54–55 / 155–162 (102–108 frames a second) / **47** | 54–55 / 83–85 / **48–49** | — / 84–86 / **48–49** |
| iPhone, *Arabesque* | 54–55 / 112 (110 frames a second) / **47–48** | 52–53 / 69 / **48** | — / 69 / **48** |

**Without the halos**, the same three:

| | Cascade | Staff | Partition |
|---|---|---|---|
| Mac, *Ode to Joy* | 59–61 / 25–27 / 27–28 | 45–48 / 26–27 / 26 | 44–45 / 10 / 11 |
| Mac, *Arabesque* | 67 / 35 / 34–35 | 49–50 / 37 / 35–37 | 59 / 13 / 13 |
| iPad, *Ode to Joy* | 34 / 44–45 / 44–45 | 37 / 33–35 / 33–34 | 34 / 9–10 / 9 |
| iPad, *Arabesque* | 34 / 38 / 38 | 35 / 37 / 37 | 42 / 13–14 / 14 |
| iPhone, *Ode to Joy* | 49 / 46–47 / 47–48 | 48–49 / 48–50 / 49–50 | — / 50 / 50 |
| iPhone, *Arabesque* | 50 / 48 / 49 | 49–50 / 48 / 48–49 | — / 48 / 49 |

**The Cascade as a GPU view** (`CYMBRA_GPU`), with its halos. "Drawn" is the
pictures the render thread encoded; the main thread's own frames are all there
in every cell:

| | Flutter | nsh 0.8.0 | nsh 0.10.1 |
|---|---|---|---|
| Mac, *Ode to Joy*: percent of a core | 60–61 | 21–22 | 25–29 |
| — pictures drawn a second (screen: 120) | 120 | **80** | **120** |
| Mac, *Arabesque*: percent of a core | 66 | 25 | 31 |
| — pictures drawn a second | 120 | **80** | **120** |
| iPad, *Ode to Joy*: percent of a core | 35 | 16 | 20–21 |
| — pictures drawn a second (screen: 60) | 60 | **40** | **59.9** |
| iPad, *Arabesque*: percent of a core | 39 | 20–21 | 23–24 |
| — pictures drawn a second | 60 | **40** | **59.9** |
| iPad, *Ode to Joy*: memory, MB | 309–310 | 160 | 182 |
| iPad, *Ode to Joy*: the graphics processor busy | 17.8 % | 17.3 % | 26.0 % |
| iPhone, *Ode to Joy*: percent of a core | 54–55 | 23–24 | 25 |
| — pictures drawn a second (screen: 120) | 120 | **79** | **112–117** |
| iPhone, *Arabesque*: percent of a core | 54–55 | 29 | 31–32 |
| — pictures drawn a second | 120 | **77** | **118–119** |
| iPhone, *Ode to Joy*: memory, MB | 280–286 | 163–165 | 171 |

What it says:

- **The halos of a canvas cost a small part of what they did.** On the iPad
  they added 113 points of a core to the Cascade (45 → 158); they now add 14
  (45 → 59). On the Mac they added 20 points and now add 4. On the iPhone,
  where 0.8.0 took 155–162 % and lost frames, the Cascade costs the same with
  halos as without (47 %).
- **On the iPhone the prototype's canvas is now under Flutter in every view
  both have**: 47 % against 54–55 % where notes fall, 48–49 % against 54–55 %
  on the staff, with every frame on time.
- **The iPad's Cascade as a canvas is still behind Flutter**: 59 % of a core
  against 35 %, and 44–45 % against 34 % with no halo at all, which no release
  moved. What is left is the canvas itself, replayed by the processor on every
  frame: the graphics processor is busy 4.3 % of the time under it, on either
  version, and 17.8 % under Flutter. The Staff view, whose lit notes have
  halos too, goes from over Flutter's figure to level with it or under
  (33–34 against 38, 38 against 38).
- **The GPU view now shows every frame, with nsh as published** — on the Mac
  (120 a second) and the iPad (59.9 of 60), for 25–31 % and 20–24 % of a core:
  under half of Flutter's on the Mac, a little over half on the iPad. That is
  what the local copy with four surfaces had given
  ([below](#the-cascade-on-the-graphics-processor)): the cause was that
  constant. On the iPhone it shows 112 to 119 of 120, not quite all. It is not
  free: on the iPad the graphics processor is busy 26 % of the time (Flutter:
  17.8 %; 0.8.0 at 40 pictures: 17.3 %), and the fourth surface is 22 MB.
- **Nothing else moved.** The Partition on the Mac and the iPad, every cell
  without halos and the memory are within two points or a few megabytes of
  0.8.0's (Cascade, with halos: 133–136 MB against 141–145 on the Mac,
  149–150 against 148 on the iPad, 96 against 95–96 on the iPhone, where
  Flutter holds 369–395, 309–310 and 280–286). Start-up too: the first frame
  269–300 ms after the app is asked for on the Mac (0.8.0: 299–310; Flutter:
  304–368), and after the process starts 136–145 ms on the iPad (0.8.0:
  115–139; Flutter: 300–316) and 134–147 ms on the iPhone (0.8.0: 137–150;
  Flutter: 282–292).

### On the Android phone

Samsung Galaxy A53 5G, 120 Hz, as [below](#on-an-android-phone). Flutter ran
without its sound (the prototype has none on Android). The phone was warm from
the first run to the last, 32 to 35 °C, and the three took turns.

![Frames a second on the Android phone, on nsh 0.8.0 and on nsh 0.10.1](docs/perf-0101-phone.svg)

Frames a second, of 120, then percent of a core, Flutter / nsh 0.8.0 /
nsh 0.10.1:

| With the halos | Frames a second | Percent of a core |
|---|---|---|
| Cascade, *Ode to Joy* | 107–120 / 39–52 / **118–120** | 102–116 / 134–137 / **72–96** |
| Cascade, *Arabesque* | 61–81 / 35–44 / **112** | 99–122 / 126–135 / **106–107** |
| Staff, *Ode to Joy* | 98–112 / 84–90 / **119–120** | 121–124 / 106–119 / **82–91** |
| Staff, *Arabesque* | 57–58 / 77–80 / **109–112** | 108 / 125–128 / **102–104** |
| Partition, *Ode to Joy* | — / 84–88 / **119–120** | — / 119–126 / **90–91** |
| Partition, *Arabesque* | — / 82–85 / **114** | — / 128–132 / **102–103** |

| Without the halos | Frames a second | Percent of a core |
|---|---|---|
| Cascade, *Ode to Joy* | 118–120 / 88–89 / **119–120** | 94–95 / 81–85 / 85–86 |
| Cascade, *Arabesque* | 88–99 / 88–97 / **113** | 107–119 / 104 / **93–94** |
| Staff, *Ode to Joy* | 109–113 / 79–84 / **119** | 114–117 / 79–80 / 85–86 |
| Staff, *Arabesque* | 56–58 / 96–100 / **113–114** | 96–97 / 113–115 / 88–101 |

The Cascade with its halos, *Ode to Joy*, each way nsh has to draw it:

| | Flutter | nsh 0.8.0 | nsh 0.10.1 |
|---|---|---|---|
| Canvas: frames a second | 107–120 | 39–52 | **118–120** |
| — percent of a core | 102–116 | 134–137 | **72–96** |
| — memory the system charges, MB | 152–158 | 471–536 | **98–100** |
| — the graphics processor busy, and its clock (one run) | 52 % at 282 MHz | 44 % at 324 MHz | **22 % at 270 MHz** |
| A surface of the app's own (`CYMBRA_SURFACE`): pictures drawn a second | | 119 | 119–120 |
| — nsh's own frames a second | | 107–108 | 119–120 |
| — percent of a core | | 65–66 | 68–69 |
| — memory, MB; the graphics processor busy (one run) | | 134–137 | 106–107; 41 % at 345 MHz |
| nsh's GPU view (`CYMBRA_GPU`): pictures drawn a second | | nothing shown | 112–118 |
| — percent of a core | | | 101–103 |
| — memory, MB; the graphics processor busy (one run) | | | 114–115; 70 % at 477 MHz |
| nsh's shader view (`CYMBRA_SHADER`): nsh's own frames a second | | 80–81 | 119 |
| — percent of a core | | 116 | 82–83 |

What it says:

- **The prototype's canvas now holds the screen's rate where notes fall, halos
  included**: 118 to 120 frames a second where 0.8.0 showed 39 to 52, for less
  processor time than Flutter, a fifth of 0.8.0's memory (98–100 MB against
  471–536; Flutter: 152–158), and a graphics processor busy half as long as
  under Flutter. Two changes of nsh's meet there: the halos drawn from kept
  masks, and the frame request no longer held back — which alone is the canvas
  without halos going from 88–89 frames a second to 119–120, as the local copy
  with that one line had given ([below](#one-frame-in-five-was-missing-and-why)).
- **On the dense piece it is Flutter that drops frames, and the prototype no
  longer does**: 61–81 a second against 112 where notes fall, 57–58 against
  109–112 on the staff. Flutter's frames on the staff take 12 ms to build
  there, as before.
- **Every view of the prototype's is at or near 120**, the Partition included
  (84–88 → 119–120, and 114 on the dense piece).
- **nsh's own GPU view now shows on Android**, at 112 to 118 pictures a
  second, but it is the dearest of the three ways there: 101–103 % of a core
  and a graphics processor busy 70 % of the time at a higher clock. The
  surface of the app's own does the same picture for 68–69 % and 41 %; the
  canvas for 72–96 % and 22 %. On this phone the canvas is now the one to use,
  and the app's own surface is no longer needed to reach the screen's rate.
- **The shader view no longer costs frames** on the simple piece (nsh's own
  frames: 80–81 → 119). The pictures it puts on the glass were not counted
  this time.
- **The system shows the first window as soon as before**: 225–235 ms
  (0.8.0: 219–293; Flutter: 393–518).

### On the Android tablet

Samsung Galaxy Tab S6 Lite, 60 Hz, as [below](#on-an-android-tablet). Flutter
ran without its sound. The tablet was at 23 °C when the first round began and
at 26 °C from the middle of it on; every program took more processor time in
the second round than in the first, which is most of the width of the ranges.

![Frames a second on the Android tablet, on nsh 0.8.0 and on nsh 0.10.1](docs/perf-0101-tablet.svg)

Frames a second, of 60, then percent of a core, Flutter / nsh 0.8.0 /
nsh 0.10.1:

| With the halos | Frames a second | Percent of a core |
|---|---|---|
| Cascade, *Ode to Joy* | 59.7–60.1 / 19.5–46.6 / **58.0–59.5** | 101–126 / 94–155 / **85–94** |
| Cascade, *Arabesque* | 56.1–59.0 / 36.1–42.9 / **57.3–59.5** | 162–170 / 166–185 / **109–137** |
| Staff, *Ode to Joy* | 59.8–59.9 / 53.8–55.9 / **57.3–59.9** | 113–127 / 120–122 / **79–95** |
| Staff, *Arabesque* | 51.1–52.2 / 57.8–58.1 / **58.2** | 143–154 / 145–177 / **121–137** |
| Partition, *Ode to Joy* | 49.1–49.2 / 49.3–49.7 / **59.9–60.1** | 111–116 / 67–101 / **56–97** |
| Partition, *Arabesque* | 22.1–22.8 / 57.3–57.7 / **59.6–60.1** | 110–114 / 103–123 / **88–107** |

| Without the halos | Frames a second | Percent of a core |
|---|---|---|
| Cascade, *Ode to Joy* | 58.9–60.1 / 57.1–58.2 / 58.5–59.9 | 80–92 / 90–107 / 81–91 |
| Cascade, *Arabesque* | 58.6–59.2 / 58.7–59.0 / 58.7–58.9 | 116–131 / 110–157 / 115–129 |
| Staff, *Ode to Joy* | 58.8–59.3 / 58.4–59.6 / 59.9–60.1 | 108–115 / 103–132 / 63–98 |
| Staff, *Arabesque* | 43.8–48.2 / 57.6–58.1 / 59.5–59.6 | 118–119 / 113–165 / 102–130 |

The Cascade with its halos, *Ode to Joy*, each way nsh has to draw it:

| | Flutter | nsh 0.8.0 | nsh 0.10.1 |
|---|---|---|---|
| Canvas: frames a second | 59.7–60.1 | 19.5–46.6 | **58.0–59.5** |
| — percent of a core | 101–126 | 94–155 | **85–94** |
| — memory the system charges, MB | 121–172 | 445–537 | **110–114** |
| — the graphics processor busy, and its clock (one run) | 46 % at 260 MHz | 36 % at 522 MHz | 34 % at 412 MHz |
| A surface of the app's own (`CYMBRA_SURFACE`): pictures drawn a second | | 59.9–60.1 | 60.1 |
| — nsh's own frames a second | | 48.7–49.7 | 59.8–60.1 |
| — percent of a core | | 67–87 | 71–89 |
| — memory, MB; the graphics processor busy (one run) | | 128–131 | 102–108; 47 % at 605 MHz |
| nsh's GPU view (`CYMBRA_GPU`): pictures drawn a second | | nothing shown | 58.7–60.1 |
| — percent of a core | | | 98–113 |
| — memory, MB; the graphics processor busy (one run) | | | 123–125; 52 % at 697 MHz |
| nsh's shader view (`CYMBRA_SHADER`): nsh's own frames a second | | 22.4–26.9 | 59.3–60.1 |
| — percent of a core | | 100–108 | 86–95 |

What it says:

- **The prototype's Cascade no longer loses frames to its halos**: 58 to 59.5
  a second where 0.8.0 showed 19.5 to 46.6, on both pieces, for a quarter of
  the memory (110–114 MB against 445–537; Flutter: 121–172). Against Flutter it
  is level on frames (Flutter: 59.7–60.1 and 56–59) and takes less processor
  time, markedly so on the dense piece (109–137 % of a core against 162–170).
- **The prototype now holds the screen's rate in all three views on both
  pieces; Flutter does not.** Flutter's page shows 49 frames a second on the
  simple piece and 22 on the dense one (a frame takes it 12–13 ms and 31–34 ms
  to build, as in the earlier pass), and its staff 51–52 on the dense piece.
  The prototype's page went from 49–50 to 60 on the simple piece.
- **The graphics processor is asked for less.** Under the prototype's canvas it
  is busy 34 % of the time at 412 MHz (Flutter: 46 % at 260 MHz; the earlier
  pass had the prototype at 540–690 MHz). In the other views, one run each:
  staff 13 % at 360 MHz against Flutter's 32 % at 419, page 18 % at 238 against
  24 % at 301.
- **nsh's own GPU view shows here too**, at 59 to 60 pictures a second, and
  again it is the dearest way: 98–113 % of a core and the graphics processor at
  its highest clock. The surface of the app's own stays the cheapest in
  processor time (71–89 %), but the canvas is within a few points of it and
  asks less of the graphics processor.
- **The shader view no longer costs frames** on the simple piece (22–27 → 59–60
  of nsh's own frames; 32 → 54–55 on the dense one).
- **The system shows the first window as soon as before**: 270–294 ms
  (0.8.0: 272–309; Flutter: 501–605).

### What the five devices now say

Items 1 to 3, 6, 7 and 9 [above](#what-came-out) were true of nsh 0.8.0. On
nsh 0.10.1, with the halos the app has:

| | Where notes fall (Cascade) | Staff | Partition |
|---|---|---|---|
| Mac | the prototype, by half | the prototype | the prototype |
| iPad | **Flutter** with the canvas (35 % against 59 %); the prototype with its GPU view (20–21 %) | level or the prototype | the prototype |
| iPhone | the prototype, by a little (47 % against 54–55 %) | the prototype, by a little | Flutter has none |
| Android phone | the prototype: fewer frames lost, less processor, less memory | the prototype | Flutter has none |
| Android tablet | level on frames; the prototype for less processor time | the prototype, which holds 58 on the dense piece where Flutter shows 51–52 | the prototype: 60 frames a second where Flutter shows 49 and 22 |

What this pass does not say:

- **Sign-in was not tried** with the copied module; the measured runs do not
  use it. Nor was leaving the app and coming back, on any device.
- **The prototype has no sound on Android**, as before; Flutter ran without
  its own there.
- **A start-up oddity, on the Mac, that day.** In some runs of launches the
  first frame came 3.9 to 4.9 seconds after the app was asked for instead of
  0.3 — the 0.10.1 build in one series, the 0.8.0 build in the next, depending
  on which was opened after which. It was not seen in the earlier pass, is not
  tied to a version, and was not looked into; the start-up figures above are
  from launches without it. An external screen was plugged into the Mac this
  time; the windows were on the built-in one, at 120 Hz.
- **Two rounds, one day, a warm phone and a tablet that warmed up as it went.** The limits
  [below](#what-this-does-not-say) hold here too.

## On a Mac

MacBook Pro, Apple M2 Max, macOS 27.2, built-in display at 120 Hz. Windows of
800 × 600 points, in front. Both hands, at the score's tempo, not waiting for a
keyboard, the written part sounding. *Ode to Joy* is the simple piece; Debussy's
first *Arabesque* the dense one.

![Processor time while playing, on the Mac](docs/perf-cpu-mac.svg)

| | Flutter | nsh prototype |
|---|---|---|
| **Asked for → the program's own `main`** | 232–246 ms | 57–66 ms |
| **Asked for → first screen drawn** | 351–366 ms (the library) | 290–300 ms (the library) |
| **Left alone on that screen** | 0.7 % of a core, 153 MB, 42 threads | 0.7 %, 92 MB, 14 threads |
| ***Ode to Joy*, Cascade** — processor | 61–62 % of a core | 43–44 % |
| … memory | 396–399 MB | 144 MB |
| ***Ode to Joy*, Staff** | 47 %, 282–289 MB | 34 %, 138–146 MB |
| ***Ode to Joy*, Partition** | 42 %, 242–246 MB | 9 %, 173 MB |
| ***Arabesque*, Cascade** | 68–69 %, 413–415 MB | 48 %, 146–148 MB |
| ***Arabesque*, Staff** | 49 %, 266–291 MB | 39–40 %, 152–154 MB |
| ***Arabesque*, Partition** | 54 %, 253–256 MB | 12 %, 424–425 MB |
| **Frames** | 120 a second, none late | 120 a second; at most 1 late in 1 800, except on the page (up to 3, and 4 to 8 with the *Arabesque*) |

Ranges are the lowest and highest of the runs: five start-ups after a discarded
first one; three runs of 15 seconds in Cascade, two in each other view, the two
programs taking turns.

On this machine nobody would tell the two apart by eye, and the prototype does
it with 70 to 80 % of Flutter's processor time where everything moves and a fifth
of it on the page. The dense piece costs everyone a little more and changes no ranking.
One figure goes the other way: the prototype's page holds the whole score as one
drawing, and the *Arabesque*'s is a long one — 424 MB, more than Flutter.

Flutter's frames, opened up: 1.0 ms to build and 2.5 ms to draw in Cascade for
the simple piece, 2.0 and 2.9 ms for the dense one (99 in 100 under 5 ms),
against 8.3 ms available.

## On an iPad

iPad Air 13-inch (M2), iPadOS 27.3, 60 Hz, plugged into the Mac. The whole
screen, landscape, 1590 × 1192 points — four times the pixels of the Mac's
windows.

![Processor time while playing, on the iPad](docs/perf-cpu-ipad.svg)

| | Flutter | nsh prototype |
|---|---|---|
| **Process started → the program's own `main`** | 113–140 ms | 14–16 ms |
| **Process started → first screen drawn** (the library) | 299–317 ms | 139–145 ms |
| **Left alone on that screen** | 1 % of a core, 215–220 MB | 1 %, 79–80 MB |
| ***Ode to Joy*, Cascade** — processor | 34 % of a core | **162 %** |
| … memory | 311 MB | 149–150 MB |
| ***Ode to Joy*, Staff** | 36–37 %, 308–309 MB | 47 %, 149 MB |
| ***Ode to Joy*, Partition** | 34 %, 325–327 MB | 10 %, 229 MB |
| ***Arabesque*, Cascade** | 39 %, 335–336 MB | **106 %**, 151 MB |
| ***Arabesque*, Staff** | 38 %, 334–335 MB | 46 %, 147–151 MB |
| ***Arabesque*, Partition** | 42 %, 331–333 MB | 14 %, 635–637 MB |
| **Frames** | 60 a second, at most 1 late in 900 | 60 a second, none late — except the *Arabesque*'s page: 59.4, 21 to 25 late in 891 |

Five start-ups after a discarded first one; three runs of 15 seconds in Cascade
and two in each other view, the programs taking turns.

Every frame is still on time, so the eye sees nothing of it — but the
prototype's Cascade keeps more than one and a half cores busy where Flutter
keeps a third of one. That is battery and heat. The simple piece costs the
prototype *more* than the dense one here: its notes are longer and wider, and
what costs is the area of the halos, not the number of notes
([below](#what-the-halos-cost)).

Flutter's frames, opened up: 3.1 ms to build and 1.1 ms to draw in Cascade (99
in 100 under 4 ms and 2 ms), against 16.7 ms available.

A start-up after a pause, or right after an install, is another matter: 0.2 to
0.8 s for the prototype, from a handful of launches nobody controlled. The
table is for an app opened again shortly after it was closed.

## On an Android tablet

Samsung Galaxy Tab S6 Lite (2020: Exynos 9611, eight cores of which four are
fast, 4 GB), Android 13, 60 Hz, 2000 × 1200 pixels, landscape. The kind of
device the two Apple machines hide. Two series, hours apart: the first stopped
when the tablet locked itself (*Ode to Joy* only), the second ran both
programs on both pieces with the graphics processor's load read beside them.
The prototype has neither piano nor sound on Android yet; Flutter was run with
its sound off and with it on.

![Processor time while playing, on the Android tablet](docs/perf-cpu-android.svg)

![Frames a second on the Android tablet](docs/perf-fps-android.svg)

| *Ode to Joy* | Flutter | nsh prototype |
|---|---|---|
| **First window shown, as the system times it** | 491–563 ms | 467–524 ms |
| **Left alone on the library** | 0 % of a core, 111–117 MB | 0 %, 100–109 MB |
| **Cascade** — processor | 141–152 % of a core | 179–183 % |
| … frames | 60.0–60.1 a second, none late | **45.9–46.9 a second, 192 to 208 late in 700** |
| … memory | 150–171 MB silent, 221 with sound | 527–572 MB |
| **Staff** — processor | 156–161 % | 168–172 % |
| … frames | 58.6–59.1 a second, 14 to 22 late | 58.5–59.4, 10 to 22 late |
| … memory | 172–175 MB silent, 223 with sound | 195–199 MB |
| **Partition** — processor | 109–125 % | 119–122 % |
| … frames | **42.9–50.5 a second, 140 to 235 late** | 58.6–58.9, 18 to 22 late |
| … memory | 166–177 MB silent, 223 with sound | 108–114 MB |

| *Arabesque* | Flutter | nsh prototype |
|---|---|---|
| **Cascade** — processor | 165–168 % | 182 % |
| … frames | 58.7–59.7 a second, 20 late | **39.3 a second, 281 late in 590** |
| **Staff** — processor | 151 % | 156 % |
| … frames | **50.3 a second, 144 late** | 56.8, 47 late |
| **Partition** — processor | 112 % | 138 % |
| … frames | **22.6 a second** | 59.0, 15 late |

Runs of 15 seconds: on *Ode to Joy* three to five in Cascade for each program and
two to four in each other view; on the *Arabesque* one or two. Memory is what
`dumpsys meminfo` charges the app, graphics included. Sound costs Flutter 50
to 70 MB and next to no processor time.

Both programs work hard — more than a core each in every view — and **each has
views it cannot hold**:

- The prototype's Cascade: 46 frames a second on the simple piece, 39 on the
  dense one. It is the halos again (below): as stacked outlines it holds 60 and
  58, for the same processor time and a third of the memory.
- Flutter's page: it rebuilds its page on every frame, 12 ms at the median and
  33 ms for one frame in a hundred on the simple piece, where 16.7 ms is all
  there is — and **31 ms at the median on the dense one, which leaves 23 frames
  a second**. Its Staff view drops to 50 on the dense piece for the same
  reason (13 ms a build). The prototype's page and staff hold 57 to 59.

## On an Android phone

Samsung Galaxy A53 5G (2022: Exynos 1280, eight cores of which two are fast,
6 GB), Android 16, **120 Hz**, 2400 × 1080 pixels, held in landscape as the app
asks. Two years younger than the tablet, with a screen that asks for twice the
frames. On a phone the Flutter app shows its toolbar in a compact form and
**does not offer the Partition view**; the prototype has one layout and shows
the same on every device.

![Frames a second on the Android phone](docs/perf-fps-phone.svg)

| | Flutter | nsh prototype |
|---|---|---|
| **Cascade**, *Ode to Joy* — frames, of 120 | 107–118 a second | **56–57, and 36 once warm** |
| … processor | 114–130 % of a core | 134–149 % |
| … memory | 211–224 MB | 471–499 MB |
| **Staff**, *Ode to Joy* — frames | 92–104 | 84–105 |
| … processor | 122–152 % | 122–130 % |
| **Cascade**, *Arabesque* — frames | 74 | **35–59** |
| … processor | 117 % | 127–149 % |
| **Staff**, *Arabesque* — frames | **58** | 79–107 |
| … processor | 114 % | 126–150 % |
| **Partition** — frames | not offered | 85–90 (*Ode to Joy*), 76–107 (*Arabesque*) |
| **Cascade**, halos as outlines / none — frames | | 76–106 / 93–107 |
| **Graphics processor busy**, Cascade | 40–50 % at 270–310 MHz | 32–67 % at 250–390 MHz |

Runs of 15 seconds; one to five a cell for the prototype, one or two for
Flutter, its sound on.

- **Neither holds 120 everywhere.** Flutter does in the Cascade on the simple
  piece and falls to 74 on the dense one; its Staff view gives 92 to 104, and
  58 on the dense piece (a build takes 12 ms there, where 8.3 ms is a frame).
- **The prototype's Cascade shows one frame in two** — 56 of 120 — and fewer
  when the phone is warm or the piece dense. It is the halos again: as outlines
  it shows 106.
- **In the Staff view the two are level on the simple piece, and the prototype
  ahead on the dense one**, as on the tablet.
- **The phone warms up, and slows down.** Its battery went from 28 °C to 33 °C
  over the runs, the system began to hold it back ("light" throttling, by its
  own account), and the same run then gave less: the prototype's Staff 105
  frames a second cold, 84 warm; its Cascade 57, then 36 to 44; Flutter's
  Cascade 118, then 107. The ranges above are that, not noise — and the two
  programs were run turn about so that each met the same heat.

## What the halos cost

The Flutter app puts a soft glow around each falling note, under each lit key
and behind the notes on the staff: a `MaskFilter.blur`. The prototype asks its
canvas for the same thing, a shadow blurred by the same amount. A switch leaves
them out (`CYMBRA_FLAT`), another draws each as six outlines of the shape, ever
wider and fainter, that add up to a blur's fade (`CYMBRA_RINGS`) — ordinary
strokes, no filter.

![What the halos cost the prototype](docs/perf-halo.svg)

| Cascade, percent of a core | Flutter | nsh, blurred | nsh, outlines | nsh, none |
|---|---|---|---|---|
| Mac, *Ode to Joy* | 61–62 | 43–44 | 36 | 28 |
| Mac, *Arabesque* | 68–69 | 48 | 43 | 34 |
| iPad, *Ode to Joy* | 34 | 162 | 86 | 45 |
| iPad, *Arabesque* | 39 | 106 | 69 | 38 |
| Android tablet, *Ode to Joy* | 141–152 | 173–183 | 181 | 114–136 |
| — frames a second | 60 | **46–50** | 60 | 59.5–60 |
| — memory, MB | 150–221 | 501–572 | 209 | 105–121 |
| Android tablet, *Arabesque* | 165–168 | 182–184 | 176 | 159 |
| — frames a second | 59 | **39–43** | 58 | 58.5 |

What the same views cost when neither side draws a halo is
[the next part](#without-halos-on-both-sides).

## Without halos, on both sides

The halo is decoration: the app can do without it. So a third pass draws none on
either side — the prototype with `CYMBRA_FLAT`, Flutter with a switch put in
the app's three painters that blur something
([`flutter/tool/flat.py`](flutter/tool/flat.py): the falling note's halo, the
glow under a lit key, the one behind an emphasised note on the staff). Same
picture on both sides again, a plainer one, on five devices: an iPhone 15 Pro
Max (120 Hz) joined the other four for it.

![Falling notes without halos, processor time](docs/perf-nohalo-cascade-cpu.svg)

![Falling notes without halos, frames a second](docs/perf-nohalo-cascade-fps.svg)

### On Apple's three

![Without halos, on the Mac](docs/perf-nohalo-mac.svg)

![Without halos, on the iPad](docs/perf-nohalo-ipad.svg)

![Without halos, on the iPhone](docs/perf-nohalo-iphone.svg)

Percent of a core, Flutter / prototype; every frame is on time in every
cell (120 a second on the Mac and the iPhone, 60 on the iPad).

| | Cascade | Staff | Partition |
|---|---|---|---|
| Mac, *Ode to Joy* | 56–57 / **27–32** | 42–43 / **30–31** | 42 / **11–12** |
| Mac, *Arabesque* | 63–64 / **36** | 46 / **37** | 53 / **14** |
| iPad, *Ode to Joy* | **32–33** / 45 | 37 / **34** | 34 / **10** |
| iPad, *Arabesque* | **34** / 38 | 35–36 / 37–38 | 42–43 / **14** |
| iPhone, *Ode to Joy* | 48–50 / 46 | 49 / 49 | — / 49 |
| iPhone, *Arabesque* | 50 / 47–48 | 49–50 / 49 | — / 48 |

- **On the Mac the prototype is ahead in every view**: half of Flutter's
  processor time where notes fall, 70 to 80 % of it on the staff, a quarter on
  the page. Its share of the graphics processor's time is a quarter of
  Flutter's in the Cascade (6–8 % against 26–27 %).
- **On the iPad one view is left where it costs more**: the Cascade, 45 %
  against 33 % on the simple piece and 38 % against 34 % on the dense one. The
  staff is level, the page costs a third of Flutter's or less.
- **On the iPhone the two are level**, within three points, in the views both
  have. Everything there lands between 46 and 51 % whatever is drawn — the
  prototype's page included, which costs a fifth of that on the other two
  machines. That looks like a system fitting the core's clock to the load, which
  would make this figure a poor judge on a phone; it was not looked into.
- **The halos cost Flutter little processor time**: 62 → 56 % in the Mac's
  Cascade, 34 → 33 % on the iPad, 53–55 → 48–50 % on the iPhone. Leaving them
  out moves the prototype, not Flutter.
- **Memory does not move**: the prototype holds 97–150 MB where Flutter holds
  237–396 MB in the views that move; its page is still one large drawing on a
  dense piece (422 MB on the Mac, 637 MB on the iPad).

### On the two Android devices

![Without halos, on the Android tablet](docs/perf-nohalo-android.svg)

![Without halos, on the Android phone](docs/perf-nohalo-phone.svg)

Frames a second, Flutter / prototype (of 60 on the tablet, of 120 on the
phone):

| | Cascade | Staff | Partition |
|---|---|---|---|
| Tablet, *Ode to Joy* | 60.0–60.1 / 58.1–60.0 | 58.8–59.7 / 57.3–59.9 | **42.1–51.1** / 52.2–52.7 |
| Tablet, *Arabesque* | 58.8–59.0 / 58.5–58.7 | **47.3–49.5** / 58.0–58.2 | **23.1** / 57.8–58.2 |
| Phone, *Ode to Joy* | 116–119 / **97–99** | 107–116 / **89–100** | — / 84–100 |
| Phone, *Arabesque* | 102–110 / **86–87** | **52–64** / 84–88 | — / 88–97 |

- **On the tablet the falling notes are level, at the screen's rate**: the
  prototype's frames come back (46–50 with its halos), for 100–116 % of a core
  against Flutter's 85–112 %, and a third less memory than Flutter instead of
  three times more (96–101 MB against 148–163 MB).
- **What is left on the tablet is Flutter's**: its Staff on the dense piece (47
  to 50 frames a second, the prototype 58) and its Partition (23 on the dense
  piece, the prototype 58). On the simple piece's Partition neither holds 60:
  Flutter gives 42 to 51, the prototype 52 to 53.
- **On the 120 Hz phone the prototype still drops a frame in five** where notes
  fall or the staff scrolls: 97–99 frames a second against Flutter's 116–119.
  Not its canvas failing to fit in 8.3 ms: it is the late frame request found
  since on the tablet ([below](#one-frame-in-five-was-missing-and-why)) — with
  that one line changed in a local copy of nsh, the same canvas shows 119–120
  on this phone. On the dense piece's Staff it is Flutter that
  falls, to 52–64, and the prototype holds 84–88.
- **Here the halos cost Flutter processor time too**, unlike on Apple's
  systems: its Cascade went from 141–152 % of a core to 85–112 % on the tablet
  and from 114–130 % to 88–100 % on the phone, at the same frames.
- **The phone warmed up over the series** (27 to 31 °C), the two programs run
  turn about.
- **The prototype's Partition on the tablet reads lower than before**: 52 where
  the earlier series had 59. Not the halos — the package
  ([the debuggable mark](#how-it-was-measured)), and under it a frame request
  of nsh's that arrives late
  ([below](#one-frame-in-five-was-missing-and-why)).

### With its halos, on the iPhone

The device was not in the earlier passes:
the prototype's Cascade shows **one frame in two** — 60 of 120, for 153 % of a
core; 80 on the dense piece, for 139 % — where Flutter shows 120 for 53–55 %.
Its Staff holds 119–120 for 75 % against Flutter's 54 %. It starts sooner there
too: first frame 116–136 ms after the process starts against 272–282 ms, and
76 MB on the first screen against 148–153 MB.

## The cascade on the graphics processor

nsh has a second way to fill a view: a *GPU view* (`gpu_view`, the `nsh-gpu`
crate), which the app draws itself with [wgpu](https://wgpu.rs) on a thread nsh
runs for it, and which the system composites under the view's children. With
`CYMBRA_GPU` set, the prototype's Cascade is one of those (`nsh/src/gpu.rs`).

The picture is the same list of marks the canvas replays
(`stage::cascade_marks`: each note's halo, hairline, body and striking edge, the
line, the lit keys' glow, the rings a judged key leaves). Each mark is one
rectangle handed to the graphics processor, and for each of its pixels a shader
works out how far it is from the mark's edge — which gives the rounded corners,
the outline, and the halo, as the blur of a rectangle has a closed form. The
main thread lists the marks of each frame; nothing else of the app changes, and
the keyboard under the notes stays a canvas.

![The Cascade drawn by the graphics processor](docs/perf-gpu.svg)

| Cascade | Flutter | nsh, canvas | nsh, GPU view | nsh, GPU view, four surfaces |
|---|---|---|---|---|
| Mac, *Ode to Joy*: percent of a core | 61–62 | 43–44 | 25 | 29–30 |
| — pictures a second (screen: 120) | 120 | 120 | **80** | 120 |
| Mac, *Arabesque*: percent of a core | 68–69 | 48 | 27 | 33 |
| — pictures a second | 120 | 120 | **80** | 120 |
| iPad, *Ode to Joy*: percent of a core | 34 | 162 | 16 | 19 |
| — pictures a second (screen: 60) | 60 | 60 | **40** | 59 |
| iPad, *Arabesque*: percent of a core | 39 | 106 | 20 | 23 |
| — pictures a second | 60 | 60 | **40** | 59 |
| iPad, *Ode to Joy*: memory, MB | 311 | 149 | 163 | 184 |

Two things came out.

**The processor's cost falls under Flutter's**, on both machines: a tenth of the
canvas's on the iPad, half of Flutter's. What is left is mostly the keyboard,
still a canvas redrawn on every frame with its own halos.

**nsh 0.8 shows two of these pictures in three.** The main thread asks for one
on every refresh (its own frames are all there: 60 and 120 a second); the render
thread encodes 40 and 80. As far as the sources say, a GPU view on Apple's
systems renders into one of three surfaces (`SLOTS` in `nsh-engine`'s
`shader_surfaces.rs`: "the one shown, one being rendered, and one the window
server may still hold") and skips the frame when none is free. At one picture
per refresh the window server still holds two of them every third time. Two
checks agree: a renderer that asks for a frame on every refresh whatever changed
(`animating`) gets the same two in three; and against a local copy of
`nsh-engine` 0.8.0 whose one constant says four, every frame is drawn (120 a
second on the Mac; 59 on the iPad, a dozen skipped in fifteen seconds). That
copy is not in this repository and the prototype does not build against it: the
last column is what a fix in nsh would give, not what nsh gives. 0.8.1 has the
same constant.

So, as nsh stands, this trades a processor at 162 % for a Cascade at 40 frames a
second on an iPad: lighter, and visibly less smooth than Flutter's 60.

What this trial is not:

- **Not on Android.** nsh's Android backend draws nothing for a GPU view yet
  (`nsh-platform-android/src/encode.rs` says so), and the tablet is where the
  Cascade dropped frames. A shader view was tried there instead
  ([below](#the-cascade-as-a-shader-view-on-android)).
- **Not a measure of the graphics processor.** Its load went up by what the
  processor's went down, and nothing here reads it — for nsh or for Flutter.
- **Not the frames on the glass.** `drawn` counts the pictures the render thread
  encoded; the system shows each at the refresh after it is done.
- **Not quite the same blur.** A halo is the blur of the mark's rectangle, its
  small rounded corners left square. Side by side in the simulator the two
  pictures are not told apart.
- **Not the whole player.** Only the Cascade's own view; the Staff view and the
  keyboard are canvases as before.

## The cascade as a shader view, on Android

nsh's Android backend draws nothing for a GPU view, but it has another way to
the graphics processor: a **shader view**, whose box one function, run for
every pixel, draws — `fn shade(uv) -> colour`, in WGSL, with a few numbers the
app sets. The same Cascade was written as one of those (`nsh/src/shade.rs`,
behind `CYMBRA_SHADER`):

- The picture is that one function. It is handed the parts of the cascade — the
  notes, the glows of the lit keys, the rings — as a list of numbers, and works
  out for its pixel what each lays there: a note's halo (the same closed form
  as the GPU view's), the hairline around it, its bar, its bright edge.
- nsh lets a shader's numbers take 4096 bytes: the list holds 126 parts, and a
  denser moment would lose its last ones (not checked on the *Arabesque*).
- Every pixel goes through the whole list, so a part far from the pixel is
  passed over at once.

It shows the same picture, on the iPad simulator and on the tablet. And on the
tablet it is **slower than the canvas**:

![The cascade as a shader view on the Android tablet](docs/perf-shader-android.svg)

| Cascade, Android tablet | nsh, canvas | nsh, shader view | … a quarter of the pixels | … a sixteenth |
|---|---|---|---|---|
| *Ode to Joy* — frames a second, of 60 | 49–50 | **20–21** | 36–37 | 48 |
| … processor, percent of a core | 164–170 | 108–109 | 111–115 | 130 |
| … memory | 511–552 MB | 164–169 MB | 137–140 MB | 132 MB |
| … graphics processor busy | 34–36 % at 480 MHz | 29–31 % at 510–600 MHz | 24–29 % at 440 MHz | 26 % at 370 MHz |
| *Arabesque* — frames a second | 43 | 27 | | |

One or two runs of 15 seconds each, the canvas runs in the same package and the
same minutes. "A quarter of the pixels" is the view made half as wide and half
as high and shown enlarged twice (`CYMBRA_SHADER=2`): a way to see what the
cost follows, not a picture to ship — the notes' edges are no longer sharp.

Why, as nsh's sources say (`nsh-engine/src/shader.rs`,
`nsh-platform-android/src/shader.rs`): on Android a shader view's frame is
rendered off screen, **read back from the graphics processor into memory,
copied into a bitmap** and drawn by the view like any picture — on the thread
that runs everything else. Nothing stays on the graphics processor. The cost
follows the pixels: 49 ms a frame at full size, 27 ms at a quarter, 21 ms at a
sixteenth, where the canvas takes 20 ms for the whole frame. The graphics
processor is busy a third of the time: it is not what the frames wait for. How
much of those milliseconds is the function itself and how much the way back was
not separated.

So on Android, today, nsh itself has no way to the graphics processor that
beats its canvas for a full-screen picture that moves: the GPU view draws
nothing, the shader view pays for the round trip. (A view the app brings does:
the next section.) What the shader view does give is memory
(a third of the canvas's) and processor time (two thirds) — at two frames in
five.

- **The frames are counted where they are handed to the screen**: a local copy
  of nsh's Android backend, with one line added that logs each frame it gives
  the view. Like the four-surface copy above, it is not what the repository
  builds.
- **A shader view's picture is late by a frame or two** (the engine says so:
  rendered, then read back on a later tick), while the keyboard under it is a
  canvas. Not measured, and not visible at 20 frames a second.
- **The tablet only.** Not the phone; and on Apple's systems, where the engine
  can keep a shader view's frames on the graphics processor, it was only looked
  at.

## The cascade on a surface of its own, on Android

Neither of nsh's two ways to the graphics processor serves on Android: the GPU
view draws nothing there, the shader view pays for a round trip. But nsh lets
an app register a native view of its own (`nsh_platform_android::components!`),
and Android has a view an app draws straight onto: a `SurfaceView`. So the
prototype's Android crate registers one (`nsh/android/src/surface.rs`, behind
`CYMBRA_SURFACE`), hands its window to wgpu — Vulkan, on the tablet's Mali-G72
— and draws the board with the very painter of the GPU view
([above](#the-cascade-on-the-graphics-processor)), from a thread of its own.
Nothing is read back: the picture goes from the graphics processor to the
screen, as a texture does in Flutter. Same marks, same picture, checked on the
tablet's screen.

![The cascade on a surface of its own, on the Android tablet](docs/perf-surface-android.svg)

| Cascade with its halos, Android tablet | Flutter | nsh, canvas | nsh, canvas, no halo | nsh, own surface |
|---|---|---|---|---|
| *Ode to Joy* — pictures a second, of 60 | 60 | 50–51 | 60 | **60** |
| … processor, percent of a core | 141–152 | 168 | 109–110 | **83–86** |
| … memory | 150–171 MB silent, 221 with sound | 551 MB | 99–104 MB | 129–132 MB |
| … graphics processor busy | 34 % at 260–270 MHz | 35–37 % at 510–540 MHz | 33–35 % at 440–490 MHz | 35–40 % at 530–600 MHz |
| *Arabesque* — pictures a second | 58.7–59.7 | 43–44 | 59 | **60** |
| … processor, percent of a core | 165–168 | 179–180 | 148–152 | **88–92** |

One to three runs of 15 seconds each, the prototype's on the same afternoon in
the same package; Flutter's figures are those of the full series
([above](#on-an-android-tablet)). The surface draws the halos — the distance to
the note's edge, per pixel — for what the canvas costs without them, less a
quarter: with or without halos it reads the same (80–81 % without).

![The cascade on a surface of its own, on the Android phone](docs/perf-surface-phone.svg)

| Cascade with its halos, Android phone | Flutter | nsh, canvas | nsh, canvas, no halo | nsh, own surface |
|---|---|---|---|---|
| *Ode to Joy* — pictures a second, of 120 | 115–118 | 40–54 | 97–104 | **118–119** |
| … processor, percent of a core | 107–124 | 140 | 74–93 | **63–69** |
| … memory | 159–165 MB | 480–529 MB | 102–104 MB | 134 MB (197–201 at first, see under the table) |
| … graphics processor busy | 37–41 % at 280–310 MHz | 37–45 % at 230–300 MHz | 43 % at 360–380 MHz | 45–50 % at 340 MHz |
| *Arabesque* — pictures a second | 89–99 | 37–56 | 94–95 | **118–119** |
| … processor, percent of a core | 134–137 | 141 | 84–114 | **65–74** |

The phone, plugged in again later: two runs of 15 seconds a cell, the four
programs turn about within half an hour, the battery at 29 to 30 °C; Mali-G68,
Vulkan. Flutter was run silent, like the prototype. At 120 Hz the
surface is ahead of Flutter on pictures as well once the piece is dense, for
half the processor time. And of some 1790 pictures, 20 to 64 came late (1 to
4 %), where the tablet had none.

**The memory, and 64 MB of it that nothing used.** The surface first held more
than Flutter on this phone — 197–201 MB against 159–165 — which it did not on
the tablet. It was wgpu's allocator: left to itself it reserves the graphics
memory by blocks of 64 MB (128 MB for the kind the processor cannot read), a
desktop's sizes, and the painter takes half a megabyte of the first one. The
phone's driver (Mali-G68) charges the app the whole block the moment it is
reserved; the tablet's (Mali-G72) does not, so nothing showed there. One
package with a switch, `dumpsys meminfo` after ten seconds of play, no halos:

| | wgpu's own choice | `MemoryHints::MemoryUsage` |
|---|---|---|
| Reserved, by the allocator's own report | 65 536 KB in one block | 4 096 KB in one block |
| … of which used | 534 KB | 534 KB |
| Phone: graphics memory charged to the app | 96–101 MB | 35 MB |
| … all its memory | 155–159 MB | 96 MB |
| Tablet: graphics memory charged to the app | 23 MB | 23 MB |
| … all its memory | 104 MB | 102 MB |

Vulkan alone rather than Vulkan and GL, or one picture waiting rather than
two, change nothing on either device. The repository now asks for the sparing
setting (one line in `surface.rs`), and the usual runs on the phone give 134 MB
with the halos where Flutter, turn about with it, holds 153–161;
103–106 MB without halos, the canvas 101–105; 155–165 MB on the dense piece
with halos, 221–222 before. Pictures and processor time are what they were
(119.5 a second, 60–66 % of a core). The 30 MB the halos add on both devices
were not looked into: under the surface the keyboard is still a canvas of
nsh's, and its lit keys glow.

### One frame in five was missing, and why

The surface first drew what the canvas draws: the marks the app lists at each of
nsh's frames (`CYMBRA_SURFACE=ticks` still does). It showed **48.5 to 48.9
pictures a second** on the simple piece, with or without halos, the render
thread waiting for nothing (3.3 ms a picture) and the cores' clocks as in a run
that holds 60. The frames were missing upstream: nsh's own.

Android's trace (`atrace gfx view sched`) shows where. An app's loop on nsh's
`next_frame()` is woken by a display-frame callback, and asks for the next one
when its turn is over — by an ordinary message to the main thread
(`NshView.requestJsFrame`: `main.post(…postFrameCallback…)`). Whenever a view
has asked to be redrawn, Android holds ordinary messages back until that redraw
has run, at the next refresh; a request that arrives behind it is posted one
refresh late, and the callback fires on the one after:

```
 0.00  main    Choreographer#doFrame
 0.05  main      animation      <- nsh's frame: the app's thread wakes
 0.35  main      traversal, draw
 0.63  main        a view asks for a redraw: ordinary messages now wait
 1.19  app     its turn is over: asks for the next frame, by a message
16.47  main    Choreographer#doFrame
16.56  main      traversal      <- no `animation`: the request has not been read
18.22  main    the request is read
33.21  main    Choreographer#doFrame
33.27  main      animation      <- one refresh late
```

A canvas that takes a few milliseconds to replay hides it: the app's turn ends
before the view asks for its redraw, and its message is ahead. That is why the
canvas without halos holds 60 on this tablet, and why the lightest view did
not: **the prototype's Partition gave 49 to 53 frames a second on the simple
piece for no load at all** ([above](#on-the-two-android-devices)), and 58–59
only in the package Android runs slower.

With that message marked asynchronous in a local copy of nsh's Android backend
— one method, not what the repository builds — nothing else changed:

```java
// nsh-platform-android 0.8.0, java/com/longbridge/nsh/NshView.java — as published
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

| Android tablet, frames a second of 60 | nsh as published | the local copy |
|---|---|---|
| Own surface following nsh's frames, *Ode to Joy* | 48.5–48.9 | 60.0–60.1 |
| … *Arabesque* | 58.0–58.1 | 59.9–60.0 |
| Partition, *Ode to Joy* | 48.9–53 | 60.1 |
| Canvas, no halo, *Ode to Joy* | 59.9–60.1 | 60.1 |
| Canvas with halos, *Ode to Joy* | 50.1 | 50.6 |

The canvas with its halos stays where it was: that one is the blur, and the
processor.

On the phone it is the same message:

| Android phone, frames a second of 120 | nsh as published | the local copy |
|---|---|---|
| Canvas, no halo, *Ode to Joy* | 97–104 | 119.4–119.7 |
| … *Arabesque* | 94–95 | 115–118 |
| Staff, no halo, *Ode to Joy* | 87–97 | 118–119 |
| Partition, *Ode to Joy* | 62–85 | 108–117 |
| Own surface following nsh's frames, *Ode to Joy* | 106–108 | 119.3–119.5 |

Two runs a cell, one afternoon, the phone at 30 to 31 °C. So the frame in five
the prototype lost there without any blur
([above](#on-the-two-android-devices)) was not its canvas failing to fit in
8.3 ms: every view of the prototype is within a few frames of 120 on this
phone once the request is on time, where Flutter's Staff and its Cascade on the
dense piece are not.

### What the repository builds: a surface that keeps time itself

An app cannot change that line; it can stop depending on it. While the music
plays, the app now leaves on the board not a list of marks but the game as it
stands (`Board::play`): the render thread moves it on by the time that has
passed and lists the marks itself, at every refresh of the screen — the
presentation is what paces it. A frame nsh is late for is then not a frame the
picture misses. On **nsh as published**:

| Android tablet, *Ode to Joy*, own surface | following nsh's frames | keeping time itself |
|---|---|---|
| Pictures drawn a second, of 60 | 48.5–48.9 | **60.1** |
| … of which late | 168–173 of 730 | 0 of 901 |
| … longest gaps (99th percentile) | 34 ms | 19 ms |
| The app's own frames a second (sound, judging) | 48.5–48.9 | 48.6–49.1 |
| Processor, percent of a core | 79–83 | 83–86 |

- **The game itself still ticks 49 times a second.** A note's sound, a key's
  judgement, the keyboard's lit keys (a canvas of nsh's, under the surface) come
  with nsh's frames, so one time in five a refresh later than the note's
  picture. Not looked at closely; the eye did not catch it.
- **What the surface shows between two frames is a guess**: the game moved on
  as if no key were touched (and, in the demo, as the demo would play it). The
  next frame lists the true state again. A key struck is therefore seen at nsh's
  next frame, as before, not sooner.
- **The game is copied twice a picture** — once left on the board, once moved
  on. On the dense piece the surface costs 88–92 % of a core keeping time
  itself, 72–77 % following nsh's frames at 58. Sharing the score's notes
  instead of copying them was not tried. (88 to 92 % there, 83 to 86 % on the
  simple piece: the lower figures an hour before the higher, the same package
  giving both.)
- **Pictures are counted where the render thread hands them to the system**,
  one per refresh waited for; not on the glass.
- **The surface is a window under the app's**, which shows through a hole.
  Checked on the tablet: the settings dialog shows above it, the cascade dimmed
  behind; turned to portrait and back while it plays (the app asking for it, in
  a scratch build), the surface takes its new size and the notes fall onto the
  narrower keys; and left for the home screen and opened again, the cascade is
  back. That last one first left it **black for good**: Android takes the
  surface away when the app leaves the screen and makes another when it
  returns, and setting up the old one again is an error that ended the render
  thread. With no Java of its own to be called back, the thread now asks ten
  times a second whether the surface is still the view's, and starts again on
  the one it finds. On the phone, which the app holds in landscape, a panel of
  the app's shows above the surface the same.
- **Paused is not out of sight.** With one of the system's sheets over the app
  (the share sheet: Android calls the app paused, not stopped) the notes keep
  falling behind it, as Flutter's do; under the notification shade the app is
  not even paused; from the list of recent apps and back, and after twelve and
  thirty seconds on the home screen, the picture is back at once with nothing
  in the log — on the tablet and on the phone. The back key, on the phone,
  ends the activity and keeps the process: opened again, the app makes a new
  view and a new render thread, and the cascade is there (the piece from its
  start: the prototype keeps nothing across that). Not checked: the screen
  turned off and on (it locks the device, which a script cannot unlock), a
  split screen, a second display, a call coming in.
- **Out of sight, the prototype went on playing** — with any way of drawing,
  not this one only. nsh's frames keep coming in the background, so the piece
  advanced on the home screen, for 50 % of a core on the engine's thread and
  20 % on the main one with the surface (29 % and 20 % with the canvas). The
  Flutter app's clock stops there and its notes are silenced. Time now passes
  for the game only while the app is somewhere on the screen (nsh's
  `lifecycle()`), and both voices are silenced when it leaves: 3 % of a core on
  the home screen with the surface, nothing over 1 % with the canvas, and after
  32 seconds away the piece is 2.5 seconds further — the time to leave and come
  back (the phone: nothing over 1 % of a core on the home screen either way,
  and 3 seconds further). Seen on Android; the rule is the same code
  everywhere, not checked on Apple's systems.
- **On the phone as on the tablet.** At 120 Hz the surface keeping time
  itself shows 118–119 pictures a second
  ([above](#the-cascade-on-a-surface-of-its-own-on-android)) while nsh's own
  frames come 106–108 times on the simple piece and 116–117 on the dense one;
  following nsh's frames, it shows what they give. On Apple's systems nsh's
  GPU view does this already.

## The graphics processor's load

The first passes read the processor only, and said so: Flutter hands its drawing
to the graphics processor, where nothing was looking. This pass looks — with a
different instrument on each machine, each the same for both programs:

| | What is read | How |
|---|---|---|
| Mac | the time the graphics processor spent on each process's commands, as a share of the playing window | the driver's own count per client, in the I/O registry (`perf/gpu-time.sh`, in `perf/measure.sh`) — the app's, and WindowServer's, which puts every window on screen |
| iPad | the share of the time the graphics processor was busy, and with whose commands | ten seconds of Xcode's Metal System Trace while the piece plays (`perf/device-gpu.sh`) — the app's, and `backboardd`'s, the system process that puts its views on screen |
| Android tablet | the share of the time the graphics processor was busy, whoever for, and the clock it ran at | the kernel's two figures, read twice a second for twelve seconds (`perf/android-gpu.sh`) |

![The graphics processor's load on the iPad](docs/perf-gpu-load.svg)

**iPad** — share of the time the graphics processor is busy, *Ode to Joy*:

| | Flutter | nsh, canvas | nsh, GPU view |
|---|---|---|---|
| Cascade: the app's own commands | 8.5–9.3 % | 0 | 12.8–13.6 % |
| … the system's, showing it | 9.0–9.2 % | 4.3–4.6 % | 4.1–4.8 % |
| … busy in all | **17.4–18.3 %** | **4.3–4.6 %** | **17.6–18.3 %** |
| … and the processor, percent of a core | 36–38 | 160–163 | 17 |
| Staff: busy in all | 17.4 % | 6.4 % | — |
| Partition: busy in all | 17.5 % | 5.7 % | — |

**Mac** — share of the window the graphics processor spent on each one's
commands, *Ode to Joy*, two runs (WindowServer alone, nothing playing: 4 to 6 %):

| | Flutter | nsh, canvas | nsh, GPU view |
|---|---|---|---|
| Cascade: the app | 30 % | 9–11 % | 5–6 % |
| … WindowServer | 17–19 % | 16–17 % | 11–12 % |
| Staff: the app | 14 % | 5 % | — |
| … WindowServer | 17 % | 16 % | — |
| Partition: the app | 6–7 % | 0 | — |
| … WindowServer | 17–18 % | 15–16 % | — |

**Android tablet** — share of the time the graphics processor is busy, and its
clock:

| | Flutter | nsh |
|---|---|---|
| Cascade, *Ode to Joy* | 34 % at 260–270 MHz | **34–48 % at 540–690 MHz** |
| … halos as outlines / none | | 47 % at 650 MHz / 34 % at 420 MHz |
| Staff | 32–39 % at 380–415 MHz | 43 % at 560 MHz |
| Partition | 24–31 % at 290–305 MHz | 20–24 % at 200–265 MHz |
| Cascade, *Arabesque* | 27 % at 250 MHz | 31 % at 370 MHz |

What it says:

1. **On the iPad the work really is somewhere else.** The prototype's canvas
   leaves the graphics processor idle 95 % of the time and keeps 1.6 cores
   busy; Flutter keeps it busy 18 % of the time and a third of a core. Neither
   figure alone was the cost of the Cascade.
2. **Flutter's graphics load on the iPad does not depend on the view**: 17 to
   18 % in all three views, half its own and half the system's. That is what a
   full-screen surface redrawn and shown sixty times a second costs, whatever
   is on it — the price of owning the renderer. The prototype's page, which
   redraws next to nothing, costs 6 %.
3. **The prototype's GPU view loads the graphics processor as Flutter does**
   (18 %), for half Flutter's processor time — while showing two frames in
   three. At every frame it would load it more than Flutter.
4. **On the Mac the prototype is the lighter on both processors**: a third of
   Flutter's graphics time in the Cascade, on a canvas (Core Animation does
   some of a canvas's work on the graphics processor there), and less again as
   a GPU view.
5. **On Android the prototype's canvas is on the graphics processor already**
   (Android's canvas is hardware-accelerated), and loads it more than Flutter:
   busy as often or more, at twice the clock. There the prototype is the
   heavier on both processors, and the one that drops frames.

What it does not say:

- **Busy is not loaded.** A graphics processor slows its clock when little is
  asked of it, so "busy 18 % of the time" at a low clock is less work than at a
  high one. The tablet says its clock; the iPad's trace and the Mac's count do
  not.
- **Three instruments, three meanings.** The figures compare programs on one
  machine, not machines.
- **The Mac's WindowServer figure is every window's**, not only the app's:
  subtract the 4 to 6 % it costs with nothing playing, and what is left is
  mostly the 120 Hz composition of whichever window is in front.
- **The iPad's trace sometimes keeps only its last half second** when exported
  (the tracer's choice, not seen coming); those and the ten-second ones agree to
  a point, and both are in the ranges above.
- **Still no energy.** The system keeps a count of the energy it charges a
  process (`task_info`), and one of its graphics time, which stays at zero for
  an app reading itself; neither was verified against anything.

## The first pass

Before the prototype drew halos, gradients and rings, on the same Mac and iPad
(Flutter's column is this pass's):

| Processor, *Ode to Joy* | Flutter | nsh prototype then | nsh prototype now |
|---|---|---|---|
| Mac, Cascade | 61–62 % | 23–24 % | 43–44 % |
| Mac, Staff | 47 % | 27 % | 34 % |
| Mac, Partition | 42 % | 7 % | 9 % |
| iPad, Cascade | 34 % | 32–33 % | 162 % |
| iPad, Staff | 36–37 % | 33–34 % | 47 % |
| iPad, Partition | 34 % | 5 % | 10 % |

It said "half the processor time on the Mac, about level on the iPad" and warned
that the prototype drew less. Drawing the same, the half became 70 %, and level
became five times as much.

## What this does not say

1. **The prototype is still not the product.** Both sides are a player and
   nothing else; nothing here says what accounts, purchases or a catalogue
   would cost *in nsh*.
2. **The Flutter program is the app's code, not a rewrite.** It keeps what lives inside
   the files it borrows whole — the app's keyboard shortcuts, its on-screen
   keyboard, four languages compiled in — none of which runs during a
   measurement ([its README](flutter/README.md) lists them). The prototype's
   three trials (sign-in and catalogue, shop, pushes) are switched off for these
   runs (`CYMBRA_ALONE`); that changed nothing measurable (143 ms and 80 MB
   with or without, on the iPad), but their code is still in its binary.
3. **The two pages are not driven alike.** In Partition the prototype moves a
   thin line and redraws an overlay a few times a second; the app repaints its
   page on every frame. The same picture, each framework's own way — and a
   choice in each program's code more than a property of either.
4. **What still differs in the scene.** The prototype's Cascade has no slimmer
   tail for a tied note; its pill shows the share of right keys where the app's
   blends timing in; it has no shake and no firework. The lit keys are the next
   notes' on both sides.
5. **Two Android devices, both Samsung, both mid-range.** A tablet of 2020 and
   a phone of 2022; a current high-end phone would say something else again,
   and so might another maker's. The prototype has no sound on Android;
   Flutter was run with its sound and without. The phone's figures move with
   its temperature.
6. **Frames are counted where each framework says they began**, not where they
   reached the glass: Flutter's own frame timings on one side, the instants nsh
   hands the app's animation loop on the other. The graphics processor's load
   was read in a later pass, a different way on each machine
   ([above](#the-graphics-processors-load)); energy was not.
7. **Processor time is the whole process's, all threads.** Over 100 % means
   more than one core busy. On the devices each app accounts for itself
   (`getrusage`); work the system does on an app's behalf in its own processes
   — putting the frame on the glass, mixing the sound — is in nobody's figure.
8. **Memory is not one thing.** `top` on the Mac, the "physical footprint" on
   the iPad, `dumpsys meminfo` on Android: comparable across programs on one
   machine, not across machines.
9. **The delay between a key and its sound was not measured.** Both use the
   same synthesizer and the same audio library, in Rust.
10. **The Flutter build is not the one in the stores.** It is the app's
    player with stand-ins around it, under a throwaway identifier so that it
    shares nothing with the real app's data, built with a newer Flutter than
    CI's (3.47.5).
11. **Two pieces, a few runs each, one day**, other programs open on the Mac
    (load average 2 to 5).

## How it was measured

Nobody clicked. Each app carries a script that does what a person would, and
says when things happen — one line each, `PERF <microseconds since 1970> <what>`:

| | |
|---|---|
| `perf/flutter_perf_main.dart` | the Flutter side: the program's own `main`, unchanged, with the script beside it. It finds widgets in the tree and presses them through the same call a finger's touch arrives by, and reads Flutter's frame timings. Built with `-t`, never part of the app |
| `nsh/src/measure.rs` | the prototype's side: with `CYMBRA_MEASURE` the app opens on a score, already running, and counts the frames of its own animation loop |
| `flutter/` | the Flutter program measured (the *twin*, in the tools' names): `sync.sh` assembles it from `apps/music/lib` and its own stand-ins |
| `flutter/tool/flat.py` | puts the no-halo switch in the app's three painters that blur something, in the copy `sync.sh` makes. `perf/flutter_perf_flat.dart` holds the switch, which the script sets from `PERF_FLAT` |
| `perf/nsh-bundle.sh` | wraps the prototype's binary as an app bundle, so that all are opened the same way |
| `perf/measure.sh` | one run on the Mac, from outside: opens the app the way the Finder would (which also brings it to the front), waits for the lines above, reads processor time and memory with `ps` and `top` — the same way for both |
| `perf/device.sh` | one run on an iPhone or an iPad: launches the installed app through `devicectl` with its script; each app accounts for itself |
| `perf/android.sh` | one run on an Android device: the switches are system properties (`debug.perf.*`), the lines come back through the system log, and the system's own timing of the first window and its account of the memory are added from outside |
| `perf/gpu-time.sh` | the graphics processor's time charged to one process on the Mac, from the driver's count; `perf/measure.sh` reads it for the app and for WindowServer |
| `perf/device-gpu.sh`, `perf/gpu-intervals.py` | a run on an iPhone or an iPad with ten seconds of Xcode's Metal System Trace, and what each process had of the graphics processor in it |
| `perf/android-gpu.sh` | a run on an Android device with the graphics processor's busy share and clock sampled while the piece plays |
| `perf/figures.json`, `perf/charts.py` | the figures of the charts above, written by hand from the runs, and the short script that draws them (`perf/charts.py perf/figures.json docs`) |

What was found on the way:

- **A window behind another costs less.** Started from a shell, the Flutter
  window stayed behind the others and the prototype's came to the front; the
  first figures compared a hidden window with a visible one. All are now opened
  with `open`.
- **An app left running costs the next one.** One series never closed
  Flutter's windows: some twenty of them were playing behind the others by the
  end, and every figure of that series was thrown away. The series now closes
  every program before each run.
- **A tablet that locks keeps answering.** Behind its lock screen an app is
  launched, plays and reports — a third of the processor time, every frame "on
  time". The runs made after the tablet locked were recognised by the system
  refusing to time their first window, and discarded.
- **The prototype's Android package was marked debuggable** until the phone
  series (a leftover of bringing it up). Android then runs an app's Java side
  unoptimised and checks every call into its library, and the prototype's
  canvas is replayed by Java. Run for run against the same package without the
  mark, on the phone: the same frames, about 5 % less processor time, and a
  first window in 300 ms instead of 600. The tablet's first figures were taken
  with the mark, and for one view it mattered the other way round: the
  prototype's Partition on the simple piece gives **58–59 frames a second with
  the mark and 52–53 without**, run turn about on the same afternoon, halos or
  not (the earlier, unmarked package gives 53 too). The lighter view is the one
  that loses frames, and loses them when the package does less work. It read
  like a core left at a low clock; it is a message that arrives too late, and
  slower Java makes it arrive in time
  ([above](#one-frame-in-five-was-missing-and-why)) — the cores' clocks were
  the same either way. The no-halo series is unmarked throughout. The package is no longer marked
  (`ANDROID_DEBUGGABLE` puts it back).
- **A phone is not laid out like a tablet.** The Flutter app's view toggle
  shows icons instead of names there, and no Partition; the script looks for
  either.
- **An iPhone shows 60 frames a second unless the app asks otherwise.** On a
  120 Hz iPhone an app is held to 60 without
  `CADisableMinimumFrameDurationOnPhone` in its `Info.plist`, whatever its
  display link asks for. Flutter's template has the key; the prototype's
  hand-written `Info.plist` did not (`nsh package` sets it), so its first
  iPhone series drew half of Flutter's frames, for less processor time
  — a flattering figure once more. Those runs were made again with the key.
- **A phone that warms up slows down.** See [above](#on-an-android-phone): the
  programs are run turn about, and the temperature noted with each run.
- **A tablet kept awake has to be touched.** The second series sends a tap to
  an empty corner before each run; a wake-up key alone had not kept the first
  one from locking.
- **The Flutter script looks for English, and the tablet speaks French.** On
  Android the app's own language was set to English for the measured copy
  (`cmd locale set-app-locales`), which touches nothing else on the device.
- **The Flutter app remembers the last view used.** The script asks for its
  view by name every time.
- **Pictures without capturing the screen.** The Flutter script has the app draw
  itself into a file (its own layer tree). The prototype has no such thing in an
  optimised build: that it played is known from its frames and its sound.
- **The Flutter tool CI pins (3.41) cannot build for macOS on this Mac**: its
  check of a framework's architectures does not get on with this Xcode's `lipo`.
  The code generators ran on 3.41.9 and the builds on 3.47.5 (Impeller, Metal).
- **The whole Flutter app, built with Xcode 27, does not start on iPadOS 27.**
  Seen while it was still timed beside the other two. An app built against
  this SDK has to declare its windows the newer way (the scene life cycle),
  and this one does not yet. The builds in the stores are made with Xcode 26
  and are not concerned — until CI's machine, which is not pinned to an Xcode,
  moves on. That is the app's own work to do; its player built alone, made
  from a current template, and the prototype start as they are.
- **A launched app has no environment, on iOS as Dart sees it and on Android at
  all.** On iOS the script asks the system (`getenv`); on Android each switch is
  a system property and each line a line of the log.
- **The iPad's language reaches the script.** It finds screens by their English
  wording, and the iPad speaks French: the apps are launched in English.
- **On Android the two "first frames" are not the same instant.** The prototype
  says its own two frames after its view is mounted, Flutter when it
  rasterises one; the table gives the system's timing of the first window
  instead, the same for both.

## Run it

```bash
# From apps/music-rust-ui. The prototype, as an app bundle.
perf/nsh-bundle.sh /tmp/perf

# Flutter's player alone, the "twin" (the app's generated files must exist:
# melos run generate).
(cd flutter && ./sync.sh && flutter pub get &&
  flutter build macos --release -t lib/perf_main.dart)

# One run of each.
perf/measure.sh twin flutter/build/macos/Build/Products/Release/MusicTwin.app play:cascade /tmp/twin.log
PERF_ALONE=1 perf/measure.sh nsh /tmp/perf/ScoreSpike.app play:cascade /tmp/nsh.log
```

`start` instead of `play:cascade` measures a start-up; `staff` and `partition`
are the other two views. `PERF_SCORE=arabesque-l-66-no-1-in-e-major` plays the
dense piece; `PERF_FLAT=1` leaves the halos out on both sides and `PERF_RINGS=1`
draws the prototype's as outlines, and
`PERF_GPU=1` has its Cascade drawn by the graphics processor (on Android too
since nsh 0.10.0; the log then has a `drawn` line, the pictures its render
thread encoded);
`PERF_SHADER=1` has it drawn by a shader view, on any device (`PERF_SHADER=2`:
a view of half the size each way, shown enlarged); on Android `PERF_SURFACE=1`
has it drawn onto a surface of the app's own, which keeps time itself
(`PERF_SURFACE=ticks`: only at nsh's frames), the log's `drawn` line then being
the pictures handed to the screen and its `frames` line nsh's. The
apps play out loud. Give the bundles' paths without `..` in them: the script
finds the process by its path. A playing run's line has
`gpu[app% windowserver%]`: the share of the window the graphics processor spent
on the app's commands and on WindowServer's.

On an iPhone or an iPad, unlocked and plugged in:

```bash
# The prototype, signed for the device (nsh/ios/bundle.sh says with what), held
# in landscape as the Flutter build is.
(cd nsh && IOS_ORIENTATION=landscape ios/bundle.sh device)
xcrun devicectl device install app --device <device> nsh/target/ios/device/ScoreSpike.app

# The Flutter build: built unsigned, then signed like the prototype — each
# framework under Frameworks/, then the app with the profile's entitlements.
(cd flutter && flutter build ios --release --no-codesign -t lib/perf_main.dart)

# One run of each.
perf/device.sh twin <device> play:cascade /tmp/twin.log
PERF_ALONE=1 perf/device.sh nsh <device> play:cascade /tmp/nsh.log

# The same run, longer, with the graphics processor's load traced beside it.
PERF_ALONE=1 perf/device-gpu.sh nsh <device> play:cascade /tmp/nsh-gpu.log
```

On an Android device, unlocked, its screen kept on:

```bash
(cd nsh && ANDROID_ORIENTATION=landscape android/bundle.sh)
adb -s <serial> install -r nsh/target/android/ScoreSpike.apk
(cd flutter && flutter build apk --release --target-platform android-arm64 -t lib/perf_main.dart)
adb -s <serial> install -r flutter/build/app/outputs/flutter-apk/app-release.apk

PERF_SILENT=1 perf/android.sh twin <serial> play:cascade /tmp/twin.log
PERF_ALONE=1 perf/android.sh nsh <serial> play:cascade /tmp/nsh.log

# The same run with the graphics processor's busy share and clock sampled.
PERF_ALONE=1 perf/android-gpu.sh nsh <serial> play:cascade /tmp/nsh-gpu.log
```

The three scripts also take `flutter` for the whole app, built with the same
script beside its `main` under another identifier than the real one's; its
figures are no longer reported here.

The prototype's Android package claims the address the real app's Google sign-in
comes back to: uninstall it from a device that has the real app once the runs
are over.

## What was left out

- A high-end Android phone, another maker's; the iPhone with its halos beyond
  one or two runs a view.
- The falling notes drawn once and moved, in the prototype — the other remedy
  the halos point at.
- The Staff view and the keyboard drawn by the graphics processor. The shader
  view on the phone, and what part of its cost is the round trip.
- The app's own surface in a split screen, on a second display, with the
  screen turned off and on; what the 30 MB its halos add are made of.
- Energy, and the graphics processor's clock on the Mac and the iPad.
- The delay from key to sound.
