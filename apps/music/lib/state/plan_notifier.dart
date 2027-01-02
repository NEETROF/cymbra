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

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/app_platform.dart';
import '../services/plan_service.dart';
import 'session_notifier.dart';

part 'plan_notifier.g.dart';

/// The caller's plan and betas as the server decided them. No screen names it:
/// Cymbra Music sells nothing (change: make-music-free). It tells the flags and
/// the sounds that what the server answers for this account has changed, and
/// which prices in points the sounds show crossed out.
/// `PlanSnapshotView.free` when signed out or unreachable.
@Riverpod(keepAlive: true)
class Plan extends _$Plan {
  @override
  Future<PlanSnapshotView> build() async {
    if (!ref.watch(canUseOnlineServicesProvider)) {
      return PlanSnapshotView.free;
    }
    final platform = ref.watch(appPlatformProvider);
    try {
      return await ref.read(planServiceProvider).getMyPlan(platform);
    } catch (e) {
      debugPrint('plan read failed: $e');
      return PlanSnapshotView.free;
    }
  }
}
