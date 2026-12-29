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

import 'package:flutter/material.dart';

import '../theme/redesign_theme.dart';

/// Lays an explanation over the whole screen, from inside the sheet: it can be
/// taller than the sheet of a phone. In the theme of the app, not in that of the
/// sheet.
class SheetHelpOverlay extends StatefulWidget {
  const SheetHelpOverlay({super.key, required this.builder});

  /// Receives the place of the sheet on the screen.
  final Widget Function(BuildContext context, Rect sheet) builder;

  @override
  State<SheetHelpOverlay> createState() => _SheetHelpOverlayState();
}

class _SheetHelpOverlayState extends State<SheetHelpOverlay> {
  // One for each opening: a controller does not show again once unmounted.
  final _portal = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: (overlay) {
      final sheet = context.findAncestorRenderObjectOfType<RenderBox>()!;
      final screen = Overlay.of(overlay).context.findRenderObject();
      return RedesignTheme(
        child: Builder(
          builder: (context) => widget.builder(
            context,
            MatrixUtils.transformRect(
              sheet.getTransformTo(screen),
              Offset.zero & sheet.size,
            ),
          ),
        ),
      );
    },
  );
}
