import 'package:flutter/material.dart';

enum MediaKind { libro, pelicula, serie }

enum MediaStatus { pendiente, enCurso, terminado }

const kindNames = {
  MediaKind.libro: 'Libro',
  MediaKind.pelicula: 'Película',
  MediaKind.serie: 'Serie',
};

const kindPlurals = {
  MediaKind.libro: 'Libros',
  MediaKind.pelicula: 'Películas',
  MediaKind.serie: 'Series',
};

const kindIconsMedia = {
  MediaKind.libro: Icons.menu_book_outlined,
  MediaKind.pelicula: Icons.movie_outlined,
  MediaKind.serie: Icons.tv_outlined,
};

/// Texto del estado según el tipo ("Por leer", "Viendo", "Visto"…).
String statusLabel(MediaKind k, MediaStatus s) {
  switch (s) {
    case MediaStatus.pendiente:
      return k == MediaKind.libro ? 'Por leer' : 'Por ver';
    case MediaStatus.enCurso:
      return k == MediaKind.libro ? 'Leyendo' : 'Viendo';
    case MediaStatus.terminado:
      return k == MediaKind.libro ? 'Leído' : 'Visto';
  }
}

const statusIcons = {
  MediaStatus.pendiente: Icons.bookmark_border,
  MediaStatus.enCurso: Icons.play_circle_outline,
  MediaStatus.terminado: Icons.check_circle_outline,
};

class MediaItem {
  int id;
  MediaKind kind;
  String title;
  String altTitle; // título en el otro idioma
  int? year;
  String creator; // autor o director
  MediaStatus status;
  int rating; // 0 = sin nota; 1-10 = de media estrella en media estrella
  String review;
  String recommendedBy;
  String progress; // "Temporada 2, episodio 5", "Página 120"…
  String synopsis;
  String synopsisSource; // de dónde viene la sinopsis (TMDB, Wikipedia…)
  String? cover; // nombre del archivo de la carátula
  String source; // catalog, online o manual
  int qid; // elemento de Wikidata (0 si no se conoce): para carátula y sinopsis
  int genres; // máscara de genres.dart
  int company; // 0 = sin indicar, 1 = a solas, 2 = en compañía (películas y series)
  String watchedWith; // nombres separados por comas
  String list; // lista importada de la que viene (p. ej. «Mis 1000 películas pendientes»)
  String tag; // etiqueta de esa lista (p. ej. la hoja «Cine español»)
  bool starred; // marcada como destacada
  int pages; // libros: páginas totales (0 = no se sabe)
  int page; // libros: página por la que vas
  DateTime added;
  DateTime? finished;

  MediaItem({
    required this.id,
    required this.kind,
    required this.title,
    this.altTitle = '',
    this.year,
    this.creator = '',
    this.status = MediaStatus.pendiente,
    this.rating = 0,
    this.review = '',
    this.recommendedBy = '',
    this.progress = '',
    this.synopsis = '',
    this.synopsisSource = '',
    this.cover,
    this.source = 'manual',
    this.qid = 0,
    this.genres = 0,
    this.company = 0,
    this.watchedWith = '',
    this.list = '',
    this.tag = '',
    this.starred = false,
    this.pages = 0,
    this.page = 0,
    DateTime? added,
    this.finished,
  }) : added = added ?? DateTime.now();

  double get stars => rating / 2;

  /// Progreso de lectura (0..1) si se conocen las páginas.
  double? get readFraction => kind == MediaKind.libro && pages > 0 ? (page / pages).clamp(0, 1).toDouble() : null;

  /// ¿Tiene sentido preguntar con quién? (películas y series)
  bool get canHaveCompany => kind != MediaKind.libro;

  List<String> get withNames => splitNames(watchedWith);

  /// "Vista con Ana y Pablo", "Vista a solas" o '' si no se ha indicado.
  String get companyText {
    if (!canHaveCompany) return '';
    if (company == 1) return 'Vista a solas';
    if (company == 2) {
      final n = withNames;
      return n.isEmpty ? 'Vista en compañía' : 'Vista con ${joinNames(n)}';
    }
    return '';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'alt': altTitle,
        'year': year,
        'creator': creator,
        'status': status.name,
        'rating': rating,
        'review': review,
        'rec': recommendedBy,
        'progress': progress,
        'synopsis': synopsis,
        if (synopsisSource.isNotEmpty) 'synSrc': synopsisSource,
        'cover': cover,
        'source': source,
        if (qid != 0) 'qid': qid,
        if (genres != 0) 'genres': genres,
        if (company != 0) 'company': company,
        if (watchedWith.isNotEmpty) 'with': watchedWith,
        if (list.isNotEmpty) 'list': list,
        if (tag.isNotEmpty) 'tag': tag,
        if (starred) 'star': true,
        if (pages > 0) 'pages': pages,
        if (page > 0) 'page': page,
        'added': added.toIso8601String(),
        'finished': finished?.toIso8601String(),
      };

