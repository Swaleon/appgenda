import 'dart:async';

import 'package:flutter/material.dart';

import 'catalog.dart';
import 'genres.dart';
import 'media.dart';
import 'media_info.dart';
import 'ocio_screen.dart';
import 'ocio_settings.dart';
import 'ocio_widgets.dart';
import 'online_search.dart';
import 'store.dart';

/// Descarga de carátulas (sustituible en las pruebas).
Download mediaDownloader = httpDownload;

/// Datos de un título antes de apuntarlo.
class MediaDraft {
  MediaKind kind;
  String title;
  String alt;
  int? year;
  String creator;
  String synopsis;
  String? coverUrl;
  String source;
  int qid;
  int genres;
  String note; // descripción breve (no es sinopsis)
  List<String> others; // otros títulos en castellano
  int pages;
  MediaDraft({
    this.pages = 0,
    this.others = const [],
    this.qid = 0,
    this.genres = 0,
    this.note = '',
    required this.kind,
    this.title = '',
    this.alt = '',
    this.year,
    this.creator = '',
    this.synopsis = '',
    this.coverUrl,
    this.source = 'manual',
  });

  factory MediaDraft.fromCatalog(CatalogEntry e) => MediaDraft(
        kind: e.kind,
        title: e.title,
        alt: e.alt,
        year: e.year,
        creator: e.creator,
        qid: e.qid,
        genres: e.genres,
        others: e.others,
        pages: e.pages,
        source: 'catalog',
      );

  factory MediaDraft.fromOnline(OnlineResult r) => MediaDraft(
        kind: r.kind,
        title: r.title,
        alt: r.alt,
        year: r.year,
        creator: r.creator,
        // en Wikidata solo hay una descripción breve: la sinopsis se trae aparte
        synopsis: r.source == 'wikidata' ? '' : r.synopsis,
        note: r.source == 'wikidata' ? r.synopsis : '',
        coverUrl: r.coverUrl,
        qid: r.qid,
        genres: r.genres,
        source: 'online',
      );
}

/// Hoja para apuntar un título: estado, valoración y quién te lo recomendó.
Future<MediaItem?> showAddSheet(BuildContext context, Store store, MediaDraft draft,
    {bool editable = false}) {
  return showModalBottomSheet<MediaItem>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddSheet(store: store, draft: draft, editable: editable),
  );
}

