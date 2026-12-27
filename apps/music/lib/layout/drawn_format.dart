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

import 'device_class.dart';

/// The three formats the screens are drawn in (`design/music`).
///
/// [DeviceClass] counts the largest tablets as desktops, for the layouts that
/// need the room. The drawings do not: a tablet is a touch screen that is not a
/// phone, whatever its size.
enum DrawnFormat { phone, tablet, desktop }

extension DrawnFormatContext on BuildContext {
  DrawnFormat get drawnFormat => isPhoneLayout
      ? DrawnFormat.phone
      : isDesktopOrWebPlatform
      ? DrawnFormat.desktop
      : DrawnFormat.tablet;
}
