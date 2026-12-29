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
import 'package:music/services/auth_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/collection_changes.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/score_collections.dart';
import 'package:music/state/session_notifier.dart';

@GenerateNiceMocks([MockSpec<ScoreUploadService>()])
import 'score_collections_test.mocks.dart';

ScoreCollection _collection(String id, String name) =>
    ScoreCollection(id: id, name: name, createdAt: DateTime.utc(2026));

ProviderContainer _make(MockScoreUploadService service) {
  final c = ProviderContainer(
    overrides: [
      scoreUploadServiceProvider.overrideWithValue(service),
      canUseOnlineServicesProvider.overrideWithValue(true),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  late MockScoreUploadService service;
  setUp(() {
    service = MockScoreUploadService();
    when(service.listCollections()).thenAnswer((_) async => const []);
  });

  test('the list is read again after a change', () async {
    when(
      service.createCollection(any),
    ).thenAnswer((_) async => _collection('c2', 'Etudes'));
    final c = _make(service);
    addTearDown(c.listen(scoreCollectionsProvider, (_, _) {}).close);
    await c.read(scoreCollectionsProvider.future);
    verify(service.listCollections()).called(1);

    await c.read(collectionChangesProvider.notifier).create('Etudes');
    await c.read(scoreCollectionsProvider.future);
    verify(service.listCollections()).called(1);
    final state = c.read(collectionChangesProvider);
    expect(state.done, isA<CollectionCreated>());
    expect(state.doneSeq, 1);
    expect(state.busy, isFalse);
  });

  test('each failure has its reason, forgotten on request', () async {
    final c = _make(service);
    final changes = c.read(collectionChangesProvider.notifier);
    for (final (error, reason) in [
      (AuthException(AuthError.alreadyExists), CollectionError.nameTaken),
      (AuthException(AuthError.invalidArgument), CollectionError.invalidName),
      (StateError('offline'), CollectionError.failed),
    ]) {
      when(service.createCollection(any)).thenThrow(error);
      await changes.create('x');
      expect(c.read(collectionChangesProvider).error, reason);
      expect(c.read(collectionChangesProvider).doneSeq, 0);
    }
    changes.forgetError();
    expect(c.read(collectionChangesProvider).error, isNull);
  });

  test('a score is filed, and the change taken back', () async {
    final c = _make(service);
    final changes = c.read(collectionChangesProvider.notifier);
    await changes.file(
      const CatalogEntry(
        id: 'contrib-s1',
        title: 'Mine',
        composer: '',
        level: PracticeLevel.beginner,
        contributedId: 's1',
      ),
      added: [_collection('c1', 'A')],
      removed: [_collection('c2', 'B')],
    );
    verify(service.addToCollection('c1', 's1')).called(1);
    verify(service.removeFromCollection('c2', 's1')).called(1);

    final done = c.read(collectionChangesProvider).done! as CollectionFiled;
    expect(done.undo, isFalse);
    await changes.takeBack(done);
    verify(service.addToCollection('c2', 's1')).called(1);
    verify(service.removeFromCollection('c1', 's1')).called(1);
    expect(
      (c.read(collectionChangesProvider).done! as CollectionFiled).undo,
      isTrue,
    );
  });

  test('renaming and deleting go through', () async {
    final c = _make(service);
    final changes = c.read(collectionChangesProvider.notifier);
    await changes.rename('c1', 'Nocturnes');
    expect(c.read(collectionChangesProvider).done, isA<CollectionRenamed>());
    await changes.delete('c1');
    expect(c.read(collectionChangesProvider).done, isA<CollectionDeleted>());
    verify(service.renameCollection('c1', 'Nocturnes')).called(1);
    verify(service.deleteCollection('c1')).called(1);
  });

  test('the scores of a collection come from the server', () async {
    when(
      service.listMyScoresInCollection('c1'),
    ).thenAnswer((_) async => const []);
    final c = _make(service);
    expect(await c.read(scoresInCollectionProvider('c1').future), isEmpty);
    verify(service.listMyScoresInCollection('c1')).called(1);
  });
}
