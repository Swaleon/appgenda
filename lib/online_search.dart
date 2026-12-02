import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'genres.dart';
import 'media.dart';

/// Resultado de una búsqueda en internet.
class OnlineResult {
  final MediaKind kind;
  final String title;
  final String alt;
  final int? year;
  final String creator;
  final String synopsis;
  final String? coverUrl;
  final String source; // openlibrary, tmdb, wikidata
  final int qid; // elemento de Wikidata, si se conoce
  final int genres;
  const OnlineResult({
    this.qid = 0,
    this.genres = 0,
    required this.kind,
    required this.title,
    this.alt = '',
    this.year,
    this.creator = '',
    this.synopsis = '',
    this.coverUrl,
    required this.source,
  });
}

class OnlineException implements Exception {
  final String message;
  const OnlineException(this.message);
  @override
  String toString() => message;
}

typedef Fetch = Future<String> Function(Uri uri);
typedef Download = Future<List<int>?> Function(String url);

const _agent = 'Appgenda/1.0 (agenda personal; contacto no disponible)';

/// Petición GET con tiempo límite. Solo se usa si activas la búsqueda en internet.
Future<String> httpFetch(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.getUrl(uri).timeout(const Duration(seconds: 10));
    req.headers.set(HttpHeaders.userAgentHeader, _agent);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final res = await req.close().timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw OnlineException('El servicio respondió con error (${res.statusCode}).');
    }
    return await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 15));
  } on TimeoutException {
    throw const OnlineException('El servicio tarda demasiado en responder.');
  } on SocketException {
    throw const OnlineException('No hay conexión a internet.');
  } on HandshakeException {
    throw const OnlineException('No se pudo establecer una conexión segura.');
  } finally {
    client.close(force: true);
  }
}

Future<List<int>?> httpDownload(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 10));
    req.headers.set(HttpHeaders.userAgentHeader, _agent);
    final res = await req.close().timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) return null;
    final bytes = <int>[];
    await for (final chunk in res.timeout(const Duration(seconds: 15))) {
      bytes.addAll(chunk);
      if (bytes.length > 3 * 1024 * 1024) return null; // carátulas razonables
    }
    return bytes;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

const _filmClasses = {'Q11424', 'Q202866', 'Q24869', 'Q93204', 'Q226730'};
const _seriesClasses = {'Q5398426', 'Q1259759', 'Q63952888', 'Q117467246'};
const _bookClasses = {'Q7725634', 'Q571', 'Q8261', 'Q277759'};

class OnlineSearch {
  OnlineSearch({Fetch? fetch}) : _fetch = fetch ?? httpFetch;
  final Fetch _fetch;

