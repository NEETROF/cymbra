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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A pill to search a list, with a cross once something is typed.
///
/// Drawings: `Refonte-aide-recherche-*`, `Refonte-lire-*`.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.clearLabel,
    required this.query,
    required this.onChanged,
    this.onClosed,
    this.autofocus = false,
  });

  final String hint;
  final String clearLabel;

  /// The search in force: emptied from elsewhere, the field empties too.
  final String query;
  final ValueChanged<String> onChanged;

  /// Set when the field itself can be put away: the cross is then always
  /// there, and closes it.
  final VoidCallback? onClosed;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final _text = TextEditingController(text: widget.query);

  @override
  void didUpdateWidget(SearchField old) {
    super.didUpdateWidget(old);
    if (widget.query != _text.text) _text.text = widget.query;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final size = compact ? TextSize.s15 : TextSize.s17;
    final active = widget.query.isNotEmpty;
    return SearchBar(
      controller: _text,
      autoFocus: widget.autofocus,
      hintText: widget.hint,
      onChanged: widget.onChanged,
      textInputAction: TextInputAction.search,
      constraints: BoxConstraints(minHeight: compact ? 44 : 52),
      padding: WidgetStatePropertyAll(
        EdgeInsets.only(left: compact ? 14 : 18, right: 4),
      ),
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(tokens.surface),
      side: WidgetStateProperty.resolveWith(
        (states) => active || states.contains(WidgetState.focused)
            ? BorderSide(color: tokens.accent, width: 2)
            : BorderSide.none,
      ),
      textStyle: WidgetStatePropertyAll(context.type.text(size)),
      hintStyle: WidgetStatePropertyAll(context.type.muted(size)),
      leading: Icon(Icons.search, size: 22, color: tokens.mutedText),
      trailing: [
        if (active || widget.onClosed != null)
          IconButton(
            onPressed: widget.onClosed ?? () => widget.onChanged(''),
            tooltip: widget.clearLabel,
            icon: Icon(Icons.close, size: 20, color: tokens.mutedText),
          ),
      ],
    );
  }
}

/// What takes the place of the list when a search finds nothing.
class NothingFound extends StatelessWidget {
  const NothingFound({
    super.key,
    required this.message,
    required this.clearLabel,
    required this.onClear,
  });

  final String message;
  final String clearLabel;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(Gaps.lg),
      child: Column(
        spacing: Gaps.md,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.type.muted(
              context.metrics.compact ? TextSize.s14 : TextSize.s18,
            ),
          ),
          OutlinedButton(onPressed: onClear, child: Text(clearLabel)),
        ],
      ),
    ),
  );
}
