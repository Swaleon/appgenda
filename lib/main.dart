import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:table_calendar/table_calendar.dart';

import 'edit_screen.dart';
import 'models.dart';
import 'notes_screen.dart';
import 'debts.dart';
import 'debts_screen.dart';
import 'media.dart';
import 'ocio_screen.dart';
import 'ocio_settings.dart';
import 'notifications.dart';
import 'session_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'training_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  await Notifier.init();
  final store = Store();
  await store.load();
  runApp(AgendaApp(store: store));
}

class AgendaApp extends StatelessWidget {
  final Store store;
  const AgendaApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = paletteById(store.paletteId);
        return MaterialApp(
          title: 'Appgenda',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(p, Brightness.light),
          darkTheme: buildTheme(p, Brightness.dark),
          themeMode: store.themeMode,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: HomeScreen(store: store),
          builder: (context, child) => SystemBarsGuard(child: child!),
        );
      },
    );
  }
}

/// Coloca toda la app (pantallas, hojas inferiores y diálogos) por encima de los
/// botones de navegación de Android, que en Android 15+ se dibujan sobre la app.
/// Con el teclado abierto Android ya no reserva ese hueco, así que no se suma dos veces.
class SystemBarsGuard extends StatelessWidget {
  final Widget child;
  const SystemBarsGuard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final pad = mq.padding;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: Padding(
        padding: EdgeInsets.only(left: pad.left, right: pad.right, bottom: pad.bottom),
        child: MediaQuery(
          data: mq
              .removePadding(removeLeft: true, removeRight: true, removeBottom: true)
              .removeViewPadding(removeLeft: true, removeRight: true, removeBottom: true),
          child: child,
        ),
      ),
    );
  }
}

String _cap(String s) => toBeginningOfSentenceCase(s);

/// Pestañas de la app (se pueden ocultar desde Ajustes, salvo «Hoy»).
class AppTab {
  final String id;
  final String title;
  final IconData icon, selectedIcon;
  final String hint;
  const AppTab(this.id, this.title, this.icon, this.selectedIcon, this.hint);
}

const allTabs = [
  AppTab('hoy', 'Hoy', Icons.today_outlined, Icons.today, 'Lo de hoy, siempre visible'),
  AppTab('calendario', 'Calendario', Icons.calendar_month_outlined, Icons.calendar_month, 'Vista por meses y semanas'),
  AppTab('entrenamiento', 'Entrenamiento', Icons.fitness_center_outlined, Icons.fitness_center,
      'Sesiones, cuerpo 3D, metas y progreso'),
  AppTab('rutinas', 'Rutinas', Icons.autorenew, Icons.autorenew, 'Lo que se repite: medicamentos, hábitos…'),
  AppTab('eventos', 'Eventos', Icons.event_outlined, Icons.event, 'Cumpleaños, citas y fechas importantes'),
  AppTab('ocio', 'Ocio', Icons.local_movies_outlined, Icons.local_movies, 'Películas, series y libros'),
  AppTab('cuentas', 'Cuentas', Icons.account_balance_wallet_outlined, Icons.account_balance_wallet,
      'Dinero que te deben y que debes'),
  AppTab('notas', 'Notas', Icons.sticky_note_2_outlined, Icons.sticky_note_2, 'Notas escritas y de voz'),
];

List<AppTab> visibleTabs(Store store) =>
    [for (final t in allTabs) if (t.id == 'hoy' || !store.hiddenTabs.contains(t.id)) t];

typedef OpenFn = void Function(DateTime day, {Entry? entry, Kind kind});

class HomeScreen extends StatefulWidget {
  final Store store;
  const HomeScreen({super.key, required this.store});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _ocioKey = GlobalKey<OcioTabState>();
  int _tab = 0;
  final _pages = PageController();
  DateTime _selected = dateOnly(DateTime.now());

  void _goToId(String id) {
    final i = visibleTabs(store).indexWhere((t) => t.id == id);
    if (i >= 0) _goTo(i);
  }

