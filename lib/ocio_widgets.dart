import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'genres.dart';
import 'media.dart';
import 'media_info.dart';
import 'store.dart';

Color kindColorMedia(ColorScheme cs, MediaKind k) => switch (k) {
      MediaKind.libro => cs.tertiary,
      MediaKind.pelicula => cs.primary,
      MediaKind.serie => cs.secondary,
    };

/// Estrellas de 0 a 5 con medias estrellas. [value] va de 0 a 10.
class StarRating extends StatelessWidget {
  final int value;
  final double size;
  final ValueChanged<int>? onChanged;
  const StarRating({super.key, required this.value, this.size = 18, this.onChanged});

  int _fromDx(double dx) => ((dx / (size * 5)) * 10).ceil().clamp(1, 10);

  @override
  Widget build(BuildContext context) {
    final color = Colors.amber.shade700;
    final stars = Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 5; i++)
        Icon(
          value >= (i + 1) * 2
              ? Icons.star_rounded
              : (value == i * 2 + 1 ? Icons.star_half_rounded : Icons.star_outline_rounded),
          size: size,
          color: value > i * 2 ? color : Theme.of(context).colorScheme.outline,
        ),
    ]);
    final w = Semantics(
      label: value == 0 ? 'Sin valorar' : '${value / 2} de 5 estrellas',
      child: stars,
    );
    if (onChanged == null) return w;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => onChanged!(_fromDx(d.localPosition.dx)),
      onHorizontalDragUpdate: (d) => onChanged!(_fromDx(d.localPosition.dx)),
      child: w,
    );
  }
}

/// Portada provisional (sin conexión o sin imagen): degradado con el título.
class CoverPlaceholder extends StatelessWidget {
  final MediaKind kind;
  final String title;
  final double width, height;
  const CoverPlaceholder(
      {super.key, required this.kind, this.title = '', required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = kindColorMedia(cs, kind);
    var h = 0;
    for (final c in title.codeUnits) {
      h = (h * 31 + c) & 0xffff;
    }
    final hsl = HSLColor.fromColor(base);
    final c1 = hsl.withHue((hsl.hue + (h % 70) - 35) % 360).withSaturation(.45).withLightness(.42).toColor();
    final c2 = hsl.withHue((hsl.hue + (h % 50) + 20) % 360).withSaturation(.5).withLightness(.25).toColor();
    final big = width >= 80;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c1, c2]),
      ),
      padding: EdgeInsets.all(big ? 10 : 4),
      child: big && title.isNotEmpty
          ? Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Icon(kindIconsMedia[kind], color: Colors.white70, size: 22),
              Flexible(
                child: Text(title,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              const SizedBox(height: 4),
            ])
          : Center(child: Icon(kindIconsMedia[kind], color: Colors.white70, size: width * .45)),
    );
  }
}

/// Carátula (archivo guardado) o una portada provisional con el título.
class MediaCover extends StatelessWidget {
  final Store store;
  final MediaItem? item;
  final MediaKind kind;
  final String? coverFile;
  final String title;
  final double width, height;
  const MediaCover({
    super.key,
    required this.store,
    required this.kind,
    this.item,
    this.coverFile,
    this.title = '',
    this.width = 52,
    this.height = 76,
  });

  @override
  Widget build(BuildContext context) {
    final file = coverFile ?? item?.cover;
    final placeholder =
        CoverPlaceholder(kind: kind, title: item?.title ?? title, width: width, height: height);
    Widget child = placeholder;
    if (file != null) {
      final f = File(store.coverPath(file));
      if (f.existsSync()) {
        child = Image.file(
          f,
          width: width,
          height: height,
          fit: BoxFit.cover,
          cacheWidth: (width * 3).round(),
          errorBuilder: (c, e, s) => placeholder,
        );
      }
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(width >= 80 ? 12 : 8),
      child: SizedBox(width: width, height: height, child: child),
    );
  }
}

