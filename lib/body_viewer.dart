import 'package:flutter/material.dart';

import 'analysis.dart';
import 'body3d.dart';
import 'exercise_library.dart';
import 'store.dart';
import 'workout.dart';

String _ago(DateTime d, DateTime now) {
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days == 0) return 'hoy';
  if (days == 1) return 'ayer';
  return 'hace $days días';
}

String _dur(Duration d) {
  if (d.inHours < 1) return 'menos de 1 h';
  if (d.inHours < 36) return '${d.inHours} h';
  return '${(d.inHours / 24).round()} días';
}

/// Cuerpo 3D a pantalla completa: todo el espacio es para girarlo y verlo bien.
class BodyViewerScreen extends StatefulWidget {
  final Store store;
  const BodyViewerScreen({super.key, required this.store});
  @override
  State<BodyViewerScreen> createState() => _BodyViewerScreenState();
}

class _BodyViewerScreenState extends State<BodyViewerScreen> {
  Muscle? _selected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    final a = Analysis(store);
    final rec = a.recovery();
    final m = _selected;
    return Scaffold(
      appBar: AppBar(title: const Text('Cuerpo 3D')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
              child: Body3DView(
                status: rec,
                selected: _selected,
                onTap: (x) => setState(() => _selected = x),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: m == null
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Wrap(spacing: 12, runSpacing: 4, alignment: WrapAlignment.center, children: [
                        for (final s in RecState.values)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: stateColors[s] ?? cs.outline.withValues(alpha: .5)),
                            ),
                            const SizedBox(width: 4),
                            Text(stateLabels[s]!, style: const TextStyle(fontSize: 11)),
                          ]),
                      ]),
                      const SizedBox(height: 6),
                      Text('Arrastra para girar · pellizca para acercar · dos dedos para mover · toca un músculo',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: cs.outline)),
                    ]),
                  )
                : _MusclePanel(
                    store: store,
                    analysis: a,
                    status: rec[m]!,
                    onClose: () => setState(() => _selected = null),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _MusclePanel extends StatelessWidget {
  final Store store;
  final Analysis analysis;
  final MuscleStatus status;
  final VoidCallback onClose;
  const _MusclePanel(
      {required this.store, required this.analysis, required this.status, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final m = status.muscle;
    final a = analysis;
    final color = stateColors[status.state] ?? cs.outline;
    final recent = a.recentExercises(m);
    final last = a.lastTrained(m, minEff: .5);
    String text;
    if (status.state == RecState.untrained) {
      text = last == null
          ? 'Aún no lo has trabajado.'
          : 'Última vez ${_ago(last, a.now)}. Descansado y listo.';
    } else if (status.state == RecState.recovered) {
      text = 'Trabajado ${_ago(status.last!, a.now)}. Ya está recuperado.';
    } else {
      text = 'Trabajado ${_ago(status.last!, a.now)}. Le faltan ${_dur(status.remaining(a.now)!)} de descanso.';
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      color: cs.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
            const SizedBox(width: 10),
            Expanded(child: Text(muscleNames[m]!, style: Theme.of(context).textTheme.titleMedium)),
            Text(stateLabels[status.state]!, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            IconButton(icon: const Icon(Icons.close), tooltip: 'Cerrar', onPressed: onClose),
          ]),
          Text(text),
          if (status.state != RecState.recovered && status.state != RecState.untrained) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: status.fraction,
              color: color,
              minHeight: 7,
              borderRadius: BorderRadius.circular(6),
            ),
          ],
          if (recent.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Lo trabajó: ${recent.take(3).join(' · ')}',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ExerciseLibraryScreen(store: store, initialMuscle: m))),
              icon: const Icon(Icons.fitness_center, size: 18),
              label: const Text('Ver ejercicios para este músculo'),
            ),
          ),
        ]),
      ),
    );
  }
}
