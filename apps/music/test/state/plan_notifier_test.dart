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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/app_platform.dart';
import 'package:music/services/plan_service.dart';
import 'package:music/state/plan_notifier.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/src/grpc/plans.pb.dart' as plans;

import 'plan_notifier_test.mocks.dart';

@GenerateNiceMocks([MockSpec<PlanService>()])
ProviderContainer _container(PlanService service, {bool online = true}) {
  final c = ProviderContainer(
    overrides: [
      planServiceProvider.overrideWithValue(service),
      appPlatformProvider.overrideWithValue(AppPlatform.android),
      canUseOnlineServicesProvider.overrideWithValue(online),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('signed out ⇒ free without a call', () async {
    final svc = MockPlanService();
    final c = _container(svc, online: false);
    expect(await c.read(planProvider.future), PlanSnapshotView.free);
    verifyNever(svc.getMyPlan(any));
  });

  test('signed in ⇒ the plan and betas the server answers', () async {
    const answer = PlanSnapshotView(plan: 'premium', betas: ['some-beta']);
    final svc = MockPlanService();
    when(svc.getMyPlan(any)).thenAnswer((_) async => answer);
    final c = _container(svc);
    expect(await c.read(planProvider.future), answer);
    verify(svc.getMyPlan(AppPlatform.android)).called(1);
  });

  test('a failed read is free, never an error', () async {
    final svc = MockPlanService();
    when(svc.getMyPlan(any)).thenThrow(Exception('down'));
    final c = _container(svc);
    expect(await c.read(planProvider.future), PlanSnapshotView.free);
  });

  test('the wire answer keeps the plan and the beta keys only', () {
    final view = toPlanView(
      plans.GetMyPlanResponse(
        plan: 'free',
        canPurchaseHere: true,
        products: ['premium_monthly'],
        betas: [plans.BetaMembership(campaignKey: 'some-beta')],
      ),
    );
    expect(view, const PlanSnapshotView(plan: 'free', betas: ['some-beta']));
  });
}