/// Carátula de un título del catálogo o de internet: la descarga (si la búsqueda en
/// internet está activada) cuando la fila lleva un momento en pantalla.
class RemoteCover extends StatefulWidget {
  final Store store;
  final MediaKind kind;
  final String title;
  final int qid;
  final String? url;
  final double width, height;
  const RemoteCover({
    super.key,
    required this.store,
    required this.kind,
    required this.title,
    this.qid = 0,
    this.url,
    this.width = 44,
    this.height = 64,
  });
  @override
  State<RemoteCover> createState() => _RemoteCoverState();
}

class _RemoteCoverState extends State<RemoteCover> {
  String? _path;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(RemoteCover old) {
    super.didUpdateWidget(old);
    if (old.qid != widget.qid || old.url != widget.url) {
      _path = null;
      _start();
    } else if (_path == null && _wait == null && widget.store.onlineSearch) {
      _start(); // se acaba de activar internet
    }
  }

  void _start() {
    _wait?.cancel();
    final svc = MediaInfoService.instance;
    if (widget.qid <= 0 || !widget.store.onlineSearch) return;
    if (svc.knows(widget.qid)) {
      _path = svc.known(widget.qid);
      return;
    }
    // espera un poco: al deslizar rápido no se descargan las filas que solo pasan
    _wait = Timer(const Duration(milliseconds: 280), () async {
      svc.tmdbKey = widget.store.tmdbKey;
      final qid = widget.qid;
      final p = await svc.thumb(qid, widget.kind, title: widget.title);
      if (mounted && p != null && qid == widget.qid) setState(() => _path = p);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width, h = widget.height;
    final placeholder = CoverPlaceholder(kind: widget.kind, title: widget.title, width: w, height: h);
    Widget child = placeholder;
    final url = widget.url;
    if (_path != null) {
      child = Image.file(File(_path!),
          width: w, height: h, fit: BoxFit.cover, cacheWidth: (w * 3).round(),
          errorBuilder: (c, e, s) => placeholder);
    } else if (url != null && url.isNotEmpty && widget.store.onlineSearch) {
      child = Image.network(url,
          width: w, height: h, fit: BoxFit.cover, cacheWidth: (w * 3).round(),
          errorBuilder: (c, e, s) => placeholder);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(w >= 80 ? 12 : 8),
      child: SizedBox(width: w, height: h, child: child),
    );
  }
}

/// Medalla con la posición en el ranking (oro, plata y bronce para el podio).
class RankBadge extends StatelessWidget {
  final int position;
  const RankBadge({super.key, required this.position});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final medal = switch (position) {
      1 => const Color(0xFFE0B000),
      2 => const Color(0xFF9EA7B0),
      3 => const Color(0xFFC07A3C),
      _ => null,
    };
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: medal ?? cs.surfaceContainerHighest,
        boxShadow: medal == null ? null : [BoxShadow(color: medal.withValues(alpha: .45), blurRadius: 6)],
      ),
      child: Text('$position',
          style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: medal == null ? cs.onSurfaceVariant : Colors.white)),
    );
  }
}

/// Permite deslizar dentro de un PageView interior y, al llegar a su borde, seguir
/// arrastrando hacia el PageView exterior (el de las pestañas de la app).
class PagerHandoff extends StatefulWidget {
  final PageController outer;
  final Widget child;
  const PagerHandoff({super.key, required this.outer, required this.child});
  @override
  State<PagerHandoff> createState() => _PagerHandoffState();
}

class _PagerHandoffState extends State<PagerHandoff> {
  double? _startPage;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.horizontal) return false;
    final outer = widget.outer;
    if (!outer.hasClients) return false;
    if (n is OverscrollNotification && n.dragDetails != null) {
      _startPage ??= outer.page?.roundToDouble();
      final pos = outer.position;
      pos.jumpTo((pos.pixels + n.overscroll).clamp(pos.minScrollExtent, pos.maxScrollExtent));
    } else if (n is ScrollEndNotification && _startPage != null) {
      final start = _startPage!;
      _startPage = null;
      final p = outer.page ?? start;
      final diff = p - start;
      final target = diff.abs() > .22 ? start + (diff > 0 ? 1 : -1) : start;
      outer.animateToPage(target.round(),
          duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.child);
}

