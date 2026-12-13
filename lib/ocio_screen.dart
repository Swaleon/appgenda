import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

import 'catalog.dart';
import 'genres.dart';
import 'media.dart';
import 'media_info.dart';
import 'ocio_add.dart';
import 'media_import.dart';
import 'ocio_settings.dart';
import 'ocio_widgets.dart';
import 'recommended.dart';
import 'store.dart';

/// Marca un título como terminado pidiendo la valoración (se puede saltar).
Future<void> completeMedia(BuildContext context, Store store, MediaItem m) async {
  final r = await showRateSheet(context,
      kind: m.kind,
      title: m.title,
      rating: m.rating,
      review: m.review,
      company: m.company,
      watchedWith: m.watchedWith,
      companions: companionSuggestions(store));
  if (r == null) return;
  m
    ..status = MediaStatus.terminado
    ..rating = r.rating
    ..review = r.review
    ..company = r.company
    ..watchedWith = r.watchedWith
    ..finished ??= DateTime.now();
  await store.saveMedia(m);
}

/// Personas para sugerir en «¿Con quién?»: con quien sueles ver cosas y quien te recomienda.
List<String> companionSuggestions(Store store) {
  final out = <String>[...store.companions];
  for (final n in store.recommenders) {
    if (!out.any((o) => normalizeText(o) == normalizeText(n))) out.add(n);
  }
  return out;
}

Future<void> deleteMediaWithUndo(ScaffoldMessengerState messenger, Store store, MediaItem m) async {
  await store.deleteMedia(m);
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text('«${m.title}» eliminado'),
      action: SnackBarAction(label: 'Deshacer', onPressed: () => store.saveMedia(m)),
    ));
}

// ───────────────────────── Pestaña Ocio ─────────────────────────

class OcioTab extends StatefulWidget {
  final Store store;
  final PageController outer; // el PageView de las pestañas de la app
  /// En la app el botón «Añadir» lo pone la pantalla principal (así no lo tapan los avisos).
  final bool showFab;
  const OcioTab({super.key, required this.store, required this.outer, this.showFab = true});
  @override
  State<OcioTab> createState() => OcioTabState();
}

