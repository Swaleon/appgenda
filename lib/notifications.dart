import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

/// Avisos locales programados en el propio sistema Android. Sin red.
class Notifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _summaryId = 2100000000;
  static const _defaultMinutes = 9 * 60; // hora del aviso si no hay hora
  static const _horizonDays = 60; // avisos sueltos programados por adelantado
  static const _maxOneShots = 400; // Android limita ~500 alarmas por app

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {}
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_clock'),
      ),
    );
  }

  static Future<void> requestPermissions() async {
    final a = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await a?.requestNotificationsPermission();
    await a?.requestExactAlarmsPermission();
  }

  static NotificationDetails _details(Kind? k) {
    final (ch, name) = switch (k) {
      Kind.medicamento => ('medicamentos', 'Medicamentos'),
      Kind.entrenamiento => ('entrenamientos', 'Entrenamientos'),
      null => ('resumen', 'Resumen diario'),
      _ => ('avisos', 'Avisos de agenda'),
    };
    return NotificationDetails(
      android: AndroidNotificationDetails(
        ch,
        name,
        importance: Importance.high,
        priority: Priority.high,
        category: k == Kind.medicamento
            ? AndroidNotificationCategory.reminder
            : AndroidNotificationCategory.event,
      ),
    );
  }

  static String _body(Entry e, int? minute) {
    final at = minute == null ? 'hoy' : 'a las ${hhmm(minute)}';
    final soon = (e.remind ?? 0) > 0
        ? 'En ${remindOptions[e.remind]!.replaceAll(' antes', '')} · '
        : '';
    switch (e.kind) {
      case Kind.medicamento:
        final dose = e.dose.isEmpty ? '' : ' (${e.dose})';
        final low = e.stock != null && e.stock! <= 5
            ? ' · Quedan ${e.stock}'
            : '';
        return '${soon}Toca tomarlo $at$dose$low';
      case Kind.entrenamiento:
        final parts = [
          if (e.category.isNotEmpty) e.category,
          if (e.duration != null) '${e.duration} min',
        ].join(' · ');
        return '$soon¡A entrenar $at!${parts.isEmpty ? '' : ' $parts'}';
      case Kind.evento:
        return '${soon}Evento $at';
      case Kind.tarea:
        return '${soon}Tarea $at';
    }
  }

  static String _title(Entry e) => switch (e.kind) {
        Kind.medicamento => '💊 ${e.title}',
        Kind.entrenamiento => '🏋️ ${e.title}',
        Kind.evento => '📅 ${e.title}',
        Kind.tarea => e.title,
      };

  static tz.TZDateTime _at(DateTime day, int minute, int remind) =>
      tz.TZDateTime(tz.local, day.year, day.month, day.day, minute ~/ 60,
              minute % 60)
          .subtract(Duration(minutes: remind));

  static const _restId = 2100000001;

  /// Aviso de fin de descanso entre series (solo si la app pasa a segundo plano).
  static Future<void> scheduleRest(int seconds) async {
    try {
      await _plugin.zonedSchedule(
        id: _restId,
        title: '⏱️ Descanso terminado',
        body: '¡A por la siguiente serie!',
        scheduledDate:
            tz.TZDateTime.now(tz.local).add(Duration(seconds: seconds)),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'descanso',
            'Descansos entre series',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('No se pudo programar el descanso: $e');
    }
  }

  static Future<void> cancelRest() => _plugin.cancel(id: _restId);

  /// Cancela todo y reprograma desde cero (idempotente).
  static Future<void> rescheduleAll(
    List<Entry> entries, {
    required bool summaryOn,
    required int summaryMinutes,
  }) async {
    await _plugin.cancelAll();
    final now = tz.TZDateTime.now(tz.local);
    final today = dateOnly(DateTime.now());
    var oneShots = 0;

    Future<void> schedule(Entry e, int slot, tz.TZDateTime when, int? minute,
        DateTimeComponents? match) async {
      if (slot > 99) return;
      try {
        await _plugin.zonedSchedule(
          id: e.id * 100 + slot,
          title: _title(e),
          body: _body(e, minute),
          scheduledDate: when,
          notificationDetails: _details(e.kind),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: match,
        );
      } catch (err) {
        debugPrint('No se pudo programar ${e.id}/$slot: $err');
      }
    }

    for (final e in entries) {
      if (e.remind == null) continue;
      final remind = e.remind!;
      final times = e.times.isEmpty ? [_defaultMinutes] : e.times;
      var slot = 0;

      final forever = e.endDate == null &&
          e.repeat != Repeat.ninguna &&
          e.repeat != Repeat.intervalo;

      if (forever) {
        final match = switch (e.repeat) {
          Repeat.diaria => DateTimeComponents.time,
          Repeat.mensual => DateTimeComponents.dayOfMonthAndTime,
          Repeat.anual => DateTimeComponents.dateAndTime,
          _ => DateTimeComponents.dayOfWeekAndTime, // semanal y días
        };
        // Para "días" hace falta un aviso por cada día de la semana elegido.
        final groups = e.repeat == Repeat.dias
            ? [for (final w in e.weekdays) (DateTime d) => d.weekday == w]
            : [(DateTime d) => true];
        for (final t in times) {
          for (final g in groups) {
            for (var i = 0; i < 400; i++) {
              final d = today.add(Duration(days: i));
              if (!g(d) || !e.occursOn(d)) continue;
              final when = _at(d, t, remind);
              if (!when.isAfter(now)) continue;
              await schedule(e, slot++, when, t, match);
              break;
            }
          }
        }
        continue;
      }

      // Avisos sueltos: fecha única, "cada X días" o con fecha de fin.
      for (var i = -7; i <= _horizonDays && oneShots < _maxOneShots; i++) {
        final d = today.add(Duration(days: i));
        if (!e.occursOn(d)) continue;
        for (final t in times) {
          final when = _at(d, t, remind);
          if (!when.isAfter(now) || oneShots >= _maxOneShots) continue;
          await schedule(e, slot++, when, t, null);
          oneShots++;
        }
        if (slot > 99) break;
      }
    }

    if (summaryOn) {
      var t = tz.TZDateTime(tz.local, now.year, now.month, now.day,
          summaryMinutes ~/ 60, summaryMinutes % 60);
      if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        id: _summaryId,
        title: '☀️ Buenos días',
        body: 'Echa un vistazo a tu agenda de hoy.',
        scheduledDate: t,
        notificationDetails: _details(null),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }
}
