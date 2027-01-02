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

import '../layout/device_class.dart';

/// Gaps of the drawings, in logical pixels.
abstract final class Gaps {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
}

/// Corner radii and heights that differ between a phone and larger screens.
///
/// Pills need no value: they use a [StadiumBorder].
@immutable
class CymbraMetrics {
  const CymbraMetrics._({
    required this.compact,
    required this.card,
    required this.paper,
    required this.dialog,
    required this.dialogPadding,
    required this.dialogWidth,
  });

  /// A phone, in landscape.
  static const phone = CymbraMetrics._(
    compact: true,
    card: 16,
    paper: 16,
    dialog: 20,
    dialogPadding: 24,
    dialogWidth: 560,
  );

  /// Tablet and desktop share their sizes in the drawings.
  static const large = CymbraMetrics._(
    compact: false,
    card: 22,
    paper: 26,
    dialog: 28,
    dialogPadding: 36,
    dialogWidth: 600,
  );

  final bool compact;
  final double card;
  final double paper;
  final double dialog;
  final double dialogPadding;
  final double dialogWidth;

  /// Smallest touch area of a control, in every format.
  static const double touch = 44;

  /// Radius of an entry in a menu or a list.
  static const double entry = 14;

  static CymbraMetrics of(BuildContext context) =>
      context.isPhoneLayout ? phone : large;
}

extension CymbraMetricsContext on BuildContext {
  CymbraMetrics get metrics => CymbraMetrics.of(this);

  /// The value for the drawing in force. A large tablet is still a tablet, so
  /// the platform tells it from a desktop, not the size of the window.
  T byFormat<T>({required T phone, required T tablet, required T desktop}) =>
      isPhoneLayout
      ? phone
      : isDesktopOrWebPlatform
      ? desktop
      : tablet;
}
