import 'dart:convert';

import 'package:appgenda/catalog.dart';
import 'package:appgenda/media.dart';
import 'package:appgenda/online_search.dart';
import 'package:flutter_test/flutter_test.dart';

const _sample = '''f\t1972\tThe Godfather\tEl padrino\tFrancis Ford Coppola
f\t1994\tPulp Fiction\t\tQuentin Tarantino
f\t1994\tThe Lion King\tEl rey león\tRoger Allers
f\t1999\tThe Matrix\tMatrix\tLana Wachowski
f\t2004\tThe Godfather\tEl padrino\tDamian Chapa
s\t2008\tBreaking Bad\tBreaking Bad\tVince Gilligan
s\t2011\tGame of Thrones\tJuego de tronos\tDavid Benioff
s\t2016\tStranger Things\t\tThe Duffer Brothers
b\t1605\tDon Quixote\tDon Quijote de la Mancha\tMiguel de Cervantes
b\t1969\tThe Godfather\tEl padrino\tMario Puzo
b\t1967\tOne Hundred Years of Solitude\tCien años de soledad\tGabriel García Márquez
b\t1954\tThe Lord of the Rings\tEl Señor de los Anillos\tJ. R. R. Tolkien
b\t1949\tNineteen Eighty-Four\t1984\tGeorge Orwell
f\t1942\tCasablanca\t\tMichael Curtiz
''';

