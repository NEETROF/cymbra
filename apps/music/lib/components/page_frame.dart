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
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A page with its title and, when there is somewhere to go back to, an arrow.
///
/// Drawings: `Refonte-reglages-app-*`, `Refonte-connexions-*`,
/// `Refonte-credits-*`, `Refonte-licences-*`.
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;

  /// A short text at the end of the title line.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    // Header height and side margins of the drawings, per format.
    final (
      double header,
      double left,
      double right,
    ) = switch (context.deviceClass) {
      DeviceClass.phone => (70, 16, 8),
      DeviceClass.tablet => (120, 28, 24),
      DeviceClass.desktop => (112, 32, 32),
    };
    // Not `canPop`: the home stays under the areas of the menu, which are left by
    // the menu. Their route says it.
    final back = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Scaffold(
      backgroundColor: context.tokens.background,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(left: left, right: right),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: header,
                child: Align(
                  alignment: compact
                      ? Alignment.centerLeft
                      : const Alignment(-1, -.05),
                  child: Row(
                    children: [
                      if (back)
                        Transform.translate(
                          offset: Offset(compact ? -10 : -6, 0),
                          child: IconButton(
                            key: const Key('page-back'),
                            icon: const Icon(Icons.arrow_back),
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).backButtonTooltip,
                            onPressed: () => Navigator.maybePop(context),
                          ),
                        ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.title(
                              compact ? TitleSize.s26 : TitleSize.s42,
                            ),
                          ),
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