  factory MediaItem.fromJson(Map<String, dynamic> j) => MediaItem(
        id: j['id'] as int,
        kind: MediaKind.values.byName(j['kind'] as String),
        title: j['title'] as String,
        altTitle: (j['alt'] ?? '') as String,
        year: j['year'] as int?,
        creator: (j['creator'] ?? '') as String,
        status: MediaStatus.values.byName((j['status'] ?? 'pendiente') as String),
        rating: (j['rating'] ?? 0) as int,
        review: (j['review'] ?? '') as String,
        recommendedBy: (j['rec'] ?? '') as String,
        progress: (j['progress'] ?? '') as String,
        synopsis: (j['synopsis'] ?? '') as String,
        synopsisSource: (j['synSrc'] ?? '') as String,
        cover: j['cover'] as String?,
        source: (j['source'] ?? 'manual') as String,
        qid: (j['qid'] ?? 0) as int,
        genres: (j['genres'] ?? 0) as int,
        company: (j['company'] ?? 0) as int,
        watchedWith: (j['with'] ?? '') as String,
        list: (j['list'] ?? '') as String,
        tag: (j['tag'] ?? '') as String,
        starred: (j['star'] ?? false) as bool,
        pages: (j['pages'] ?? 0) as int,
        page: (j['page'] ?? 0) as int,
        added: DateTime.parse(j['added'] as String),
        finished: j['finished'] == null ? null : DateTime.parse(j['finished'] as String),
      );
}

/// "Ana, Pablo" → ['Ana', 'Pablo'] (sin vacíos ni repetidos).
List<String> splitNames(String s) {
  final out = <String>[];
  for (final raw in s.split(RegExp(r'[,;]| y '))) {
    final n = raw.trim();
    if (n.isNotEmpty && !out.any((o) => normalizeText(o) == normalizeText(n))) out.add(n);
  }
  return out;
}

/// ['Ana', 'Pablo', 'Luis'] → "Ana, Pablo y Luis".
String joinNames(List<String> n) => n.length <= 1
    ? n.join()
    : '${n.sublist(0, n.length - 1).join(', ')} y ${n.last}';

/// Texto normalizado para comparar títulos (sin tildes ni mayúsculas ni signos).
String normalizeText(String s) {
  final b = StringBuffer();
  var lastSpace = true;
  for (final cu in s.toLowerCase().runes) {
    String? ch;
    if ((cu >= 97 && cu <= 122) || (cu >= 48 && cu <= 57)) {
      ch = String.fromCharCode(cu);
    } else if (cu < 128) {
      ch = null; // signos y espacios
    } else {
      ch = _fold[cu];
    }
    if (ch == null) {
      if (!lastSpace) b.write(' ');
      lastSpace = true;
    } else {
      b.write(ch);
      lastSpace = false;
    }
  }
  return b.toString().trimRight();
}

final Map<int, String> _fold = () {
  const pairs = {
    'a': 'àáâãäåāăąǎ',
    'e': 'èéêëēėęěẽ',
    'i': 'ìíîïīįıĩ',
    'o': 'òóôõöøōőǒ',
    'u': 'ùúûüūůűųũ',
    'c': 'çćčĉċ',
    'd': 'ďđ',
    'g': 'ğĝġ',
    'l': 'łľĺ',
    'n': 'ñńňņ',
    'r': 'řŕ',
    's': 'śšşŝș',
    't': 'ťţț',
    'y': 'ýÿ',
    'z': 'źżž',
  };
  final m = <int, String>{};
  pairs.forEach((k, v) {
    for (final r in v.runes) {
      m[r] = k;
    }
  });
  m['ß'.runes.first] = 'ss';
  m['œ'.runes.first] = 'oe';
  m['æ'.runes.first] = 'ae';
  return m;
}();