void main() {
  group('normalizar texto', () {
    test('quita tildes, mayúsculas y signos', () {
      expect(normalizeText('El Señor de los Anillos'), 'el senor de los anillos');
      expect(normalizeText('  ¡Amélie!  (2001) '), 'amelie 2001');
      expect(normalizeText('Cien años de soledad'), 'cien anos de soledad');
      expect(normalizeText('Léon: The Professional'), 'leon the professional');
      expect(normalizeText('Bjørk – Łódź'), 'bjork lodz');
    });
  });

  group('catálogo', () {
    late Catalog c;
    setUp(() async {
      c = Catalog();
      await c.loadFromString(_sample);
    });

    test('carga y cuenta por tipo', () {
      expect(c.ready, isTrue);
      expect(c.size, 14);
      expect(c.sizeOf(MediaKind.pelicula), 6);
      expect(c.sizeOf(MediaKind.serie), 3);
      expect(c.sizeOf(MediaKind.libro), 5);
    });

    test('se busca igual en inglés y en castellano', () {
      expect(c.search('godfather').first.title, 'El padrino');
      expect(c.search('el padrino').first.title, 'El padrino');
      expect(c.search('padrino').length, 3);
      expect(c.search('lion king').single.title, 'El rey león');
      expect(c.search('rey leon').single.alt, 'The Lion King');
      expect(c.search('juego de tronos').single.alt, 'Game of Thrones');
      expect(c.search('game of thrones').single.title, 'Juego de tronos');
    });

    test('ignora tildes y mayúsculas', () {
      expect(c.search('CIEN ANOS DE SOLEDAD').single.creator, 'Gabriel García Márquez');
      expect(c.search('señor anillos').single.kind, MediaKind.libro);
      expect(c.search('senor anillos').single.kind, MediaKind.libro);
      expect(c.search('quijote').single.alt, 'Don Quixote');
    });

    test('busca por autor, director y año', () {
      expect(c.search('tarantino').single.title, 'Pulp Fiction');
      expect(c.search('tolkien').single.kind, MediaKind.libro);
      expect(c.search('puzo').single.year, 1969);
      expect(c.search('1994').map((e) => e.title), containsAll(['Pulp Fiction', 'El rey león']));
      expect(c.search('padrino 1969').single.kind, MediaKind.libro);
    });

    test('filtra por tipo', () {
      final f = c.search('padrino', kind: MediaKind.libro);
      expect(f.single.kind, MediaKind.libro);
      expect(c.search('padrino', kind: MediaKind.serie), isEmpty);
    });

    test('mejores coincidencias primero y por popularidad', () {
      // título exacto antes que coincidencias parciales
      final r = c.search('matrix');
      expect(r.first.title, 'Matrix');
      // dentro del mismo grupo, mantiene el orden del catálogo (más conocido primero)
      final p = c.search('padrino');
      expect(p.first.kind, MediaKind.pelicula);
      expect(p.first.year, 1972);
    });

    test('sin resultados y consultas raras no fallan', () {
      expect(c.search('zzzzzz'), isEmpty);
      expect(c.search(''), isEmpty);
      expect(c.search('   '), isEmpty);
      expect(c.search('!!!'), isEmpty);
      expect(() => c.search('a|b'), returnsNormally);
    });

    test('explorar los más conocidos con paginación', () {
      expect(c.top(null, 0, 3).length, 3);
      expect(c.top(MediaKind.serie, 0, 10).length, 3);
      expect(c.top(MediaKind.serie, 2, 10).length, 1);
      expect(c.top(MediaKind.serie, 3, 10), isEmpty);
      expect(c.top(MediaKind.libro, 0, 100).first.title, 'Don Quijote de la Mancha');
    });

    test('ignora líneas dañadas', () async {
      final d = Catalog();
      await d.loadFromString('x\t1\ta\tb\tc\nf\t2000\tBien\t\tAutor\nroto\nf\t\t\t\t\n\n');
      expect(d.size, 1);
      expect(d.search('bien').single.title, 'Bien');
    });
  });

  group('MediaItem', () {
    test('sobrevive a JSON', () {
      final m = MediaItem(
        id: 3,
        kind: MediaKind.serie,
        title: 'Juego de tronos',
        altTitle: 'Game of Thrones',
        year: 2011,
        creator: 'David Benioff',
        status: MediaStatus.terminado,
        rating: 9,
        review: 'Genial',
        recommendedBy: 'Ana',
        finished: DateTime(2026, 5, 1),
      );
      final b = MediaItem.fromJson(jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>);
      expect(b.title, 'Juego de tronos');
      expect(b.rating, 9);
      expect(b.stars, 4.5);
      expect(b.recommendedBy, 'Ana');
      expect(b.status, MediaStatus.terminado);
      expect(b.finished, DateTime(2026, 5, 1));
    });

    test('textos de estado según el tipo', () {
      expect(statusLabel(MediaKind.libro, MediaStatus.pendiente), 'Por leer');
      expect(statusLabel(MediaKind.serie, MediaStatus.enCurso), 'Viendo');
      expect(statusLabel(MediaKind.pelicula, MediaStatus.terminado), 'Visto');
    });
  });

  group('búsqueda en internet (respuestas simuladas)', () {
    const openLibrary = '''{"numFound":2,"docs":[
      {"author_name":["Miguel de Cervantes Saavedra"],"cover_i":8231856,"first_publish_year":1605,"key":"/works/OL1","title":"Don Quijote"},
      {"author_name":["Vladimir Nabokov","Guy Davenport"],"first_publish_year":1983,"key":"/works/OL2","title":"Lectures on Don Quixote"},
      {"author_name":["Miguel de Cervantes Saavedra"],"first_publish_year":1605,"key":"/works/OL3","title":"don quijote"}]}''';
    const wdSearchEs = '{"search":[{"id":"Q47703"},{"id":"Q1621643"},{"id":"Q243556"},{"id":"Q1139696"}]}';
    const wdSearchEn = '{"search":[{"id":"Q47703"},{"id":"Q5351731"}]}';
    const wdEntities = '''{"entities":{
      "Q47703":{"labels":{"es":{"value":"El padrino"},"en":{"value":"The Godfather"}},
        "descriptions":{"es":{"value":"película estadounidense de 1972 dirigida por Francis Ford Coppola"}},
        "claims":{"P31":[{"mainsnak":{"datavalue":{"value":{"id":"Q11424"}}}}],
                  "P577":[{"mainsnak":{"datavalue":{"value":{"time":"+1972-03-15T00:00:00Z"}}}}]}},
      "Q1621643":{"labels":{"es":{"value":"Miguel Ángel Félix Gallardo"}},"claims":{"P31":[{"mainsnak":{"datavalue":{"value":{"id":"Q5"}}}}]}},
      "Q243556":{"labels":{"es":{"value":"El padrino"},"en":{"value":"The Godfather"}},
        "descriptions":{"es":{"value":"novela de Mario Puzo de 1969"}},
        "claims":{"P31":[{"mainsnak":{"datavalue":{"value":{"id":"Q7725634"}}}}],
                  "P577":[{"mainsnak":{"datavalue":{"value":{"time":"+1969-03-10T00:00:00Z"}}}}]}},
      "Q1139696":{"labels":{"es":{"value":"El padrino"}},"claims":{"P31":[{"mainsnak":{"datavalue":{"value":{"id":"Q7889"}}}}]}},
      "Q5351731":{"labels":{"es":{"value":"El padrino"}},"descriptions":{"es":{"value":"película de 2004"}},
        "claims":{"P31":[{"mainsnak":{"datavalue":{"value":{"id":"Q11424"}}}}],
                  "P577":[{"mainsnak":{"datavalue":{"value":{"time":"+2004-00-00T00:00:00Z"}}}}]}}}}''';
    const tmdb = '''{"results":[
      {"media_type":"movie","title":"El padrino","original_title":"The Godfather","release_date":"1972-03-14","overview":"Una familia mafiosa.","poster_path":"/abc.jpg"},
      {"media_type":"tv","name":"Breaking Bad","original_name":"Breaking Bad","first_air_date":"2008-01-20","overview":"Un profesor de química.","poster_path":null},
      {"media_type":"person","name":"Alguien"}]}''';

    Fetch fake(Map<String, String> byHost, {List<Uri>? log}) => (Uri u) async {
          log?.add(u);
          final r = byHost[u.host];
          if (r == null) throw const OnlineException('sin servicio');
          if (u.host == 'www.wikidata.org') {
            final a = u.queryParameters['action'];
            if (a == 'wbsearchentities') return u.queryParameters['language'] == 'es' ? wdSearchEs : wdSearchEn;
            return wdEntities;
          }
          return r;
        };

    test('libros: Open Library, sin duplicados y con carátula', () async {
      final o = OnlineSearch(fetch: fake({'openlibrary.org': openLibrary}));
      final r = await o.search('quijote', kind: MediaKind.libro);
      expect(r.length, 2); // "don quijote" repetido se descarta
      expect(r.first.title, 'Don Quijote');
      expect(r.first.year, 1605);
      expect(r.first.coverUrl, 'https://covers.openlibrary.org/b/id/8231856-M.jpg');
      expect(r.last.creator, 'Vladimir Nabokov, Guy Davenport');
    });

    test('películas sin clave: Wikidata clasifica y descarta lo que no es', () async {
      final o = OnlineSearch(fetch: fake({'www.wikidata.org': 'x'}));
      final r = await o.search('el padrino', kind: MediaKind.pelicula);
      expect(r.map((e) => e.kind).toSet(), {MediaKind.pelicula});
      expect(r.length, 2); // persona y videojuego fuera; la novela filtrada por tipo
      final godfather = r.firstWhere((e) => e.year == 1972);
      expect(godfather.title, 'El padrino');
      expect(godfather.alt, 'The Godfather');
      expect(godfather.synopsis, contains('Coppola'));
    });

    test('sin filtro de tipo mezcla películas y libros', () async {
      final o = OnlineSearch(fetch: fake({'www.wikidata.org': 'x', 'openlibrary.org': openLibrary}));
      final r = await o.search('padrino');
      expect(r.map((e) => e.kind).toSet(), containsAll([MediaKind.pelicula, MediaKind.libro]));
    });

    test('con clave de TMDB usa TMDB para películas y series', () async {
      final log = <Uri>[];
      final o = OnlineSearch(fetch: fake({'api.themoviedb.org': tmdb}, log: log));
      final r = await o.search('padrino', kind: MediaKind.pelicula, tmdbKey: 'MICLAVE');
      expect(log.single.host, 'api.themoviedb.org');
      expect(log.single.queryParameters['api_key'], 'MICLAVE');
      expect(log.single.queryParameters['language'], 'es-ES');
      expect(r.single.title, 'El padrino');
      expect(r.single.alt, 'The Godfather');
      expect(r.single.coverUrl, 'https://image.tmdb.org/t/p/w342/abc.jpg');
      final all = await OnlineSearch(fetch: fake({'api.themoviedb.org': tmdb}))
          .search('x y', kind: MediaKind.serie, tmdbKey: 'K');
      expect(all.single.kind, MediaKind.serie);
      expect(all.single.coverUrl, isNull);
    });

    test('si falla todo lanza un error claro; si falla solo una fuente, sigue', () async {
      final none = OnlineSearch(fetch: (u) async => throw const OnlineException('No hay conexión a internet.'));
      expect(() => none.search('padrino'), throwsA(isA<OnlineException>()));
      final partial = OnlineSearch(fetch: fake({'openlibrary.org': openLibrary}));
      final r = await partial.search('quijote');
      expect(r, isNotEmpty);
      expect(r.every((e) => e.kind == MediaKind.libro), isTrue);
    });

    test('textos muy cortos no consultan nada', () async {
      final log = <Uri>[];
      final o = OnlineSearch(fetch: fake({'openlibrary.org': openLibrary}, log: log));
      expect(await o.search('a'), isEmpty);
      expect(log, isEmpty);
    });

    test('respuestas raras no rompen', () async {
      final o = OnlineSearch(fetch: (u) async => '{"docs": null, "search": null, "results": null}');
      expect(await o.search('hola', kind: MediaKind.libro), isEmpty);
      final bad = OnlineSearch(fetch: (u) async => 'no es json');
      expect(() => bad.search('hola'), throwsA(isA<Exception>()));
    });
  });
}
