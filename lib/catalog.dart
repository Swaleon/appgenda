import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'media.dart';

/// Un título del catálogo incluido en la app.
class CatalogEntry {
  final MediaKind kind;
  final int? year;
  final String title; // en castellano si existe; si no, el original
  final String alt; // el otro idioma (vacío si coincide)
  final String creator;
  final int qid; // elemento de Wikidata (0 si no se conoce)
  final int genres; // máscara de genres.dart
  final List<String> others; // otros títulos en castellano (España, Latinoamérica…)
  final int pages; // libros: número de páginas si se conoce
  const CatalogEntry(this.kind, this.year, this.title, this.alt, this.creator,
      {this.qid = 0, this.genres = 0, this.others = const [], this.pages = 0});
}

/// Datos ya procesados (se preparan en otro hilo y se pasan sin copiar).
class _Data {
  final Uint8List raw; // el TSV en UTF-8
  final Int32List lineStart, lineEnd; // posición de cada título en [raw]
  final String keys; // claves normalizadas "en|es|autor|año|~otro~otro~\n" seguidas
  final Int32List keyStart; // n + 1 posiciones
  final Uint16List enLen, esLen;
  final Uint8List kind;
  final Int32List genres;
  final Int32List qids;
  final Int32List qidOrder; // índices ordenados por qid (para byQid)
  _Data(this.raw, this.lineStart, this.lineEnd, this.keys, this.keyStart, this.enLen, this.esLen,
      this.kind, this.genres, this.qids, this.qidOrder);
}

int _kindCode(int c) => switch (c) {
      0x66 => 1, // f → película
      0x73 => 2, // s → serie
      0x62 => 0, // b → libro
      _ => -1,
    };

/// Función aparte para que el hilo solo reciba los bytes.
Future<_Data> _buildInBackground(Uint8List bytes) => Isolate.run(() => _build(bytes));

const _kindByCode = [MediaKind.libro, MediaKind.pelicula, MediaKind.serie];

_Data _build(Uint8List raw) {
  final starts = <int>[], ends = <int>[], ks = <int>[], gs = <int>[], en = <int>[], es = <int>[], qs = <int>[];
  final keyStart = <int>[];
  final keys = StringBuffer();
  var keyLen = 0;
  var s = 0;
  final n = raw.length;
  while (s < n) {
    var e = raw.indexOf(10, s);
    if (e < 0) e = n;
    if (e > s) {
      final k = _kindCode(raw[s]);
      if (k >= 0) {
        final p = utf8.decode(Uint8List.sublistView(raw, s, e)).split('\t');
        if (p.length >= 5 && p[2].isNotEmpty) {
          final nEn = normalizeText(p[2]);
          final nEs = normalizeText(p[3]);
          if (nEn.isNotEmpty || nEs.isNotEmpty) {
            final others = p.length > 7 && p[7].isNotEmpty
                ? [for (final o in p[7].split(';')) normalizeText(o)].where((o) => o.isNotEmpty).toList()
                : const <String>[];
            final extra = others.isEmpty ? '' : '~${others.join('~')}~';
            final key = '$nEn|$nEs|${normalizeText(p[4])}|${p[1]}|$extra\n';
            keyStart.add(keyLen);
            keys.write(key);
            keyLen += key.length;
            starts.add(s);
            ends.add(e);
            ks.add(k);
            en.add(nEn.length);
            es.add(nEs.length);
            gs.add(p.length > 6 ? int.tryParse(p[6]) ?? 0 : 0);
            qs.add(p.length > 5 ? int.tryParse(p[5]) ?? 0 : 0);
          }
        }
      }
    }
    s = e + 1;
  }
  keyStart.add(keyLen);
  final order = List<int>.generate(qs.length, (i) => i)..sort((a, b) => qs[a].compareTo(qs[b]));
  return _Data(raw, Int32List.fromList(starts), Int32List.fromList(ends), keys.toString(),
      Int32List.fromList(keyStart), Uint16List.fromList(en), Uint16List.fromList(es),
      Uint8List.fromList(ks), Int32List.fromList(gs), Int32List.fromList(qs), Int32List.fromList(order));
}

