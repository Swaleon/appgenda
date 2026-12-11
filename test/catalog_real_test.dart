import 'dart:io';

import 'package:appgenda/catalog.dart';
import 'package:appgenda/media.dart';
import 'package:flutter_test/flutter_test.dart';

/// Comprueba el catálogo real incluido en la app (assets/catalog.tsv).
void main() {
  final file = File('assets/catalog.tsv');
  late Catalog c;
  late int loadMs;

  setUpAll(() async {
    c = Catalog();
    final text = file.readAsStringSync();
    final sw = Stopwatch()..start();
    await c.loadFromString(text);
    loadMs = sw.elapsedMilliseconds;
  });

  test('es grande: decenas de miles de títulos de los tres tipos', () {
    // ignore: avoid_print
    print('Catálogo: ${c.size} títulos (películas ${c.sizeOf(MediaKind.pelicula)}, '
        'series ${c.sizeOf(MediaKind.serie)}, libros ${c.sizeOf(MediaKind.libro)}); carga $loadMs ms');
    expect(c.size, greaterThan(600000));
    expect(c.sizeOf(MediaKind.pelicula), greaterThan(330000));
    expect(c.sizeOf(MediaKind.serie), greaterThan(70000));
    expect(c.sizeOf(MediaKind.libro), greaterThan(150000));
  });

  String? find(String q, MediaKind kind, {String? contains}) {
    final r = c.search(q, kind: kind, limit: 40);
    for (final e in r) {
      if (contains == null || e.title.toLowerCase().contains(contains) || e.alt.toLowerCase().contains(contains)) {
        return '${e.title}${e.alt.isEmpty ? '' : ' / ${e.alt}'}';
      }
    }
    return null;
  }

  test('títulos famosos, buscándolos en castellano y en inglés', () {
    const films = ['el padrino', 'the godfather', 'pulp fiction', 'titanic', 'matrix', 'el rey leon', 'the lion king',
      'casablanca', 'regreso al futuro', 'back to the future', 'parasite', 'amelie', 'inception', 'origen'];
    for (final q in films) {
      expect(find(q, MediaKind.pelicula), isNotNull, reason: 'película "$q"');
    }
    const series = ['breaking bad', 'juego de tronos', 'game of thrones', 'friends', 'stranger things', 'la casa de papel', 'the office'];
    for (final q in series) {
      expect(find(q, MediaKind.serie), isNotNull, reason: 'serie "$q"');
    }
    const books = ['don quijote', 'cien anos de soledad', 'one hundred years of solitude', 'el senor de los anillos',
      'harry potter', '1984', 'crimen y castigo', 'orgullo y prejuicio', 'el principito'];
    for (final q in books) {
      expect(find(q, MediaKind.libro), isNotNull, reason: 'libro "$q"');
    }
  });

  test('el mismo título aparece con su nombre en castellano cuando existe', () {
    final r = c.search('godfather', kind: MediaKind.pelicula, limit: 25);
    expect(r.any((e) => e.title.toLowerCase() == 'el padrino' && e.alt.toLowerCase() == 'the godfather'), isTrue,
        reason: r.map((e) => '${e.title}/${e.alt}').join(' | '));
    final s = c.search('game of thrones', kind: MediaKind.serie, limit: 25);
    expect(s.any((e) => e.title.toLowerCase() == 'juego de tronos'), isTrue,
        reason: s.map((e) => '${e.title}/${e.alt}').join(' | '));
  });

  test('películas por su título en España o Latinoamérica', () {
    String first(String q) {
      final e = c.search(q, kind: MediaKind.pelicula, limit: 5).first;
      return '${e.title}|${e.alt}|${e.others.join(';')}'.toLowerCase();
    }

    expect(first('origen'), contains('inception'));
    expect(first('el padrino ii'), contains('godfather'));
    expect(first('la naranja mecanica'), contains('clockwork'));
    expect(first('tiburon'), contains('jaws'));
    expect(first('volver al futuro'), contains('back to the future'));
    // hay muchos más títulos con nombre en castellano que antes
    var withEs = 0;
    for (final e in c.top(MediaKind.pelicula, 0, 5000)) {
      if (e.alt.isNotEmpty || e.others.isNotEmpty) withEs++;
    }
    expect(withEs, greaterThan(3200));
  });

  test('buscar es rápido (no bloquea la interfaz)', () {
    final queries = ['a', 'el', 'la casa', 'padrino', 'harry potter', 'zzzz', 'the', 'amor', 'star wars', 'tolkien'];
    final times = <int>[];
    for (final q in queries) {
      final sw = Stopwatch()..start();
      c.search(q);
      times.add(sw.elapsedMilliseconds);
    }
    // ignore: avoid_print
    print('Tiempos de búsqueda (ms, modo depuración): ${times.join(', ')}');
    // en depuración es varias veces más lento que en la app final
    expect(times.reduce((a, b) => a > b ? a : b), lessThan(400));
  });

  test('explorar los más conocidos es inmediato', () {
    final sw = Stopwatch()..start();
    final page = c.top(MediaKind.pelicula, 1000, 40);
    expect(page.length, 40);
    expect(sw.elapsedMilliseconds, lessThan(300)); // en depuración y con otras pruebas en paralelo
  });

  test('géneros: la mayoría de películas conocidas lo tienen y el filtro funciona', () {
    final top = c.top(MediaKind.pelicula, 0, 1000);
    expect(top.where((e) => e.genres != 0).length, greaterThan(800));
    expect(top.where((e) => e.qid > 0).length, 1000);
    final horror = c.top(MediaKind.pelicula, 0, 50, genre: 1 << 8);
    expect(horror.length, 50);
    expect(horror.every((e) => e.genres & (1 << 8) != 0), isTrue);
    final sw = Stopwatch()..start();
    c.search('amor', genre: 1 << 11);
    expect(sw.elapsedMilliseconds, lessThan(400));
  });

  test('no hay títulos vacíos ni con códigos de Wikidata', () {
    for (final e in c.top(null, 0, 2000)) {
      expect(e.title.trim(), isNotEmpty);
      expect(RegExp(r'^Q\d+$').hasMatch(e.title), isFalse);
    }
  });
}
