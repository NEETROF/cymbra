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
/// Drawings: `Refonte-aide-recherche-*`, `Refonte-lire-*`,
/// `Refonte-catalogue-*`; with [onCard], `Refonte-catalogue-compositeur-*`;
/// with [onTap], the last line of `Refonte-catalogue-filtres-*`.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    required String this.clearLabel,
    required this.query,
    required ValueChanged<String> this.onChanged,
    this.onSubmitted,
    this.onClosed,
    this.onCard = false,
    this.autofocus = false,
  }) : onTap = null;

  /// Shows what was chosen; a touch opens the page where to choose it.
  const SearchField.link({
    super.key,
    required this.hint,
    required this.query,
    required VoidCallback this.onTap,
    this.onCard = false,
  }) : clearLabel = null,
       onChanged = null,
       onSubmitted = null,
       onClosed = null,
       autofocus = false;

  final String hint;
  final String? clearLabel;

  /// The search in force: emptied from elsewhere, the field empties too.
  final String query;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;

  /// Smaller, and raised above the card it stands on.
  final bool onCard;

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
    final small = compact || widget.onCard;
    final size = small ? TextSize.s15 : TextSize.s17;
    final link = widget.onTap != null;
    final active = !link && widget.query.isNotEmpty;
    // Flutter's bar answers the touch around its text field without a name.
    return Semantics(
      label: widget.hint,
      child: SearchBar(
        controller: _text,
        autoFocus: widget.autofocus,
        hintText: widget.hint,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        onTap: widget.onTap,
        readOnly: link,
        textInputAction: TextInputAction.search,
        constraints: BoxConstraints(minHeight: small ? 44 : 52),
        padding: WidgetStatePropertyAll(
          // Flutter puts it before the icon, and again before the words.
          EdgeInsets.only(left: small ? 10 : 12, right: 4),
        ),
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(
          widget.onCard ? tokens.raised : tokens.surface,
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => active || (!link && states.contains(WidgetState.focused))
              ? BorderSide(color: tokens.accent, width: 2)
              : BorderSide.none,
        ),
        textStyle: WidgetStatePropertyAll(context.type.text(size)),
        hintStyle: WidgetStatePropertyAll(context.type.muted(size)),
        leading: Padding(
          padding: EdgeInsets.only(left: small ? 4 : 8),
          child: Icon(
            Icons.search,
            size: small ? 20 : 24,
            color: tokens.mutedText,
          ),
        ),
        trailing: [
          if (active || widget.onClosed != null)
            IconButton(
              onPressed: widget.onClosed ?? () => widget.onChanged?.call(''),
              tooltip: widget.clearLabel,
              icon: Icon(Icons.close, size: 20, color: tokens.mutedText),
            ),
        ],
      ),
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
