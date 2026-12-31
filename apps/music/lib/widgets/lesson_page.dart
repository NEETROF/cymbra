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

import '../layout/device_class.dart';
import 'lesson_frame.dart' show drawnFormatOf;
import 'lesson_header.dart';

/// A lesson, or a test, over the whole screen: its header, then its paper.
///
/// Drawings: `Refonte-lecon-*`, `Refonte-test-*`.
class LessonPage extends StatelessWidget {
  const LessonPage({super.key, required this.header, required this.child});

  final LessonHeader header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (side, height, bottom) = switch (drawnFormatOf(context)) {
      DeviceClass.phone => (16.0, 56.0, 14.0),
      DeviceClass.tablet => (36.0, 80.0, 32.0),
      DeviceClass.desktop => (40.0, 76.0, 28.0),
    };
    return Scaffold(
      body: SafeArea(
        // The home indicator of a phone stays under the paper's own margin.
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, 0, side, bottom),
          child: Column(
            children: [
              SizedBox(height: height, child: header),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