class OcioTabState extends State<OcioTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  MediaKind? _kind;
  int _sort = 0; // 0 recientes, 1 nota, 2 título
  String? _from;
  int _genre = 0; // máscara de un género (0 = todos)
  String? _with; // filtro «visto con»: null todos, '' a solas, o un nombre
  String? _list; // filtro por lista importada
  bool _onlyStarred = false;
  bool _searching = false;
  String _q = '';
  final _qCtrl = TextEditingController();
  final _inner = PageController();
  int _page = 0;
  bool _backfilled = false;

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    // prepara el catálogo en segundo plano para que el buscador responda al instante
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // la lista del Excel ya no va en tus pendientes: está en «Recomendadas»
      final moved = await store.dropUntouchedFromList(bundledListName);
      if (moved > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Tu lista de películas está ahora en la pestaña «Recomendadas» '
              '($moved quitadas de Pendientes; las que habías tocado se quedan).'),
          duration: const Duration(seconds: 6),
        ));
      }
      await Catalog.instance.load();
      _backfill();
    });
  }

  /// Completa en segundo plano carátulas, sinopsis y géneros de lo ya apuntado.
  Future<void> _backfill() async {
    if (_backfilled || !Catalog.instance.ready) return;
    _backfilled = store.onlineSearch;
    // Poco a poco y sin insistir: pedir cientos de carátulas seguidas hace que Wikipedia
    // bloquee la conexión un rato y entonces no carga ninguna.
    final svc = MediaInfoService.instance;
    final todo = List.of(store.media)..sort((a, b) => b.added.compareTo(a.added));
    var budget = 25;
    for (final m in todo) {
      if (!mounted || budget <= 0) return;
      if (m.qid != 0 && m.cover != null && m.synopsis.isNotEmpty) continue;
      if (m.qid != 0 && !store.onlineSearch) continue;
      if (m.qid == 0 && m.source == 'lista') continue;
      if (store.onlineSearch && svc.paused) return;
      budget--;
      await enrichMedia(store, m);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }

  @override
  void dispose() {
    _inner.dispose();
    super.dispose();
  }

  List<MediaItem> _items(MediaStatus s) {
    final l = store.media
        .where((m) =>
            m.status == s &&
            (_kind == null || m.kind == _kind) &&
            (_from == null || m.recommendedBy.trim() == _from) &&
            (_genre == 0 || m.genres & _genre != 0) &&
            (_list == null || m.list == _list) &&
            (!_onlyStarred || m.starred) &&
            (_q.isEmpty ||
                normalizeText('${m.title} ${m.altTitle} ${m.creator} ${m.tag} ${m.year ?? ''}').contains(normalizeText(_q))) &&
            (_with == null ||
                (_with!.isEmpty
                    ? m.company == 1
                    : m.company == 2 && m.withNames.any((n) => normalizeText(n) == normalizeText(_with!)))))
        .toList();
    int byRecent(MediaItem a, MediaItem b) =>
        (b.finished ?? b.added).compareTo(a.finished ?? a.added);
    switch (_sort) {
      case 1:
        l.sort((a, b) => b.rating != a.rating ? b.rating.compareTo(a.rating) : byRecent(a, b));
      case 2:
        l.sort((a, b) => normalizeText(a.title).compareTo(normalizeText(b.title)));
      case 3:
        l.sort((a, b) => a.starred != b.starred ? (a.starred ? -1 : 1) : byRecent(a, b));
      default:
        l.sort(byRecent);
    }
    return l;
  }

  /// Abre el buscador para añadir (con el tipo que se esté filtrando).
  void openAdd() => _add();

  void _add() => Navigator.push(context,
      MaterialPageRoute(builder: (_) => AddMediaScreen(store: store, initialKind: _kind)));

  void _open(MediaItem m) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => MediaDetailScreen(store: store, item: m)));

  void _actions(MediaItem m) {
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(m.title,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(c).textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          for (final s in MediaStatus.values.where((s) => s != m.status))
            ListTile(
              leading: Icon(statusIcons[s]),
              title: Text('Pasar a «${statusLabel(m.kind, s)}»'),
              onTap: () async {
                Navigator.pop(c);
                if (s == MediaStatus.terminado) {
                  await completeMedia(context, store, m);
                } else {
                  m.status = s;
                  await store.saveMedia(m);
                }
              },
            ),
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: const Text('Ver detalle y editar'),
            onTap: () {
              Navigator.pop(c);
              _open(m);
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: Theme.of(c).colorScheme.error),
            title: Text('Eliminar', style: TextStyle(color: Theme.of(c).colorScheme.error)),
            onTap: () {
              Navigator.pop(c);
              deleteMediaWithUndo(messenger, store, m);
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(listenable: store, builder: _content);
  }

  Widget _content(BuildContext context, Widget? _) {
    final cs = Theme.of(context).colorScheme;
    final lists = [for (final s in MediaStatus.values) _items(s)];
    final total = store.media.length;
    final names = store.recommenders;
    final companions = store.companions;
    final importedLists = <String>{for (final m in store.media) if (m.list.isNotEmpty) m.list}.toList()..sort();
    const tabNames = ['Pendientes', 'En curso', 'Terminados', 'Ranking', 'Recomendadas'];
    var genresUsed = 0;
    for (final m in store.media) {
      genresUsed |= m.genres;
    }
    final ranked = lists[2].where((m) => m.rating > 0).toList()
      ..sort((a, b) => b.rating != a.rating
          ? b.rating.compareTo(a.rating)
          : (b.finished ?? b.added).compareTo(a.finished ?? a.added));
    if (!_backfilled && store.onlineSearch) WidgetsBinding.instance.addPostFrameCallback((_) => _backfill());

    return Scaffold(
      floatingActionButton: widget.showFab
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Añadir'),
            )
          : null,
      body: Column(children: [
        // Tipo + ordenar / filtrar
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
          child: Row(children: [
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 0, children: [
                ChoiceChip(
                  label: const Text('Todo'),
                  visualDensity: VisualDensity.compact,
                  selected: _kind == null,
                  onSelected: (_) => setState(() => _kind = null),
                ),
                for (final k in MediaKind.values)
                  ChoiceChip(
                    avatar: Icon(kindIconsMedia[k], size: 15),
                    label: Text(kindPlurals[k]!),
                    visualDensity: VisualDensity.compact,
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = _kind == k ? null : k),
                  ),
              ]),
            ),
            IconButton(
              tooltip: 'Buscar en mi lista',
              icon: Icon(_searching ? Icons.search_off : Icons.search),
              onPressed: () => setState(() {
                _searching = !_searching;
                if (!_searching) {
                  _q = '';
                  _qCtrl.clear();
                }
              }),
            ),
            PopupMenuButton<String>(
              tooltip: 'Ordenar y filtrar',
              icon: Badge(
                isLabelVisible:
                    _from != null || _sort != 0 || _genre != 0 || _with != null || _list != null || _onlyStarred,
                smallSize: 8,
                child: const Icon(Icons.tune),
              ),
              onSelected: (v) => setState(() {
                if (v == 'import') {
                  WidgetsBinding.instance.addPostFrameCallback((_) => showImportSheet(context, store));
                  return;
                }
                if (v == 'star') {
                  _onlyStarred = !_onlyStarred;
                  return;
                }
                if (v == 'l') _list = null;
                if (v.startsWith('l:')) _list = v.substring(2);
                if (v.startsWith('s') && v != 'star') _sort = int.parse(v.substring(1));
                if (v == 'all') _from = null;
                if (v.startsWith('r:')) _from = v.substring(2);
                if (v == 'g') _genre = 0;
                if (v == 'w') _with = null;
                if (v == 'w:') _with = '';
                if (v.startsWith('w:') && v.length > 2) _with = v.substring(2);
                if (v.startsWith('g:')) _genre = 1 << int.parse(v.substring(2));
              }),
              itemBuilder: (_) => [
                const PopupMenuItem(
                    value: 'import',
                    child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.playlist_add),
                        title: Text('Importar una lista…'))),
                const PopupMenuDivider(),
                const PopupMenuItem(enabled: false, child: Text('Ordenar por')),
                CheckedPopupMenuItem(value: 's0', checked: _sort == 0, child: const Text('Más recientes')),
                CheckedPopupMenuItem(value: 's1', checked: _sort == 1, child: const Text('Mejor nota')),
                CheckedPopupMenuItem(value: 's2', checked: _sort == 2, child: const Text('Título (A-Z)')),
                if (store.media.any((m) => m.starred)) ...[
                  CheckedPopupMenuItem(value: 's3', checked: _sort == 3, child: const Text('Marcadas primero')),
                  const PopupMenuDivider(),
                  CheckedPopupMenuItem(value: 'star', checked: _onlyStarred, child: const Text('Solo las marcadas ★')),
                ],
                if (importedLists.isNotEmpty) ...[
                  const PopupMenuDivider(),
                  const PopupMenuItem(enabled: false, child: Text('Lista')),
                  CheckedPopupMenuItem(value: 'l', checked: _list == null, child: const Text('Todas')),
                  for (final n in importedLists) CheckedPopupMenuItem(value: 'l:$n', checked: _list == n, child: Text(n)),
                ],
                if (names.isNotEmpty) ...[
                  const PopupMenuDivider(),
                  const PopupMenuItem(enabled: false, child: Text('Recomendado por')),
                  CheckedPopupMenuItem(value: 'all', checked: _from == null, child: const Text('Todos')),
                  for (final n in names.take(12))
                    CheckedPopupMenuItem(value: 'r:$n', checked: _from == n, child: Text(n)),
                ],
                if (companions.isNotEmpty || store.media.any((m) => m.company == 1)) ...[
                  const PopupMenuDivider(),
                  const PopupMenuItem(enabled: false, child: Text('Visto con')),
                  CheckedPopupMenuItem(value: 'w', checked: _with == null, child: const Text('Cualquiera')),
                  CheckedPopupMenuItem(value: 'w:', checked: _with == '', child: const Text('A solas')),
                  for (final n in companions.take(12))
                    CheckedPopupMenuItem(value: 'w:$n', checked: _with == n, child: Text(n)),
                ],
                if (genresUsed != 0) ...[
                  const PopupMenuDivider(),
                  const PopupMenuItem(enabled: false, child: Text('Género')),
                  CheckedPopupMenuItem(value: 'g', checked: _genre == 0, child: const Text('Todos')),
                  for (var b = 0; b < genreNames.length; b++)
                    if (genresUsed & (1 << b) != 0)
                      CheckedPopupMenuItem(value: 'g:$b', checked: _genre == 1 << b, child: Text(genreNames[b])),
                ],
              ],
            ),
          ]),
        ),
        if (_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: TextField(
              controller: _qCtrl,
              autofocus: true,
              onChanged: (v) => setState(() => _q = v.trim()),
              decoration: InputDecoration(
                hintText: 'Buscar en mi lista (título, director, año, categoría…)',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                suffixIcon: _q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() {
                              _q = '';
                              _qCtrl.clear();
                            })),
              ),
            ),
          ),
        if (_list != null || _onlyStarred)
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 2),
            child: Wrap(spacing: 6, children: [
              if (_list != null)
                InputChip(
                  label: Text(_list!),
                  avatar: const Icon(Icons.list_alt, size: 16),
                  visualDensity: VisualDensity.compact,
                  onDeleted: () => setState(() => _list = null),
                ),
              if (_onlyStarred)
                InputChip(
                  label: const Text('Marcadas'),
                  avatar: const Icon(Icons.star, size: 16),
                  visualDensity: VisualDensity.compact,
                  onDeleted: () => setState(() => _onlyStarred = false),
                ),
            ]),
          ),
        if (_with != null)
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                label: Text(_with!.isEmpty ? 'Vistas a solas' : 'Vistas con $_with'),
                avatar: Icon(_with!.isEmpty ? Icons.person : Icons.group, size: 16),
                visualDensity: VisualDensity.compact,
                onDeleted: () => setState(() => _with = null),
              ),
            ),
          ),
        if (_genre != 0)
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                label: Text(genreList(_genre).first),
                avatar: const Icon(Icons.local_offer_outlined, size: 16),
                visualDensity: VisualDensity.compact,
                onDeleted: () => setState(() => _genre = 0),
              ),
            ),
          ),
        // Pendientes | En curso | Terminados | Ranking | Recomendadas
        Row(children: [
          for (var i = 0; i < tabNames.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => _inner.animateToPage(i,
                    duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                        bottom: BorderSide(
                            color: _page == i ? cs.primary : cs.outlineVariant,
                            width: _page == i ? 3 : 1)),
                  ),
                  child: Column(children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tabNames[i],
                          maxLines: 1,
                          style: TextStyle(
                              fontWeight: _page == i ? FontWeight.bold : FontWeight.normal,
                              color: _page == i ? cs.primary : cs.onSurfaceVariant)),
                    ),
                    i == 3
                        ? Icon(Icons.emoji_events_outlined, size: 15, color: _page == 3 ? cs.primary : cs.outline)
                        : i == 4
                            ? Icon(Icons.recommend_outlined, size: 15, color: _page == 4 ? cs.primary : cs.outline)
                            : Text('${lists[i].length}', style: TextStyle(fontSize: 12, color: cs.outline)),
                  ]),
                ),
              ),
            ),
        ]),
        Expanded(
          child: PagerHandoff(
            outer: widget.outer,
            child: PageView(
              controller: _inner,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (var i = 0; i < 3; i++)
                  _StatusList(
                    store: store,
                    status: MediaStatus.values[i],
                    items: lists[i],
                    totalAll: total,
                    kind: _kind,
                    onAdd: _add,
                    onOpen: _open,
                    onActions: _actions,
                  ),
                _RankingList(
                  store: store,
                  items: ranked,
                  unrated: lists[2].length - ranked.length,
                  onOpen: _open,
                  onActions: _actions,
                ),
                RecommendedList(store: store, kind: _kind),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _StatusList extends StatelessWidget {
  final Store store;
  final MediaStatus status;
  final List<MediaItem> items;
  final int totalAll;
  final MediaKind? kind;
  final VoidCallback onAdd;
  final ValueChanged<MediaItem> onOpen, onActions;
  const _StatusList({
    required this.store,
    required this.status,
    required this.items,
    required this.totalAll,
    required this.kind,
    required this.onAdd,
    required this.onOpen,
    required this.onActions,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (items.isEmpty) {
      final (icon, text) = switch (status) {
        MediaStatus.pendiente => (
            Icons.bookmark_add_outlined,
            totalAll == 0
                ? 'Apunta aquí lo que quieres ver o leer, o lo que te han recomendado.\n\nBúscalo en el catálogo con su nombre en inglés o castellano.'
                : 'No hay nada pendiente con este filtro.'
          ),
        MediaStatus.enCurso => (Icons.play_circle_outline, 'Lo que estés viendo o leyendo ahora aparecerá aquí.'),
        MediaStatus.terminado => (
            Icons.rate_review_outlined,
            'Cuando termines algo, valóralo con estrellas y escribe qué te pareció.'
          ),
      };
      return ListView(
        padding: const EdgeInsets.fromLTRB(32, 48, 32, 96),
        children: [
          Icon(icon, size: 56, color: cs.outline.withValues(alpha: .5)),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: cs.outline)),
          if (status == MediaStatus.pendiente) ...[
            const SizedBox(height: 16),
            Center(
              child: FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.search),
                label: const Text('Buscar y añadir'),
              ),
            ),
          ],
        ],
      );
    }
    // resumen de lectura del año (en Terminados)
    final year = DateTime.now().year;
    final booksYear = status == MediaStatus.terminado
        ? items.where((m) => m.kind == MediaKind.libro && (m.finished ?? m.added).year == year).toList()
        : const <MediaItem>[];
    final pagesYear = booksYear.fold(0, (a, m) => a + m.pages);
    final header = booksYear.isEmpty ? 0 : 1;
    return ListView.builder(
      padding: const EdgeInsets.only(top: 6, bottom: 96),
      itemCount: items.length + header,
      itemBuilder: (c, j) {
        if (header == 1 && j == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: Row(children: [
              Icon(Icons.auto_stories_outlined, size: 18, color: cs.tertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'En $year has leído ${booksYear.length} ${booksYear.length == 1 ? 'libro' : 'libros'}'
                  '${pagesYear > 0 ? ' · ${NumberFormat.decimalPattern('es').format(pagesYear)} páginas' : ''}',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ),
            ]),
          );
        }
        final i = j - header;
        final m = items[i];
        return MediaCard(
          key: ValueKey(m.id),
          store: store,
          item: m,
          onTap: () => onOpen(m),
          onLongPress: () => onActions(m),
          onComplete: status == MediaStatus.terminado
              ? null
              : () => completeMedia(context, store, m),
        );
      },
    );
  }
}

