import 'dart:convert';
import 'dart:io';

import 'package:appgenda/catalog.dart';
import 'package:appgenda/genres.dart';
import 'package:appgenda/media.dart';
import 'package:appgenda/media_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('géneros: nombres, máscaras y TMDB', () {
    expect(genreList(genreBit('Drama') | genreBit('Crimen')), ['Crimen', 'Drama']);
    expect(genresFromText(['Fiction, science fiction', 'Space opera']), genreBit('Ciencia ficción'));
    expect(genresFromTmdb([18, 80]), genreBit('Drama') | genreBit('Crimen'));
    expect(genreLabel(0), '');
  });

  test('catálogo: qid y géneros, y filtro por género', () async {
    final c = Catalog();
    await c.loadFromString('f\t1972\tThe Godfather\tEl padrino\tCoppola\t47703\t80\n'
        'f\t1994\tPulp Fiction\t\tTarantino\t104123\t24\n'
        'b\t1969\tThe Godfather\tEl padrino\tPuzo\n');
    final e = c.search('padrino', kind: MediaKind.pelicula).single;
    expect(e.qid, 47703);
    expect(e.genres, 80);
    expect(c.search('godfather').length, 2);
    expect(c.search('fi', genre: genreBit('Comedia')).map((e) => e.title), ['Pulp Fiction']);
    expect(c.search('godfather', genre: genreBit('Comedia')), isEmpty);
    // una sola letra: solo títulos que empiezan por ella
    expect(c.search('p').map((e) => e.title), ['Pulp Fiction']);
    expect(c.search('e').length, 2);
    expect(c.search('f'), isEmpty);
    expect(c.count(MediaKind.pelicula, genre: genreBit('Crimen')), 2);
    expect(c.top(null, 0, 10, genre: genreBit('Drama')).single.title, 'El padrino');
    expect(c.match(MediaKind.libro, 'El padrino', 1969)?.creator, 'Puzo');
    expect(c.match(MediaKind.libro, 'El padrino', 1990), isNull);
  });

  test('catálogo: se encuentra por otros títulos en castellano (España y Latinoamérica)', () async {
    final c = Catalog();
    await c.loadFromString('f\t2010\tInception\t\tChristopher Nolan\t25188\t4096\tOrigen;El origen\n'
        'f\t2001\tOrigin Story\t\tAlguien\t1\t\n'
        'f\t1999\tThe Matrix\tMatrix\tWachowski\t83495\t\n');
    final r = c.search('origen');
    expect(r.first.title, 'Inception', reason: 'coincidencia exacta con un título alternativo');
    expect(r.first.others, ['Origen', 'El origen']);
    expect(c.search('el origen').single.title, 'Inception');
    expect(c.search('inception').single.title, 'Inception');
    expect(c.search('matrix').single.title, 'Matrix');
    expect(c.match(MediaKind.pelicula, 'El origen', 2010)?.qid, 25188);
  });

  test('sinopsis: elige el argumento (solo el principio) o la introducción', () {
    const art = 'El padrino es una película de 1972.\n\n'
        '== Argumento ==\nEn 1945, Vito Corleone celebra la boda de su hija mientras atiende peticiones de favores.\n'
        '=== Subsección ===\nMás detalles del argumento que siguen aquí.\n'
        '== Reparto ==\nMarlon Brando';
    final r = pickSynopsis(art, RegExp(r'^(argumento|sinopsis)$'))!;
    expect(r.$2, isTrue);
    expect(r.$1, contains('Vito Corleone'));
    expect(r.$1, isNot(contains('Marlon')));
    expect(r.$1, isNot(contains('==')));
    final intro = pickSynopsis('Una novela muy conocida de un autor famoso del siglo XX.\n== Historia ==\nx',
        RegExp(r'^(argumento)$'))!;
    expect(intro.$2, isFalse);
    expect(intro.$1, startsWith('Una novela'));
  });

  test('carátulas: agrupa peticiones, usa la imagen de Wikipedia y la guarda en caché', () async {
    final dir = Directory.systemTemp.createTempSync('appgenda_info');
    final calls = <Uri>[];
    var downloads = 0;
    Future<String> fetch(Uri u) async {
      calls.add(u);
      if (u.host == 'www.wikidata.org') {
        return jsonEncode({
          'entities': {
            'Q1': {'sitelinks': {'enwiki': {'title': 'The Godfather'}, 'eswiki': {'title': 'El padrino'}}},
            'Q2': {'sitelinks': {'eswiki': {'title': 'Solo en español'}}},
            'Q3': {'sitelinks': {}},
          }
        });
      }
      if (u.host == 'en.wikipedia.org' && u.queryParameters['prop'] == 'pageimages') {
        return jsonEncode({
          'query': {
            'pages': [
              {'title': 'The Godfather', 'thumbnail': {'source': 'https://upload.example/godfather.jpg'}}
            ]
          }
        });
      }
      if (u.host == 'es.wikipedia.org' && u.queryParameters['prop'] == 'pageimages') {
        return jsonEncode({
          'query': {
            'normalized': [{'from': 'Solo en español', 'to': 'Solo en Español'}],
            'pages': [
              {'title': 'Solo en Español', 'thumbnail': {'source': 'https://upload.example/es.jpg'}}
            ]
          }
        });
      }
      if (u.queryParameters['prop'] == 'extracts') {
        return jsonEncode({
          'query': {
            'pages': [
              {'extract': 'Intro.\n== Argumento ==\nVito Corleone dirige la familia con mano firme durante años.\n== Reparto ==\nBrando'}
            ]
          }
        });
      }
      throw StateError('inesperado $u');
    }

    final svc = MediaInfoService(
        fetch: fetch,
        download: (url) async {
          downloads++;
          return [1, 2, 3];
        },
        cacheDir: () async => dir);
    final r = await Future.wait([
      svc.thumb(1, MediaKind.pelicula),
      svc.thumb(2, MediaKind.pelicula),
      svc.thumb(3, MediaKind.pelicula),
    ]);
    expect(r[0], isNotNull);
    expect(r[1], isNotNull, reason: 'sin artículo en inglés usa el castellano (con título normalizado)');
    expect(r[2], isNull);
    expect(calls.where((u) => u.host == 'www.wikidata.org').length, 1, reason: 'una sola petición para los 3');
    expect(downloads, 2);
    // segunda vez: sin red
    final before = calls.length;
    expect(await svc.thumb(1, MediaKind.pelicula), r[0]);
    final svc2 = MediaInfoService(fetch: fetch, download: (_) async => null, cacheDir: () async => dir);
    expect(await svc2.thumb(1, MediaKind.pelicula), isNotNull, reason: 'queda en la caché del móvil');
    expect(await svc2.thumb(3, MediaKind.pelicula), isNull);
    expect(calls.length, before);

    final info = await svc.info(1, MediaKind.pelicula);
    expect(info!.synopsis, contains('Vito Corleone'));
    expect(info.source, 'Wikipedia');
  });

  test('sin conexión no se rompe y no recuerda el fallo como «sin imagen»', () async {
    final dir = Directory.systemTemp.createTempSync('appgenda_info2');
    final svc = MediaInfoService(
        fetch: (u) async => throw const SocketException('sin red'),
        download: (_) async => null,
        cacheDir: () async => dir);
    expect(await svc.thumb(5, MediaKind.libro), isNull);
    expect(svc.knows(5), isFalse);
    expect(await svc.info(5, MediaKind.libro), isNull);
    expect(File('${dir.path}/ocio_cache/t5.none').existsSync(), isFalse);
  });
}