  void _goTo(int i) {
    setState(() => _tab = i);
    _pages.animateToPage(i,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Notifier.requestPermissions();
      final rec = store.recoveredFrom;
      if (rec != null && mounted) {
        store.recoveredFrom = null;
        showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            icon: const Icon(Icons.healing),
            title: const Text('Datos recuperados'),
            content: Text('El archivo de datos estaba dañado y se ha recuperado la copia automática del '
                '${DateFormat("d 'de' MMMM", 'es').format(rec)}. Lo apuntado después de esa fecha puede faltar.'),
            actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendido'))],
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) setState(() {});
  }

  void _open(DateTime day, {Entry? entry, Kind kind = Kind.tarea}) =>
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => EditScreen(
                  store: store,
                  entry: entry,
                  initialDate: day,
                  initialKind: kind)));

  /// Hoja para elegir qué crear: más claro que un formulario genérico.
  void _addSheet() {
    final day = visibleTabs(store)[_tab.clamp(0, visibleTabs(store).length - 1)].id == 'calendario'
        ? _selected
        : dateOnly(DateTime.now());
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) {
        final cs = Theme.of(c).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('¿Qué quieres añadir?',
                  style: Theme.of(c).textTheme.titleMedium),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.5,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final k in Kind.values)
                    _AddOption(
                      icon: kindIcons[k]!,
                      label: kindLabels[k]!,
                      hint: kindHints[k]!,
                      color: kindColor(cs, k.index),
                      onTap: () {
                        Navigator.pop(c);
                        _open(day, kind: k);
                      },
                    ),
                  _AddOption(
                    icon: Icons.sticky_note_2_outlined,
                    label: 'Nota / idea',
                    hint: 'Sin fecha: ideas y objetivos',
                    color: cs.primary,
                    onTap: () {
                      Navigator.pop(c);
                      openNote(context, store, null);
                    },
                  ),
                  _AddOption(
                    icon: Icons.mic,
                    label: 'Nota de voz',
                    hint: 'Graba y guarda al momento',
                    color: cs.error,
                    onTap: () async {
                      Navigator.pop(c);
                      final n = await recordVoiceNote(context, store);
                      if (n != null && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: const Text('Nota de voz guardada en Notas'),
                          action: SnackBarAction(
                              label: 'Ver', onPressed: () => _goToId('notas')),
                        ));
                      }
                    },
                  ),
                ],
              ),
            ]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final tabs = visibleTabs(store);
        if (_tab >= tabs.length) {
          // se ha ocultado la pestaña en la que estabas
          _tab = tabs.length - 1;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_pages.hasClients) _pages.jumpToPage(_tab);
          });
        }
        final current = tabs[_tab].id;
        Widget page(String id) => switch (id) {
              'calendario' => _CalendarTab(
                  store: store,
                  selected: _selected,
                  onSelect: (d) => setState(() => _selected = d),
                  onOpen: _open,
                ),
              'entrenamiento' => TrainingTab(store: store),
              'rutinas' => _RoutinesTab(store: store, onOpen: _open),
              'eventos' => _EventsTab(store: store, onOpen: _open),
              'ocio' => OcioTab(key: _ocioKey, store: store, outer: _pages, showFab: false),
              'cuentas' => DebtsTab(store: store, showFab: false),
              'notas' => NotesTab(store: store),
              _ => _TodayTab(store: store, onOpen: _open, onGoTo: _goToId),
            };
        return Scaffold(
          appBar: AppBar(
            flexibleSpace: store.gradients ? const _AppBarGradient() : null,
            title: Text(tabs[_tab].title),
            actions: [
              IconButton(
                  icon: const Icon(Icons.search),
                  tooltip: 'Buscar',
                  onPressed: () => showSearch(
                      context: context, delegate: _Search(store, _open))),
              IconButton(
                  icon: const Icon(Icons.palette_outlined),
                  tooltip: 'Ajustes',
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => SettingsScreen(store: store)))),
            ],
          ),
          // Se puede deslizar entre pestañas o tocar la barra inferior.
          body: PageView(
            controller: _pages,
            onPageChanged: (i) => setState(() => _tab = i),
            children: [
              for (final t in tabs) _KeepAlive(page(t.id), key: ValueKey('tab-${t.id}')),
            ],
          ),
          floatingActionButton: switch (current) {
            'ocio' => FloatingActionButton.extended(
                onPressed: () => _ocioKey.currentState?.openAdd(),
                icon: const Icon(Icons.add),
                label: const Text('Añadir'),
              ),
            'cuentas' => FloatingActionButton.extended(
                onPressed: () => showDebtSheet(context, store),
                icon: const Icon(Icons.add),
                label: const Text('Apuntar'),
              ),
            'notas' => FloatingActionButton.extended(
                onPressed: () => openNote(context, store, null),
                icon: const Icon(Icons.edit_note),
                label: const Text('Nota'),
              ),
            'entrenamiento' => FloatingActionButton.extended(
                onPressed: () => _open(dateOnly(DateTime.now()), kind: Kind.entrenamiento),
                icon: const Icon(Icons.event_repeat),
                label: const Text('Programar'),
              ),
            _ => FloatingActionButton.extended(
                onPressed: _addSheet,
                icon: const Icon(Icons.add),
                label: const Text('Añadir'),
              ),
          },
          bottomNavigationBar: _BottomBar(
            gradient: store.gradients,
            selected: _tab,
            onTap: _goTo,
            items: [
              for (final t in tabs) _BarItem(t.icon, t.selectedIcon, t.title),
            ],
          ),
        );
      },
    );
  }
}

// ───────────────────────── Elementos comunes ─────────────────────────

