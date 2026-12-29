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

import '../components/buttons.dart';
import '../components/chips.dart';
import '../components/form_dialog.dart';
import '../components/form_window.dart';
import '../components/message_dialog.dart';
import '../components/short_message.dart';
import '../components/window_blocks.dart';
import '../components/window_rows.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/score_upload_service.dart';
import '../state/catalog_search_notifier.dart';
import '../state/collection_changes.dart';
import '../state/contributed_scores.dart';
import '../state/score_catalog.dart';
import '../state/score_collections.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';

/// Localized wording for a collection failure — the raw error never shows.
String collectionErrorMessage(AppLocalizations l10n, CollectionError e) =>
    switch (e) {
      CollectionError.nameTaken => l10n.collectionsErrorNameTaken,
      CollectionError.invalidName => l10n.collectionsErrorInvalidName,
      CollectionError.failed => l10n.collectionsErrorFailed,
    };

/// How many scores each collection holds, by id. Empty while the server does
/// not say which collections a score is in.
Map<String, int> _countsOf(WidgetRef ref) {
  final uploads = ref.watch(myUploadsProvider).valueOrNull ?? const [];
  final filed = ref.watch(filedCataloguePiecesProvider).valueOrNull ?? const [];
  if (filed.isEmpty && uploads.every((s) => s.collectionIds.isEmpty)) {
    return const {};
  }
  return {
    for (final c in ref.watch(scoreCollectionsProvider).valueOrNull ?? const [])
      c.id:
          uploads.where((s) => s.collectionIds.contains(c.id)).length +
          filed.where((e) => e.collectionIds.contains(c.id)).length,
  };
}

/// What to show of the player's shelf: everything, the favourites, one
/// collection; and the way to their collections.
///
/// Drawings: `Refonte-catalogue-mes-*`, `Refonte-favoris-*`,
/// `Refonte-collection-*`.
class CollectionBar extends ConsumerWidget {
  const CollectionBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (favorites, current) = ref.watch(
      catalogSearchProvider.select((s) => (s.favoritesOnly, s.collectionId)),
    );
    final search = ref.read(catalogSearchProvider.notifier);
    // The list is an aid: while it loads or fails, the shelf is still there.
    final collections =
        ref.watch(scoreCollectionsProvider).valueOrNull ?? const [];
    return Row(
      spacing: Gaps.sm,
      children: [
        FilterPill(
          key: const Key('hub-shelf-all'),
          label: l10n.catalogueShelfAll,
          selected: !favorites && current == null,
          onPressed: search.showShelf,
        ),
        FilterPill(
          key: const Key('hub-shelf-favorites'),
          label: l10n.catalogueFavorites,
          selected: favorites,
          onPressed: () => search.showShelf(favorites: true),
        ),
        for (final c in collections)
          FilterPill(
            key: Key('hub-shelf-${c.id}'),
            label: c.name,
            selected: current == c.id,
            onPressed: () => search.showShelf(collectionId: c.id),
          ),
        FilterPill(
          key: const Key('hub-collections'),
          label: context.metrics.compact
              ? l10n.collectionsShort
              : l10n.collectionsManage,
          selected: false,
          leading: Icons.settings,
          onPressed: () => unawaited(showCollectionManager(context)),
        ),
      ],
    );
  }
}

