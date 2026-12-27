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

import 'package:cymbra_flags/cymbra_flags.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/legal_links.dart';

part 'community_invite.g.dart';

/// The server-evaluated **`community_invite.enabled`** flag key (change:
/// add-discord-notifications).
const String kCommunityInviteFlag = 'community_invite.enabled';

/// The stable address of the community server. The site redirects it to the
/// invitation in force, so no invitation code is ever written in the app.
final Uri kCommunityInviteUrl = Uri.parse('https://cymbra.app/discord');

/// Whether the fetched flags show the invitation. It defaults **on** and the
/// flag withdraws it: a guest who never reached the server still sees it.
bool communityInviteEnabledIn(FlagSnapshot flags) =>
    flags.getBool(kCommunityInviteFlag, or: true);

/// Whether the invitation to the community server may be shown. Plain `false`
/// by default so tests never build the flag client; `main.dart` overrides it
/// with [communityInviteEnabledIn] over the remote flags.
@Riverpod(keepAlive: true)
bool communityInviteEnabled(Ref ref) => false;

/// Opens the community server outside the app. A device that cannot open it
/// changes nothing: the launcher swallows the failure.
@riverpod
void Function() openCommunity(Ref ref) {
  final launcher = ref.watch(legalLinkLauncherProvider);
  return () => launcher.open(kCommunityInviteUrl);
}