// ───────────────────────── Ranking ─────────────────────────

class _RankingList extends StatelessWidget {
  final Store store;
  final List<MediaItem> items; // ya ordenados de mejor a peor nota
  final int unrated;
  final ValueChanged<MediaItem> onOpen, onActions;
  const _RankingList(
      {required this.store, required this.items, required this.unrated, required this.onOpen, required this.onActions});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (items.isEmpty) {
      return ListView(padding: const EdgeInsets.fromLTRB(32, 48, 32, 96), children: [
        Icon(Icons.emoji_events_outlined, size: 56, color: cs.outline.withValues(alpha: .5)),
        const SizedBox(height: 12),
        Text(
            unrated > 0
                ? 'Tienes $unrated ${unrated == 1 ? 'título terminado' : 'títulos terminados'} sin nota. Valóralos con estrellas y aparecerán aquí, de mejor a peor.'
                : 'Aquí verás tu ranking: lo que has visto y leído, ordenado por la nota que le des.',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.outline)),
      ]);
    }
    final avg = items.fold<int>(0, (a, m) => a + m.rating) / items.length / 2;
    // empates: misma nota, misma posición (1, 2, 2, 4…)
    final pos = <int>[];
    for (var i = 0; i < items.length; i++) {
      pos.add(i > 0 && items[i].rating == items[i - 1].rating ? pos[i - 1] : i + 1);
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 6, bottom: 96),
      itemCount: items.length + 1,
      itemBuilder: (c, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Text(
              '${items.length} valorados · nota media ${avg.toStringAsFixed(1).replaceAll('.', ',')} ★'
              '${unrated > 0 ? ' · $unrated sin nota' : ''}',
              style: TextStyle(fontSize: 12, color: cs.outline),
            ),
          );
        }
        final m = items[i - 1];
        final p = pos[i - 1];
        final meta = [kindNames[m.kind]!, if (m.year != null) '${m.year}', if (m.genres != 0) genreLabel(m.genres, max: 2)]
            .join(' · ');
        return Card(
          key: ValueKey('rank${m.id}'),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          color: p <= 3 ? cs.surfaceContainerHighest : cs.surfaceContainerHigh,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onOpen(m),
            onLongPress: () => onActions(m),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                RankBadge(position: p),
                const SizedBox(width: 10),
                MediaCover(store: store, item: m, kind: m.kind, width: 40, height: 58),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                    const SizedBox(height: 2),
                    Row(children: [
                      StarRating(value: m.rating, size: 15),
                      const SizedBox(width: 6),
                      Text(fmtStars(m.rating), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

// ───────────────────────── Detalle y edición ─────────────────────────

class MediaDetailScreen extends StatefulWidget {
  final Store store;
  final MediaItem item;
  const MediaDetailScreen({super.key, required this.store, required this.item});
  @override
  State<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

class _MediaDetailScreenState extends State<MediaDetailScreen> {
  late final _review = TextEditingController(text: widget.item.review);
  late final _rec = TextEditingController(text: widget.item.recommendedBy);
  late final _progress = TextEditingController(text: widget.item.progress);
  Timer? _timer;
  bool _dirty = false;
  bool _loadingInfo = false;

  Store get store => widget.store;
  MediaItem get item => widget.item;

  @override
  void initState() {
    super.initState();
    _enrich();
  }

  Future<void> _enrich() async {
    if (item.cover != null && item.synopsis.isNotEmpty && item.genres != 0) return;
    final online = store.onlineSearch;
    if (online) setState(() => _loadingInfo = true);
    await Catalog.instance.load();
    await enrichMedia(store, item);
    if (mounted) setState(() => _loadingInfo = false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_dirty) _flush();
    _review.dispose();
    _rec.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _scheduleSave() {
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), _flush);
  }

  void _flush() {
    _dirty = false;
    item
      ..review = _review.text.trim()
      ..recommendedBy = _rec.text.trim()
      ..progress = _progress.text.trim();
    store.saveMedia(item);
  }

  Future<void> _setStatus(MediaStatus s) async {
    if (s == item.status) return;
    if (s == MediaStatus.terminado) {
      _flush();
      await completeMedia(context, store, item);
      if (!mounted) return;
      _review.text = item.review;
      setState(() {});
      return;
    }
    setState(() {
      item.status = s;
      if (s != MediaStatus.terminado) item.finished = item.finished; // se conserva por si vuelves
    });
    store.saveMedia(item);
  }

  Future<void> _editInfo() async {
    final title = TextEditingController(text: item.title);
    final creator = TextEditingController(text: item.creator);
    final year = TextEditingController(text: item.year?.toString() ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Datos del título'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Título')),
          const SizedBox(height: 10),
          TextField(controller: creator, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: item.kind == MediaKind.libro ? 'Autor' : 'Director')),
          const SizedBox(height: 10),
          TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Año')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok == true && title.text.trim().isNotEmpty) {
      setState(() {
        item
          ..title = title.text.trim()
          ..creator = creator.text.trim()
          ..year = int.tryParse(year.text.trim());
      });
      store.saveMedia(item);
    }
    title.dispose();
    creator.dispose();
    year.dispose();
  }

  bool _expanded = false;

  Widget _synopsisBlock(ColorScheme cs) {
    if (item.synopsis.isNotEmpty) {
      final src = item.synopsisSource;
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Sinopsis', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: Text(item.synopsis,
                  maxLines: _expanded ? null : 5, overflow: _expanded ? null : TextOverflow.ellipsis),
            ),
            Text(
              [if (!_expanded) 'Toca para leer más', if (src.isNotEmpty) 'Fuente: $src'].join(' · '),
              style: TextStyle(fontSize: 11, color: cs.outline),
            ),
          ]),
        ),
      );
    }
    if (_loadingInfo) {
      return const Padding(
        padding: EdgeInsets.only(top: 16),
        child: Row(children: [
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 10),
          Text('Buscando carátula y sinopsis…'),
        ]),
      );
    }
    if (!store.onlineSearch) {
      return Card(
        margin: const EdgeInsets.only(top: 16),
        color: cs.secondaryContainer.withValues(alpha: .6),
        child: ListTile(
          leading: const Icon(Icons.image_search),
          title: const Text('Carátula y sinopsis'),
          subtitle: const Text('Actívalo para descargarlas de internet. Tu lista sigue solo en el móvil.'),
          trailing: FilledButton.tonal(
            onPressed: () async {
              if (await askEnableOnline(context, store) && mounted) _enrich();
            },
            child: const Text('Activar'),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fmt = DateFormat("d 'de' MMMM y", 'es');
    final isBook = item.kind == MediaKind.libro;
    final names = store.recommenders;
    final meta = [if (item.year != null) '${item.year}', if (item.creator.isNotEmpty) item.creator].join(' · ');
    return Scaffold(
      appBar: AppBar(
        title: Text(kindNames[item.kind]!),
        actions: [
          IconButton(tooltip: 'Editar datos', icon: const Icon(Icons.edit_outlined), onPressed: _editInfo),
          IconButton(
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('¿Quitar de tu lista?'),
                  content: Text('Se eliminará «${item.title}» con su valoración y comentarios.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Eliminar')),
                  ],
                ),
              );
              if (ok != true) return;
              _dirty = false;
              nav.pop();
              deleteMediaWithUndo(messenger, store, item);
            },
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 48), children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          MediaCover(store: store, item: item, kind: item.kind, width: 110, height: 160),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, style: Theme.of(context).textTheme.titleLarge),
              if (item.altTitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(item.altTitle, style: TextStyle(color: cs.outline, fontStyle: FontStyle.italic)),
                ),
              if (meta.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(meta, style: TextStyle(color: cs.onSurfaceVariant)),
                ),
              if (item.genres != 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(spacing: 4, runSpacing: 4, children: [
                    for (final g in genreList(item.genres).take(4))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                            color: cs.secondaryContainer, borderRadius: BorderRadius.circular(10)),
                        child: Text(g, style: TextStyle(fontSize: 11, color: cs.onSecondaryContainer)),
                      ),
                  ]),
                ),
              if (item.rating > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: StarRating(value: item.rating, size: 22),
                ),
            ]),
          ),
        ]),
        _synopsisBlock(cs),
        const SizedBox(height: 20),
        SegmentedButton<MediaStatus>(
          showSelectedIcon: false,
          segments: [
            for (final s in MediaStatus.values)
              ButtonSegment(
                value: s,
                icon: Icon(statusIcons[s], size: 18),
                label: Text(statusLabel(item.kind, s)),
              ),
          ],
          selected: {item.status},
          onSelectionChanged: (v) => _setStatus(v.first),
        ),
        const SizedBox(height: 16),
        if (item.status == MediaStatus.terminado)
          Card(
            color: cs.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                StarRating(
                  value: item.rating,
                  size: 40,
                  onChanged: (v) {
                    setState(() => item.rating = v);
                    store.saveMedia(item);
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  item.rating == 0 ? 'Toca las estrellas para valorarlo' : '${fmtStars(item.rating)} de 5',
                  style: TextStyle(color: item.rating == 0 ? cs.outline : cs.onSurface),
                ),
                if (item.rating > 0)
                  TextButton(
                    onPressed: () {
                      setState(() => item.rating = 0);
                      store.saveMedia(item);
                    },
                    child: const Text('Quitar valoración'),
                  ),
                if (item.finished != null)
                  TextButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: item.finished!,
                        firstDate: DateTime(1990),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (d != null) {
                        setState(() => item.finished = d);
                        store.saveMedia(item);
                      }
                    },
                    icon: const Icon(Icons.event, size: 18),
                    label: Text('${isBook ? 'Leído' : 'Visto'} el ${fmt.format(item.finished!)}'),
                  ),
              ]),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
                'Cuando lo ${isBook ? 'leas' : 'veas'} podrás valorarlo con estrellas.',
                style: TextStyle(fontSize: 12, color: cs.outline)),
          ),
        if (item.canHaveCompany && item.status != MediaStatus.pendiente) ...[
          const SizedBox(height: 14),
          CompanyPicker(
            key: ValueKey('company${item.id}'),
            company: item.company,
            watchedWith: item.watchedWith,
            suggestions: companionSuggestions(store),
            isSeries: item.kind == MediaKind.serie,
            onChanged: (c, w) {
              item
                ..company = c
                ..watchedWith = w;
              _scheduleSave();
            },
          ),
        ],
        if (isBook && item.status != MediaStatus.pendiente) ...[
          const SizedBox(height: 14),
          _PageProgress(item: item, onChanged: () {
            setState(() {});
            store.saveMedia(item);
          }),
        ],
        if (item.status == MediaStatus.enCurso) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _progress,
            onChanged: (_) => _scheduleSave(),
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Por dónde vas',
              hintText: isBook ? 'Página 120, capítulo 8…' : (item.kind == MediaKind.serie ? 'Temporada 2, episodio 5…' : 'Minuto 45…'),
              prefixIcon: const Icon(Icons.timelapse),
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _review,
          onChanged: (_) => _scheduleSave(),
          minLines: 3,
          maxLines: 10,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Mi opinión y comentarios',
            alignLabelWithHint: true,
            prefixIcon: Padding(padding: EdgeInsets.only(bottom: 48), child: Icon(Icons.edit_note)),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _rec,
          onChanged: (_) => _scheduleSave(),
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Recomendado por', prefixIcon: Icon(Icons.person_outline)),
        ),
        if (names.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, children: [
              for (final n in names.take(6))
                ActionChip(
                  label: Text(n, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() => _rec.text = n);
                    _scheduleSave();
                  },
                ),
            ]),
          ),
        const SizedBox(height: 18),
        Text('Apuntado el ${fmt.format(item.added)}', style: TextStyle(fontSize: 12, color: cs.outline)),
      ]),
    );
  }
}

