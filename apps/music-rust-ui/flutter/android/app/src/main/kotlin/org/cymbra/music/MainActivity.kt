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

// The app's package, not the twin's identifier: the engine's entry points for
// `EngineOutput` are named after it (`Java_org_cymbra_music_EngineOutput_…`).
package org.cymbra.music

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * The app's activity without its microphone: it loads the engine and owns the
 * sound's way out. `AudioRouter.kt` and `EngineOutput.kt`, beside this file,
 * are the app's own, copied by `sync.sh`.
 */
class MainActivity : FlutterActivity() {
    companion object {
        init {
            // As in the app: loaded on the JVM's side so that `JNI_OnLoad` runs,
            // which the engine's MIDI needs (the bridge's own `dlopen` does not
            // trigger it).
            System.loadLibrary("rust_lib_music")
        }
    }

    private var audioRouter: AudioRouter? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        audioRouter = AudioRouter(this).also {
            it.attach(flutterEngine.dartExecutor.binaryMessenger)
        }
    }

    override fun onDestroy() {
        audioRouter?.dispose()
        audioRouter = null
        super.onDestroy()
    }
}
