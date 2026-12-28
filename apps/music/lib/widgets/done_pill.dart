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

import '../components/floating_notices.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';

/// How long a [DonePill] stays, enough to read it twice.
const Duration kDonePillDuration = Duration(seconds: 4);

OverlayEntry? _entry;
Timer? _timer;

/// Shows [text] at the bottom of the page of [context], beside the menu, for
/// [kDonePillDuration]. It replaces the one before.
void showDonePill(BuildContext context, String text) {
  _dismiss();
  final overlay = Overlay.of(context);
  // The menu, at the side, is not part of the page.
  final page = context.findRenderObject()! as RenderBox;
  final whole = overlay.context.findRenderObject()! as RenderBox;
  final left = page.localToGlobal(Offset.zero, ancestor: whole).dx;
  final right = whole.size.width - left - page.size.width;
  final entry = OverlayEntry(
    builder: (_) => RedesignTheme(
      child: _Placed(text, left: left, right: right),
    ),
  );
  _entry = entry;
  overlay.insert(entry);
  _timer = Timer(kDonePillDuration, _dismiss);
}

void _dismiss() {
  _timer?.cancel();
  _timer = null;
  _entry?.remove();
  _entry = null;
}

class _Placed extends StatelessWidget {
  const _Placed(this.text, {required this.left, required this.right});
  final String text;
  final double left;
  final double right;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Padding(
      padding: EdgeInsets.only(left: left, right: right),
      child: SafeArea(
        minimum: EdgeInsets.fromLTRB(
          Gaps.md,
          Gaps.md,
          Gaps.md,
          context.byFormat(phone: 14, tablet: 44, desktop: 28),
        ),
        child: Align(alignment: Alignment.bottomCenter, child: DonePill(text)),
      ),
    ),
  );
}
