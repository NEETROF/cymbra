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

/// A catalogue score's title and composer in one language, each optional
/// (change: localize-music-catalog-names).
class LocalizedName {
  const LocalizedName({this.title, this.composer});

  final String? title;
  final String? composer;
}

/// The name to show in [language]: that language's, else the English one, else
/// the [original]. The single place this order is written; title and composer
/// are resolved separately through [pick].
String resolveCatalogName(
  Map<String, LocalizedName> names,
  String language,
  String original,
  String? Function(LocalizedName) pick,
) {
  for (final code in [language, 'en']) {
    final name = names[code];
    final text = name == null ? null : pick(name);
    if (text != null && text.trim().isNotEmpty) return text;
  }
  return original;
}