/// Says that a score was put in a collection or left one, and lets the player
/// undo it. Says as well a failure that no window is there to show.
class CollectionMessages extends ConsumerWidget {
  const CollectionMessages({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(collectionChangesProvider.select((s) => s.doneSeq), (_, _) {
      final change = ref.read(collectionChangesProvider).done;
      if (change is! CollectionFiled || change.undo) return;
      final l10n = AppLocalizations.of(context);
      showShortMessage(
        context,
        switch ((change.added, change.removed)) {
          ([final one], []) => l10n.collectionsFiled(one.name),
          ([], [final one]) => l10n.collectionsTakenOut(one.name),
          _ => l10n.collectionsUpdated,
        },
        action: l10n.commonCancel,
        onAction: () => unawaited(
          ref.read(collectionChangesProvider.notifier).takeBack(change),
        ),
      );
    });
    ref.listen(collectionChangesProvider.select((s) => s.error), (_, error) {
      if (error == null || !(ModalRoute.isCurrentOf(context) ?? true)) return;
      showShortMessage(
        context,
        collectionErrorMessage(AppLocalizations.of(context), error),
      );
      ref.read(collectionChangesProvider.notifier).forgetError();
    });
    return child;
  }
}

Future<void> _open(BuildContext context, Widget window) =>
    showCymbraDialog(context, builder: (_) => RedesignTheme(child: window));

/// Opens the list of the collections.
Future<void> showCollectionManager(BuildContext context) =>
    _open(context, const _Manager());

/// Lets the player choose the collections [entry] is in.
Future<void> showAddToCollection(BuildContext context, CatalogEntry entry) =>
    _open(context, _Filing(entry: entry));

/// Closes the window it is in once a change of kind [T] went through.
class _CloseOn<T extends CollectionChange> extends ConsumerWidget {
  const _CloseOn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(collectionChangesProvider.select((s) => s.doneSeq), (_, _) {
      if (ref.read(collectionChangesProvider).done is T) {
        Navigator.of(context).pop();
      }
    });
    return child;
  }
}

class _Manager extends ConsumerWidget {
  const _Manager();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final collections =
        ref.watch(scoreCollectionsProvider).valueOrNull ?? const [];
    final counts = _countsOf(ref);
    return FormWindow(
      title: l10n.collectionsYours,
      text: collections.isEmpty ? l10n.collectionsIntro : null,
      width: 560,
      phoneWidth: 520,
      actions: const [],
      children: [
        if (collections.isNotEmpty)
          _Lines([
            for (final c in collections)
              WindowRow(
                key: Key('collection-${c.id}'),
                icon: Icons.folder_outlined,
                title: c.name,
                text: _count(l10n, counts[c.id]),
                buttons: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    tooltip: l10n.collectionsRename,
                    onPressed: () =>
                        unawaited(_open(context, _Naming(collection: c))),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    color: Theme.of(context).colorScheme.error,
                    tooltip: l10n.collectionsDelete,
                    onPressed: () => unawaited(
                      _open(
                        context,
                        _Deletion(collection: c, count: counts[c.id]),
                      ),
                    ),
                  ),
                ],
              ),
          ]),
        _NewCollection(first: collections.isEmpty),
      ],
    );
  }
}

String? _count(AppLocalizations l10n, int? count) =>
    count == null ? null : l10n.scoreHubResultsCount(count);

class _Lines extends StatelessWidget {
  const _Lines(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (index, row) in rows.indexed) ...[
        if (index > 0) const Divider(),
        row,
      ],
    ],
  );
}

class _NewCollection extends StatelessWidget {
  const _NewCollection({required this.first});

  final bool first;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ElevatedButton.icon(
      key: const Key('collection-new'),
      onPressed: () => unawaited(_open(context, const _Naming())),
      icon: const Icon(Icons.add),
      label: Text(first ? l10n.collectionsCreateFirst : l10n.collectionsNew),
    );
  }
}

/// Gives a name to a new collection, or another one to [collection].
class _Naming extends ConsumerStatefulWidget {
  const _Naming({this.collection});

  final ScoreCollection? collection;

  @override
  ConsumerState<_Naming> createState() => _NamingState();
}

class _NamingState extends ConsumerState<_Naming> {
  late final _name = TextEditingController(text: widget.collection?.name);