class _AddSheet extends StatefulWidget {
  final Store store;
  final MediaDraft draft;
  final bool editable;
  const _AddSheet({required this.store, required this.draft, required this.editable});
  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  late MediaKind _kind = widget.draft.kind;
  MediaStatus _status = MediaStatus.pendiente;
  int _rating = 0;
  int _company = 0;
  String _with = '';
  late final _title = TextEditingController(text: widget.draft.title);
  late final _year = TextEditingController(text: widget.draft.year?.toString() ?? '');
  late final _creator = TextEditingController(text: widget.draft.creator);
  final _review = TextEditingController();
  final _rec = TextEditingController();
  MediaInfo? _info;
  bool _loadingInfo = false;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    final d = widget.draft;
    if (widget.editable || d.qid <= 0 || d.synopsis.isNotEmpty || !widget.store.onlineSearch) return;
    setState(() => _loadingInfo = true);
    final svc = MediaInfoService.instance..tmdbKey = widget.store.tmdbKey;
    final info = await svc.info(d.qid, d.kind);
    if (!mounted) return;
    setState(() {
      _info = info;
      _loadingInfo = false;
    });
  }

  @override
  void dispose() {
    for (final c in [_title, _year, _creator, _review, _rec]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Escribe el título')));
      return;
    }
    final store = widget.store;
    final d = widget.draft;
    final item = MediaItem(
      id: store.newMediaId(),
      kind: _kind,
      title: title,
      altTitle: d.alt.isNotEmpty ? d.alt : (d.others.isNotEmpty ? d.others.first : ''),
      year: int.tryParse(_year.text.trim()) ?? (widget.editable ? null : d.year),
      creator: _creator.text.trim(),
      status: _status,
      rating: _status == MediaStatus.terminado ? _rating : 0,
      review: _status == MediaStatus.terminado ? _review.text.trim() : '',
      recommendedBy: _rec.text.trim(),
      company: _kind != MediaKind.libro && _status != MediaStatus.pendiente ? _company : 0,
      watchedWith: _kind != MediaKind.libro && _status != MediaStatus.pendiente && _company == 2 ? _with : '',
      synopsis: d.synopsis.isNotEmpty ? d.synopsis : (_info?.synopsis ?? ''),
      synopsisSource: d.synopsis.isNotEmpty ? (d.source == 'online' ? 'internet' : '') : (_info?.source ?? ''),
      source: d.source,
      qid: d.qid,
      pages: d.pages,
      genres: d.genres != 0 ? d.genres : (_info?.genres ?? 0),
      finished: _status == MediaStatus.terminado ? DateTime.now() : null,
    );
    await store.saveMedia(item);
    final url = d.coverUrl;
    // la carátula y la sinopsis se completan en segundo plano; si falla, queda la portada provisional
    unawaited(() async {
      if (url != null && url.isNotEmpty) {
        final bytes = await mediaDownloader(url);
        if (bytes != null && bytes.isNotEmpty) {
          final name = await store.saveCover(item.id, bytes);
          if (name != null) {
            item.cover = name;
            await store.saveMedia(item);
          }
        }
      }
      await enrichMedia(store, item);
    }());
    if (mounted) Navigator.pop(context, item);
  }

  Widget _synopsis(ColorScheme cs) {
    final d = widget.draft;
    final text = d.synopsis.isNotEmpty ? d.synopsis : (_info?.synopsis ?? '');
    if (text.isNotEmpty) {
      final src = d.synopsis.isNotEmpty ? '' : (_info?.source ?? '');
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: InkWell(
          onTap: () => setState(() => _showAll = !_showAll),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Sinopsis', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(text, maxLines: _showAll ? null : 4, overflow: _showAll ? null : TextOverflow.ellipsis),
            Text(_showAll ? (src.isEmpty ? '' : 'Fuente: $src') : 'Toca para leer más',
                style: TextStyle(fontSize: 11, color: cs.outline)),
          ]),
        ),
      );
    }
    if (_loadingInfo) {
      return const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator());
    }
    if (d.note.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(d.note, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      );
    }
    if (!widget.store.onlineSearch && d.qid > 0) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () async {
            if (await askEnableOnline(context, widget.store) && mounted) {
              setState(() {});
              _loadInfo();
            }
          },
          icon: const Icon(Icons.image_search, size: 18),
          label: const Text('Ver carátula y sinopsis (usa internet)'),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    final d = widget.draft;
    final meta = [if (d.year != null) '${d.year}', if (d.creator.isNotEmpty) d.creator].join(' · ');
    final sugg = store.recommenders.take(6).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.editable) ...[
            Text('Añadir manualmente', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final k in MediaKind.values)
                ChoiceChip(
                  avatar: Icon(kindIconsMedia[k], size: 16),
                  label: Text(kindNames[k]!),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _creator,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                      labelText: _kind == MediaKind.libro ? 'Autor (opcional)' : 'Director (opcional)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _year,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Año'),
                ),
              ),
            ]),
          ] else ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RemoteCover(
                  store: store, kind: d.kind, title: d.title, qid: d.qid, url: d.coverUrl, width: 84, height: 122),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.title, style: Theme.of(context).textTheme.titleMedium, maxLines: 3, overflow: TextOverflow.ellipsis),
                  if (d.alt.isNotEmpty)
                    Text(d.alt, style: TextStyle(fontSize: 12, color: cs.outline), maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (meta.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(meta, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    ),
                  if ((d.genres | (_info?.genres ?? 0)) != 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(spacing: 4, runSpacing: 4, children: [
                        for (final g in genreList(d.genres != 0 ? d.genres : _info!.genres).take(4))
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                                color: cs.secondaryContainer, borderRadius: BorderRadius.circular(10)),
                            child: Text(g, style: TextStyle(fontSize: 11, color: cs.onSecondaryContainer)),
                          ),
                      ]),
                    ),
                ]),
              ),
            ]),
            _synopsis(cs),
          ],
          const SizedBox(height: 16),
          Text('¿Cómo lo quieres apuntar?', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final s in MediaStatus.values)
              ChoiceChip(
                avatar: Icon(statusIcons[s], size: 16),
                label: Text(s == MediaStatus.terminado
                    ? (_kind == MediaKind.libro ? 'Ya lo he leído' : 'Ya lo he visto')
                    : statusLabel(_kind, s)),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
              ),
          ]),
          if (_status == MediaStatus.terminado) ...[
            const SizedBox(height: 14),
            Center(child: StarRating(value: _rating, size: 40, onChanged: (v) => setState(() => _rating = v))),
            const SizedBox(height: 10),
            TextField(
              controller: _review,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'Tu opinión (opcional)', prefixIcon: Icon(Icons.edit_note)),
            ),
          ],
          if (_kind != MediaKind.libro && _status != MediaStatus.pendiente) ...[
            const SizedBox(height: 14),
            CompanyPicker(
              company: _company,
              watchedWith: _with,
              suggestions: companionSuggestions(store),
              isSeries: _kind == MediaKind.serie,
              onChanged: (c, w) {
                _company = c;
                _with = w;
              },
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _rec,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: '¿Quién te lo recomendó? (opcional)', prefixIcon: Icon(Icons.person_outline)),
          ),
          if (sugg.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, children: [
                for (final n in sugg)
                  ActionChip(
                    label: Text(n, style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _rec.text = n),
                  ),
              ]),
            ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.add),
              label: const Text('Añadir a mi lista'),
            ),
          ),
        ]),
      ),
    );
  }
}

