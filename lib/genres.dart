/// Géneros de películas, series y libros. El orden (bit) coincide con GENRES de
/// tool/build_catalog.py: el catálogo guarda una máscara de bits por título.
const genreNames = [
  'Acción',
  'Aventura',
  'Animación',
  'Comedia',
  'Crimen',
  'Documental',
  'Drama',
  'Fantasía',
  'Terror',
  'Musical',
  'Misterio',
  'Romance',
  'Ciencia ficción',
  'Suspense',
  'Bélica',
  'Western',
  'Histórica',
  'Biografía',
  'Infantil y familiar',
  'Deportes',
  'Poesía',
  'Ensayo y no ficción',
  'Juvenil',
];

/// Mismas reglas que el generador del catálogo (sobre textos en inglés).
final _genreRules = [
  r'\baction\b|martial art|kung fu|wuxia|superhero|disaster|samurai|chanbara|swashbuck',
  r'adventure|swashbuck|sword-and-sandal|pirate|jungle|road movie',
  r'animat|\banime\b|cartoon|stop-motion|stop motion',
  r'comed|sitcom|satir|parod|slapstick|mockumentary|humou?r|farce|tragicomed',
  r'crime|criminal|gangster|heist|mafia|yakuza|police|detective|\bnoir\b|neo-noir|prison',
  r'documentar|docudrama|docuseries',
  r'drama|coming-of-age|coming of age|tragedy|melodrama|tragicomed',
  r'fantasy|fairy tale|sword and sorcery|supernatural|magic realism|magical realism|myth',
  r'horror|slasher|zombie|vampire|splatter|\bghost|gothic|monster|werewolf',
  r'musical|\bmusic|\bdance|(?<!space )opera\b|operetta|concert',
  r'myster|whodunit|detective',
  r'romance|romantic|\blove\b',
  r'science fiction|sci-fi|cyberpunk|dystopi|space opera|apocalyptic|time travel|kaiju|tokusatsu|steampunk|\balien|utopi|mecha',
  r'thriller|suspense|psychological|\bspy\b|espionage|giallo',
  r'\bwar\b|military|anti-war|world war',
  r'western',
  r'histor|period|costume|alternate history',
  r'biograph|biopic|memoir|diary',
  r'children|\bfamily|\bkids?\b|juvenile',
  r'sport|boxing|football|baseball|basketball|soccer|olympic',
  r'poetry|\bpoem|\bverse|sonnet|haiku',
  r'essay|non-fiction|nonfiction|philosoph|treatise|self-help|popular science|travel literature|reportage|journalism|true crime',
  r'young adult|\bteen',
].map((p) => RegExp(p)).toList();

/// Géneros a partir de etiquetas en inglés (p. ej. temas de Open Library).
int genresFromText(Iterable<String> labels) {
  var m = 0;
  for (final raw in labels) {
    final l = raw.toLowerCase();
    for (var b = 0; b < _genreRules.length; b++) {
      if (_genreRules[b].hasMatch(l)) m |= 1 << b;
    }
  }
  return m;
}

int genreBit(String name) => 1 << genreNames.indexOf(name);

List<String> genreList(int mask) => [
      for (var b = 0; b < genreNames.length; b++)
        if (mask & (1 << b) != 0) genreNames[b],
    ];

/// "Drama · Crimen" (como mucho [max] géneros).
String genreLabel(int mask, {int max = 3}) => genreList(mask).take(max).join(' · ');

/// Géneros de TMDB (películas y series) → máscara.
int genresFromTmdb(Iterable<int> ids) {
  const map = {
    28: ['Acción'],
    12: ['Aventura'],
    16: ['Animación'],
    35: ['Comedia'],
    80: ['Crimen'],
    99: ['Documental'],
    18: ['Drama'],
    10751: ['Infantil y familiar'],
    14: ['Fantasía'],
    36: ['Histórica'],
    27: ['Terror'],
    10402: ['Musical'],
    9648: ['Misterio'],
    10749: ['Romance'],
    878: ['Ciencia ficción'],
    53: ['Suspense'],
    10752: ['Bélica'],
    37: ['Western'],
    10759: ['Acción', 'Aventura'],
    10762: ['Infantil y familiar'],
    10765: ['Ciencia ficción', 'Fantasía'],
    10768: ['Bélica'],
  };
  var m = 0;
  for (final id in ids) {
    for (final n in map[id] ?? const <String>[]) {
      m |= genreBit(n);
    }
  }
  return m;
}
