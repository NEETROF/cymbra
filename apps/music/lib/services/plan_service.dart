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
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:grpc/grpc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../src/grpc/plans.pbgrpc.dart' as plans;
import 'app_platform.dart';
import 'grpc_client.dart';
import 'rpc_deadlines.dart';

part 'plan_service.freezed.dart';
part 'plan_service.g.dart';

// --- Domain view models ------------------------------------------------------
//
// Freezed model mapped from the wire type, so the notifiers and their tests never
// touch the generated proto. The answer also carries purchase fields, which only
// older installed versions read (change: make-music-free).

/// The caller's plan as the server decided it, and the betas they belong to.
@freezed
abstract class PlanSnapshotView with _$PlanSnapshotView {
  const factory PlanSnapshotView({
    /// `free` | `premium`.
    required String plan,

    /// Keys of the active beta campaigns.
    @Default([]) List<String> betas,
  }) = _PlanSnapshotView;

  /// The free plan, no memberships (signed-out / plans disabled).
  static const free = PlanSnapshotView(plan: 'free');
}

// --- Conversion --------------------------------------------------------------

plans.Platform _toPlatform(AppPlatform p) => switch (p) {
  AppPlatform.ios => plans.Platform.PLATFORM_IOS,
  AppPlatform.macos => plans.Platform.PLATFORM_MACOS,
  AppPlatform.android => plans.Platform.PLATFORM_ANDROID,
  AppPlatform.linux => plans.Platform.PLATFORM_LINUX,
  AppPlatform.windows => plans.Platform.PLATFORM_WINDOWS,
  AppPlatform.web => plans.Platform.PLATFORM_WEB,
};

PlanSnapshotView toPlanView(plans.GetMyPlanResponse r) => PlanSnapshotView(
  plan: r.plan,
  betas: [for (final b in r.betas) b.campaignKey],
);

// --- Service seam ------------------------------------------------------------

/// Seam over the backend `PlanService`: the caller's plan and betas. The call is
/// bearer-authenticated; the production impl refreshes transparently on
/// `UNAUTHENTICATED`. Tests override the provider with a mockito mock. Failures
/// throw `AuthException`.
abstract class PlanService {
  /// The caller's plan and betas, as seen from [platform].
  Future<PlanSnapshotView> getMyPlan(AppPlatform platform);
}

/// Production [PlanService] over the generated `PlanServiceClient`.
class GrpcPlanService implements PlanService {
  GrpcPlanService({
    required ClientChannel channel,
    required AuthedRunner authed,
    RpcDeadlines deadlines = const RpcDeadlines(),
  }) : _client = plans.PlanServiceClient(channel, interceptors: [deadlines]),
       _authed = authed;

  final plans.PlanServiceClient _client;
  final AuthedRunner _authed;

  @override
  Future<PlanSnapshotView> getMyPlan(AppPlatform platform) => _authed(
    (bearer) async => toPlanView(
      await _client.getMyPlan(
        plans.GetMyPlanRequest(platform: _toPlatform(platform)),
        options: bearerOptions(bearer),
      ),
    ),
  );
}

/// Production plan-service provider. Override in tests with a mock.
@Riverpod(keepAlive: true)
PlanService planService(Ref ref) => GrpcPlanService(
  channel: ref.watch(cymbraChannelProvider),
  authed: ref.watch(authedRunnerProvider),
  deadlines: ref.watch(rpcDeadlinesProvider),
);