class _OccTile extends StatelessWidget {
  final Store store;
  final Occurrence o;
  final OpenFn onOpen;
  final bool showDate;
  const _OccTile(
      {required this.store,
      required this.o,
      required this.onOpen,
      this.showDate = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final e = o.entry;
    final done = o.done;
    final color = kindColor(cs, e.kind.index);
    final checkable = e.kind != Kind.evento;
    final streak = e.repeats && e.kind != Kind.evento ? e.streak() : 0;
    final sub = [
      if (showDate) _cap(DateFormat('EEE d MMM', 'es').format(o.day)),
      if (o.timeLabel != null) o.timeLabel!,
      if (e.kind == Kind.medicamento && e.dose.isNotEmpty) e.dose,
      if (e.kind == Kind.entrenamiento) ...[
        if (e.category.isNotEmpty) e.category,
        if (e.duration != null) '${e.duration} min',
        if (e.plan.isNotEmpty) '${e.plan.length} ejercicios',
      ],
      if (e.remind != null) '🔔',
      if (streak > 1) '🔥 $streak',
    ].join(' · ');
    final lowStock =
        e.kind == Kind.medicamento && e.stock != null && e.stock! <= 5;

    final tile = Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: done ? cs.surfaceContainerLow : color.withValues(alpha: .10),
      child: ListTile(
        leading: checkable
            ? IconButton(
                tooltip: done ? 'Desmarcar' : 'Marcar como hecho',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  final wasDone = o.done;
                  store.toggle(o);
                  // un entrenamiento marcado como hecho: ofrecer apuntar sus ejercicios
                  if (!wasDone && e.kind == Kind.entrenamiento) {
                    ScaffoldMessenger.of(context)
                      ..clearSnackBars()
                      ..showSnackBar(SnackBar(
                        content: Text('«${e.title}» hecho'),
                        action: SnackBarAction(
                          label: 'Apuntar ejercicios',
                          onPressed: () => logPastWorkout(context, store, entry: e, day: o.day),
                        ),
                      ));
                  }
                },
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    done ? Icons.check_circle : e.icon,
                    key: ValueKey(done),
                    color: done ? cs.outline : color,
                  ),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(e.icon, color: color)),
        title: Text(
          e.title,
          style: TextStyle(
            decoration: done ? TextDecoration.lineThrough : null,
            color: done ? cs.outline : null,
            fontWeight: e.priority == 1 ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        subtitle: sub.isEmpty && e.notes.isEmpty && !lowStock
            ? null
            : Text.rich(TextSpan(children: [
                TextSpan(text: sub),
                if (lowStock)
                  TextSpan(
                      text: '${sub.isEmpty ? '' : '\n'}Quedan ${e.stock}',
                      style: TextStyle(
                          color: cs.error, fontWeight: FontWeight.bold)),
                if (e.notes.isNotEmpty)
                  TextSpan(text: '\n${e.notes}'),
              ]), maxLines: 3, overflow: TextOverflow.ellipsis),
        trailing: e.kind == Kind.entrenamiento &&
                !done &&
                dateOnly(o.day) == dateOnly(DateTime.now())
            ? FilledButton.tonal(
                style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact),
                onPressed: () =>
                    startWorkout(context, store, entry: e, day: o.day),
                child: const Text('Empezar'),
              )
            : e.priority == 1
                ? Icon(Icons.flag, color: cs.error, size: 20)
                : null,
        onTap: () => onOpen(o.day, entry: e),
      ),
    );

    return tile;
  }
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Empty(this.icon, this.text);
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.outline;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: c.withValues(alpha: .5)),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: c)),
        ]),
      ),
    );
  }
}

/// Tarjeta de bienvenida con lo básico para moverse por la app (se cierra para siempre).
class _WelcomeCard extends StatelessWidget {
  final Store store;
  const _WelcomeCard({required this.store});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget tip(IconData i, String t) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 18, color: cs.onPrimaryContainer),
            const SizedBox(width: 8),
            Expanded(child: Text(t, style: TextStyle(color: cs.onPrimaryContainer))),
          ]),
        );
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      color: cs.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('¡Bienvenido a tu agenda!',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: cs.onPrimaryContainer)),
            ),
          ]),
          tip(Icons.swipe, 'Desliza a los lados para cambiar de pestaña.'),
          tip(Icons.add_circle_outline, 'El botón de abajo a la derecha añade cosas en cada pestaña.'),
          tip(Icons.touch_app_outlined, 'Mantén pulsado un elemento para ver más opciones.'),
          tip(Icons.search, 'La lupa busca en todo: agenda, notas, ocio y cuentas.'),
          tip(Icons.palette_outlined, 'En Ajustes eliges colores, ocultas pestañas y haces copias de seguridad.'),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: store.dismissWelcome, child: const Text('Entendido')),
          ),
        ]),
      ),
    );
  }
}

/// De un vistazo: lo más útil del resto de pestañas (cuentas, lo que estás viendo, próximo evento).
class _Glance extends StatelessWidget {
  final Store store;
  final void Function(String tabId)? onGoTo;
  const _Glance({required this.store, this.onGoTo});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hidden = store.hiddenTabs;
    final chips = <Widget>[];
    Widget chip(IconData icon, String text, String tab, {Color? color}) => ActionChip(
          avatar: Icon(icon, size: 18, color: color),
          label: Text(text, overflow: TextOverflow.ellipsis),
          onPressed: onGoTo == null ? null : () => onGoTo!(tab),
        );
    // próximo evento (dos semanas)
    if (!hidden.contains('eventos')) {
      final today = dateOnly(DateTime.now());
      for (var i = 1; i <= 14; i++) {
        final d = today.add(Duration(days: i));
        final ev = store.forDay(d).where((o) => o.entry.kind == Kind.evento).toList();
        if (ev.isNotEmpty) {
          final when = i == 1 ? 'mañana' : 'en $i días';
          chips.add(chip(Icons.event, '${ev.first.entry.title} $when', 'eventos', color: cs.secondary));
          break;
        }
      }
    }
    if (!hidden.contains('cuentas') && store.debts.isNotEmpty) {
      final bs = balances(store.debts);
      final owed = bs.where((b) => b.cents > 0).fold(0, (a, b) => a + b.cents);
      final owe = bs.where((b) => b.cents < 0).fold(0, (a, b) => a - b.cents);
      if (owed > 0) chips.add(chip(Icons.call_received, 'Te deben ${fmtMoney(owed)}', 'cuentas', color: debtColor(context, 1)));
      if (owe > 0) chips.add(chip(Icons.call_made, 'Debes ${fmtMoney(owe)}', 'cuentas', color: debtColor(context, -1)));
    }
    if (!hidden.contains('ocio')) {
      final now = store.media.where((m) => m.status == MediaStatus.enCurso).toList();
      if (now.isNotEmpty) {
        final m = now.first;
        final verb = m.kind == MediaKind.libro ? 'Leyendo' : 'Viendo';
        chips.add(chip(kindIconsMedia[m.kind]!, '$verb: ${m.title}', 'ocio', color: cs.tertiary));
      }
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final c in chips) ConstrainedBox(constraints: const BoxConstraints(maxWidth: 320), child: c),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? color;
  const _Header(this.text, this.icon, {this.color});
  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Row(children: [
        Icon(icon, size: 18, color: c),
        const SizedBox(width: 8),
        Flexible(
          child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.bold)),
        ),
      ]),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final double? progress;
  final Color color;
  const _StatCard(
      {required this.icon,
      required this.value,
      required this.label,
      required this.color,
      this.progress});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        color: color.withValues(alpha: .12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: color, size: 20),
              const Spacer(),
              Text(value,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold, color: color)),
            ]),
            const SizedBox(height: 6),
            if (progress != null)
              LinearProgressIndicator(
                value: progress,
                color: color,
                backgroundColor: color.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(4),
              ),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}

