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

// The sample replaces both providers for itself only.
// ignore_for_file: scoped_providers_should_specify_dependencies

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:music/components/discord_invitation.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

/// The invitation is shown unless the flag withdraws it, and opens nothing here.
final discordInvitationSamples = CatalogueEntry(
  'discord_invitation',
  (context) => [
    ProviderScope(
      overrides: [
        communityInviteEnabledProvider.overrideWithValue(true),
        openCommunityProvider.overrideWithValue(nothing),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gaps.xl,
        children: [
          const DiscordInvitation.community(),
          // Beside a ranking on a phone, across a small desktop window.
          SizedBox(
            width: context.metrics.compact ? 300 : 520,
            child: const DiscordInvitation.communityCard(),
          ),
          // The pill is drawn for a phone, the reminder for larger screens.
          if (context.metrics.compact)
            const DiscordInvitation.homeHeader()
          else
            const DiscordInvitation.home(),
          const DiscordInvitation.help(),
        ],
      ),
    ),
  ],
);
