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

/// Words to search for, in a pill.
///
/// Drawings: `Refonte-catalogue-*`; with [onCard] and [clearable],
/// `Refonte-catalogue-compositeur-*`; with [onTap], which opens a page instead
/// of a keyboard, the last line of `Refonte-catalogue-filtres-*`.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.text = '',
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.onCard = false,
    this.clearable = false,
    this.autofocus = false,
  });

  final String hint;

  /// What it holds. A new value replaces the words typed.
  final String text;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final bool onCard;
  final bool clearable;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(SearchField old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text && widget.text != _controller.text) {
      _controller.text = widget.text;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final size = compact || widget.onCard ? TextSize.s15 : TextSize.s16;
    OutlineInputBorder border(Color? color) => OutlineInputBorder(
      gapPadding: 0,
      borderRadius: BorderRadius.circular(CymbraMetrics.touch),
      borderSide: color == null
          ? BorderSide.none
          : BorderSide(color: color, width: 2),
    );
    return ValueListenableBuilder(
      valueListenable: _controller,
      builder: (context, value, _) => TextField(
        controller: _controller,
        autofocus: widget.autofocus,
        readOnly: widget.onTap != null,
        onTap: widget.onTap,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        style: context.type.text(size),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: widget.onCard ? tokens.raised : tokens.surface,
          hintText: widget.hint,
          hintStyle: context.type.muted(size),
          contentPadding: EdgeInsets.zero,
          prefixIcon: Padding(
            padding: EdgeInsetsDirectional.only(
              start: compact || widget.onCard ? 16 : 20,
              end: 8,
            ),
            child: Icon(
              Icons.search,
              size: compact || widget.onCard ? 20 : 22,
              color: tokens.mutedText,
            ),
          ),
          // The icon gives the field its height; large text can add to it.
          prefixIconConstraints: BoxConstraints(
            minHeight: compact || widget.onCard ? CymbraMetrics.touch : 52,
          ),
          suffixIcon: widget.clearable && value.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: MaterialLocalizations.of(
                    context,
                  ).deleteButtonTooltip,
                  onPressed: _clear,
                )
              : null,
          border: border(null),
          enabledBorder: border(null),
          focusedBorder: border(widget.onTap == null ? tokens.accent : null),
        ),
      ),
    );
  }
}