// ───────────────────────── Pantalla de búsqueda / catálogo ─────────────────────────

class AddMediaScreen extends StatefulWidget {
  final Store store;
  final MediaKind? initialKind;
  final Catalog? catalog;
  final OnlineSearch? online;
  const AddMediaScreen(
      {super.key, required this.store, this.initialKind, this.catalog, this.online});
  @override
  State<AddMediaScreen> createState() => _AddMediaScreenState();
}

class _AddMediaScreenState extends State<AddMediaScreen> {
  final _q = TextEditingController();
  final _scroll = ScrollController();
  MediaKind? _kind;
  int _genre = 0; // máscara de un género (0 = todos)
  Timer? _debounce, _onlineDebounce;
  List<CatalogEntry> _results = const [];
  final List<CatalogEntry> _top = [];
  bool _topDone = false;
  List<OnlineResult> _online = const [];
  bool _onlineLoading = false;
  String? _onlineError;
  String _onlineFor = '';

  Store get store => widget.store;
  Catalog get catalog => widget.catalog ?? Catalog.instance;
  OnlineSearch get onlineSearch => widget.online ?? _defaultOnline;
  static final _defaultOnline = OnlineSearch();

  @override
  void initState() {
    super.initState();
    _kind = widget.initialKind;
    _scroll.addListener(_onScroll);
    catalog.load().then((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _onlineDebounce?.cancel();
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _query => _q.text.trim();

  void _onScroll() {
    if (_query.isEmpty &&
        !_topDone &&
        _scroll.hasClients &&
        _scroll.position.pixels > _scroll.position.maxScrollExtent - 500) {
      _loadMoreTop();
    }
  }

  void _loadMoreTop() {
    final more = catalog.top(_kind, _top.length, 40, genre: _genre);
    setState(() {
      _top.addAll(more);
      if (more.length < 40) _topDone = true;
    });
  }

  void _refresh() {
    final q = _query;
    setState(() {
      if (q.isEmpty) {
        _results = const [];
        _top.clear();
        _topDone = false;
        _online = const [];
        _onlineError = null;
      } else {
        _results = catalog.search(q, kind: _kind, genre: _genre);
      }
    });
    if (q.isEmpty) {
      _loadMoreTop();
    } else if (store.onlineSearch) {
      _onlineDebounce?.cancel();
      if (q.length >= 3) {
        _onlineDebounce = Timer(const Duration(milliseconds: 700), () => _runOnline(q));
      }
    }
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 160), () {
      if (mounted) _refresh();
    });
    setState(() {}); // actualiza el botón de borrar
  }

  Future<void> _runOnline(String q) async {
    if (!mounted) return;
    setState(() {
      _onlineLoading = true;
      _onlineError = null;
      _onlineFor = q;
    });
    try {
      final r = await onlineSearch.search(q, kind: _kind, tmdbKey: store.tmdbKey);
      if (!mounted || _onlineFor != q) return;
      setState(() {
        _online = r;
        _onlineLoading = false;
      });
    } on OnlineException catch (e) {
      if (!mounted || _onlineFor != q) return;
      setState(() {
        _onlineError = e.message;
        _onlineLoading = false;
      });
    } catch (_) {
      if (!mounted || _onlineFor != q) return;
      setState(() {
        _onlineError = 'No se pudo buscar en internet.';
        _onlineLoading = false;
      });
    }
  }

  Future<void> _enableOnline() async {
    if (!await askEnableOnline(context, store) || !mounted) return;
    setState(() {});
    if (_query.length >= 2) _runOnline(_query);
  }

  Future<void> _add(MediaDraft d, {bool editable = false}) async {
    final existing = store.findMedia(d.kind, d.title, d.year);
    if (existing != null && !editable) {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => MediaDetailScreen(store: store, item: existing)));
      return;
    }
    final item = await showAddSheet(context, store, d, editable: editable);
    if (item == null || !mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text('«${item.title}» añadido a ${statusLabel(item.kind, item.status).toLowerCase()}'),
        action: SnackBarAction(label: 'Ver', onPressed: () => Navigator.pop(context)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _query;
    final rows = <Widget Function()>[];

    Widget header(String text, {String? sub}) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
            if (sub != null) Text(sub, style: TextStyle(fontSize: 12, color: cs.outline)),
          ]),
        );

    if (!catalog.ready) {
      rows.add(() => const Padding(
            padding: EdgeInsets.all(24),
            child: Column(children: [LinearProgressIndicator(), SizedBox(height: 12), Text('Preparando el catálogo…')]),
          ));
    } else if (q.isEmpty) {
      final n = catalog.count(_kind, genre: _genre);
      final what = _genre == 0 ? 'Los más conocidos' : genreList(_genre).first;
      rows.add(() => header('$what · ${_fmtCount(n)} títulos',
          sub: 'Escribe arriba para buscar por título en inglés o castellano, autor, director o año.'));
      if (!store.onlineSearch) {
        rows.add(() => Card(
              margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              color: cs.secondaryContainer.withValues(alpha: .6),
              child: ListTile(
                leading: const Icon(Icons.image_outlined),
                title: const Text('¿Quieres ver carátulas y sinopsis?'),
                subtitle: const Text('Se descargan de internet al verlas. Tu lista sigue solo en el móvil.'),
                trailing: FilledButton.tonal(onPressed: _enableOnline, child: const Text('Activar')),
              ),
            ));
      }
      for (final e in _top) {
        rows.add(() => _tile(MediaDraft.fromCatalog(e)));
      }
      if (!_topDone) {
        rows.add(() => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())));
      }
    } else {
      rows.add(() => header(_results.isEmpty ? 'Catálogo' : 'Catálogo · ${_results.length}${_results.length >= 60 ? '+' : ''} resultados'));
      if (_results.isEmpty) {
        rows.add(() => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text('No hay coincidencias en el catálogo. Prueba con otra palabra o búscalo en internet.',
                  style: TextStyle(color: cs.outline)),
            ));
      }
      for (final e in _results) {
        rows.add(() => _tile(MediaDraft.fromCatalog(e)));
      }
      // internet
      if (store.onlineSearch) {
        rows.add(() => header('Resultados de internet'));
        if (_onlineLoading) {
          rows.add(() => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())));
        } else if (_onlineError != null) {
          rows.add(() => ListTile(
                leading: Icon(Icons.wifi_off, color: cs.error),
                title: Text(_onlineError!),
                trailing: TextButton(onPressed: () => _runOnline(q), child: const Text('Reintentar')),
              ));
        } else if (q.length < 3) {
          rows.add(() => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Escribe al menos 3 letras.', style: TextStyle(color: cs.outline))));
        } else if (_online.isEmpty && _onlineFor == q) {
          rows.add(() => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Sin resultados en internet.', style: TextStyle(color: cs.outline))));
        }
        for (final r in _online) {
          rows.add(() => _tile(MediaDraft.fromOnline(r), online: true));
        }
      } else {
        rows.add(() => Card(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              color: cs.secondaryContainer.withValues(alpha: .6),
              child: ListTile(
                leading: const Icon(Icons.public),
                title: const Text('¿No lo encuentras?'),
                subtitle: const Text('Busca también en internet: más títulos, carátulas y sinopsis.'),
                trailing: FilledButton.tonal(onPressed: _enableOnline, child: const Text('Activar')),
              ),
            ));
      }
      rows.add(() => ListTile(
            leading: Icon(Icons.add_circle_outline, color: cs.primary),
            title: Text('Añadir «$q» manualmente'),
            subtitle: const Text('Si no aparece en ningún sitio, apúntalo tú'),
            onTap: () => _add(MediaDraft(kind: _kind ?? MediaKind.pelicula, title: q), editable: true),
          ));
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _q,
          autofocus: true,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Título, autor, director o año…',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            suffixIcon: _q.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Borrar',
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _q.clear();
                      _refresh();
                    }),
          ),
        ),
      ),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('Todo'),
                  selected: _kind == null,
                  onSelected: (_) {
                    _kind = null;
                    _refresh();
                  },
                ),
              ),
              for (final k in MediaKind.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(kindIconsMedia[k], size: 16),
                    label: Text(kindPlurals[k]!),
                    selected: _kind == k,
                    onSelected: (_) {
                      _kind = k;
                      // un género que no encaja con el tipo dejaría la lista vacía sin motivo visible
                      if (_genre != 0 && !_genreFits(_genre.bitLength - 1, k)) _genre = 0;
                      _refresh();
                    },
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            children: [
              for (var b = -1; b < genreNames.length; b++)
                if (b < 0 || _kind == null || _genreFits(b, _kind!))
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(b < 0 ? 'Todos los géneros' : genreNames[b], style: const TextStyle(fontSize: 12)),
                      visualDensity: VisualDensity.compact,
                      showCheckmark: false,
                      selected: b < 0 ? _genre == 0 : _genre == 1 << b,
                      onSelected: (_) {
                        _genre = b < 0 || _genre == 1 << b ? 0 : 1 << b;
                        if (_scroll.hasClients) _scroll.jumpTo(0);
                        _refresh();
                      },
                    ),
                  ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 32),
            itemCount: rows.length,
            itemBuilder: (c, i) => rows[i](),
          ),
        ),
      ]),
    );
  }

  Widget _tile(MediaDraft d, {bool online = false}) {
    final cs = Theme.of(context).colorScheme;
    final existing = store.findMedia(d.kind, d.title, d.year);
    final meta = [
      if (d.year != null) '${d.year}',
      if (d.creator.isNotEmpty) d.creator,
    ].join(' · ');
    final leading = RemoteCover(
        store: store, kind: d.kind, title: d.title, qid: d.qid, url: d.coverUrl, width: 44, height: 64);
    return ListTile(
      leading: leading,
      title: Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (d.alt.isNotEmpty) d.alt else if (d.others.isNotEmpty) 'También: ${d.others.take(2).join(' · ')}',
          if (meta.isNotEmpty) meta else kindNames[d.kind]!,
          if (d.genres != 0) genreLabel(d.genres),
          if (online && (d.synopsis.isNotEmpty || d.note.isNotEmpty)) d.synopsis.isNotEmpty ? d.synopsis : d.note,
        ].join('\n'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: d.alt.isNotEmpty || d.others.isNotEmpty || d.genres != 0 || (online && (d.synopsis.isNotEmpty || d.note.isNotEmpty)),
      trailing: existing != null
          ? Chip(
              avatar: Icon(Icons.check, size: 14, color: cs.primary),
              label: const Text('En tu lista', style: TextStyle(fontSize: 11)),
              visualDensity: VisualDensity.compact,
            )
          : IconButton.filledTonal(
              tooltip: 'Añadir a mi lista',
              icon: const Icon(Icons.add),
              onPressed: () => _add(d),
            ),
      onTap: () => _add(d),
    );
  }
}

String _fmtCount(int n) {
  final t = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < t.length; i++) {
    if (i > 0 && (t.length - i) % 3 == 0) b.write('.');
    b.write(t[i]);
  }
  return b.toString();
}

/// Géneros que tienen sentido para cada tipo (los libros no son «Animación»…).
bool _genreFits(int bit, MediaKind kind) {
  final name = genreNames[bit];
  if (kind == MediaKind.libro) {
    return !const {'Animación', 'Documental', 'Musical', 'Western', 'Deportes'}.contains(name);
  }
  return !const {'Poesía', 'Ensayo y no ficción'}.contains(name);
}
