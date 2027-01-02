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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../state/community_invite.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'text_height.dart';

/// Where the invitation to the community server stands: each place has its
/// own drawing.
enum _Place { community, communityCard, home, homeHeader, help }

/// The invitation to the community Discord server (change:
/// add-discord-notifications, `music-community-invite`).
///
/// It opens the server itself, and takes no room while the flag withdraws it.
/// A host whose layout depends on it (a gap, a column) watches
/// `communityInviteEnabledProvider`. The home leaves it out when offline.
///
/// Drawings: `Refonte-classements-*`, `Refonte-accueil-provisoire-*`,
/// `Refonte-aide-*`.
class DiscordInvitation extends ConsumerWidget {
  /// The band of the Community area, across the page.
  const DiscordInvitation.community({super.key}) : _place = _Place.community;

  /// The short card of the Community area on a phone, beside a ranking.
  const DiscordInvitation.communityCard({super.key})
    : _place = _Place.communityCard;

  /// The thin reminder at the bottom of the home, tablet and desktop.
  const DiscordInvitation.home({super.key}) : _place = _Place.home;

  /// The button in the header of the home, on a phone.
  const DiscordInvitation.homeHeader({super.key}) : _place = _Place.homeHeader;

  /// The end of the list of questions of the help.
  const DiscordInvitation.help({super.key}) : _place = _Place.help;

  final _Place _place;

  /// The lowest reminder of the home of this [width] that shows all its words.
  static double homeHeightFor(BuildContext context, double width) =>
      _HomeReminder.heightFor(context, width);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(communityInviteEnabledProvider)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final open = ref.watch(openCommunityProvider);
    return switch (_place) {
      _Place.community => _band(
        context,
        logo: compact ? 38 : 60,
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 9)
            : EdgeInsets.symmetric(
                horizontal: 24,
                vertical: isDesktopOrWebPlatform ? 22 : 26,
              ),
        title: l10n.discordTitle,
        text: l10n.discordText,
        action: _JoinButton(
          label: compact ? l10n.discordJoinShort : l10n.discordJoin,
          semanticLabel: l10n.discordJoin,
          onPressed: open,
        ),
      ),
      _Place.communityCard => _band(
        context,
        logo: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        title: 'Discord',
        text: l10n.discordAge,
        action: _JoinButton(
          label: l10n.discordJoinShort,
          semanticLabel: l10n.discordJoin,
          onPressed: open,
        ),
      ),
      _Place.home => _HomeReminder(onOpen: open),
      _Place.homeHeader => _HeaderPill(onOpen: open),
      _Place.help => ColoredBox(
        color: context.tokens.raised,
        child: _DiscordLine(
          stackedUnder: compact ? 300 : 480,
          gap: compact ? 10 : 16,
          logo: compact ? 34 : 44,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 28,
            vertical: context.isUpright
                ? 16
                : context.byFormat(phone: 7, tablet: 22, desktop: 18),
          ),
          title: Text(
            l10n.discordHelpTitle,
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s18,
              weight: FontWeight.w700,
            ),
          ),
          text: compact ? l10n.discordHelpTextShort : l10n.discordHelpText,
          textSize: compact ? TextSize.s12 : TextSize.s15,
          action: _JoinButton(
            label: l10n.discordAsk,
            tight: true,
            semanticLabel: l10n.discordAsk,
            onPressed: open,
          ),
        ),
      ),
    };
  }

  Widget _band(
    BuildContext context, {
    required double logo,
    required EdgeInsets padding,
    required String title,
    required String text,
    required Widget action,
  }) => Card(
    child: _DiscordLine(
      logo: logo,
      padding: padding,
      title: Text(
        title,
        style: context.type.title(
          context.metrics.compact ? TitleSize.s16 : TitleSize.s23,
        ),
      ),
      text: text,
      textSize: context.metrics.compact ? TextSize.s13 : TextSize.s16,
      action: action,
    ),
  );
}

/// Logo, two lines of words, button.
class _DiscordLine extends StatelessWidget {
  const _DiscordLine({
    required this.logo,
    required this.padding,
    required this.title,
    required this.text,
    required this.textSize,
    required this.action,
    this.stackedUnder,
    this.gap,
  });

  final double logo;
  final EdgeInsets padding;
  final Widget title;
  final String text;
  final TextSize textSize;
  final Widget action;

  /// The width, for a text of normal size, below which the button goes under
  /// the words: a narrow window or a large text. Null when it never does.
  final double? stackedUnder;