// ───────────────────────── Hoy ─────────────────────────

class _TodayTab extends StatelessWidget {
  final Store store;
  final OpenFn onOpen;
  final void Function(String tabId)? onGoTo;
  const _TodayTab({required this.store, required this.onOpen, this.onGoTo});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 6) return 'Buenas noches';
    if (h < 13) return 'Buenos días';
    if (h < 21) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final today = dateOnly(DateTime.now());
    final items = store.forDay(today);
    final overdue = store.overdue();
    final meds = items.where((o) => o.entry.kind == Kind.medicamento).toList();
    final workouts =
        items.where((o) => o.entry.kind == Kind.entrenamiento).toList();
    final agenda = items
        .where((o) =>
            o.entry.kind == Kind.tarea || o.entry.kind == Kind.evento)
        .toList();
    final checkable = items.where((o) => o.entry.kind != Kind.evento).toList();
    final doneCount = checkable.where((o) => o.done).length;
    final (wDone, wPlanned) = store.weekWorkouts();
    final low = store.lowStock();

    Widget tiles(List<Occurrence> l) => Column(children: [
          for (final o in l) _OccTile(store: store, o: o, onOpen: onOpen),
        ]);

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_greeting(),
                style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600)),
            Text(_cap(DateFormat("EEEE d 'de' MMMM", 'es').format(today)),
                style: Theme.of(context).textTheme.headlineSmall),
          ]),
        ),
        if (checkable.isNotEmpty || wPlanned > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              if (checkable.isNotEmpty)
                _StatCard(
                  icon: Icons.task_alt,
                  value: '$doneCount/${checkable.length}',
                  label: 'Hecho hoy',
                  progress: doneCount / checkable.length,
                  color: cs.primary,
                ),
              if (wPlanned > 0)
                _StatCard(
                  icon: Icons.fitness_center,
                  value: '$wDone/$wPlanned',
                  label: 'Entrenamientos esta semana',
                  progress: wDone / wPlanned,
                  color: cs.tertiary,
                ),
            ]),
          ),
        if (!store.welcomeSeen) _WelcomeCard(store: store),
        _Glance(store: store, onGoTo: onGoTo),
        if (low.isNotEmpty)
          Card(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            color: cs.errorContainer,
            child: ListTile(
              leading: Icon(Icons.inventory_2_outlined,
                  color: cs.onErrorContainer),
              title: Text('Quedan pocas unidades',
                  style: TextStyle(color: cs.onErrorContainer)),
              subtitle: Text(
                  low.map((e) => '${e.title} (${e.stock})').join(', '),
                  style: TextStyle(color: cs.onErrorContainer)),
            ),
          ),
        if (overdue.isNotEmpty) ...[
          _Header('Pendientes de días anteriores', Icons.history,
              color: cs.error),
          for (final o in overdue)
            _OccTile(store: store, o: o, onOpen: onOpen, showDate: true),
        ],
        if (meds.isNotEmpty) ...[
          _Header('Medicación', Icons.medication_outlined,
              color: kindColor(cs, Kind.medicamento.index)),
          tiles(meds),
        ],
        if (workouts.isNotEmpty) ...[
          _Header('Entrenamiento', Icons.fitness_center,
              color: kindColor(cs, Kind.entrenamiento.index)),
          tiles(workouts),
        ],
        if (agenda.isNotEmpty) ...[
          _Header('Agenda', Icons.checklist),
          tiles(agenda),
        ],
        if (items.isEmpty && overdue.isEmpty)
          const Padding(
              padding: EdgeInsets.only(top: 60),
              child: _Empty(Icons.wb_sunny_outlined,
                  'Día libre.\nPulsa «Añadir» para crear un objetivo, evento, entrenamiento o medicamento.')),
        if (checkable.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Toca el icono de cada tarjeta para marcarla. Desliza a los lados para cambiar de pestaña.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: cs.outline)),
          ),
      ],
    );
  }
}

// ───────────────────────── Calendario ─────────────────────────

