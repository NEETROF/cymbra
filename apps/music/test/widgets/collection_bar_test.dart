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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/catalog_search_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/score_collections.dart';
import 'package:music/widgets/collection_bar.dart';

import '../support/hub_harness.dart';

ScoreCollection _c(String id, String name) =>
    ScoreCollection(id: id, name: name, createdAt: DateTime.utc(2026));

ContributedScore _score({List<String> collections = const []}) =>
    ContributedScore(
      id: 's1',
      level: PracticeLevel.beginner,
      createdAt: DateTime.utc(2026),
      measureCount: 4,
      timeSig: '4/4',
      keyFifths: 0,
      title: 'Sunday waltz',
      collectionIds: collections,
    );

/// The player's shelf, on screen.
Future<FakeHubUploads> _pumpShelf(
  WidgetTester tester, {
  List<ScoreCollection> collections = const [],
  List<String> filed = const [],
}) async {
  final uploads = FakeHubUploads(
    mine: [_score(collections: filed)],
    collections: collections,
  );
  final c = hubContainer(uploads: uploads);
  await pumpHub(tester, c);
  c.read(catalogSearchProvider.notifier).setMyScoresOnly(true);
  await settleHub(tester);
  return uploads;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settleHub(tester);
}

void main() {
  testWidgets('a collection shows its scores only', (tester) async {
    await _pumpShelf(
      tester,
      collections: [_c('c1', 'Chopin'), _c('c2', 'Etudes')],
      filed: ['c1'],
    );
    await _tap(tester, find.byKey(const Key('hub-shelf-c1')));
    expect(find.text('Sunday waltz'), findsWidgets);
    await _tap(tester, find.byKey(const Key('hub-shelf-c2')));
    expect(find.text('Sunday waltz'), findsNothing);
    expect(find.text('No scores here'), findsNothing);
    await _tap(tester, find.byKey(const Key('hub-shelf-all')));
    expect(find.text('Sunday waltz'), findsWidgets);
  });

  testWidgets('a first collection is created, a taken name is said', (
    tester,
  ) async {
    final uploads = await _pumpShelf(tester);
    uploads.changeError = AuthException(AuthError.alreadyExists);
    await _tap(tester, find.byKey(const Key('hub-collections')));
    await _tap(tester, find.byKey(const Key('collection-new')));
    await tester.enterText(find.byType(TextField).last, 'Chopin');
    await _tap(tester, find.byKey(const Key('collection-save')));
    expect(
      find.text('You already have a collection with that name.'),
      findsOneWidget,
    );
    expect(find.textContaining('AuthException'), findsNothing);

    uploads.changeError = null;
    await _tap(tester, find.byKey(const Key('collection-save')));
    expect(uploads.calls, ['create Chopin']);
    expect(find.byKey(const Key('collection-save')), findsNothing);
    expect(find.byKey(const Key('collection-c1')), findsOneWidget);
  });

  testWidgets('a collection is renamed, or left as it is', (tester) async {
    final uploads = await _pumpShelf(tester, collections: [_c('c1', 'Chopin')]);
    await _tap(tester, find.byKey(const Key('hub-collections')));
    await _tap(tester, find.byIcon(Icons.edit));
    await _tap(tester, find.widgetWithText(OutlinedButton, 'Cancel'));
    expect(uploads.calls, isEmpty);
    await _tap(tester, find.byIcon(Icons.edit));
    await tester.enterText(find.byType(TextField).last, 'Nocturnes');
    await _tap(tester, find.byKey(const Key('collection-save')));
    expect(uploads.calls, ['rename c1 Nocturnes']);
  });

  testWidgets('deleting a collection asks first', (tester) async {
    final uploads = await _pumpShelf(
      tester,
      collections: [_c('c1', 'Chopin')],
      filed: ['c1'],
    );
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await _tap(tester, find.byKey(const Key('hub-collections')));
    final bin = find.byTooltip(l10n.collectionsDelete);
    await _tap(tester, bin);
    expect(find.text(l10n.collectionsDeleteText(1)), findsOneWidget);
    await _tap(tester, find.text(l10n.catalogueKeep));
    expect(uploads.calls, isEmpty);
    await _tap(tester, bin);
    await _tap(tester, find.text(l10n.collectionsDelete).last);
    expect(uploads.calls, ['delete c1']);
  });

  testWidgets('a score is filed, and the message takes it back', (
    tester,
  ) async {
    final uploads = await _pumpShelf(tester, collections: [_c('c1', 'Chopin')]);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await _tap(tester, find.byKey(const Key('hub-file')));
    await _tap(tester, find.byKey(const Key('collection-c1')));
    await _tap(tester, find.byKey(const Key('collection-file')));
    expect(uploads.calls, ['add s1 to c1']);
    expect(find.byKey(const Key('collection-file')), findsNothing);
    expect(find.text(l10n.collectionsFiled('Chopin')), findsOneWidget);
    await _tap(tester, find.text(l10n.commonCancel));
    expect(uploads.calls.last, 'take s1 from c1');
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('filing that fails says so and stays open', (tester) async {
    final uploads = await _pumpShelf(tester, collections: [_c('c1', 'Chopin')]);
    uploads.changeError = StateError('offline');
    await _tap(tester, find.byKey(const Key('hub-file')));
    await _tap(tester, find.byKey(const Key('collection-c1')));
    await _tap(tester, find.byKey(const Key('collection-file')));
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.collectionsErrorFailed), findsOneWidget);
    expect(find.textContaining('StateError'), findsNothing);
  });

  testWidgets('nothing changed closes without asking the server', (
    tester,
  ) async {
    final uploads = await _pumpShelf(tester, collections: [_c('c1', 'Chopin')]);
    await _tap(tester, find.byKey(const Key('hub-file')));
    await _tap(tester, find.byKey(const Key('collection-file')));
    expect(find.byKey(const Key('collection-file')), findsNothing);
    expect(uploads.calls, isEmpty);
  });

  test('every failure has its own wording', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect({
      for (final e in CollectionError.values) collectionErrorMessage(l10n, e),
    }, hasLength(CollectionError.values.length));
  });
}
