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

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';

import '../layout/device_class.dart';
import '../services/file_picker_service.dart' show DroppedFile;

/// Lets files be dropped on [child], on a computer only.
class FileDropArea extends StatelessWidget {
  const FileDropArea({super.key, required this.onDropped, required this.child});

  /// Null while a drop would be ignored.
  final ValueChanged<List<DroppedFile>>? onDropped;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isDesktopOrWebPlatform) return child;
    // The plugin reports a drop even to a page hidden by another one.
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    return DropTarget(
      enable: visible && onDropped != null,
      onDragDone: (details) => onDropped?.call([
        for (final file in details.files)
          (name: file.name, read: file.readAsBytes),
      ]),
      child: child,
    );
  }
}