/// Tarjeta de un título de la lista.
class MediaCard extends StatelessWidget {
  final Store store;
  final MediaItem item;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onComplete;
  const MediaCard({
    super.key,
    required this.store,
    required this.item,
    required this.onTap,
    required this.onLongPress,
    this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final m = item;
    final color = kindColorMedia(cs, m.kind);
    final meta = [
      if (m.year != null) '${m.year}',
      if (m.creator.isNotEmpty) m.creator,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: cs.surfaceContainerHigh,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MediaCover(store: store, item: m, kind: m.kind),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text(m.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  ),
                  if (m.starred)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(Icons.star, size: 16, color: Colors.amber.shade700, semanticLabel: 'Marcada'),
                    ),
                ]),
                const SizedBox(height: 2),
                Row(children: [
                  Icon(kindIconsMedia[m.kind], size: 14, color: color),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(meta.isEmpty ? kindNames[m.kind]! : meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ),
                ]),
                if (m.genres != 0 || m.tag.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                        [if (m.genres != 0) genreLabel(m.genres), if (m.tag.isNotEmpty && genreLabel(m.genres) != m.tag) m.tag]
                            .join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: cs.outline)),
                  ),
                if (m.rating > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: StarRating(value: m.rating, size: 16),
                  ),
                if (m.status == MediaStatus.enCurso && m.readFraction != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: m.readFraction,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('p. ${m.page}/${m.pages}', style: TextStyle(fontSize: 11, color: cs.primary)),
                    ]),
                  ),
                if (m.status == MediaStatus.enCurso && m.progress.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(m.progress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: cs.primary)),
                  ),
                if (m.review.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('“${m.review}”',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12, fontStyle: FontStyle.italic, color: cs.onSurfaceVariant)),
                  ),
                if (m.companyText.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(m.company == 1 ? Icons.person : Icons.group, size: 14, color: cs.outline),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(m.companyText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: cs.outline)),
                      ),
                    ]),
                  ),
                if (m.recommendedBy.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.person_outline, size: 14, color: cs.outline),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text('Recomendado por ${m.recommendedBy}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: cs.outline)),
                      ),
                    ]),
                  ),
              ]),
            ),
            if (onComplete != null)
              IconButton(
                tooltip: m.kind == MediaKind.libro ? 'Marcar como leído' : 'Marcar como visto',
                onPressed: onComplete,
                icon: Icon(Icons.check_circle_outline, color: cs.primary),
              ),
          ]),
        ),
      ),
    );
  }
}

/// "¿La viste a solas o en compañía? ¿Con quién?" (películas y series).
class CompanyPicker extends StatefulWidget {
  final int company; // 0 sin indicar, 1 a solas, 2 en compañía
  final String watchedWith;
  final List<String> suggestions;
  final void Function(int company, String watchedWith) onChanged;
  final bool isSeries;
  const CompanyPicker({
    super.key,
    required this.company,
    required this.watchedWith,
    required this.suggestions,
    required this.onChanged,
    this.isSeries = false,
  });
  @override
  State<CompanyPicker> createState() => _CompanyPickerState();
}

class _CompanyPickerState extends State<CompanyPicker> {
  late int _company = widget.company;
  late final _with = TextEditingController(text: widget.watchedWith);

