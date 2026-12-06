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

/// Stands in for the app's file: no drum kit is ever loaded.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'piano_catalog.dart';

final selectedKitProvider = NotifierProvider<SelectedKit, String>(
  SelectedKit.new,
);

class SelectedKit extends Notifier<String> {
  @override
  String build() => defaultKitId;

  Future<void> select(String id) async {}
}