  @override
  void initState() {
    super.initState();
    // An error left by another window is not about this name.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(collectionChangesProvider.notifier).forgetError();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final changes = ref.read(collectionChangesProvider.notifier);
    unawaited(switch (widget.collection) {
      final c? => changes.rename(c.id, _name.text),
      null => changes.create(_name.text),
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(collectionChangesProvider);
    final renaming = widget.collection != null;
    final window = FormWindow(
      title: renaming ? l10n.collectionsRenameTitle : l10n.collectionsNew,
      width: 560,
      phoneWidth: 520,
      actions: [
        const _Cancel(),
        FilledButton(
          key: const Key('collection-save'),
          onPressed: state.busy ? null : _save,
          child: Text(
            renaming ? l10n.collectionsRename : l10n.collectionsCreate,
          ),
        ),
      ],
      children: [
        WindowField(
          key: const Key('collection-name'),
          label: l10n.collectionsItsName,
          controller: _name,
          autofocus: true,
          onChanged: (_) =>
              ref.read(collectionChangesProvider.notifier).forgetError(),
          onSubmitted: (_) => _save(),
        ),
        if (state.error case final error?)
          ErrorLine(collectionErrorMessage(l10n, error)),
      ],
    );
    return renaming
        ? _CloseOn<CollectionRenamed>(child: window)
        : _CloseOn<CollectionCreated>(child: window);
  }
}

class _Cancel extends StatelessWidget {
  const _Cancel();

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: () => Navigator.of(context).pop(),
    child: Text(AppLocalizations.of(context).commonCancel),
  );
}

class _Deletion extends ConsumerWidget {
  const _Deletion({required this.collection, required this.count});

  final ScoreCollection collection;
  final int? count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(collectionChangesProvider);
    return _CloseOn<CollectionDeleted>(
      child: MessageDialog(
        title: l10n.catalogueDeleteTitle(collection.name),
        text: l10n.collectionsDeleteText(count ?? 0),
        note: switch (state.error) {
          final error? => collectionErrorMessage(l10n, error),
          null => null,
        },
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.catalogueKeep),
          ),
          DangerButton(
            label: l10n.collectionsDelete,
            onPressed: state.busy
                ? null
                : () => unawaited(
                    ref
                        .read(collectionChangesProvider.notifier)
                        .delete(collection.id),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Filing extends ConsumerStatefulWidget {
  const _Filing({required this.entry});

  final CatalogEntry entry;

  @override
  ConsumerState<_Filing> createState() => _FilingState();
}

class _FilingState extends ConsumerState<_Filing> {
  late final Set<String> _before = widget.entry.collectionIds.toSet();
  late Set<String> _ticked = {..._before};

  void _save(List<ScoreCollection> collections) {
    List<ScoreCollection> only(Set<String> ids) => [
      for (final c in collections)
        if (ids.contains(c.id)) c,
    ];
    final added = only(_ticked.difference(_before));
    final removed = only(_before.difference(_ticked));
    if (added.isEmpty && removed.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    unawaited(
      ref
          .read(collectionChangesProvider.notifier)
          .file(widget.entry, added: added, removed: removed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final collections =
        ref.watch(scoreCollectionsProvider).valueOrNull ?? const [];
    final counts = _countsOf(ref);
    final state = ref.watch(collectionChangesProvider);
    // A collection created from here is made for this score.
    ref.listen(collectionChangesProvider.select((s) => s.done), (_, done) {
      if (done is CollectionCreated) {
        setState(() => _ticked = {..._ticked, done.collection.id});
      }
    });
    return _CloseOn<CollectionFiled>(
      child: FormWindow(
        title: l10n.collectionsOfScore,
        text: widget.entry.displayTitle(l10n),
        width: 560,
        phoneWidth: 520,
        actions: [
          const _Cancel(),
          FilledButton(
            key: const Key('collection-file'),
            onPressed: state.busy ? null : () => _save(collections),
            child: Text(l10n.commonSave),
          ),
        ],
        children: [
          if (collections.isNotEmpty)
            _Lines([
              for (final c in collections)
                WindowRow(
                  key: Key('collection-${c.id}'),
                  icon: Icons.folder_outlined,
                  title: c.name,
                  text: _count(l10n, counts[c.id]),
                  ticked: _ticked.contains(c.id),
                  onTap: () => setState(
                    () => _ticked = _ticked.contains(c.id)
                        ? _ticked.difference({c.id})
                        : {..._ticked, c.id},
                  ),
                ),
            ]),
          _NewCollection(first: collections.isEmpty),
          if (state.error case final error?)
            ErrorLine(collectionErrorMessage(l10n, error)),
        ],
      ),
    );
  }
}
