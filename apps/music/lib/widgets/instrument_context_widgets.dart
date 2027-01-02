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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/drums_offer_dialog.dart';
import '../state/drums_access.dart';
import '../state/instrument_context.dart';
import '../theme/redesign_theme.dart';

/// Tells once, on the home only, that the drums are there: the next time the
/// user is on — or arrives at — the home while drums are visible, unless the
/// first launch already asked for the instrument (change:
/// ask-music-instrument-at-first-launch). A visibility flip landing mid-play
/// defers to the next arrival here — never a dialog over the player.
///
/// A dedicated listener widget per the layering rules: the side effect
/// (showing a dialog) lives here, not in a build method.
class InstrumentChoiceListener extends ConsumerStatefulWidget {
  const InstrumentChoiceListener({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<InstrumentChoiceListener> createState() =>
      _InstrumentChoiceListenerState();
}

class _InstrumentChoiceListenerState
    extends ConsumerState<InstrumentChoiceListener> {
  bool _showing = false;
  bool _rearmed = false;

  void _maybeOffer() {
    _rearmed = false;
    if (!mounted || _showing) return;
    final record = ref.read(instrumentContextProvider);
    // Never decide before the stored record is read back: pre-hydration the
    // defaults claim "never offered" and every launch would re-prompt. The
    // hydration listener in build re-checks the moment it lands.
    if (!record.hydrated) return;
    if (record.choiceOffered || !ref.read(drumsEnabledProvider)) return;
    // Only while the home route is the current one: a flip landing while the
    // player (or any pushed screen) is on top waits for the return here.
    // Nothing rebuilds this widget when that route pops, so re-arm a
    // post-frame check — it requests no frame itself (free while idle) and
    // the return transition guarantees frames to fire on.
    if (!_homeOnTop()) {
      _rearm();
      return;
    }

    _showing = true;
    // Offered at most once per installation, whatever is answered — the
    // switcher stays permanently in view, so a dismissed modal loses nothing.
    ref.read(instrumentContextProvider.notifier).markChoiceOffered();
    unawaited(_offer());
  }

  Future<void> _offer() async {
    final wanted = await showDialog<bool>(
      context: context,
      builder: (_) => const RedesignTheme(child: DrumsOfferDialog()),
    );
    _showing = false;
    if (!mounted || wanted != true) return;
    ref.read(instrumentContextProvider.notifier).select(AppInstrument.drums);
  }

  /// The home is a page of the areas' navigator, itself inside a route that the
  /// player covers: both have to be on top.
  bool _homeOnTop() {
    final areas = Navigator.maybeOf(context)?.context;
    return (ModalRoute.of(context)?.isCurrent ?? true) &&
        (areas == null || (ModalRoute.of(areas)?.isCurrent ?? true));
  }

  void _rearm() {
    if (_rearmed) return;
    _rearmed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOffer());
  }

  @override
  Widget build(BuildContext context) {
    // React to visibility arriving (the flag snapshot resolves async), and
    // check on every (re)build — which is what fires on returning to the
    // home after a deferred flip.
    ref.listen(drumsEnabledProvider, (_, visible) {
      if (visible) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOffer());
      }
    });
    // Hydration landing is the other async arrival the offer waits on.
    ref.listen(instrumentContextProvider.select((s) => s.hydrated), (
      _,
      hydrated,
    ) {
      if (hydrated) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOffer());
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOffer());
    return widget.child;
  }
}
