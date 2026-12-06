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

import Cocoa
import CoreMIDI
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // As in the app: a CoreMIDI client made on the main thread, so that a
  // keyboard plugged in after start-up is seen (CoreMIDI tells the main run
  // loop only). The block can stay empty; the property keeps the client alive.
  private var midiRefreshClient = MIDIClientRef()

  override func applicationDidFinishLaunching(_ notification: Notification) {
    MIDIClientCreateWithBlock("TwinMidiRefresh" as CFString, &midiRefreshClient) { _ in }
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
