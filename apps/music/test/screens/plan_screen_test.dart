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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/screens/plan_screen.dart';
import 'package:music/services/app_platform.dart';
import 'package:music/services/legal_links.dart';
import 'package:music/services/plan_service.dart';
import 'package:music/services/store_client.dart';
import 'package:music/state/plan_notifier.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/session_notifier.dart';

import '../state/plan_notifier_test.mocks.dart';
import '../support/localized.dart';

class _RecordingLauncher implements LegalLinkLauncher {
  final List<Uri> opened = [];
  @override
  Future<void> open(Uri url) async => opened.add(url);
}

class _FakeStore extends Fake implements StoreClient {
  _FakeStore({this.available = true, Stream<StoreEvent>? events})
    : _events = events ?? const Stream.empty();
  final bool available;
  final Stream<StoreEvent> _events;
  final List<StoreReceipt> completed = [];
  final List<String?> accounts = [];
  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<void> setAccount(String? userId) async => accounts.add(userId);
  @override
  Future<List<StoreProduct>> products(Set<String> ids) async => [
    for (final id in ids)
      StoreProduct(
        id: id,
        title: id,
        description: '',
        price: id.contains('year') ? '39,99 €' : '4,99 €',
      ),
  ];
  @override
  Stream<StoreEvent> get events => _events;
  @override
  Future<void> complete(StoreReceipt receipt) async => completed.add(receipt);
}

