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

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'software_licences.g.dart';

/// A project the app uses, with the text of each of its licences.
typedef SoftwareLicences = ({String name, List<String> texts});

/// Every notice registered in Flutter's [LicenseRegistry]: the Dart packages,
/// the Rust crates and the fonts, one entry per project, in alphabetical order.
@riverpod
Future<List<SoftwareLicences>> softwareLicences(Ref ref) async {
  final byName = <String, List<String>>{};
  await for (final entry in LicenseRegistry.licenses) {
    final text = entry.paragraphs.map((p) => p.text).join('\n\n');
    for (final name in entry.packages) {
      final texts = byName.putIfAbsent(name, () => []);
      if (!texts.contains(text)) texts.add(text);
    }
  }
  return [
    for (final MapEntry(:key, :value) in byName.entries)
      (name: key, texts: value),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// The usual name of the licence written in [text], or null when it is not one
/// of the common ones: better no name than a wrong one.
String? licenceName(String text) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  bool has(String words) => flat.contains(words);
  if (has('sil open font license version 1.1')) {
    return 'SIL Open Font License 1.1';
  }
  if (has('apache license') && has('version 2.0')) return 'Apache License 2.0';
  if (has('mozilla public license') && has('2.0')) {
    return 'Mozilla Public License 2.0';
  }
  if (has('redistribution and use in source and binary forms')) {
    return has('neither the name') ? 'BSD 3-Clause' : 'BSD 2-Clause';
  }
  if (has('permission is hereby granted, free of charge') &&
      has('the software is provided "as is"')) {
    return 'MIT License';
  }
  if (has('permission to use, copy, modify, and/or distribute this software')) {
    return 'ISC License';
  }
  return null;
}
