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

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'coach_target.g.dart';

/// A control of the player the guided tour can point at. Each is registered by
/// a [CoachTarget] around the real control, so the tour reads where it stands
/// instead of assuming it.
enum CoachAnchor { waitMode, passage, views, settings }

/// Finds the controls of the tour on the screen.
class CoachTargetRegistry {
  final Map<CoachAnchor, GlobalKey> _keys = {};

  GlobalKey keyFor(CoachAnchor anchor) =>
      _keys.putIfAbsent(anchor, () => GlobalKey(debugLabel: anchor.name));

  /// Where [anchor] is on the whole screen, or null when it is not laid out.
  Rect? rectFor(CoachAnchor anchor) {
    final box = _keys[anchor]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Where a sign worth explaining stands on the whole screen. Set by the
  /// notation in view, the only one that knows its signs.
  Rect? Function()? signRect;
}

@Riverpod(keepAlive: true)
CoachTargetRegistry coachTargetRegistry(Ref ref) => CoachTargetRegistry();

/// Registers [child] as the control behind [anchor]. Changes nothing to it.
class CoachTarget extends ConsumerWidget {
  const CoachTarget({required this.anchor, required this.child, super.key});

  final CoachAnchor anchor;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => KeyedSubtree(
    key: ref.read(coachTargetRegistryProvider).keyFor(anchor),
    child: child,
  );
}
