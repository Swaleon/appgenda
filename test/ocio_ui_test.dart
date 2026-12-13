import 'dart:convert';
import 'dart:io';

import 'package:appgenda/catalog.dart';
import 'package:appgenda/media.dart';
import 'package:appgenda/media_import.dart';
import 'package:appgenda/media_info.dart';
import 'package:appgenda/ocio_add.dart';
import 'package:appgenda/ocio_screen.dart';
import 'package:appgenda/ocio_widgets.dart';
import 'package:appgenda/online_search.dart';
import 'package:appgenda/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

// géneros: Crimen = 16, Drama = 64, Comedia = 8
const _sample = '''f\t1972\tThe Godfather\tEl padrino\tFrancis Ford Coppola\t47703\t80
f\t1994\tPulp Fiction\t\tQuentin Tarantino\t104123\t24
s\t2008\tBreaking Bad\tBreaking Bad\tVince Gilligan\t1079\t80
b\t1605\tDon Quixote\tDon Quijote de la Mancha\tMiguel de Cervantes\t480\t
b\t1969\tThe Godfather\tEl padrino\tMario Puzo
''';

// PNG de 1x1 píxel
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

Future<void> _settle(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Widget _app(Widget home) => MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

Future<Store> _setup(WidgetTester t) async {
  await initializeDateFormatting('es');
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
  final dir = Directory.systemTemp.createTempSync('appgenda_ocio');
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
  m.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
  await t.binding.setSurfaceSize(const Size(380, 800));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final store = Store();
  await t.runAsync(() => store.load());
  await t.runAsync(() => Catalog.instance.loadFromString(_sample));
  // carátulas y sinopsis simuladas: las pruebas nunca salen a internet
  final prev = MediaInfoService.instance;
  MediaInfoService.instance = MediaInfoService(
      fetch: (u) async {
        if (u.host == 'www.wikidata.org') {
          final ids = u.queryParameters['ids']!.split('|');
          return jsonEncode({
            'entities': {
              for (final q in ids) q: {'sitelinks': {'enwiki': {'title': 'T$q'}}}
            }
          });
        }
        if (u.queryParameters['prop'] == 'pageimages') {
          final titles = u.queryParameters['titles']!.split('|');
          return jsonEncode({
            'query': {
              'pages': [
                for (final ti in titles) {'title': ti, 'thumbnail': {'source': 'https://img.example/$ti.png'}}
              ]
            }
          });
        }
        return jsonEncode({
          'query': {
            'pages': [
              {'extract': 'Intro breve.\n== Plot ==\nUna familia poderosa y sus negocios a lo largo de muchos años.'}
            ]
          }
        });
      },
      download: (_) async => _png,
      cacheDir: () async => dir);
  addTearDown(() => MediaInfoService.instance = prev);
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Ocio: buscar en el catálogo, apuntar como visto con nota y verlo en Terminados', (t) async {
    final store = await _setup(t);
    final outer = PageController();
    await t.pumpWidget(_app(Scaffold(
        body: PageView(controller: outer, children: [OcioTab(store: store, outer: outer)]))));
    await _settle(t);

    expect(find.text('Pendientes'), findsOneWidget);
    expect(find.text('Buscar y añadir'), findsOneWidget);

    await t.tap(find.text('Añadir'));
    await _settle(t);
    expect(find.textContaining('Los más conocidos'), findsOneWidget);
    expect(find.textContaining('carátulas y sinopsis'), findsWidgets); // ofrece activarlas
    // filtrar por género: Comedia → solo Pulp Fiction
    await t.dragUntilVisible(find.text('Comedia'), find.byType(ListView).at(1), const Offset(-120, 0));
    await t.ensureVisible(find.text('Comedia'));
    await _settle(t);
    await t.tap(find.text('Comedia'));
    await _settle(t);
    expect(find.text('Pulp Fiction'), findsOneWidget);
    expect(find.text('El padrino'), findsNothing,
        reason: t.widgetList<Text>(find.byType(Text)).map((w) => w.data).join(' | '));
    await t.tap(find.text('Comedia')); // tocarlo otra vez quita el filtro
    await _settle(t);
    expect(find.text('El padrino'), findsWidgets); // el catálogo se ve sin escribir

    // Se busca por el título en inglés y sale el título en castellano
    await t.enterText(find.byType(TextField).first, 'godfather');
    await _settle(t);
    expect(find.text('El padrino'), findsNWidgets(2)); // película y libro
    expect(find.textContaining('The Godfather'), findsWidgets);

    await t.tap(find.byTooltip('Añadir a mi lista').first);
    await _settle(t);
    await t.tap(find.text('Ya lo he visto'));
    await _settle(t);
    // 5 estrellas: tocar el extremo derecho de las estrellas
    final stars = t.getRect(find.byType(StarRating).last);
    await t.tapAt(Offset(stars.right - 3, stars.center.dy));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Tu opinión (opcional)'), 'Una obra maestra');
    await t.enterText(find.widgetWithText(TextField, '¿Quién te lo recomendó? (opcional)'), 'Ana');
    await t.ensureVisible(find.text('Añadir a mi lista').last);
    await _settle(t);
    await t.tap(find.text('Añadir a mi lista').last);
    await _settle(t, 1200);

    expect(store.media.length, 1);
    final m = store.media.single;
    expect(m.title, 'El padrino');
    expect(m.kind, MediaKind.pelicula);
    expect(m.status, MediaStatus.terminado);
    expect(m.rating, 10);
    expect(m.review, 'Una obra maestra');
    expect(m.recommendedBy, 'Ana');
    expect(m.finished, isNotNull);
    expect(m.qid, 47703, reason: 'se guarda el identificador para la carátula y la sinopsis');
    expect(m.genres, 80);
    expect(find.textContaining('añadido'), findsWidgets);
    // ahora el resultado indica que ya está en la lista
    expect(find.text('En tu lista'), findsOneWidget);

    // Volver y comprobar que aparece en Terminados con su nota
    await t.tap(find.byType(BackButton));
    await _settle(t);
    await t.tap(find.text('Terminados'));
    await _settle(t, 800);
    expect(find.text('El padrino'), findsOneWidget);
    expect(find.byType(StarRating), findsWidgets);
    expect(find.textContaining('Una obra maestra'), findsOneWidget);
    expect(find.text('Recomendado por Ana'), findsOneWidget);

    // Detalle: cambiar la nota y el comentario se guarda
    await t.tap(find.text('El padrino'));
    await _settle(t);
    expect(find.text('Carátula y sinopsis'), findsOneWidget); // sin internet, ofrece activarlo
    await t.dragUntilVisible(
        find.text('Mi opinión y comentarios'), find.byType(ListView).last, const Offset(0, -200));
    expect(find.text('Mi opinión y comentarios'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Mi opinión y comentarios'), 'La mejor');
    await _settle(t, 1000);
    expect(store.media.single.review, 'La mejor');
  });

  testWidgets('Ocio: apuntar algo que me han recomendado (manual) y empezarlo', (t) async {
    final store = await _setup(t);
    final outer = PageController();
    await t.pumpWidget(_app(Scaffold(
        body: PageView(controller: outer, children: [OcioTab(store: store, outer: outer)]))));
    await _settle(t);
    await t.tap(find.text('Buscar y añadir'));
    await _settle(t);
    await t.enterText(find.byType(TextField).first, 'serie rara xyz');
    await _settle(t);
    expect(find.textContaining('No hay coincidencias'), findsOneWidget);
    await t.tap(find.textContaining('manualmente'));
    await _settle(t);
    await t.tap(find.text('Serie').last);
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, '¿Quién te lo recomendó? (opcional)'), 'Pablo');
    await t.tap(find.text('Añadir a mi lista').last);
    await _settle(t, 1000);

    expect(store.media.single.title, 'serie rara xyz');
    expect(store.media.single.kind, MediaKind.serie);
    expect(store.media.single.status, MediaStatus.pendiente);
    expect(store.media.single.recommendedBy, 'Pablo');
    expect(store.recommenders, ['Pablo']);

    await t.tap(find.byType(BackButton));
    await _settle(t);
    expect(find.text('Recomendado por Pablo'), findsOneWidget);

    // Pasar a «Viendo» desde el menú de pulsación larga
    await t.longPress(find.text('serie rara xyz'));
    await _settle(t);
    await t.tap(find.text('Pasar a «Viendo»'));
    await _settle(t, 800);
    expect(store.media.single.status, MediaStatus.enCurso);
  });

  testWidgets('Ocio: activar internet pide confirmación y muestra resultados online con carátula', (t) async {
    final store = await _setup(t);
    mediaDownloader = (url) async => _png;
    addTearDown(() => mediaDownloader = httpDownload);
    final online = OnlineSearch(fetch: (u) async => jsonEncode({
          'docs': [
            {'title': 'El Quijote online', 'author_name': ['Cervantes'], 'first_publish_year': 1605, 'cover_i': 7},
          ]
        }));
    await t.pumpWidget(_app(AddMediaScreen(store: store, online: online, initialKind: MediaKind.libro)));
    await _settle(t);

    await t.enterText(find.byType(TextField).first, 'quijote');
    await _settle(t);
    expect(find.text('¿No lo encuentras?'), findsOneWidget);
    expect(store.onlineSearch, isFalse);
    await t.tap(find.text('Activar'));
    await _settle(t);
    expect(find.text('Carátulas, sinopsis y más títulos'), findsOneWidget); // diálogo de aviso
    expect(find.textContaining('Solo se envía el texto que buscas'), findsOneWidget);
    await t.tap(find.text('Activar').last);
    await _settle(t, 1500);
    expect(store.onlineSearch, isTrue);
    expect(find.text('Resultados de internet'), findsOneWidget);
    expect(find.text('El Quijote online'), findsOneWidget);

    await t.tap(find.byTooltip('Añadir a mi lista').last);
    await _settle(t);
    await t.tap(find.text('Añadir a mi lista').last);
    await _settle(t, 1500);
    final m = store.media.single;
    expect(m.title, 'El Quijote online');
    expect(m.source, 'online');
    expect(m.cover, isNotNull, reason: 'la carátula se descarga y se guarda en el móvil');
    expect(File(store.coverPath(m.cover!)).existsSync(), isTrue);
  });

  testWidgets('Ocio: un fallo de internet se explica y se puede reintentar', (t) async {
    final store = await _setup(t);
    await t.runAsync(() => store.setOnline(true));
    var calls = 0;
    final online = OnlineSearch(fetch: (u) async {
      calls++;
      throw const OnlineException('No hay conexión a internet.');
    });
    await t.pumpWidget(_app(AddMediaScreen(store: store, online: online)));
    await _settle(t);
    await t.enterText(find.byType(TextField).first, 'matrix');
    await _settle(t, 1500);
    expect(find.text('No hay conexión a internet.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(calls, greaterThan(0));
    // el catálogo sigue funcionando aunque falle internet
    await t.enterText(find.byType(TextField).first, 'pulp');
    await _settle(t, 1500);
    expect(find.text('Pulp Fiction'), findsWidgets);
  });

  testWidgets('Deslizar dentro de Ocio recorre sus secciones y luego pasa a la pestaña siguiente', (t) async {
    final store = await _setup(t);
    final outer = PageController(initialPage: 1);
    await t.pumpWidget(_app(Scaffold(
      body: PageView(controller: outer, children: [
        const Center(child: Text('Pestaña anterior')),
        OcioTab(store: store, outer: outer),
        const Center(child: Text('Pestaña siguiente')),
      ]),
    )));
    await _settle(t);

    final inner = find.descendant(of: find.byType(OcioTab), matching: find.byType(PageView));
    Future<void> swipe(double dx) async {
      await t.drag(inner, Offset(dx, 0));
      await _settle(t, 700);
    }

    Text sel() => t.widget<Text>(find
        .descendant(of: find.byType(OcioTab), matching: find.text('Pendientes'))
        .first);
    expect(sel(), isNotNull);
    expect(outer.page, closeTo(1, .02), reason: 'paso 1');
    await swipe(-300); // Pendientes → En curso
    expect(outer.page, closeTo(1, .02), reason: 'paso 2');
    await swipe(-300); // En curso → Terminados
    expect(outer.page, closeTo(1, .02), reason: 'paso 3');
    await swipe(-300); // Terminados → Ranking
    expect(outer.page, closeTo(1, .02), reason: 'paso 3b');
    await swipe(-300); // Ranking → Recomendadas
    expect(outer.page, closeTo(1, .02), reason: 'paso 3c');
    await swipe(-300); // se acaba Ocio → pestaña siguiente
    expect(outer.page, closeTo(2, .02), reason: 'paso 4');
    expect(find.text('Pestaña siguiente'), findsOneWidget);

    // y de vuelta: se vuelve a Ocio y se recorre al revés
    await t.drag(find.byType(PageView).first, const Offset(300, 0));
    await _settle(t, 700);
    expect(outer.page, closeTo(1, .02), reason: 'paso 5');
    // deja que la pestaña termine de asentarse antes del siguiente gesto
    await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    await swipe(300); // Recomendadas → Ranking
    await swipe(300); // Ranking → Terminados
    await swipe(300); // Terminados → En curso
    await swipe(300); // En curso → Pendientes
    expect(outer.page, closeTo(1, .02), reason: 'paso 6');
    await swipe(300); // primera sección → pestaña anterior
    expect(outer.page, closeTo(0, .02), reason: 'paso 7');
  });

  testWidgets('Recomendadas: la lista del Excel va aparte, se busca, se añade y sale de Pendientes', (t) async {
    final store = await _setup(t);
    // como si se hubiera importado en la 1.14: una sin tocar y otra ya valorada
    await t.runAsync(() => importRows(
        store,
        const [ImportRow('Cinema Paradiso', year: 1988, tag: 'Drama'), ImportRow('Gran Torino', year: 2008, tag: 'Drama')],
        bundledListName));
    store.media.firstWhere((m) => m.title == 'Gran Torino').rating = 8;
    expect(store.media.length, 2);
    final outer = PageController();
    await t.pumpWidget(_app(Scaffold(
        body: PageView(controller: outer, children: [OcioTab(store: store, outer: outer)]))));
    for (var i = 0; i < 30 && store.media.length > 1; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(store.media.map((m) => m.title), ['Gran Torino'], reason: 'la que no se tocó sale de Pendientes');
    expect(find.textContaining('Recomendadas'), findsWidgets);

    await t.tap(find.text('Recomendadas'));
    for (var i = 0; i < 40 && find.textContaining('películas recomendadas').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('1000 películas recomendadas'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Buscar en las recomendadas'), 'cinema paradiso');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Cinema Paradiso'), findsOneWidget);
    await t.tap(find.byTooltip('Añadir a pendientes'));
    for (var i = 0; i < 30 && store.media.length < 2; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    final added = store.media.firstWhere((m) => m.title == 'Cinema Paradiso');
    expect(added.status, MediaStatus.pendiente);
    expect(added.list, isEmpty, reason: 'añadida a mano: no vuelve a quitarse');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Añadir a pendientes'), findsNothing);
    await t.pump(const Duration(seconds: 7));
  });

  testWidgets('Ranking: ordena lo terminado por nota, con empates y filtro por género', (t) async {
    final store = await _setup(t);
    MediaItem mk(String title, int rating, int genres, {MediaStatus st = MediaStatus.terminado}) => MediaItem(
        id: store.newMediaId(), kind: MediaKind.pelicula, title: title, status: st, rating: rating,
        genres: genres, finished: DateTime(2026, 1, 1));
    await t.runAsync(() async {
      await store.saveMedia(mk('Buena', 8, 64));
      await store.saveMedia(mk('Obra maestra', 10, 16));
      await store.saveMedia(mk('Empate', 8, 8));
      await store.saveMedia(mk('Sin nota', 0, 64));
      await store.saveMedia(mk('Pendiente top', 0, 64, st: MediaStatus.pendiente));
    });
    final outer = PageController();
    await t.pumpWidget(_app(Scaffold(
        body: PageView(controller: outer, children: [OcioTab(store: store, outer: outer)]))));
    await _settle(t);
    await t.tap(find.text('Ranking'));
    await _settle(t, 800);
    expect(find.textContaining('3 valorados'), findsOneWidget);
    expect(find.textContaining('1 sin nota'), findsOneWidget);
    final y1 = t.getTopLeft(find.text('Obra maestra')).dy;
    final y2 = t.getTopLeft(find.text('Buena')).dy;
    final y3 = t.getTopLeft(find.text('Empate')).dy;
    expect(y1 < y2 && y1 < y3, isTrue, reason: 'la mejor nota va primero');
    expect(find.text('Sin nota'), findsNothing);
    expect(find.text('Pendiente top'), findsNothing);
    // empate: dos con la posición 2
    final badges = t.widgetList<RankBadge>(find.byType(RankBadge)).map((b) => b.position).toList();
    expect(badges, [1, 2, 2]);
    // filtrar por género desde el menú
    await t.tap(find.byTooltip('Ordenar y filtrar'));
    await _settle(t);
    await t.tap(find.text('Drama').last);
    await _settle(t, 800);
    expect(find.text('Buena'), findsOneWidget);
    expect(find.text('Obra maestra'), findsNothing);
  });

  testWidgets('Al activar internet en el catálogo aparecen las carátulas sin tener que desplazarse', (t) async {
    final store = await _setup(t);
    await t.pumpWidget(_app(AddMediaScreen(store: store)));
    await _settle(t);
    Finder imgs() => find.descendant(of: find.byType(RemoteCover), matching: find.byType(Image));
    expect(imgs(), findsNothing);
    await t.tap(find.text('Activar'));
    await _settle(t);
    await t.tap(find.text('Activar').last);
    await _settle(t, 1500);
    expect(store.onlineSearch, isTrue);
    for (var i = 0; i < 30 && imgs().evaluate().isEmpty; i++) {
      await _settle(t, 200); // descarga simulada con E/S real del disco
    }
    expect(imgs(), findsWidgets);
    // la ficha al tocar un título muestra la sinopsis
    await t.tap(find.text('El padrino').first);
    await _settle(t, 1500);
    expect(find.text('Sinopsis'), findsOneWidget);
    expect(find.textContaining('Una familia poderosa'), findsOneWidget);
  });

  testWidgets('Películas: marcar como vista en compañía, con quién, y filtrar por ello', (t) async {
    final store = await _setup(t);
    await t.runAsync(() async {
      await store.saveMedia(MediaItem(id: store.newMediaId(), kind: MediaKind.pelicula, title: 'Película de cine'));
      await store.saveMedia(MediaItem(
          id: store.newMediaId(), kind: MediaKind.pelicula, title: 'Película sola',
          status: MediaStatus.terminado, company: 1, finished: DateTime(2026, 1, 1)));
      await store.saveMedia(MediaItem(id: store.newMediaId(), kind: MediaKind.libro, title: 'Un libro'));
    });
    final outer = PageController();
    await t.pumpWidget(_app(Scaffold(
        body: PageView(controller: outer, children: [OcioTab(store: store, outer: outer)]))));
    await _settle(t);

    // marcar la película como vista: pregunta con quién
    final card = find.ancestor(of: find.text('Película de cine'), matching: find.byType(MediaCard));
    await t.tap(find.descendant(of: card, matching: find.byTooltip('Marcar como visto')));
    await _settle(t);
    expect(find.text('¿Cómo la has visto?'), findsOneWidget);
    await t.tap(find.text('En compañía'));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, '¿Con quién? (opcional)'), 'Ana, Pablo');
    await _settle(t);
    await t.tap(find.text('Guardar'));
    await _settle(t, 1000);
    final m = store.media.firstWhere((x) => x.title == 'Película de cine');
    expect(m.status, MediaStatus.terminado);
    expect(m.company, 2);
    expect(m.withNames, ['Ana', 'Pablo']);
    expect(store.companions, containsAll(['Ana', 'Pablo']));

    // en Terminados se ve con quién
    await t.tap(find.text('Terminados'));
    await _settle(t, 800);
    expect(find.text('Vista con Ana y Pablo'), findsOneWidget);
    expect(find.text('Vista a solas'), findsOneWidget);

    // filtrar: vistas con Pablo
    await t.tap(find.byTooltip('Ordenar y filtrar'));
    await _settle(t);
    await t.tap(find.text('Pablo').last);
    await _settle(t, 800);
    expect(find.text('Película de cine'), findsOneWidget);
    expect(find.text('Película sola'), findsNothing);
    expect(find.text('Vistas con Pablo'), findsOneWidget);

    // los libros no preguntan con quién
    await t.tap(find.byTooltip('Ordenar y filtrar'));
    await _settle(t);
    await t.tap(find.text('Cualquiera')); // quitar filtro
    await _settle(t);
    await t.tap(find.text('Pendientes'));
    await _settle(t, 800);
    final bookCard = find.ancestor(of: find.text('Un libro'), matching: find.byType(MediaCard));
    await t.tap(find.descendant(of: bookCard, matching: find.byTooltip('Marcar como leído')));
    await _settle(t);
    expect(find.text('¿Cómo la has visto?'), findsNothing);
  });

  test('nombres de compañía: separar y unir', () {
    expect(splitNames('Ana, Pablo y Luis; ana'), ['Ana', 'Pablo', 'Luis']);
    expect(joinNames(['Ana']), 'Ana');
    expect(joinNames(['Ana', 'Pablo', 'Luis']), 'Ana, Pablo y Luis');
    final m = MediaItem(id: 1, kind: MediaKind.libro, title: 'x', company: 2, watchedWith: 'Ana');
    expect(m.companyText, '', reason: 'en libros no se muestra');
  });
}