class _CalendarTab extends StatelessWidget {
  final Store store;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final OpenFn onOpen;
  const _CalendarTab(
      {required this.store,
      required this.selected,
      required this.onSelect,
      required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = store.forDay(selected);
    final narrow = MediaQuery.sizeOf(context).width < 360 || MediaQuery.textScalerOf(context).scale(10) > 12;
    // Todo desplazable: en móviles pequeños o con letra grande el mes no cabe entero
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: TableCalendar<Occurrence>(
        locale: 'es',
        firstDay: DateTime.utc(2000),
        lastDay: DateTime.utc(2100),
        focusedDay: selected,
        startingDayOfWeek: StartingDayOfWeek.monday,
        availableCalendarFormats: const {
          CalendarFormat.month: 'Mes',
          CalendarFormat.twoWeeks: '2 semanas',
          CalendarFormat.week: 'Semana',
        },
        selectedDayPredicate: (d) => isSameDay(d, selected),
        onDaySelected: (d, _) => onSelect(dateOnly(d)),
        eventLoader: (d) => store.forDay(d),
        // el deslizamiento horizontal se reserva para cambiar de pestaña y el vertical para bajar
        availableGestures: AvailableGestures.none,
        headerStyle: HeaderStyle(
          titleCentered: true,
          formatButtonVisible: !narrow,
          leftChevronMargin: EdgeInsets.zero,
          rightChevronMargin: EdgeInsets.zero,
          titleTextFormatter: (d, _) => _cap(DateFormat('MMMM y', 'es').format(d)),
        ),
        calendarStyle: CalendarStyle(
          todayDecoration: BoxDecoration(
              color: cs.primary.withValues(alpha: .25), shape: BoxShape.circle),
          todayTextStyle: TextStyle(color: cs.onSurface),
          selectedDecoration:
              BoxDecoration(color: cs.primary, shape: BoxShape.circle),
          selectedTextStyle: TextStyle(color: cs.onPrimary),
        ),
        calendarBuilders: CalendarBuilders(
          // un punto por cada tipo presente ese día, con su color
          markerBuilder: (context, day, events) {
            if (events.isEmpty) return null;
            final kinds = events.map((o) => o.entry.kind).toSet().toList()
              ..sort((a, b) => a.index - b.index);
            return Positioned(
              bottom: 4,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final k in kinds)
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                        color: kindColor(cs, k.index), shape: BoxShape.circle),
                  ),
              ]),
            );
          },
        ),
      )),
      const SliverToBoxAdapter(child: Divider(height: 1)),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            Expanded(
              child: Text(
                  _cap(DateFormat("EEEE d 'de' MMMM", 'es').format(selected)),
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            if (!isSameDay(selected, DateTime.now()))
              TextButton(
                  onPressed: () => onSelect(dateOnly(DateTime.now())),
                  child: const Text('Ir a hoy')),
          ]),
        ),
      ),
      if (items.isEmpty)
        const SliverToBoxAdapter(
            child: Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: _Empty(Icons.event_available, 'Sin nada este día')))
      else
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 96),
          sliver: SliverList.list(children: [
            for (final o in items) _OccTile(store: store, o: o, onOpen: onOpen),
          ]),
        ),
    ]);
  }
}

// ───────────────────────── Rutinas ─────────────────────────

String _frequencyText(Entry e) {
  switch (e.repeat) {
    case Repeat.ninguna:
      return 'Una vez';
    case Repeat.dias:
      final ds = e.weekdays.toList()..sort();
      return ds.length == 7
          ? 'Cada día'
          : ds.map((d) => weekdayShort[d - 1]).join(' ');
    case Repeat.intervalo:
      return 'Cada ${e.interval} días';
    default:
      return repeatLabels[e.repeat]!;
  }
}

class _RoutinesTab extends StatelessWidget {
  final Store store;
  final OpenFn onOpen;
  const _RoutinesTab({required this.store, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final workouts = store.ofKinds({Kind.entrenamiento});
    final meds = store.ofKinds({Kind.medicamento});
    final habits =
        store.ofKinds({Kind.tarea}).where((e) => e.repeats).toList();
    final today = dateOnly(DateTime.now());

    if (workouts.isEmpty && meds.isEmpty && habits.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const _Empty(Icons.autorenew,
              'Aquí verás tus entrenamientos, medicamentos y objetivos que se repiten.'),
          Wrap(spacing: 8, children: [
            FilledButton.tonalIcon(
                onPressed: () => onOpen(today, kind: Kind.entrenamiento),
                icon: const Icon(Icons.fitness_center),
                label: const Text('Entrenamiento')),
            FilledButton.tonalIcon(
                onPressed: () => onOpen(today, kind: Kind.medicamento),
                icon: const Icon(Icons.medication_outlined),
                label: const Text('Medicamento')),
          ]),
        ]),
      );
    }

    Widget card(Entry e) {
      final color = kindColor(cs, e.kind.index);
      final streak = e.streak();
      final ended = e.endDate != null && e.endDate!.isBefore(today);
      final info = [
        _frequencyText(e),
        if (e.times.isNotEmpty) e.times.map(hhmm).join(', '),
        if (e.kind == Kind.entrenamiento && e.duration != null)
          '${e.duration} min',
        if (e.kind == Kind.medicamento && e.dose.isNotEmpty) e.dose,
        if (e.endDate != null)
          ended
              ? 'Terminado'
              : 'Hasta ${DateFormat('d MMM', 'es').format(e.endDate!)}',
      ].join(' · ');
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        color: color.withValues(alpha: ended ? .04 : .10),
        child: ListTile(
          leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: .2),
              child: Icon(e.icon, color: color)),
          title: Text(e.title,
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: ended ? cs.outline : null)),
          subtitle: Text(info),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (streak > 0)
                Text('🔥 $streak',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              if (e.kind == Kind.medicamento && e.stock != null)
                Text('${e.stock} uds',
                    style: TextStyle(
                        fontSize: 12,
                        color: e.stock! <= 5 ? cs.error : cs.outline,
                        fontWeight:
                            e.stock! <= 5 ? FontWeight.bold : null)),
              if (e.remind != null)
                Icon(Icons.notifications_active_outlined,
                    size: 16, color: cs.outline),
            ],
          ),
          onTap: () => onOpen(today, entry: e),
        ),
      );
    }

    return ListView(padding: const EdgeInsets.only(bottom: 96), children: [
      if (workouts.isNotEmpty) ...[
        _Header('Entrenamientos', Icons.fitness_center,
            color: kindColor(cs, Kind.entrenamiento.index)),
        ...workouts.map(card),
      ],
      if (meds.isNotEmpty) ...[
        _Header('Medicamentos', Icons.medication_outlined,
            color: kindColor(cs, Kind.medicamento.index)),
        ...meds.map(card),
      ],
      if (habits.isNotEmpty) ...[
        _Header('Objetivos que se repiten', Icons.repeat),
        ...habits.map(card),
      ],
    ]);
  }
}