Future<void> _pump(
  WidgetTester tester, {
  required PlanSnapshotView snapshot,
  required AppPlatform platform,
  StoreClient? store,
  LegalLinkLauncher? launcher,
  EdgeInsets viewPadding = EdgeInsets.zero,
  MockPlanService? service,
  bool premiumOffer = true,
}) async {
  final svc = service ?? MockPlanService();
  when(svc.getMyPlan(any)).thenAnswer((_) async => snapshot);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        planServiceProvider.overrideWithValue(svc),
        storeClientProvider.overrideWithValue(store ?? _FakeStore()),
        appPlatformProvider.overrideWithValue(platform),
        canUseOnlineServicesProvider.overrideWithValue(true),
        currentUserIdProvider.overrideWithValue('u1'),
        plansEnabledProvider.overrideWithValue(true),
        premiumOfferEnabledProvider.overrideWithValue(premiumOffer),
        nowFnProvider.overrideWithValue(() => DateTime.utc(2026, 3, 1)),
        legalLinkLauncherProvider.overrideWithValue(
          launcher ?? _RecordingLauncher(),
        ),
      ],
      child: localizedApp(
        MediaQuery(
          data: MediaQueryData(padding: viewPadding, viewPadding: viewPadding),
          child: const PlanScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _free = PlanSnapshotView(plan: 'free');

PlanSnapshotView _freeBuyable(PlanChannel channel) => PlanSnapshotView(
  plan: 'free',
  canPurchaseHere: true,
  purchaseChannel: channel,
  products: const ['premium_monthly', 'premium_yearly'],
);

void main() {
  testWidgets(
    'iOS: store products with prices, restore, no web link/code field',
    (tester) async {
      await _pump(
        tester,
        snapshot: _freeBuyable(PlanChannel.apple),
        platform: AppPlatform.ios,
      );
      expect(find.byKey(const Key('plan-status')), findsOneWidget);
      expect(find.text('Free plan'), findsOneWidget);
      expect(find.byKey(const Key('plan-buy-premium_monthly')), findsOneWidget);
      expect(find.textContaining('4,99 €'), findsOneWidget);
      // Restore sits below the purchase card, and the card grew when the
      // guideline-3.1.2 legal block landed in it: in an 800x600 test window the
      // ListView no longer builds the button, so scroll it into existence
      // rather than assert on a viewport accident.
      await tester.scrollUntilVisible(
        find.byKey(const Key('plan-restore')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('plan-restore')), findsOneWidget);
      // Store builds: no web checkout button, no "I've paid" refresh, no code
      // field anywhere.
      expect(find.byKey(const Key('plan-refresh')), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('browser'), findsNothing);
    },
  );

  testWidgets('Windows: web checkout buttons + refresh, no restore', (
    tester,
  ) async {
    await _pump(
      tester,
      snapshot: _freeBuyable(PlanChannel.web),
      platform: AppPlatform.windows,
    );
    expect(find.byKey(const Key('plan-buy-premium_monthly')), findsOneWidget);
    expect(find.byKey(const Key('plan-buy-premium_yearly')), findsOneWidget);
    expect(find.byKey(const Key('plan-refresh')), findsOneWidget);
    expect(find.byKey(const Key('plan-restore')), findsNothing);
    expect(find.textContaining('browser'), findsWidgets);
  });

  // Guideline 3.1.2: the App Store refused 1.30.0 because the subscription flow
  // carried no renewal terms and no links to the Terms of Use / privacy policy.
  // Both buy paths must show them — the store one and the desktop web checkout —
  // so this asserts on each, and on the links actually resolving.
  testWidgets('store purchase: renewal terms + working legal links', (
    tester,
  ) async {
    final launcher = _RecordingLauncher();
    await _pump(
      tester,
      snapshot: _freeBuyable(PlanChannel.apple),
      platform: AppPlatform.ios,
      launcher: launcher,
    );
    expect(find.byKey(const Key('plan-legal-renewal')), findsOneWidget);

    await tester.tap(find.byKey(const Key('plan-legal-terms')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('plan-legal-privacy')));
    await tester.pump();
    expect(launcher.opened, hasLength(2));
    expect(launcher.opened.every((u) => u.host == 'cymbra.app'), isTrue);
    expect(launcher.opened[0], isNot(launcher.opened[1]));
  });

  testWidgets('web checkout also carries the legal block', (tester) async {
    await _pump(
      tester,
      snapshot: _freeBuyable(PlanChannel.web),
      platform: AppPlatform.windows,
    );
    expect(find.byKey(const Key('plan-legal-renewal')), findsOneWidget);
    expect(find.byKey(const Key('plan-legal-terms')), findsOneWidget);
    expect(find.byKey(const Key('plan-legal-privacy')), findsOneWidget);
  });

  // The block belongs to the purchase card, not the screen: an account that
  // cannot buy here must not be shown subscription terms it cannot act on.
  testWidgets('managed elsewhere: no purchase card, so no legal block', (
    tester,
  ) async {
    await _pump(
      tester,
      snapshot: const PlanSnapshotView(
        plan: 'premium',
        source: 'google',
        managedOn: PlanChannel.google,
      ),
      platform: AppPlatform.ios,
    );
    expect(find.byKey(const Key('plan-legal-renewal')), findsNothing);
  });

  testWidgets('managed elsewhere: no purchase button, says where', (
    tester,
  ) async {
    await _pump(
      tester,
      snapshot: const PlanSnapshotView(
        plan: 'premium',
        source: 'google',
        managedOn: PlanChannel.google,
        unlocks: ['catalog.unlimited'],
      ),
      platform: AppPlatform.ios,
    );
    expect(find.byKey(const Key('plan-managed-elsewhere')), findsOneWidget);
    expect(find.textContaining('Google Play'), findsWidgets);
    expect(find.byKey(const Key('plan-buy-premium_monthly')), findsNothing);
    expect(find.byKey(const Key('plan-manage')), findsOneWidget);
  });

  testWidgets('manage opens the store subscription page via the launcher', (
    tester,
  ) async {
    final launcher = _RecordingLauncher();
    await _pump(
      tester,
      snapshot: const PlanSnapshotView(
        plan: 'premium',
        source: 'apple',
        managedOn: PlanChannel.apple,
        endsAt: null,
      ),
      platform: AppPlatform.ios,
      launcher: launcher,
    );
    await tester.tap(find.byKey(const Key('plan-manage')));
    await tester.pump();
    expect(launcher.opened.single.host, 'apps.apple.com');
  });

  testWidgets('trial: "trial until", rights-end warning, can still subscribe', (
    tester,
  ) async {
    await _pump(
      tester,
      snapshot: PlanSnapshotView(
        plan: 'premium',
        source: 'code',
        endsAt: DateTime.utc(2026, 5, 30),
        endsWithoutRenewal: true,
        trialCampaignKey: 'beta-premium',
        trialCampaignName: 'Beta premium',
        trialEndsAt: DateTime.utc(2026, 5, 30),
        canPurchaseHere: true,
        purchaseChannel: PlanChannel.apple,
        products: const ['premium_monthly'],
        unlocks: const ['catalog.unlimited', 'offline.cache'],
        betas: [
          BetaMembershipView(
            campaignKey: 'beta-premium',
            campaignName: 'Beta premium',
            kind: 'premium_trial',
            joinedAt: DateTime.utc(2026, 3, 1),
            endsAt: DateTime.utc(2026, 5, 30),
          ),
        ],
      ),
      platform: AppPlatform.ios,
    );
    expect(find.text('Premium trial'), findsOneWidget);
    expect(find.textContaining('Trial until'), findsOneWidget);
    expect(find.textContaining('Rights end on'), findsOneWidget);
    // Plan dates carry their YEAR: a renewal or expiry routinely sits months —
    // or more than a year — ahead, and a year-less "Fri, May 30" reads as the
    // coming May whatever the actual year.
    expect(find.textContaining('2026'), findsWidgets);
    expect(find.textContaining('removed from this device'), findsOneWidget);
    expect(find.byKey(const Key('plan-betas')), findsOneWidget);
    expect(find.text('Beta premium'), findsWidgets);
    // The purchase card sits below the fold of the test viewport.
    await tester.drag(
      find.byKey(const Key('plan-screen')),
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();
    expect(find.text('Keep Premium after your trial'), findsOneWidget);
    expect(find.byKey(const Key('plan-buy-premium_monthly')), findsOneWidget);
  });

  testWidgets(
    'feature-beta member on free lists the beta and the free paywall',
    (tester) async {
      await _pump(
        tester,
        snapshot: _freeBuyable(PlanChannel.apple).copyWith(
          betas: [
            BetaMembershipView(
              campaignKey: 'midi-drums',
              campaignName: 'MIDI drums',
              kind: 'feature',
              joinedAt: DateTime.utc(2026, 3, 1),
            ),
          ],
        ),
        platform: AppPlatform.ios,
      );
      expect(find.text('Free plan'), findsOneWidget);
      expect(find.text('MIDI drums'), findsOneWidget);
      expect(find.text('Go Premium'), findsOneWidget);
    },
  );

  testWidgets(
    'store unavailable shows a localized message, never a raw error',
    (tester) async {
      await _pump(
        tester,
        snapshot: _freeBuyable(PlanChannel.apple),
        platform: AppPlatform.ios,
        store: _FakeStore(available: false),
      );
      expect(find.byKey(const Key('plan-store-unavailable')), findsOneWidget);
      expect(find.byKey(const Key('plan-buy-premium_monthly')), findsNothing);
    },
  );

  testWidgets(
    'a receipt bound to another Cymbra account: explicit snackbar, no sync',
    (tester) async {
      // The aggregator keeps the receipt with its original account (restore
      // policy "keep with original"): the store client reports it, the plan is
      // not synced, and the user is told which way out exists.
      final svc = MockPlanService();
      final events = StreamController<StoreEvent>.broadcast();
      final store = _FakeStore(events: events.stream);
      await _pump(
        tester,
        snapshot: _free,
        platform: AppPlatform.ios,
        store: store,
        service: svc,
      );
      events.add(const StoreEvent.otherAccount());
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This purchase is linked to another Cymbra account. '
          'Sign in with that account to use it.',
        ),
        findsOneWidget,
      );
      verifyNever(svc.syncStorePlan(any));
      await events.close();
    },
  );

  testWidgets('store success but sync failed: "pending" snackbar, plan kept', (
    tester,
  ) async {
    final svc = MockPlanService();
    when(svc.syncStorePlan(any)).thenThrow(Exception('offline'));
    final events = StreamController<StoreEvent>.broadcast();
    final store = _FakeStore(events: events.stream);
    await _pump(
      tester,
      snapshot: _free,
      platform: AppPlatform.ios,
      store: store,
      service: svc,
    );
    events.add(
      const StoreEvent.receipt(StoreReceipt(productId: 'premium_monthly')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Purchase confirmed by the store — your plan will update in a moment.',
      ),
      findsOneWidget,
    );
    expect(find.text('Free plan'), findsOneWidget);
    await events.close();
  });

  testWidgets('plans disabled / free with no channel: status only', (
    tester,
  ) async {
    await _pump(tester, snapshot: _free, platform: AppPlatform.linux);
    expect(find.text('Free plan'), findsOneWidget);
    expect(find.byKey(const Key('plan-purchase')), findsNothing);
    expect(find.byKey(const Key('plan-managed-elsewhere')), findsNothing);
    expect(find.byKey(const Key('plan-restore')), findsNothing);
  });

  testWidgets('landscape notch: app bar and content clear the side inset', (
    tester,
  ) async {
    // iPhone landscape: no top inset, a sensor-housing inset on the left.
    await _pump(
      tester,
      snapshot: _free,
      platform: AppPlatform.ios,
      viewPadding: const EdgeInsets.only(left: 59),
    );
    expect(tester.getTopLeft(find.byType(AppBar)).dx, greaterThanOrEqualTo(59));
    expect(
      tester.getTopLeft(find.byKey(const Key('plan-screen'))).dx,
      greaterThanOrEqualTo(59),
    );
  });

  group('while Premium is not offered', () {
    testWidgets('nothing can be bought, even if the server still says so', (
      tester,
    ) async {
      await _pump(
        tester,
        snapshot: _freeBuyable(PlanChannel.apple),
        platform: AppPlatform.ios,
        premiumOffer: false,
      );
      expect(find.byKey(const Key('plan-purchase')), findsNothing);
      expect(find.byKey(const Key('plan-benefits')), findsNothing);
      expect(find.textContaining('Premium'), findsNothing);
    });

    testWidgets('a running subscription can still be managed', (tester) async {
      await _pump(
        tester,
        snapshot: const PlanSnapshotView(
          plan: 'premium',
          source: 'apple',
          managedOn: PlanChannel.apple,
        ),
        platform: AppPlatform.ios,
        premiumOffer: false,
      );
      expect(find.byKey(const Key('plan-manage')), findsOneWidget);
      expect(find.byKey(const Key('plan-restore')), findsOneWidget);
      expect(find.byKey(const Key('plan-benefits')), findsNothing);
    });

    testWidgets('a trial says when it ends, without inviting to subscribe', (
      tester,
    ) async {
      await _pump(
        tester,
        snapshot: PlanSnapshotView(
          plan: 'premium',
          source: 'code',
          trialCampaignKey: 'beta',
          trialCampaignName: 'Beta',
          trialEndsAt: DateTime.utc(2026, 5, 30),
          endsAt: DateTime.utc(2026, 5, 30),
          endsWithoutRenewal: true,
          canPurchaseHere: true,
          products: const ['premium_monthly'],
        ),
        platform: AppPlatform.ios,
        premiumOffer: false,
      );
      expect(find.textContaining('Trial until'), findsOneWidget);
      expect(find.textContaining('subscribe'), findsNothing);
      expect(find.textContaining('removed from this device'), findsNothing);
      expect(find.byKey(const Key('plan-purchase')), findsNothing);
    });
  });
}