  /// On both sides of the words, when it is not the usual one.
  final double? gap;

  @override
  Widget build(BuildContext context) {
    final stackedUnder = this.stackedUnder;
    return Padding(
      padding: padding,
      child: stackedUnder == null
          ? _line(context)
          : LayoutBuilder(
              builder: (context, constraints) =>
                  constraints.maxWidth <
                      MediaQuery.textScalerOf(context).scale(stackedUnder)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Gaps.sm,
                      children: [_line(context, alone: true), action],
                    )
                  : _line(context),
            ),
    );
  }

  Widget _line(BuildContext context, {bool alone = false}) {
    final compact = context.metrics.compact;
    final gap = this.gap ?? (compact ? 10 : 22);
    return Row(
      children: [
        DiscordLogo(size: logo),
        SizedBox(width: gap),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: compact ? 0 : 5,
            children: [
              title,
              Text(text, style: context.type.muted(textSize)),
            ],
          ),
        ),
        if (!alone) ...[SizedBox(width: gap), action],
      ],
    );
  }
}

/// The mark of Discord, white on its own colour in both themes.
class DiscordLogo extends StatelessWidget {
  const DiscordLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: DiscordColors.background,
        borderRadius: BorderRadius.circular(size * .3),
      ),
      child: Icon(
        Icons.discord,
        size: size * .62,
        color: DiscordColors.foreground,
      ),
    ),
  );
}

class _JoinButton extends StatelessWidget {
  const _JoinButton({
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
    this.tight = false,
  });

  final String label;
  final String semanticLabel;

  /// A longer label, in a narrower panel.
  final bool tight;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return FilledButton.icon(
      onPressed: onPressed,
      iconAlignment: IconAlignment.end,
      icon: Icon(Icons.open_in_new, size: compact ? 17 : 20),
      label: Text(label, semanticsLabel: semanticLabel),
      style:
          cymbraButtonStyle(
            context.tokens,
            context.metrics,
            size: ButtonSize.medium,
            background: DiscordColors.background,
            foreground: DiscordColors.foreground,
          ).copyWith(
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(
                horizontal: compact
                    ? 14
                    : tight
                    ? 22
                    : 26,
              ),
            ),
            textStyle: WidgetStatePropertyAll(
              context.type.text(
                compact
                    ? TextSize.s14
                    : tight
                    ? TextSize.s16
                    : TextSize.s17,
                weight: FontWeight.w700,
              ),
            ),
          ),
    );
  }
}

class _HomeReminder extends StatelessWidget {
  const _HomeReminder({required this.onOpen});

  final VoidCallback onOpen;

  static const _padding = EdgeInsets.fromLTRB(10, 3, 10, 3);
  static const _logo = 34.0;
  static const _gap = 14.0;

  static TextSpan _words(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextSpan(
      text: l10n.discordHomeTitle,
      style: context.type.text(TextSize.s16, weight: FontWeight.w700),
      children: [
        TextSpan(
          text: '   ${l10n.discordText}',
          style: context.type.muted(TextSize.s16),
        ),
      ],
    );
  }

  static double heightFor(BuildContext context, double width) {
    final (_, label) = ButtonSize.small.of(context.metrics);
    final button =
        textLineSize(
          context,
          AppLocalizations.of(context).discordJoinShort,
          context.type.text(label, weight: FontWeight.w700),
        ).width +
        // Its margins, its icon and the gap between them.
        74;
    return _padding.vertical +
        spanHeightIn(
          context,
          _words(context),
          width - _padding.horizontal - _logo - _gap - button,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: context.tokens.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: _padding,
        child: Row(
          children: [
            const DiscordLogo(size: _logo),
            const SizedBox(width: _gap),
            Expanded(child: Text.rich(_words(context))),
            ButtonScale(
              size: ButtonSize.small,
              child: TextButton.icon(
                onPressed: onOpen,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(
                  l10n.discordJoinShort,
                  semanticsLabel: l10n.discordJoin,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: AppLocalizations.of(context).discordJoin,
    excludeSemantics: true,
    onTap: onOpen,
    child: InkWell(
      onTap: onOpen,
      customBorder: const StadiumBorder(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CymbraMetrics.touch),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: const ShapeDecoration(
              color: DiscordColors.background,
              shape: StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                const Icon(
                  Icons.discord,
                  size: 19,
                  color: DiscordColors.foreground,
                ),
                Text(
                  'Discord',
                  style: context.type.text(
                    TextSize.s14,
                    weight: FontWeight.w700,
                    color: DiscordColors.foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