// ───────────────────────── Eventos ─────────────────────────

class _EventsTab extends StatelessWidget {
  final Store store;
  final OpenFn onOpen;
  const _EventsTab({required this.store, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = store.upcomingEvents(90);
    if (list.isEmpty) {
      return const _Empty(
          Icons.event_note, 'Sin eventos en los próximos 90 días.');
    }
    final today = dateOnly(DateTime.now());
    return ListView(padding: const EdgeInsets.only(bottom: 96), children: [
      for (var i = 0; i < list.length; i++) ...[
        if (i == 0 || list[i].day != list[i - 1].day)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              () {
                final diff = list[i].day.difference(today).inDays;
                final label = _cap(
                    DateFormat("EEEE d 'de' MMMM", 'es').format(list[i].day));
                if (diff == 0) return 'Hoy · $label';
                if (diff == 1) return 'Mañana · $label';
                return 'En $diff días · $label';
              }(),
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold),
            ),
          ),
        _OccTile(store: store, o: list[i], onOpen: onOpen),
      ],
    ]);
  }
}

// ───────────────────────── Ajustes ─────────────────────────

class SettingsScreen extends StatelessWidget {
  final Store store;
  const SettingsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        Widget swatches(PaletteGroup group) => Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final p in palettes.where((p) => p.group == group))
                  _Swatch(
                    palette: p,
                    selected: store.paletteId == p.id,
                    onTap: () => store.setLook(palette: p.id),
                  ),
              ],
            );
        return Scaffold(
          appBar: AppBar(title: const Text('Ajustes')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Apariencia', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto),
                    label: Text('Auto')),
                ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode),
                    label: Text('Claro')),
                ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode),
                    label: Text('Oscuro')),
              ],
              selected: {store.themeMode},
              onSelectionChanged: (s) => store.setLook(mode: s.first),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () {
                  final others = palettes.where((p) => p.id != store.paletteId).toList()..shuffle();
                  store.setLook(palette: others.first.id);
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(SnackBar(content: Text('Paleta «${others.first.name}»')));
                },
                icon: const Icon(Icons.casino_outlined),
                label: const Text('Sorpréndeme'),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.gradient),
              title: const Text('Degradados de color'),
              subtitle: const Text('En la barra superior y en la pestaña activa'),
              value: store.gradients,
              onChanged: (v) => store.setLook(gradients: v),
            ),
            for (final g in PaletteGroup.values) ...[
              const SizedBox(height: 20),
              Text(paletteGroupNames[g]!, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (g == PaletteGroup.combinada)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('Tres colores que combinan: uno principal y dos de acento.',
                      style: TextStyle(fontSize: 12, color: cs.outline)),
                ),
              const SizedBox(height: 8),
              swatches(g),
            ],
            const Divider(height: 40),
            Text('Pestañas', style: Theme.of(context).textTheme.titleMedium),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text('Oculta las que no uses para tener la barra más despejada. Los datos no se borran.',
                  style: TextStyle(fontSize: 12, color: cs.outline)),
            ),
            for (final tab in allTabs)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(tab.icon),
                title: Text(tab.title),
                subtitle: Text(tab.hint),
                value: tab.id == 'hoy' || !store.hiddenTabs.contains(tab.id),
                onChanged: tab.id == 'hoy' ? null : (v) => store.setTabHidden(tab.id, !v),
              ),
            const Divider(height: 40),
            Text('Avisos', style: Theme.of(context).textTheme.titleMedium),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.wb_sunny_outlined),
              title: const Text('Resumen matutino'),
              subtitle: Text(
                  'Un aviso diario a las ${TimeOfDay(hour: store.summaryMinutes ~/ 60, minute: store.summaryMinutes % 60).format(context)}'),
              value: store.summaryOn,
              onChanged: (v) => store.setSummary(v, store.summaryMinutes),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.access_time),
              title: const Text('Cambiar hora del resumen'),
              onTap: () async {
                final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                        hour: store.summaryMinutes ~/ 60,
                        minute: store.summaryMinutes % 60));
                if (t != null) store.setSummary(true, t.hour * 60 + t.minute);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.battery_alert_outlined),
              title: const Text('¿No llegan los avisos?'),
              subtitle: const Text(
                  'Ajustes del móvil › Apps › Appgenda › Batería › Sin restricciones.'),
            ),
            const Divider(height: 40),
            OnlineSettingsSection(store: store),
            const Divider(height: 40),
            Text('Copia de seguridad',
                style: Theme.of(context).textTheme.titleMedium),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text(
                  'Cada día se guarda sola una copia en el móvil (las de los últimos ${Store.keepBackups} días). '
                  'Para no perder nada si cambias o pierdes el móvil, guarda de vez en cuando una copia fuera de él.',
                  style: TextStyle(fontSize: 12, color: cs.outline)),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.ios_share),
              title: const Text('Guardar copia fuera del móvil'),
              subtitle: const Text('Como archivo: a Drive, al correo, a WhatsApp…'),
              onTap: () async {
                final f = await store.exportFile();
                await SharePlus.instance.share(ShareParams(
                  files: [XFile(f.path, mimeType: 'application/json')],
                  subject: 'Copia de seguridad de Appgenda',
                  text: 'Copia de seguridad de Appgenda (${DateFormat('d/M/y').format(DateTime.now())})',
                ));
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.file_open_outlined),
              title: const Text('Restaurar desde un archivo'),
              subtitle: const Text('Elige una copia que guardaste antes'),
              onTap: () async {
                final f = await FilePicker.pickFile(type: FileType.any);
                if (f == null || !context.mounted) return;
                final text = utf8.decode(await f.readAsBytes(), allowMalformed: true);
                if (context.mounted) await _restore(context, text);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: const Text('Copias automáticas'),
              subtitle: const Text('Volver a como estaba todo un día concreto'),
              onTap: () => _autoBackups(context),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.copy),
              title: const Text('Copiar al portapapeles'),
              subtitle: const Text('Para pegarla donde quieras'),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: store.exportJson()));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Copia guardada en el portapapeles')));
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.paste),
              title: const Text('Restaurar desde el portapapeles'),
              onTap: () async {
                final data = await Clipboard.getData('text/plain');
                if (context.mounted) await _restore(context, data?.text ?? '');
              },
            ),
            Text('Las notas de voz y las carátulas no van en la copia; todo lo demás, sí.',
                style: TextStyle(fontSize: 11, color: cs.outline)),
            const SizedBox(height: 12),
            Card(
              color: cs.secondaryContainer,
              child: const ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Tus datos solo están en este móvil'),
                subtitle: Text('Tu agenda, notas y listas nunca salen del móvil. Solo si activas la búsqueda en internet de «Ocio» se envía el texto que buscas y el identificador de los títulos que ves (para sus carátulas y sinopsis).'),
              ),
            ),
          ]),
        );
      },
    );
  }

  Future<void> _autoBackups(BuildContext context) async {
    final list = await store.listBackups();
    if (!context.mounted) return;
    final fmt = DateFormat("EEEE d 'de' MMMM y", 'es');
    final picked = await showModalBottomSheet<BackupFile>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Copias automáticas', style: Theme.of(c).textTheme.titleMedium),
          ),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Todavía no hay copias. Se hace una cada día al abrir la app.'),
            ),
          for (final b in list)
            ListTile(
              leading: const Icon(Icons.restore),
              title: Text(_cap(fmt.format(b.date))),
              subtitle: Text('${(b.bytes / 1024).toStringAsFixed(0)} KB'),
              onTap: () => Navigator.pop(c, b),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    final text = await picked.file.readAsString();
    if (!context.mounted) return;
    await _restore(context, text,
        what: 'Volverás a como estaba todo el ${fmt.format(picked.date)}.');
  }

  Future<void> _restore(BuildContext c, String text, {String? what}) async {
    if (!Store.looksLikeBackup(text)) {
      ScaffoldMessenger.of(c).showSnackBar(
          const SnackBar(content: Text('Eso no parece una copia de Appgenda')));
      return;
    }
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        icon: const Icon(Icons.restore),
        title: const Text('¿Restaurar copia?'),
        content: Text('${what ?? 'Se reemplazarán todos los datos actuales.'}\n\n'
            'Por si acaso, antes se guarda una copia de lo que tienes ahora.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Restaurar')),
        ],
      ),
    );
    if (ok != true || !c.mounted) return;
    try {
      await store.importJson(text);
      if (c.mounted) {
        ScaffoldMessenger.of(c)
            .showSnackBar(const SnackBar(content: Text('Copia restaurada')));
      }
    } catch (_) {
      if (c.mounted) {
        ScaffoldMessenger.of(c).showSnackBar(const SnackBar(
            content: Text('No se pudo leer la copia: no se ha cambiado nada')));
      }
    }
  }
}

