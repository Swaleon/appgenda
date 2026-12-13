import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'catalog.dart';
import 'genres.dart';
import 'media.dart';
import 'online_search.dart';
import 'store.dart';

/// Sinopsis y datos extra de un título (de TMDB o Wikipedia).
class MediaInfo {
  final String synopsis;
  final String source; // 'TMDB', 'Wikipedia', 'Wikipedia (en inglés)'
  final int genres;
  const MediaInfo({this.synopsis = '', this.source = '', this.genres = 0});

  Map<String, dynamic> toJson() => {'s': synopsis, 'src': source, 'g': genres};
  factory MediaInfo.fromJson(Map<String, dynamic> j) => MediaInfo(
      synopsis: (j['s'] ?? '') as String, source: (j['src'] ?? '') as String, genres: (j['g'] ?? 0) as int);
}

/// Carátulas y sinopsis bajo demanda. Solo se usa con la búsqueda en internet activada:
/// envía el identificador de Wikidata del título (no tus datos) a Wikidata/Wikipedia o TMDB.
/// Todo lo descargado queda en la caché del móvil.
class MediaInfoService {
  MediaInfoService({Fetch? fetch, Download? download, Future<Directory> Function()? cacheDir})
      : _fetch = fetch ?? httpFetch,
        _download = download ?? httpDownload,
        _cacheDirFn = cacheDir ?? getTemporaryDirectory;

  static MediaInfoService instance = MediaInfoService();

  final Fetch _fetch;
  final Download _download;
  final Future<Directory> Function() _cacheDirFn;

  Future<Directory>? _dir;
  final Map<int, String?> _thumbs = {}; // qid → archivo (null = no tiene)
  final Map<int, Completer<String?>> _pending = {};
  final Map<int, MediaKind> _queue = {};
  final Map<int, (String?, String?)> _links = {}; // qid → (título en eswiki, en enwiki)
  Timer? _timer;
  DateTime _pauseUntil = DateTime(2000);
  int _downloads = 0;
  final List<Completer<void>> _waiting = [];
  String tmdbKey = '';

  /// Tras un error de red o un bloqueo por exceso de peticiones se deja de pedir un rato.
  bool get paused => DateTime.now().isBefore(_pauseUntil);
  void _pause() => _pauseUntil = DateTime.now().add(const Duration(seconds: 90));

  /// Respuesta de la API: un error dentro del JSON también cuenta como fallo (no como «no hay»).
  Map<String, dynamic> _json(String body) {
    final j = jsonDecode(body) as Map<String, dynamic>;
    if (j['error'] != null) throw OnlineException('${(j['error'] as Map?)?['code'] ?? 'error'}');
    return j;
  }

  Future<Directory> _cache() => _dir ??= () async {
        final base = await _cacheDirFn();
        final d = Directory('${base.path}/ocio_cache');
        await d.create(recursive: true);
        // 1.14.2: borra los «sin carátula» guardados antes, que pudieron deberse a un bloqueo
        try {
          final mark = File('${d.path}/.v2');
          if (!mark.existsSync()) {
            for (final f in d.listSync()) {
              if (f is File && f.path.endsWith('.none')) f.deleteSync();
            }
            mark.writeAsStringSync('');
          }
        } catch (_) {}
        unawaited(_prune(d));
        return d;
      }();