/// Páginas de un libro: total y por cuál vas, con barra y botones rápidos.
class _PageProgress extends StatefulWidget {
  final MediaItem item;
  final VoidCallback onChanged;
  const _PageProgress({required this.item, required this.onChanged});
  @override
  State<_PageProgress> createState() => _PageProgressState();
}

class _PageProgressState extends State<_PageProgress> {
  MediaItem get m => widget.item;
  late final _total = TextEditingController(text: m.pages > 0 ? '${m.pages}' : '');
  late final _page = TextEditingController(text: m.page > 0 ? '${m.page}' : '');

  @override
  void dispose() {
    _total.dispose();
    _page.dispose();
    super.dispose();
  }

  void _set({int? page, int? total}) {
    if (total != null) m.pages = total;
    if (page != null) {
      m.page = m.pages > 0 ? page.clamp(0, m.pages) : page;
      _page.text = m.page > 0 ? '${m.page}' : '';
    }
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final f = m.readFraction;
    final reading = m.status == MediaStatus.enCurso;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        if (reading) ...[
          Expanded(
            child: TextField(
              controller: _page,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (v) => _set(page: int.tryParse(v) ?? 0),
              decoration: const InputDecoration(labelText: 'Voy por la página', prefixIcon: Icon(Icons.bookmark_outline)),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: TextField(
            controller: _total,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (v) => _set(total: int.tryParse(v) ?? 0),
            decoration: const InputDecoration(labelText: 'Páginas del libro', prefixIcon: Icon(Icons.menu_book_outlined)),
          ),
        ),
      ]),
      if (reading) ...[
        const SizedBox(height: 8),
        if (f != null)
          Row(children: [
            Expanded(child: LinearProgressIndicator(value: f, minHeight: 8, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 10),
            Text('${(f * 100).round()} %', style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary)),
          ]),
        Wrap(spacing: 6, children: [
          for (final n in const [10, 25, 50])
            ActionChip(
              label: Text('+$n págs.'),
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _set(page: m.page + n)),
            ),
        ]),
        if (f != null && m.page < m.pages)
          Text('Te quedan ${m.pages - m.page} páginas.', style: TextStyle(fontSize: 12, color: cs.outline)),
      ],
    ]);
  }
}

String fmtStars(int rating) {
  final v = rating / 2;
  return v == v.roundToDouble() ? v.toInt().toString() : v.toString().replaceAll('.', ',');
}