  @override
  void dispose() {
    _with.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(_company, _company == 2 ? _with.text.trim() : '');

  void _toggleName(String n) {
    final names = splitNames(_with.text);
    final i = names.indexWhere((o) => normalizeText(o) == normalizeText(n));
    if (i >= 0) {
      names.removeAt(i);
    } else {
      names.add(n);
    }
    setState(() => _with.text = names.join(', '));
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final chosen = splitNames(_with.text).map(normalizeText).toSet();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('¿Cómo la has visto?',
          style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [
        ChoiceChip(
          avatar: const Icon(Icons.person, size: 16),
          label: const Text('A solas'),
          selected: _company == 1,
          onSelected: (_) {
            setState(() => _company = _company == 1 ? 0 : 1);
            _emit();
          },
        ),
        ChoiceChip(
          avatar: const Icon(Icons.group, size: 16),
          label: const Text('En compañía'),
          selected: _company == 2,
          onSelected: (_) {
            setState(() => _company = _company == 2 ? 0 : 2);
            _emit();
          },
        ),
      ]),
      if (_company == 2) ...[
        const SizedBox(height: 8),
        TextField(
          controller: _with,
          onChanged: (_) {
            setState(() {});
            _emit();
          },
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: '¿Con quién? (opcional)',
            hintText: 'Ana, Pablo…',
            prefixIcon: Icon(Icons.group_outlined),
          ),
        ),
        if (widget.suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, runSpacing: 0, children: [
              for (final n in widget.suggestions.take(8))
                FilterChip(
                  label: Text(n, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  selected: chosen.contains(normalizeText(n)),
                  onSelected: (_) => _toggleName(n),
                ),
            ]),
          ),
      ],
    ]);
  }
}

/// Resultado de la hoja de valorar.
class RateResult {
  final int rating;
  final String review;
  final int company;
  final String watchedWith;
  const RateResult(this.rating, this.review, this.company, this.watchedWith);
}

/// Hoja para valorar y comentar (al terminar algo). En películas y series pregunta
/// también si la viste a solas o con quién ([companions] son sugerencias).
Future<RateResult?> showRateSheet(BuildContext context,
    {required MediaKind kind,
    required String title,
    int rating = 0,
    String review = '',
    int company = 0,
    String watchedWith = '',
    List<String> companions = const []}) {
  return showModalBottomSheet<RateResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => _RateSheet(
        kind: kind,
        title: title,
        rating: rating,
        review: review,
        company: company,
        watchedWith: watchedWith,
        companions: companions),
  );
}

class _RateSheet extends StatefulWidget {
  final MediaKind kind;
  final String title;
  final int rating;
  final String review;
  final int company;
  final String watchedWith;
  final List<String> companions;
  const _RateSheet({
    required this.kind,
    required this.title,
    required this.rating,
    required this.review,
    required this.company,
    required this.watchedWith,
    required this.companions,
  });
  @override
  State<_RateSheet> createState() => _RateSheetState();
}

class _RateSheetState extends State<_RateSheet> {
  late int _rating = widget.rating;
  late final _review = TextEditingController(text: widget.review);
  late int _company = widget.company;
  late String _with = widget.watchedWith;

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  String get _label => switch (_rating) {
        0 => 'Toca las estrellas para valorar',
        <= 2 => 'Muy mala',
        <= 4 => 'Floja',
        <= 6 => 'Normal',
        <= 8 => 'Buena',
        _ => '¡Imprescindible!',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final done = widget.kind == MediaKind.libro ? 'leído' : 'visto';
    RateResult result(int r) => RateResult(r, _review.text.trim(), _company, _with);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Lo has $done', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(widget.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          StarRating(value: _rating, size: 44, onChanged: (v) => setState(() => _rating = v)),
          const SizedBox(height: 6),
          Text(_label, style: TextStyle(color: _rating == 0 ? cs.outline : cs.onSurface)),
          const SizedBox(height: 14),
          TextField(
            controller: _review,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: '¿Qué te ha parecido? (opcional)', prefixIcon: Icon(Icons.edit_note)),
          ),
          if (widget.kind != MediaKind.libro) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: CompanyPicker(
                company: _company,
                watchedWith: _with,
                suggestions: widget.companions,
                isSeries: widget.kind == MediaKind.serie,
                onChanged: (c, w) {
                  _company = c;
                  _with = w;
                },
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, result(0)),
                child: const Text('Sin valorar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(context, result(_rating)),
                icon: const Icon(Icons.check),
                label: const Text('Guardar'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