  /// Busca en internet. Libros: Open Library. Películas y series: TMDB si hay clave;
  /// si no, Wikidata. Lanza [OnlineException] solo si fallan todas las fuentes.
  Future<List<OnlineResult>> search(String query,
      {MediaKind? kind, String tmdbKey = ''}) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final jobs = <Future<List<OnlineResult>>>[];
    if (kind == null || kind == MediaKind.pelicula || kind == MediaKind.serie) {
      jobs.add(tmdbKey.trim().isNotEmpty
          ? _tmdb(q, kind, tmdbKey.trim())
          : _wikidata(q, kind));
    }
    if (kind == null || kind == MediaKind.libro) jobs.add(_openLibrary(q));
    final results = <OnlineResult>[];
    Object? error;
    var okCount = 0;
    for (final r in await Future.wait(jobs.map((j) => j.then<Object>((v) => v, onError: (Object e) => e)))) {
      if (r is List<OnlineResult>) {
        okCount++;
        results.addAll(r);
      } else {
        error = r;
      }
    }
    if (okCount == 0 && error != null) {
      throw error is OnlineException ? error : const OnlineException('No se pudo buscar en internet.');
    }
    return results;
  }

  // ── Open Library (libros, sin clave) ──
  Future<List<OnlineResult>> _openLibrary(String q) async {
    final uri = Uri.https('openlibrary.org', '/search.json', {
      'q': q,
      'limit': '15',
      'fields': 'key,title,author_name,first_publish_year,cover_i,subject',
    });
    final j = jsonDecode(await _fetch(uri)) as Map<String, dynamic>;
    final out = <OnlineResult>[];
    final seen = <String>{};
    for (final d in (j['docs'] as List? ?? const [])) {
      final m = d as Map<String, dynamic>;
      final title = (m['title'] ?? '') as String;
      if (title.isEmpty) continue;
      final authors = (m['author_name'] as List?)?.cast<String>() ?? const [];
      final year = m['first_publish_year'] as int?;
      if (!seen.add('${normalizeText(title)}|${authors.isEmpty ? '' : authors.first}')) continue;
      final cover = m['cover_i'];
      out.add(OnlineResult(
        kind: MediaKind.libro,
        title: title,
        year: year,
        creator: authors.take(2).join(', '),
        genres: genresFromText(((m['subject'] as List?) ?? const []).whereType<String>().take(25)),
        coverUrl: cover == null ? null : 'https://covers.openlibrary.org/b/id/$cover-M.jpg',
        source: 'openlibrary',
      ));
    }
    return out;
  }

  // ── TMDB (películas y series, con la clave del usuario) ──
  Future<List<OnlineResult>> _tmdb(String q, MediaKind? kind, String key) async {
    final uri = Uri.https('api.themoviedb.org', '/3/search/multi', {
      'api_key': key,
      'query': q,
      'language': 'es-ES',
      'include_adult': 'false',
    });
    final j = jsonDecode(await _fetch(uri)) as Map<String, dynamic>;
    final out = <OnlineResult>[];
    for (final d in (j['results'] as List? ?? const [])) {
      final m = d as Map<String, dynamic>;
      final type = m['media_type'];
      if (type != 'movie' && type != 'tv') continue;
      final isMovie = type == 'movie';
      final k = isMovie ? MediaKind.pelicula : MediaKind.serie;
      if (kind != null && kind != k) continue;
      final title = ((isMovie ? m['title'] : m['name']) ?? '') as String;
      final orig = ((isMovie ? m['original_title'] : m['original_name']) ?? '') as String;
      if (title.isEmpty) continue;
      final date = ((isMovie ? m['release_date'] : m['first_air_date']) ?? '') as String;
      final poster = m['poster_path'] as String?;
      out.add(OnlineResult(
        kind: k,
        title: title,
        alt: orig != title ? orig : '',
        year: date.length >= 4 ? int.tryParse(date.substring(0, 4)) : null,
        synopsis: (m['overview'] ?? '') as String,
        genres: genresFromTmdb(((m['genre_ids'] as List?) ?? const []).whereType<int>()),
        coverUrl: poster == null ? null : 'https://image.tmdb.org/t/p/w342$poster',
        source: 'tmdb',
      ));
    }
    return out;
  }

  // ── Wikidata (películas y series sin clave; también sirve para libros) ──
  Future<List<OnlineResult>> _wikidata(String q, MediaKind? kind) async {
    Future<List<String>> ids(String lang) async {
      final uri = Uri.https('www.wikidata.org', '/w/api.php', {
        'action': 'wbsearchentities',
        'search': q,
        'language': lang,
        'uselang': lang,
        'type': 'item',
        'limit': '20',
        'format': 'json',
      });
      final j = jsonDecode(await _fetch(uri)) as Map<String, dynamic>;
      return [for (final r in (j['search'] as List? ?? const [])) (r as Map)['id'] as String];
    }

    final found = await Future.wait([ids('es'), ids('en').catchError((_) => <String>[])]);
    final all = <String>{...found[0], ...found[1]}.take(40).toList();
    if (all.isEmpty) return const [];
    final uri = Uri.https('www.wikidata.org', '/w/api.php', {
      'action': 'wbgetentities',
      'ids': all.join('|'),
      'props': 'claims|labels|descriptions',
      'languages': 'es|en',
      'format': 'json',
    });
    final j = jsonDecode(await _fetch(uri)) as Map<String, dynamic>;
    final entities = (j['entities'] as Map?)?.cast<String, dynamic>() ?? const {};
    final out = <OnlineResult>[];
    for (final id in all) {
      final e = entities[id] as Map<String, dynamic>?;
      if (e == null) continue;
      final claims = (e['claims'] as Map?)?.cast<String, dynamic>() ?? const {};
      final classes = <String>{};
      for (final c in (claims['P31'] as List? ?? const [])) {
        final id = (((c as Map)['mainsnak'] as Map?)?['datavalue'] as Map?)?['value']?['id'];
        if (id is String) classes.add(id);
      }
      MediaKind? k;
      if (classes.any(_filmClasses.contains)) {
        k = MediaKind.pelicula;
      } else if (classes.any(_seriesClasses.contains)) {
        k = MediaKind.serie;
      } else if (classes.any(_bookClasses.contains)) {
        k = MediaKind.libro;
      }
      if (k == null || (kind != null && kind != k)) continue;
      String? label(String lang) => ((e['labels'] as Map?)?[lang] as Map?)?['value'] as String?;
      String? desc(String lang) => ((e['descriptions'] as Map?)?[lang] as Map?)?['value'] as String?;
      final es = label('es'), en = label('en');
      final title = es ?? en;
      if (title == null || RegExp(r'^Q\d+$').hasMatch(title)) continue;
      int? year;
      for (final p in ['P577', 'P580', 'P571']) {
        for (final c in (claims[p] as List? ?? const [])) {
          final t = (((c as Map)['mainsnak'] as Map?)?['datavalue'] as Map?)?['value']?['time'] as String?;
          final m = t == null ? null : RegExp(r'[+-]?(\d{4})').firstMatch(t);
          if (m != null) {
            year = int.tryParse(m.group(1)!);
            break;
          }
        }
        if (year != null) break;
      }
      out.add(OnlineResult(
        kind: k,
        title: title,
        alt: (es != null && en != null && en != es) ? en : '',
        year: year,
        synopsis: desc('es') ?? desc('en') ?? '',
        qid: int.tryParse(id.substring(1)) ?? 0,
        source: 'wikidata',
      ));
    }
    return out;
  }
}
