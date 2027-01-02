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

/// Names of the two component checks, as written in an exception.
const directStyling = 'direct_styling';
const repeatedStructure = 'repeated_structure';

/// A written exception to a component check:
///
/// ```dart
/// // ignore: repeated_structure, the store badge follows Apple's own rules
/// ```
///
/// The comment sits on the line above, or uses `ignore_for_file` for the whole
/// file. custom_lint reads the same syntax.
class CheckException {
  CheckException._(this.offset, this.length, this._line, this._parts);

  final int offset;
  final int length;

  /// The line it applies to, from 0; null for the whole file.
  final int? _line;
  final List<String> _parts;

  /// A reason is a sentence, not one more rule name.
  bool get hasReason =>
      _parts.any((part) => part.split(RegExp(r'\s+')).length >= 2);

  bool covers(String rule, int line) =>
      _parts.contains(rule) && (_line == null || _line == line);
}

final _comment = RegExp(r'//\s*ignore(_for_file)?\s*:(.*)$', multiLine: true);

/// The exceptions to a component check written in [source].
List<CheckException> readExceptions(String source) => [
  for (final match in _comment.allMatches(source))
    if (match[2]!.split(',').map((part) => part.trim()).toList()
        case final parts
        when parts.contains(directStyling) || parts.contains(repeatedStructure))
      CheckException._(
        match.start,
        match.end - match.start,
        match[1] != null
            ? null
            : '\n'.allMatches(source.substring(0, match.start)).length + 1,
        parts,
      ),
];
