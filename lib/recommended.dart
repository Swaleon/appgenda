import 'package:flutter/material.dart';

import 'catalog.dart';
import 'media.dart';
import 'media_import.dart';
import 'ocio_add.dart';
import 'ocio_screen.dart' show MediaDetailScreen;
import 'ocio_widgets.dart';
import 'store.dart';

/// Pestaña «Recomendadas» de Ocio: la lista de películas de tu Excel, aparte de tu lista.
/// No se copia a tus pendientes: añades solo las que quieras.
class RecommendedList extends StatefulWidget {
  final Store store;
  final MediaKind? kind; // filtro de tipo de Ocio (la lista es de películas)
  const RecommendedList({super.key, required this.store, this.kind});
  @override
  State<RecommendedList> createState() => _RecommendedListState();
}

class _RecommendedListState extends State<RecommendedList> with AutomaticKeepAliveClientMixin {
  static List<ImportRow>? _cache;
  List<ImportRow>? _rows = _cache;
  String _q = '';
  String? _tag;
  bool _onlyStarred = false;
  bool _hideMine = false;
  final _ctrl = TextEditingController();

  Store get store => widget.store;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (_rows == null) {
      loadBundledList().then((r) {
        _cache = r;
        if (mounted) setState(() => _rows = r);
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  MediaItem? _mine(ImportRow r) {
    if (r.qid > 0) {
      for (final m in store.media) {
        if (m.qid == r.qid) return m;
      }
    }
    return store.findMedia(MediaKind.pelicula, r.title, r.year);
  }

  Future<void> _open(ImportRow r) async {
    final mine = _mine(r);
    if (mine != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => MediaDetailScreen(store: store, item: mine)));
      return;
    }
    final e = r.qid > 0 ? Catalog.instance.byQid(r.qid) : null;
    final draft = e != null
        ? MediaDraft.fromCatalog(e)
        : MediaDraft(kind: MediaKind.pelicula, title: r.title, year: r.year, genres: r.genres, source: 'lista');
    final item = await showAddSheet(context, store, draft);
    if (item == null || !mounted) return;
    _added(item);
  }

  Future<void> _quickAdd(ImportRow r) async {
    await importRows(store, [r], '');
    if (!mounted) return;
    final item = _mine(r);
    if (item != null) _added(item);
  }

  void _added(MediaItem item) {
    setState(() {});
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
          content: Text('«${item.title}» añadida a ${statusLabel(item.kind, item.status).toLowerCase()}')));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final rows = _rows;
    if (widget.kind != null && widget.kind != MediaKind.pelicula) {
      return _empty(cs, Icons.local_movies_outlined, 'Las recomendadas son películas',
          'Elige «Todo» o «Películas» arriba para verlas.');
    }
    if (rows == null) return const Center(child: CircularProgressIndicator());
    final tags = <String>[];
    for (final r in rows) {
      if (r.tag.isNotEmpty && !tags.contains(r.tag)) tags.add(r.tag);
    }
    final nq = normalizeText(_q);
    final shown = [
      for (final r in rows)
        if ((_tag == null || r.tag == _tag) &&
            (!_onlyStarred || r.starred) &&
            (nq.isEmpty || normalizeText('${r.title} ${r.year ?? ''} ${r.tag}').contains(nq)) &&
            (!_hideMine || _mine(r) == null))
          r,
    ]..sort((a, b) => (b.starred ? 1 : 0) - (a.starred ? 1 : 0));
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${rows.length} películas recomendadas (tu lista de Excel). Toca una para verla o añadirla.',
                  style: TextStyle(fontSize: 12, color: cs.outline)),
              const SizedBox(height: 6),
              TextField(
                controller: _ctrl,
                onChanged: (v) => setState(() => _q = v.trim()),
                decoration: InputDecoration(
                  hintText: 'Buscar en las recomendadas',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  suffixIcon: _q.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar',
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(() {
                                _q = '';
                                _ctrl.clear();
                              })),
                ),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                FilterChip(
                  label: const Text('★ Marcadas'),
                  visualDensity: VisualDensity.compact,
                  selected: _onlyStarred,
                  onSelected: (v) => setState(() => _onlyStarred = v),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Ocultar las que ya tengo'),
                  visualDensity: VisualDensity.compact,
                  selected: _hideMine,
                  onSelected: (v) => setState(() => _hideMine = v),
                ),
                for (final t in tags) ...[
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(t),
                    visualDensity: VisualDensity.compact,
                    selected: _tag == t,
                    onSelected: (_) => setState(() => _tag = _tag == t ? null : t),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (shown.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _empty(cs, Icons.search_off, 'Ninguna coincide', 'Prueba con otra búsqueda o quita los filtros.'),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 96),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (context, i) => _tile(context, shown[i]),
            ),
          ),
      ]),
    );
  }

  Widget _tile(BuildContext context, ImportRow r) {
    final cs = Theme.of(context).colorScheme;
    final mine = _mine(r);
    final sub = [if (r.year != null) '${r.year}', if (r.tag.isNotEmpty) r.tag].join(' · ');
    return ListTile(
      onTap: () => _open(r),
      leading: RemoteCover(store: store, kind: MediaKind.pelicula, title: r.title, qid: r.qid, width: 40, height: 58),
      title: Row(children: [
        if (r.starred) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.star, size: 16, color: cs.tertiary)),
        Flexible(child: Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis)),
      ]),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: mine != null
          ? Chip(
              label: Text(statusLabel(mine.kind, mine.status), style: const TextStyle(fontSize: 11)),
              visualDensity: VisualDensity.compact,
              avatar: Icon(Icons.check, size: 14, color: cs.primary),
            )
          : IconButton(
              tooltip: 'Añadir a pendientes',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: () => _quickAdd(r),
            ),
    );
  }

  Widget _empty(ColorScheme cs, IconData icon, String title, String sub) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: cs.outline),
            const SizedBox(height: 8),
            Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(sub, style: TextStyle(color: cs.outline), textAlign: TextAlign.center),
          ]),
        ),
      );
}