class _Swatch extends StatelessWidget {
  final Palette palette;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch(
      {required this.palette, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final s = palette.scheme(b);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 92,
        child: Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: selected ? s.primary : Colors.transparent, width: 3),
            ),
            padding: const EdgeInsets.all(3),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // tres porciones: principal (mitad), secundario y acento
                gradient: SweepGradient(
                  startAngle: 0,
                  endAngle: 6.2832,
                  stops: const [0, .5, .5, .75, .75, 1],
                  colors: [s.primary, s.primary, s.secondary, s.secondary, s.tertiary, s.tertiary],
                ),
              ),
              child: Center(
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: s.primaryContainer),
                  child: selected ? Icon(Icons.check, size: 16, color: s.onPrimaryContainer) : null,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(palette.name,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : null)),
        ]),
      ),
    );
  }
}

// ───────────────────────── Búsqueda ─────────────────────────

class _Search extends SearchDelegate<void> {
  final Store store;
  final OpenFn onOpen;
  _Search(this.store, this.onOpen) : super(searchFieldLabel: 'Buscar');

  @override
  List<Widget> buildActions(BuildContext context) => [
        if (query.isNotEmpty)
          IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
      ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
      icon: const Icon(Icons.arrow_back), onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => _list(context);
  @override
  Widget buildSuggestions(BuildContext context) => _list(context);

  Widget _list(BuildContext context) {
    if (query.trim().isEmpty) {
      return const _Empty(Icons.search,
          'Busca en tu agenda, notas, películas, series, libros y cuentas. No importan las tildes.');
    }
    final q = normalizeText(query.trim());
    final r = store.search(query.trim());
    bool has(String t) => normalizeText(t).contains(q);
    final notes = store.notes
        .where((n) => has(n.title) || has(n.body) || n.steps.any((s) => has(s.text)))
        .toList();
    final media = store.searchMedia(query.trim());
    final people = store.searchDebtPeople(query.trim());
    if (r.isEmpty && notes.isEmpty && media.isEmpty && people.isEmpty) {
      return const _Empty(Icons.search_off, 'Sin resultados');
    }
    void go(VoidCallback f) {
      close(context, null);
      f();
    }

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      if (r.isNotEmpty) _Header('Agenda (${r.length})', Icons.event_note),
      for (final e in r)
        ListTile(
          leading: Icon(e.icon),
          title: Text(e.title),
          subtitle: Text(
              '${kindLabels[e.kind]} · ${_cap(DateFormat('EEE d MMM y', 'es').format(e.date))}'),
          onTap: () => go(() => onOpen(e.date, entry: e)),
        ),
      if (notes.isNotEmpty) _Header('Notas (${notes.length})', Icons.sticky_note_2_outlined),
      for (final n in notes)
        ListTile(
          leading: Icon(n.isGoal ? Icons.flag_outlined : Icons.sticky_note_2_outlined),
          title: Text(n.heading),
          subtitle: Text(n.isGoal ? 'Objetivo (nota)' : 'Nota'),
          onTap: () => go(() => openNote(context, store, n)),
        ),
      if (media.isNotEmpty) _Header('Ocio (${media.length})', Icons.local_movies_outlined),
      for (final m in media)
        ListTile(
          leading: Icon(kindIconsMedia[m.kind]),
          title: Text(m.title),
          subtitle: Text([
            statusLabel(m.kind, m.status),
            if (m.rating > 0) '${m.rating / 2} ★',
            if (m.recommendedBy.isNotEmpty) 'de ${m.recommendedBy}',
          ].join(' · ')),
          onTap: () => go(() => Navigator.push(
              context, MaterialPageRoute(builder: (_) => MediaDetailScreen(store: store, item: m)))),
        ),
      if (people.isNotEmpty) _Header('Cuentas (${people.length})', Icons.account_balance_wallet_outlined),
      for (final p in people)
        Builder(builder: (c) {
          final bal = store.balanceOf(p);
          return ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(p),
            subtitle: Text(bal == 0
                ? 'Al día'
                : bal > 0
                    ? 'Te debe ${fmtMoney(bal)}'
                    : 'Le debes ${fmtMoney(bal)}'),
            onTap: () => go(() => Navigator.push(
                context, MaterialPageRoute(builder: (_) => PersonDebtsScreen(store: store, person: p)))),
          );
        }),
    ]);
  }
}

