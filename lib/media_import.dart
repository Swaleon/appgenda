import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'catalog.dart';
import 'genres.dart';
import 'media.dart';
import 'store.dart';

/// Una fila de una lista para importar.
class ImportRow {
  final String title;
  final int? year;
  final String tag; // hoja o categoría de la lista
  final int genres;
  final bool starred;
  final bool seen;
  final int qid;
  final MediaKind kind;
  const ImportRow(this.title,
      {this.year, this.tag = '', this.genres = 0, this.starred = false, this.seen = false, this.qid = 0, this.kind = MediaKind.pelicula});
}

class ImportResult {
  final int added, already, linked;

  /// Ya estaban pero sin ficha, y ahora se han enlazado al catálogo.
  final int completed;
  const ImportResult(this.added, this.already, this.linked, [this.completed = 0]);
}

/// Nombre de la lista incluida en la app.
const bundledListName = 'Mis 1000 películas pendientes';

/// La lista de películas que venía en tu Excel (convertida y enlazada con Wikidata).
Future<List<ImportRow>> loadBundledList({AssetBundle? bundle}) async {
  final text = await (bundle ?? rootBundle).loadString('assets/lista_1000.json');
  return [
    for (final o in jsonDecode(text) as List)
      ImportRow(
        (o as Map)['t'] as String,
        year: o['y'] as int?,
        tag: (o['l'] ?? '') as String,
        genres: (o['g'] ?? 0) as int,
        starred: (o['h'] ?? 0) == 1,
        seen: (o['v'] ?? 0) == 1,
        qid: (o['q'] ?? 0) as int,
      ),
  ];
}

// ───────────────────────── Leer archivos ─────────────────────────

