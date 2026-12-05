// A smoke test of the app as a person meets it, written for `nsh test`:
//
//   nsh test                                  without a screen
//   nsh test --target ios --device <name>     the real app in an iOS simulator
//   nsh test --target android                 on an Android device or emulator
//
// (The runner also takes `--target macos`, which was not tried.)
//
// On a real platform the steps are the platform's own taps on the native views,
// and the pictures land in target/e2e/. It only checks that the screens come up
// and that a piece runs: everything finer (the wait mode with keys played, the
// settings, the reading aids) is in tests/app.rs, where a test can play the piano.
import { expect, open, test } from "nsh/test";

// The app's `testID`s (the `*_TEST_ID` constants of src/).
const id = (name: string) => `id:${name}`;

test("a score is opened, set up and plays in each view", async () => {
  const app = await open(".");

  await app.waitFor(id("library"));
  await app.waitFor("text:Ode to Joy (theme)");
  // The hub is offered, and nothing is asked of the server until it is pressed:
  // this test leaves it alone (tests/hub.rs plays it, over doubles).
  await app.waitFor(id("hub-reach"));
  // So is the shop, and the store is no more asked than the server
  // (tests/shop.rs plays it, over a scripted store).
  await app.waitFor(id("shop"));
  // And the pushes: on a real iOS the app looks whether it may notify, which
  // shows a person nothing, and asks nobody (tests/notify.rs plays the rest,
  // over a scripted system).
  await app.waitFor(id("notify"));
  await picture(app, "library");

  // A card opens the player with its settings over it.
  await app.press(id("card-ode-to-joy"));
  await app.waitFor(id("setup"));
  await app.waitFor("text:Key · C");
  await picture(app, "setup");
  await app.press(id("setup-confirm"));
  await app.waitFor(id("setup"), { state: "gone" });
  await app.waitFor(id("player-cascade"));
  await app.waitFor("text:Now Playing: Ode to Joy (theme)");

  // Nobody is at the piano: without wait mode the piece counts in and runs on.
  // Empty, the progress line is not on screen at all.
  const progress = () => app.layout(id("player-progress"))?.width ?? 0;
  expect(progress()).toBe(0);
  await app.press(id("player-wait"));
  await app.press(id("player-play"));
  await app.waitUntil(() => progress() > 0, { timeout: 15_000 });
  await picture(app, "cascade");

  // The staff is offered at every size.
  await app.press(id("player-mode-staff"));
  await app.waitFor(id("player-staff"));
  await app.waitFor(id("player-keyboard"));
  await picture(app, "staff");

  await app.press(id("player-back"));
  await app.waitFor(id("library"));
});

/** A picture of the screen, on the platforms that draw one. */
async function picture(app: Awaited<ReturnType<typeof open>>, name: string) {
  try {
    await app.screenshot(`target/e2e/${name}.png`);
  } catch {
    // Without a screen there is nothing to take a picture of.
  }
}