/// Catálogo local (Wikidata, CC0): cientos de miles de películas, series y libros
/// con su título en inglés y en castellano. Funciona sin conexión.
class Catalog {
  Catalog({AssetBundle? bundle, this.asset = 'assets/catalog.tsv'}) : _bundle = bundle;

  static final Catalog instance = Catalog();

  final AssetBundle? _bundle;
  final String asset;

  _Data? _d;
  final List<Int32List> _byKind = [Int32List(0), Int32List(0), Int32List(0)];
  final Map<String, Int32List> _filtered = {};
  Future<void>? _loading;
  bool ready = false;

  int get size => _d?.kind.length ?? 0;
  int sizeOf(MediaKind k) => _byKind[k.index].length;

  /// Carga (una sola vez) en otro hilo para no bloquear la interfaz.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final data = await (_bundle ?? rootBundle).load(asset);
    final bytes = Uint8List.sublistView(data);
    _set(await _buildInBackground(bytes));
  }

  /// Carga desde texto (pruebas). Los textos pequeños se procesan aquí mismo.
  Future<void> loadFromString(String text) => _loading ??= () async {
        final bytes = Uint8List.fromList(utf8.encode(text));
        _set(bytes.length < 1 << 20 ? _build(bytes) : await _buildInBackground(bytes));
      }();

  void _set(_Data d) {
    _d = d;
    final lists = [<int>[], <int>[], <int>[]];
    for (var i = 0; i < d.kind.length; i++) {
      lists[d.kind[i]].add(i);
    }
    for (var k = 0; k < 3; k++) {
      _byKind[k] = Int32List.fromList(lists[k]);
    }
    _filtered.clear();
    ready = true;
  }

  CatalogEntry entry(int i) {
    final d = _d!;
    final p = utf8.decode(Uint8List.sublistView(d.raw, d.lineStart[i], d.lineEnd[i])).split('\t');
    final es = p[3], en = p[2];
    return CatalogEntry(
      _kindByCode[d.kind[i]],
      int.tryParse(p[1]),
      es.isNotEmpty ? es : en,
      es.isNotEmpty ? en : '',
      p[4],
      qid: p.length > 5 ? int.tryParse(p[5]) ?? 0 : 0,
      genres: d.genres[i],
      others: p.length > 7 && p[7].isNotEmpty ? p[7].split(';') : const [],
      pages: p.length > 8 ? int.tryParse(p[8]) ?? 0 : 0,
    );
  }

  /// Índice del título al que pertenece la posición [pos] de las claves.
  int _at(int pos) {
    final ks = _d!.keyStart;
    var lo = 0, hi = ks.length - 2;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (ks[mid] <= pos) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// Búsqueda por cualquier parte del título (inglés o castellano), autor/director o año.
  /// Sin tildes ni mayúsculas. Primero coincidencias exactas, luego por inicio, por
  /// palabra y por contenido; dentro de cada grupo, de más a menos conocido.
  /// [genre] filtra por máscara de géneros (cualquiera de ellos).
  List<CatalogEntry> search(String query, {MediaKind? kind, int genre = 0, int limit = 60}) {
    final nq = normalizeText(query);
    final d = _d;
    if (nq.isEmpty || !ready || d == null) return const [];
    final tokens = nq.split(' ');
    var lead = tokens.first;
    for (final t in tokens) {
      if (t.length > lead.length) lead = t;
    }
    final tiers = [<int>[], <int>[], <int>[], <int>[]];
    final k = kind == null ? -1 : _kindByCode.indexOf(kind);
    final keys = d.keys;
    // una sola letra: solo títulos que empiezan por ella (buscarla "dentro" no sirve y es lento)
    if (nq.length == 1) {
      final out = <CatalogEntry>[];
      for (var i = 0; i < d.kind.length && out.length < limit; i++) {
        if (k >= 0 && d.kind[i] != k) continue;
        if (genre != 0 && d.genres[i] & genre == 0) continue;
        final s0 = d.keyStart[i];
        if (keys.startsWith(nq, s0) || keys.startsWith(nq, s0 + d.enLen[i] + 1)) out.add(entry(i));
      }
      return out;
    }
    var pos = keys.indexOf(lead);
    while (pos >= 0) {
      final i = _at(pos);
      final start = d.keyStart[i], end = d.keyStart[i + 1]; // end: tras el salto de línea
      if ((k < 0 || d.kind[i] == k) && (genre == 0 || d.genres[i] & genre != 0)) {
        final key = keys.substring(start, end - 1);
        var ok = true;
        if (tokens.length > 1) {
          for (final t in tokens) {
            if (!key.contains(t)) {
              ok = false;
              break;
            }
          }
        }
        if (ok) {
          final en = d.enLen[i], es = en + 1 + d.esLen[i];
          int tier;
          if ((en == nq.length && key.startsWith(nq)) ||
              (es - en - 1 == nq.length && key.startsWith(nq, en + 1))) {
            tier = 0;
          } else if (key.startsWith(nq) || (es - en - 1 > 0 && key.startsWith(nq, en + 1))) {
            tier = 1;
          } else {
            final w = key.indexOf(' $nq');
            tier = (w >= 0 && w < es) ? 2 : 3;
          }
          // otros títulos en castellano («Origen» para Inception)
          if (tier > 0) {
            final x = key.indexOf('|~');
            if (x >= 0) {
              if (key.contains('~$nq~', x)) {
                tier = 0;
              } else if (key.contains('~$nq', x)) {
                tier = 1;
              } else if (tier > 2 && key.contains(' $nq', x)) {
                tier = 2;
              }
            }
          }
          final list = tiers[tier];
          if (list.length < limit) list.add(i);
          if (tier == 0 && list.length >= limit) break;
        }
      }
      pos = keys.indexOf(lead, end);
    }
    final out = <CatalogEntry>[];
    for (final t in tiers) {
      for (final i in t) {
        if (out.length >= limit) return out;
        out.add(entry(i));
      }
    }
    return out;
  }

  Int32List _list(MediaKind? kind, int genre) {
    final d = _d!;
    if (genre == 0 && kind != null) return _byKind[kind.index];
    return _filtered.putIfAbsent('${kind?.index}|$genre', () {
      final out = <int>[];
      for (var i = 0; i < d.kind.length; i++) {
        if (kind != null && _kindByCode[d.kind[i]] != kind) continue;
        if (genre != 0 && d.genres[i] & genre == 0) continue;
        out.add(i);
      }
      return Int32List.fromList(out);
    });
  }

  /// Cuántos títulos hay de un tipo y género.
  int count(MediaKind? kind, {int genre = 0}) => ready ? _list(kind, genre).length : 0;

  /// Los más conocidos, paginados (para explorar sin escribir).
  List<CatalogEntry> top(MediaKind? kind, int offset, int limit, {int genre = 0}) {
    if (!ready) return const [];
    final l = _list(kind, genre);
    return [for (var i = offset; i < l.length && i < offset + limit; i++) entry(l[i])];
  }

  /// Título del catálogo con ese identificador de Wikidata (búsqueda binaria).
  CatalogEntry? byQid(int qid) {
    final d = _d;
    if (d == null || qid <= 0) return null;
    final order = d.qidOrder;
    var lo = 0, hi = order.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final v = d.qids[order[mid]];
      if (v == qid) return entry(order[mid]);
      if (v < qid) {
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return null;
  }

  /// Busca un título concreto (para completar los que se apuntaron sin datos del catálogo).
  CatalogEntry? match(MediaKind kind, String title, int? year) {
    final n = normalizeText(title);
    if (n.isEmpty) return null;
    for (final e in search(title, kind: kind, limit: 20)) {
      if (normalizeText(e.title) != n &&
          normalizeText(e.alt) != n &&
          !e.others.any((o) => normalizeText(o) == n)) {
        continue;
      }
      if (year != null && e.year != null && (e.year! - year).abs() > 1) continue;
      return e;
    }
    return null;
  }
}