/// Archivos de un ZIP (los .xlsx lo son). Admite entradas guardadas o comprimidas (deflate).
Map<String, Uint8List> unzip(Uint8List data) {
  final bd = ByteData.sublistView(data);
  // fin del directorio central
  var eocd = -1;
  for (var i = data.length - 22; i >= 0 && i >= data.length - 70000; i--) {
    if (bd.getUint32(i, Endian.little) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw const FormatException('No es un archivo ZIP/XLSX válido');
  final count = bd.getUint16(eocd + 10, Endian.little);
  var p = bd.getUint32(eocd + 16, Endian.little);
  final out = <String, Uint8List>{};
  for (var n = 0; n < count; n++) {
    if (bd.getUint32(p, Endian.little) != 0x02014b50) break;
    final method = bd.getUint16(p + 10, Endian.little);
    final csize = bd.getUint32(p + 20, Endian.little);
    final nameLen = bd.getUint16(p + 28, Endian.little);
    final extraLen = bd.getUint16(p + 30, Endian.little);
    final commentLen = bd.getUint16(p + 32, Endian.little);
    final local = bd.getUint32(p + 42, Endian.little);
    final name = utf8.decode(data.sublist(p + 46, p + 46 + nameLen), allowMalformed: true);
    final lNameLen = bd.getUint16(local + 26, Endian.little);
    final lExtraLen = bd.getUint16(local + 28, Endian.little);
    final start = local + 30 + lNameLen + lExtraLen;
    final raw = data.sublist(start, start + csize);
    if (method == 0) {
      out[name] = raw;
    } else if (method == 8) {
      out[name] = Uint8List.fromList(ZLibDecoder(raw: true).convert(raw));
    }
    p += 46 + nameLen + extraLen + commentLen;
  }
  return out;
}

String _xmlText(String s) => s
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

/// Hojas de un Excel: nombre de la hoja → filas (cada fila, columna → texto).
Map<String, List<Map<String, String>>> readXlsx(Uint8List bytes) {
  final files = unzip(bytes);
  String file(String n) => files[n] == null ? '' : utf8.decode(files[n]!, allowMalformed: true);
  final shared = <String>[
    for (final m in RegExp(r'<si>(.*?)</si>', dotAll: true).allMatches(file('xl/sharedStrings.xml')))
      _xmlText(m.group(1)!),
  ];
  // nombres y archivos de las hojas
  final rels = <String, String>{
    for (final m in RegExp(r'<Relationship[^>]*Id="([^"]+)"[^>]*Target="([^"]+)"').allMatches(file('xl/_rels/workbook.xml.rels')))
      m.group(1)!: m.group(2)!,
  };
  final out = <String, List<Map<String, String>>>{};
  for (final m in RegExp(r'<sheet [^>]*name="([^"]+)"[^>]*r:id="([^"]+)"').allMatches(file('xl/workbook.xml'))) {
    final name = _xmlText(m.group(1)!);
    var target = rels[m.group(2)!] ?? '';
    target = target.startsWith('/') ? target.substring(1) : 'xl/$target';
    final rows = <Map<String, String>>[];
    for (final r in RegExp(r'<row[^>]*>(.*?)</row>', dotAll: true).allMatches(file(target))) {
      final cells = <String, String>{};
      for (final c in RegExp(r'<c ([^>]*?)(?:/>|>(.*?)</c>)', dotAll: true).allMatches(r.group(1)!)) {
        final attrs = c.group(1)!;
        final col = RegExp(r'r="([A-Z]+)').firstMatch(attrs)?.group(1);
        if (col == null) continue;
        final type = RegExp(r't="(\w+)"').firstMatch(attrs)?.group(1);
        final inner = c.group(2) ?? '';
        final v = RegExp(r'<v>(.*?)</v>', dotAll: true).firstMatch(inner)?.group(1);
        String? text;
        if (type == 's' && v != null) {
          final i = int.tryParse(v);
          text = i != null && i < shared.length ? shared[i] : null;
        } else if (type == 'inlineStr') {
          text = _xmlText(inner);
        } else if (v != null) {
          text = _xmlText(v);
        }
        if (text != null) cells[col] = text.trim();
      }
      rows.add(cells);
    }
    out[name] = rows;
  }
  return out;
}

/// Filas de un CSV (separado por comas o punto y coma, con comillas).
List<List<String>> readCsv(String text) {
  final lines = const LineSplitter().convert(text.replaceFirst('﻿', ''));
  if (lines.isEmpty) return const [];
  final sep = lines.first.split(';').length > lines.first.split(',').length ? ';' : ',';
  List<String> parse(String l) {
    final out = <String>[];
    final b = StringBuffer();
    var q = false;
    for (var i = 0; i < l.length; i++) {
      final ch = l[i];
      if (ch == '"') {
        if (q && i + 1 < l.length && l[i + 1] == '"') {
          b.write('"');
          i++;
        } else {
          q = !q;
        }
      } else if (ch == sep && !q) {
        out.add(b.toString().trim());
        b.clear();
      } else {
        b.write(ch);
      }
    }
    out.add(b.toString().trim());
    return out;
  }

  return [for (final l in lines) if (l.trim().isNotEmpty) parse(l)];
}

/// Géneros a partir del nombre de una hoja o categoría en castellano.
int genresFromSpanish(String name) {
  final n = normalizeText(name);
  var m = 0;
  void add(String g) => m |= genreBit(g);
  if (n.contains('drama')) add('Drama');
  if (n.contains('thriller') || n.contains('suspense')) add('Suspense');
  if (n.contains('crimen') || n.contains('policiac')) add('Crimen');
  if (n.contains('comedia')) add('Comedia');
  if (n.contains('ciencia ficcion') || n.contains('sci fi')) add('Ciencia ficción');
  if (n.contains('accion') || n.contains('superheroe')) add('Acción');
  if (n.contains('aventura')) add('Aventura');
  if (n.contains('fantasia') || n.contains('superheroe')) add('Fantasía');
  if (n.contains('animacion')) add('Animación');
  if (n.contains('romance') || n.contains('romantic')) add('Romance');
  if (n.contains('terror') || n.contains('miedo')) add('Terror');
  if (n.contains('belica') || n.contains('guerra')) add('Bélica');
  if (n.contains('historic')) add('Histórica');
  if (n.contains('music')) add('Musical');
  if (n.contains('deporte')) add('Deportes');
  if (n.contains('western') || n.contains('oeste')) add('Western');
  if (n.contains('documental')) add('Documental');
  if (n.contains('misterio')) add('Misterio');
  if (n.contains('biograf')) add('Biografía');
  if (n.contains('infantil') || n.contains('familiar')) add('Infantil y familiar');
  return m;
}

/// Convierte las hojas de un Excel en filas: busca en cada hoja las columnas de título
/// («Película», «Título», «Title»…), año, visto y nota. Las hojas de resumen se ignoran.
List<ImportRow> rowsFromSheets(Map<String, List<Map<String, String>>> sheets) {
  final out = <ImportRow>[];
  for (final e in sheets.entries) {
    final rows = e.value;
    if (rows.isEmpty) continue;
    String? colTitle, colYear, colSeen, colNote, colKind;
    var headerAt = -1;
    for (var i = 0; i < rows.length && i < 5 && headerAt < 0; i++) {
      for (final c in rows[i].entries) {
        final h = normalizeText(c.value);
        if (colTitle == null && RegExp(r'^(pelicula|titulo|title|nombre|libro|serie|obra)$').hasMatch(h)) {
          colTitle = c.key;
        }
        if (colYear == null && RegExp(r'^(ano|year|estreno)$').hasMatch(h)) colYear = c.key;
        if (colSeen == null && RegExp(r'^(vista|visto|leido|leida|seen|hecho)$').hasMatch(h)) colSeen = c.key;
        if (colNote == null && RegExp(r'^(nota|notas|comentario|marca)$').hasMatch(h)) colNote = c.key;
        if (colKind == null && RegExp(r'^(tipo|kind)$').hasMatch(h)) colKind = c.key;
      }
      if (colTitle != null) headerAt = i;
    }
    if (colTitle == null) continue; // p. ej. la hoja «Resumen»
    if (RegExp(r'^(resumen|total|indice|summary)$').hasMatch(normalizeText(e.key))) continue;
    final genre = genresFromSpanish(e.key);
    for (final r in rows.skip(headerAt + 1)) {
      final t = r[colTitle]?.trim() ?? '';
      if (t.isEmpty) continue;
      final seenTxt = normalizeText(r[colSeen] ?? '');
      final kindTxt = normalizeText(r[colKind] ?? '');
      out.add(ImportRow(t,
          year: int.tryParse((r[colYear] ?? '').split('.').first),
          tag: e.key,
          genres: genre,
          starred: (r[colNote] ?? '').trim().isNotEmpty,
          seen: seenTxt == '1' || seenTxt == 'si' || seenTxt == 'x' || seenTxt == 'true',
          kind: kindTxt.contains('libro')
              ? MediaKind.libro
              : kindTxt.contains('serie')
                  ? MediaKind.serie
                  : MediaKind.pelicula));
    }
  }
  return out;
}

/// CSV: primera columna con título y, si hay cabecera, año / visto / nota.
List<ImportRow> rowsFromCsv(String text, String tag) {
  final rows = readCsv(text);
  if (rows.isEmpty) return const [];
  final head = rows.first.map(normalizeText).toList();
  int col(RegExp r) => head.indexWhere((h) => r.hasMatch(h));
  var ti = col(RegExp(r'^(pelicula|titulo|title|nombre|libro|serie)$'));
  final hasHeader = ti >= 0;
  if (!hasHeader) ti = 0;
  final yi = col(RegExp(r'^(ano|year)$'));
  final si = col(RegExp(r'^(vista|visto|leido|seen)$'));
  final ni = col(RegExp(r'^(nota|notas|comentario)$'));
  String at(List<String> r, int i) => i >= 0 && i < r.length ? r[i] : '';
  return [
    for (final r in rows.skip(hasHeader ? 1 : 0))
      if (at(r, ti).isNotEmpty)
        ImportRow(at(r, ti),
            year: int.tryParse(at(r, yi)),
            tag: tag,
            starred: at(r, ni).isNotEmpty,
            seen: ['1', 'si', 'x'].contains(normalizeText(at(r, si)))),
  ];
}

// ───────────────────────── Añadir a la lista ─────────────────────────

/// Añade las filas a Ocio (sin repetir lo que ya tienes) y las enlaza con el catálogo para
/// tener título original, director, géneros y, con internet, carátula y sinopsis.
Future<ImportResult> importRows(Store store, List<ImportRow> rows, String listName, {Catalog? catalog}) async {
  final cat = catalog ?? Catalog.instance;
  await cat.load();
  var added = 0, already = 0, linked = 0;
  final byQid = {for (final m in store.media) if (m.qid > 0) m.qid: m};
  final news = <MediaItem>[];
  final updated = <MediaItem>[];
  for (final r in rows) {
    CatalogEntry? e;
    if (r.qid > 0) e = cat.byQid(r.qid);
    e ??= cat.match(r.kind, r.title, r.year);
    final qid = e?.qid ?? r.qid;
    final existing = (qid > 0 ? byQid[qid] : null) ?? store.findMedia(r.kind, r.title, r.year);
    if (existing != null) {
      already++;
      // Si se importó sin ficha y ahora sí se encuentra, se completa sin duplicarla.
      if (existing.qid == 0 && qid > 0 && e != null && !byQid.containsKey(qid)) {
        existing.qid = qid;
        if (existing.creator.isEmpty) existing.creator = e.creator;
        if (existing.altTitle.isEmpty) {
          existing.altTitle = normalizeText(e.title) != normalizeText(existing.title) ? e.title : e.alt;
        }
        if (existing.year == null) existing.year = e.year;
        if (existing.genres == 0) existing.genres = e.genres;
        if (existing.pages == 0) existing.pages = e.pages;
        byQid[qid] = existing;
        updated.add(existing);
      }
      continue;
    }
    if (qid > 0) linked++;
    final item = MediaItem(
      id: store.newMediaId(),
      kind: r.kind,
      title: r.title,
      altTitle: e == null
          ? ''
          : (normalizeText(e.title) != normalizeText(r.title)
              ? e.title
              : e.alt),
      year: r.year ?? e?.year,
      creator: e?.creator ?? '',
      status: r.seen ? MediaStatus.terminado : MediaStatus.pendiente,
      source: 'lista',
      qid: qid,
      genres: (e?.genres ?? 0) != 0 ? e!.genres : r.genres,
      list: listName,
      pages: e?.pages ?? 0,
      tag: r.tag,
      starred: r.starred,
      finished: r.seen ? DateTime.now() : null,
    );
    news.add(item);
    if (qid > 0) byQid[qid] = item;
    added++;
  }
  await store.saveMediaBatch([...updated, ...news]);
  return ImportResult(added, already, linked, updated.length);
}

/// Hoja para importar una lista: la incluida (tu Excel) o un archivo Excel/CSV.
Future<void> showImportSheet(BuildContext context, Store store) async {
  final cs = Theme.of(context).colorScheme;
  final alreadyBundled = store.media.any((m) => m.list == bundledListName);
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text('Importar una lista', style: Theme.of(c).textTheme.titleMedium),
        ),
        ListTile(
          leading: Icon(Icons.local_movies, color: cs.primary),
          title: const Text(bundledListName),
          subtitle: Text(alreadyBundled
              ? 'Ya importada. Volver a importarla añade las que falten y completa las que no tenían ficha.'
              : '1.000 películas de tu Excel, por géneros, con las que marcaste destacadas.'),
          onTap: () => Navigator.pop(c, 'bundled'),
        ),
        ListTile(
          leading: const Icon(Icons.upload_file),
          title: const Text('Desde un archivo Excel o CSV'),
          subtitle: const Text('Una columna «Película» o «Título» (y, si quieres, «Año», «Vista» y «Nota»). Cada hoja se guarda como etiqueta.'),
          onTap: () => Navigator.pop(c, 'file'),
        ),
      ]),
    ),
  );
  if (choice == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  List<ImportRow> rows;
  String listName;
  try {
    if (choice == 'bundled') {
      rows = await loadBundledList();
      listName = bundledListName;
    } else {
      final f = await FilePicker.pickFile(type: FileType.any);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      final name = f.name;
      listName = name.replaceAll(RegExp(r'\.(xlsx|csv|txt)$', caseSensitive: false), '');
      rows = name.toLowerCase().endsWith('.xlsx')
          ? rowsFromSheets(readXlsx(bytes))
          : rowsFromCsv(utf8.decode(bytes, allowMalformed: true), listName);
    }
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('No se pudo leer el archivo. ¿Es un Excel (.xlsx) o un CSV?')));
    return;
  }
  if (rows.isEmpty) {
    messenger.showSnackBar(const SnackBar(content: Text('No encontré títulos en el archivo')));
    return;
  }
  if (!context.mounted) return;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const AlertDialog(
      content: Row(children: [CircularProgressIndicator(), SizedBox(width: 16), Expanded(child: Text('Importando…'))]),
    ),
  );
  final r = await importRows(store, rows, listName);
  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      duration: const Duration(seconds: 6),
      content: Text('«$listName»: ${r.added} añadidas a Pendientes'
          '${r.already > 0 ? ', ${r.already} ya estaban' : ''}'
          '${r.completed > 0 ? ' (${r.completed} completadas con su ficha)' : ''}.'),
    ));
}
