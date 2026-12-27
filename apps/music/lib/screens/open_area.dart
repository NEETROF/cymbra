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

import '../state/app_area.dart';
import '../state/session_notifier.dart';
import 'onboarding/sign_in_invitation.dart';

/// Whether [area] may open now. A guest reaching an area that needs an account
/// is offered to sign in, and goes on to it once signed in; declining leaves
/// them where they were.
///
/// Signing in replaces the whole shell, [context] included: the new one opens
/// on the [WantedArea].
Future<bool> mayEnterArea(
  BuildContext context,
  WidgetRef ref,
  AppArea area,
) async {
  if (!area.needsAccount || ref.read(canUseOnlineServicesProvider)) return true;
  final wanted = ref.read(wantedAreaProvider.notifier)..want(area);
  final signedIn = await inviteSignIn(context, ref, switch (area) {
    AppArea.community => SignInBenefit.leaderboards,
    AppArea.catalogue => SignInBenefit.saveLibrary,
    _ => SignInBenefit.keepProgress,
  });
  if (!signedIn) wanted.forget();
  return signedIn;
}

/// Goes to [area] from inside another one, asking for sign-in when it needs it.
Future<void> goToArea(BuildContext context, WidgetRef ref, AppArea area) async {
  if (!await mayEnterArea(context, ref, area) || !context.mounted) return;
  ref.read(currentAreaProvider.notifier).select(area);
}

/// Opens [screen] over the whole window, without the rail: what is played, and
/// the forms drawn on a page of their own.
Future<void> pushFullScreen(BuildContext context, Widget screen) =>
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
