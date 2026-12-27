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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/legal_links.dart';
import 'package:music/state/community_invite.dart';

import '../support/community_samples.dart';

void main() {
  test('shown until the flag withdraws it', () {
    expect(communityInviteEnabledIn(FlagSnapshot.empty('music', null)), isTrue);
    expect(
      communityInviteEnabledIn(
        const FlagSnapshot(
          app: 'music',
          identity: null,
          version: '1',
          entries: {kCommunityInviteFlag: FlagEntry(FlagKind.bool_, false)},
        ),
      ),
      isFalse,
    );
  });

  test('opens the stable address, never an invitation code', () {
    final launcher = RecordingLinkLauncher();
    final container = ProviderContainer(
      overrides: [legalLinkLauncherProvider.overrideWithValue(launcher)],
    );
    addTearDown(container.dispose);
    container.read(openCommunityProvider)();
    expect(launcher.opened, [Uri.parse('https://cymbra.app/discord')]);
  });
}