class _AddOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final Color color;
  final VoidCallback onTap;
  const _AddOption(
      {required this.icon,
      required this.label,
      required this.hint,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 30, color: color),
            const SizedBox(height: 4),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(hint,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.outline)),
          ]),
        ),
      ),
    );
  }
}

/// Mantiene el estado de cada pestaña al deslizar.
class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive(this.child, {super.key});
  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}


class _BarItem {
  final IconData icon, selectedIcon;
  final String label;
  const _BarItem(this.icon, this.selectedIcon, this.label);
}

/// Barra inferior: la pestaña activa se ensancha y muestra su nombre completo.
/// Fondo de la barra superior: un degradado suave con los colores de la paleta.
class _AppBarGradient extends StatelessWidget {
  const _AppBarGradient();
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final a = dark ? .30 : .55;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.primaryContainer.withValues(alpha: a),
            cs.secondaryContainer.withValues(alpha: a * .7),
            cs.tertiaryContainer.withValues(alpha: a),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onTap;
  final List<_BarItem> items;
  final bool gradient;
  const _BottomBar(
      {required this.selected, required this.onTap, required this.items, this.gradient = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainer,
      elevation: 3,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: LayoutBuilder(builder: (context, c) {
            final total = c.maxWidth - 16;
            final big = items.length > 1 ? total * .40 : total; // la pestaña activa muestra su nombre
            final small = items.length > 1 ? (total - big) / (items.length - 1) : 0.0;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // al mostrar u ocultar pestañas la barra se rehace (sin animar desde los anchos viejos)
              child: Row(key: ValueKey(items.map((e) => e.label).join()), children: [
                for (var i = 0; i < items.length; i++)
                  Semantics(
                    button: true,
                    selected: i == selected,
                    label: items[i].label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => onTap(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        width: i == selected ? big : small,
                        height: 44,
                        decoration: BoxDecoration(
                          color: i == selected && !gradient ? cs.secondaryContainer : Colors.transparent,
                          gradient: i == selected && gradient
                              ? LinearGradient(colors: [cs.secondaryContainer, cs.tertiaryContainer])
                              : null,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(i == selected ? items[i].selectedIcon : items[i].icon,
                              size: 24,
                              color: i == selected ? cs.onSecondaryContainer : cs.onSurfaceVariant),
                          if (i == selected)
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text(items[i].label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: cs.onSecondaryContainer)),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ),
              ]),
            );
          }),
        ),
      ),
    );
  }
}