  /// Evita que la caché crezca sin límite: deja las 2500 imágenes más recientes.
  Future<void> _prune(Directory d) async {
    try {
      final files = <File>[];
      await for (final f in d.list()) {
        if (f is File && f.path.endsWith('.jpg')) files.add(f);
      }
      if (files.length <= 3000) return;
      final stats = {for (final f in files) f: f.statSync().modified};
      files.sort((a, b) => stats[b]!.compareTo(stats[a]!));
      for (final f in files.skip(2500)) {
        try {
          f.deleteSync();
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Carátula ya conocida en esta sesión (sin esperar).
  bool knows(int qid) => _thumbs.containsKey(qid);
  String? known(int qid) => _thumbs[qid];

  /// Ruta local de la carátula del título [qid] (la descarga si hace falta).
  /// Título y autor de los libros pedidos (para buscar la portada en Open Library si
  /// Wikipedia no tiene imagen).
  final Map<int, (String, String)> _bookInfo = {};

  Future<String?> thumb(int qid, MediaKind kind, {String title = '', String author = ''}) {
    if (kind == MediaKind.libro && title.isNotEmpty) _bookInfo[qid] = (title, author);
    if (qid <= 0) return Future.value(null);
    if (_thumbs.containsKey(qid)) return Future.value(_thumbs[qid]);
    final p = _pending[qid];
    if (p != null) return p.future;
    final c = Completer<String?>();
    _pending[qid] = c;
    () async {
      try {
        final dir = await _cache();
        final f = File('${dir.path}/t$qid.jpg');
        if (f.existsSync()) return _done(qid, f.path);
        if (File('${dir.path}/t$qid.none').existsSync()) return _done(qid, null);
        if (DateTime.now().isBefore(_pauseUntil)) return _fail(qid);
        _queue[qid] = kind;
        _timer ??= Timer(const Duration(milliseconds: 90), _flush);
      } catch (_) {
        _fail(qid);
      }
    }();
    return c.future;
  }

  void _done(int qid, String? path) {
    _thumbs[qid] = path;
    _pending.remove(qid)?.complete(path);
  }

  /// Error de red: no se recuerda, para reintentar más tarde.
  void _fail(int qid) => _pending.remove(qid)?.complete(null);

  Future<void> _flush() async {
    _timer = null;
    final batch = <int, MediaKind>{};
    for (final e in _queue.entries.take(50).toList()) {
      batch[e.key] = e.value;
      _queue.remove(e.key);
    }
    if (_queue.isNotEmpty) _timer = Timer(const Duration(milliseconds: 60), _flush);
    if (batch.isEmpty) return;
    final dir = await _cache();
    final urls = <int, String>{};
    try {
      final key = tmdbKey.trim();
      if (key.isNotEmpty) {
        await Future.wait([
          for (final q in batch.keys.where((q) => batch[q] != MediaKind.libro))
            _tmdbFind(q, key).then((r) {
              final poster = r?['poster_path'];
              if (poster is String) urls[q] = 'https://image.tmdb.org/t/p/w342$poster';
            }).catchError((_) {}),
        ]);
      }
      final rest = batch.keys.where((q) => !urls.containsKey(q)).toList();
      if (rest.isNotEmpty) {
        await _resolveLinks(rest);
        final en = {for (final q in rest) if (_links[q]?.$2 != null) _links[q]!.$2!: q};
        urls.addAll(await _pageImages('en', en));
        final es = {
          for (final q in rest)
            if (!urls.containsKey(q) && _links[q]?.$1 != null) _links[q]!.$1!: q
        };
        if (es.isNotEmpty) urls.addAll(await _pageImages('es', es));
        // libros sin imagen en Wikipedia: portada de Open Library
        await Future.wait([
          for (final q in rest)
            if (!urls.containsKey(q) && batch[q] == MediaKind.libro && _bookInfo[q] != null)
              _openLibraryCover(_bookInfo[q]!.$1, _bookInfo[q]!.$2).then((u) {
                if (u != null) urls[q] = u;
              }).catchError((_) {}),
        ]);
      }
    } catch (_) {
      // sin conexión o servicio caído: se reintentará dentro de un rato
      _pause();
      for (final q in batch.keys) {
        _fail(q);
      }
      return;
    }
    for (final q in batch.keys) {
      final url = urls[q];
      if (url == null) {
        try {
          File('${dir.path}/t$q.none').writeAsStringSync('');
        } catch (_) {}
        _done(q, null);
        continue;
      }
      unawaited(() async {
        await _slot();
        try {
          final bytes = await _download(url);
          if (bytes == null || bytes.isEmpty) return _fail(q);
          final f = File('${dir.path}/t$q.jpg');
          await f.writeAsBytes(bytes, flush: true);
          _done(q, f.path);
        } catch (_) {
          _fail(q);
        } finally {
          _release();
        }
      }());
    }
  }

  Future<void> _slot() async {
    while (_downloads >= 4) {
      final c = Completer<void>();
      _waiting.add(c);
      await c.future;
    }
    _downloads++;
  }

  void _release() {
    _downloads--;
    if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
  }

  /// Títulos de los artículos de Wikipedia (castellano e inglés) de cada elemento.
  Future<void> _resolveLinks(List<int> qids) async {
    final todo = qids.where((q) => !_links.containsKey(q)).toList();
    for (var i = 0; i < todo.length; i += 50) {
      final chunk = todo.sublist(i, (i + 50).clamp(0, todo.length));
      final j = _json(await _fetch(Uri.https('www.wikidata.org', '/w/api.php', {
        'action': 'wbgetentities',
        'ids': chunk.map((q) => 'Q$q').join('|'),
        'props': 'sitelinks',
        'sitefilter': 'eswiki|enwiki',
        'format': 'json',
      })));
      final ents = (j['entities'] as Map?)?.cast<String, dynamic>() ?? const {};
      for (final q in chunk) {
        final links = ((ents['Q$q'] as Map?)?['sitelinks'] as Map?) ?? const {};
        String? t(String site) => (links[site] as Map?)?['title'] as String?;
        _links[q] = (t('eswiki'), t('enwiki'));
      }
    }
  }

  /// Imagen principal de varios artículos de una Wikipedia (incluye carteles y portadas).
  Future<Map<int, String>> _pageImages(String lang, Map<String, int> titles) async {
    final out = <int, String>{};
    if (titles.isEmpty) return out;
    final j = _json(await _fetch(Uri.https('$lang.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'prop': 'pageimages',
      'piprop': 'thumbnail',
      'pithumbsize': '320',
      'pilicense': 'any',
      'pilimit': '50',
      'redirects': '1',
      'titles': titles.keys.join('|'),
      'format': 'json',
      'formatversion': '2',
    })));
    final query = (j['query'] as Map?) ?? const {};
    final rename = <String, String>{};
    for (final k in ['normalized', 'redirects']) {
      for (final r in (query[k] as List? ?? const [])) {
        rename[(r as Map)['to'] as String] = r['from'] as String;
      }
    }
    String original(String t) {
      var cur = t;
      for (var i = 0; i < 3 && rename.containsKey(cur); i++) {
        cur = rename[cur]!;
      }
      return cur;
    }

    for (final p in (query['pages'] as List? ?? const [])) {
      final m = p as Map;
      final src = (m['thumbnail'] as Map?)?['source'] as String?;
      if (src == null) continue;
      final q = titles[original(m['title'] as String)] ?? titles[m['title']];
      if (q != null) out[q] = src;
    }
    return out;
  }

  Future<String?> _openLibraryCover(String title, String author) async {
    final j = jsonDecode(await _fetch(Uri.https('openlibrary.org', '/search.json', {
      'title': title,
      if (author.isNotEmpty) 'author': author,
      'limit': '3',
      'fields': 'cover_i',
    }))) as Map<String, dynamic>;
    for (final d in (j['docs'] as List? ?? const [])) {
      final c = (d as Map)['cover_i'];
      if (c != null) return 'https://covers.openlibrary.org/b/id/$c-M.jpg';
    }
    return null;
  }

  Future<Map<String, dynamic>?> _tmdbFind(int qid, String key) async {
    final j = jsonDecode(await _fetch(Uri.https('api.themoviedb.org', '/3/find/Q$qid', {
      'api_key': key,
      'external_source': 'wikidata_id',
      'language': 'es-ES',
    }))) as Map<String, dynamic>;
    for (final k in ['movie_results', 'tv_results']) {
      final l = j[k] as List?;
      if (l != null && l.isNotEmpty) return (l.first as Map).cast<String, dynamic>();
    }
    return null;
  }

  /// Sinopsis del título: TMDB (si hay clave) o el artículo de Wikipedia,
  /// mejor en castellano. Devuelve null si no hay conexión.
  Future<MediaInfo?> info(int qid, MediaKind kind) async {
    if (qid <= 0) return const MediaInfo();
    final dir = await _cache();
    final f = File('${dir.path}/i$qid.json');
    try {
      if (f.existsSync()) return MediaInfo.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
    } catch (_) {}
    if (paused) return null;
    MediaInfo? result;
    try {
      final key = tmdbKey.trim();
      if (key.isNotEmpty && kind != MediaKind.libro) {
        final r = await _tmdbFind(qid, key).catchError((_) => null);
        final overview = (r?['overview'] ?? '') as String;
        if (overview.isNotEmpty) {
          result = MediaInfo(
              synopsis: overview,
              source: 'TMDB',
              genres: genresFromTmdb(((r?['genre_ids'] as List?) ?? const []).whereType<int>()));
        }
      }
      if (result == null) {
        await _resolveLinks([qid]);
        final (es, en) = _links[qid] ?? (null, null);
        final esText = es == null ? null : await _extract('es', es);
        final esSyn = esText == null ? null : pickSynopsis(esText, _esPlot);
        if (esSyn != null) {
          result = MediaInfo(synopsis: esSyn.$1, source: 'Wikipedia');
        } else {
          final enText = en == null ? null : await _extract('en', en);
          final enSyn = enText == null ? null : pickSynopsis(enText, _enPlot);
          result = enSyn == null
              ? const MediaInfo()
              : MediaInfo(synopsis: enSyn.$1, source: 'Wikipedia (en inglés)');
        }
      }
    } on OnlineException {
      _pause();
      return null;
    } catch (_) {
      return null;
    }
    try {
      f.writeAsStringSync(jsonEncode(result.toJson()));
    } catch (_) {}
    return result;
  }

  Future<String?> _extract(String lang, String title) async {
    final j = _json(await _fetch(Uri.https('$lang.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'prop': 'extracts',
      'explaintext': '1',
      'exsectionformat': 'wiki',
      'redirects': '1',
      'titles': title,
      'format': 'json',
      'formatversion': '2',
    })));
    final pages = ((j['query'] as Map?)?['pages'] as List?) ?? const [];
    if (pages.isEmpty) return null;
    return (pages.first as Map)['extract'] as String?;
  }
}

final _esPlot = RegExp(r'^(argumento|sinopsis|trama|resumen|resumen del argumento|argumento y personajes|historia|premisa)$');
final _enPlot = RegExp(r'^(plot|synopsis|plot summary|summary|premise|story|plot overview|overview)$');
final _heading = RegExp(r'^(={2,6})\s*(.*?)\s*=+\s*$', multiLine: true);

/// Elige el texto de la sinopsis de un artículo en texto plano: la sección de argumento
/// si la hay (solo el principio, para no destripar el final) o la introducción.
/// Devuelve (texto, ¿es el argumento?).
(String, bool)? pickSynopsis(String text, RegExp plotNames) {
  final heads = _heading.allMatches(text).toList();
  final intro = (heads.isEmpty ? text : text.substring(0, heads.first.start)).trim();
  for (var i = 0; i < heads.length; i++) {
    final h = heads[i];
    if (h.group(1)!.length != 2) continue;
    if (!plotNames.hasMatch(h.group(2)!.toLowerCase())) continue;
    var end = text.length;
    for (var k = i + 1; k < heads.length; k++) {
      if (heads[k].group(1)!.length == 2) {
        end = heads[k].start;
        break;
      }
    }
    final body = text.substring(h.end, end).replaceAll(_heading, '').trim();
    if (body.length > 40) return (_shorten(body, 750), true);
  }
  if (intro.length > 40) return (_shorten(intro, 750), false);
  return null;
}

String _shorten(String s, int max) {
  final paras = s.split(RegExp(r'\n+')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  final b = StringBuffer();
  for (final p in paras) {
    if (b.length > 0 && b.length + p.length > max) break;
    if (b.length > 0) b.write('\n\n');
    b.write(p);
  }
  var out = b.toString();
  if (out.length > max + 200) {
    final cut = out.lastIndexOf('. ', max);
    out = cut > max ~/ 2 ? '${out.substring(0, cut + 1)} […]' : '${out.substring(0, max)}…';
  }
  return out;
}

final Set<int> _enriching = {};

/// Completa un título de tu lista (carátula, sinopsis, géneros) si la búsqueda en internet
/// está activada. Sin conexión no hace nada. Devuelve true si cambió algo.
Future<bool> enrichMedia(Store store, MediaItem m, {Catalog? catalog}) async {
  if (!_enriching.add(m.id)) return false;
  try {
    var changed = false;
    final cat = catalog ?? Catalog.instance;
    if (m.qid == 0 && cat.ready) {
      final e = cat.match(m.kind, m.title, m.year) ??
          (m.altTitle.isEmpty ? null : cat.match(m.kind, m.altTitle, m.year));
      if (e != null && e.qid > 0) {
        m.qid = e.qid;
        if (m.genres == 0) m.genres = e.genres;
        if (m.altTitle.isEmpty && e.alt.isNotEmpty) m.altTitle = e.alt;
        changed = true;
      }
    }
    if (!store.onlineSearch || m.qid <= 0) {
      if (changed) await store.saveMedia(m);
      return changed;
    }
    final svc = MediaInfoService.instance..tmdbKey = store.tmdbKey;
    if (m.cover == null) {
      final path = await svc.thumb(m.qid, m.kind, title: m.altTitle.isNotEmpty ? m.altTitle : m.title, author: m.creator);
      if (path != null) {
        try {
          final name = await store.saveCover(m.id, await File(path).readAsBytes());
          if (name != null) {
            m.cover = name;
            changed = true;
          }
        } catch (_) {}
      }
    }
    if (m.synopsis.isEmpty) {
      final info = await svc.info(m.qid, m.kind);
      if (info != null && info.synopsis.isNotEmpty) {
        m.synopsis = info.synopsis;
        m.synopsisSource = info.source;
        if (m.genres == 0) m.genres = info.genres;
        changed = true;
      }
    }
    if (changed && store.media.any((x) => x.id == m.id)) await store.saveMedia(m);
    return changed;
  } finally {
    _enriching.remove(m.id);
  }
}
