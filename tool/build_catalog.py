#!/usr/bin/env python3
"""Genera assets/catalog.tsv con películas, series y libros de Wikidata (CC0).

Formato (una línea por título, ordenadas de más a menos conocidas):
    tipo \t año \t título en inglés \t título en castellano \t autor/director \t qid \t géneros

tipo: f = película, s = serie, b = libro.
qid: número del elemento de Wikidata (sirve para buscar carátula y sinopsis).
géneros: máscara de bits según GENRES (en el mismo orden que lib/genres.dart).
páginas: solo libros, si se conoce (columna 9).
otros: más títulos en castellano (Wikipedia en español, alias, Latinoamérica) separados
por «;»; solo sirven para buscar.
Uso:  python tool/build_catalog.py
Necesita internet solo al ejecutarse; la app luego funciona sin conexión.
Si se interrumpe, al relanzarlo continúa donde se quedó (usa un caché en tool/.cache).
"""
import glob
import hashlib
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

UA = 'OfflineCatalogBuilder/1.0 (script de construccion de catalogo)'
ENDPOINT = 'https://query.wikidata.org/sparql'
CACHE = os.path.join(os.path.dirname(__file__), '.cache')
WORKERS = 3

# tipo -> (clases de Wikidata, mínimo de ediciones en Wikipedia, propiedad del creador)
KINDS = {
    'f': (['Q11424', 'Q202866', 'Q24869', 'Q93204', 'Q226730'], 0, 'P57'),
    's': (['Q5398426', 'Q1259759', 'Q63952888', 'Q117467246'], 1, 'P57'),
    'b': (['Q7725634', 'Q571', 'Q8261', 'Q277759'], 1, 'P50'),
}
# clases añadidas después (se listan aparte para aprovechar la caché de las primeras):
# telefilmes; cuentos, teatro, novela ligera, manga, cómic y series de cómic
MORE_CLASSES = {
    'f': ['Q506240'],
    's': [],
    'b': ['Q49084', 'Q25379', 'Q747381', 'Q8274', 'Q21198342', 'Q1004', 'Q14406742', 'Q1667921'],
}
# franjas de popularidad (para que cada consulta de la lista sea pequeña)
BANDS = [(200, 10**9), (100, 199), (60, 99), (40, 59), (30, 39), (24, 29), (20, 23),
         (17, 19), (15, 16), (13, 14), (11, 12), (9, 10), (7, 8), (4, 6),
         (3, 3), (2, 2), (1, 1), (0, 0)]

# Géneros (bit = posición). Se asignan por palabras clave en la etiqueta inglesa del género.
GENRES = [
    ('Acción', r'\baction\b|martial art|kung fu|wuxia|superhero|disaster|samurai|chanbara|swashbuck'),
    ('Aventura', r'adventure|swashbuck|sword-and-sandal|pirate|jungle|road movie'),
    ('Animación', r'animat|\banime\b|cartoon|stop-motion|stop motion'),
    ('Comedia', r'comed|sitcom|satir|parod|slapstick|mockumentary|humou?r|farce|tragicomed'),
    ('Crimen', r'crime|criminal|gangster|heist|mafia|yakuza|police|detective|\bnoir\b|neo-noir|prison'),
    ('Documental', r'documentar|docudrama|docuseries'),
    ('Drama', r'drama|coming-of-age|coming of age|tragedy|melodrama|tragicomed'),
    ('Fantasía', r'fantasy|fairy tale|sword and sorcery|supernatural|magic realism|magical realism|myth'),
    ('Terror', r'horror|slasher|zombie|vampire|splatter|\bghost|gothic|monster|werewolf'),
    ('Musical', r'musical|\bmusic|\bdance|(?<!space )opera\b|operetta|concert'),
    ('Misterio', r'myster|whodunit|detective'),
    ('Romance', r'romance|romantic|\blove\b'),
    ('Ciencia ficción', r'science fiction|sci-fi|cyberpunk|dystopi|space opera|apocalyptic|time travel|kaiju|tokusatsu|steampunk|\balien|utopi|mecha'),
    ('Suspense', r'thriller|suspense|psychological|\bspy\b|espionage|giallo'),
    ('Bélica', r'\bwar\b|military|anti-war|world war'),
    ('Western', r'western'),
    ('Histórica', r'histor|period|costume|alternate history'),
    ('Biografía', r'biograph|biopic|memoir|diary'),
    ('Infantil y familiar', r'children|\bfamily|\bkids?\b|juvenile'),
    ('Deportes', r'sport|boxing|football|baseball|basketball|soccer|olympic'),
    ('Poesía', r'poetry|\bpoem|\bverse|sonnet|haiku'),
    ('Ensayo y no ficción', r'essay|non-fiction|nonfiction|philosoph|treatise|self-help|popular science|travel literature|reportage|journalism|true crime'),
    ('Juvenil', r'young adult|\bteen'),
]
GENRE_RE = [re.compile(p) for _, p in GENRES]
ANIMATED, DOCUMENTARY = 'Q202866', 'Q93204'


def run(query, tries=8):
    data = urllib.parse.urlencode({'query': query, 'format': 'json'}).encode()
    for i in range(tries):
        try:
            req = urllib.request.Request(ENDPOINT, data=data, headers={
                'User-Agent': UA, 'Accept': 'application/sparql-results+json'})
            with urllib.request.urlopen(req, timeout=170) as r:
                return json.load(r)['results']['bindings']
        except Exception as e:
            wait = min(60, 6 * (i + 1))
            print(f'  reintento {i + 1} ({type(e).__name__}); espero {wait}s',
                  file=sys.stderr, flush=True)
            time.sleep(wait)
    raise SystemExit('Wikidata no responde')


def val(b, k):
    return b[k]['value'] if k in b else None


def qid_of(b, k='item'):
    return val(b, k).rsplit('/', 1)[1]


def cached(name, fn):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, name + '.json')
    if os.path.exists(path):
        with open(path, encoding='utf-8') as f:
            return json.load(f)
    data = fn()
    tmp = path + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        json.dump(data, f)
    os.replace(tmp, path)
    return data


def load_all(prefix):
    for path in glob.glob(os.path.join(CACHE, prefix + '*.json')):
        with open(path, encoding='utf-8') as f:
            yield json.load(f)


def h(ids):
    return hashlib.md5(' '.join(ids).encode()).hexdigest()[:14]


def chunked(fn_name, kind, todo, step, fetch, label):
    """Procesa `todo` por lotes en paralelo; cada lote queda en caché con sus ids."""
    chunks = [todo[i:i + step] for i in range(0, len(todo), step)]
    done = [0]

    def work(chunk):
        res = cached(f'{fn_name}_{kind}_{h(chunk)}', lambda: {'ids': chunk, 'rows': fetch(chunk)})
        done[0] += 1
        if done[0] % 25 == 0 or done[0] == len(chunks):
            print(f'{kind} {label} {done[0]}/{len(chunks)}', flush=True)
        return res

    with ThreadPoolExecutor(WORKERS) as ex:
        return list(ex.map(work, chunks))


LABEL_FILTER = '''FILTER EXISTS { ?item rdfs:label ?lab. FILTER(LANG(?lab) IN ("en", "es", "mul")) }'''


def list_items(kind):
    found = {}
    base, minsl, _ = KINDS[kind]
    for classes, suffix in ((base, ''), (MORE_CLASSES[kind], '_m' + h(MORE_CLASSES[kind])[:6])):
        if classes:
            _list_classes(kind, classes, minsl, suffix, found)
    return found


def _list_classes(kind, classes, minsl, suffix, found):
    values = ' '.join('wd:' + c for c in classes)
    for lo, hi in BANDS:
        if lo < minsl:
            lo = minsl
        if lo > hi:
            continue
        extra = ''  # filtrar aquí por etiqueta hace que Wikidata no responda a tiempo
        q = f'''SELECT ?item ?sl WHERE {{
  VALUES ?cls {{ {values} }}
  ?item wdt:P31 ?cls; wikibase:sitelinks ?sl.
  FILTER(?sl >= {lo} && ?sl <= {hi}) {extra} }}'''
        name = f'list_{kind}_{lo}_{hi}' + ('_l' if extra else '') + suffix
        rows = cached(name, lambda q=q: [[qid_of(b), int(val(b, 'sl'))] for b in run(q)])
        for qid, sl in rows:
            found[qid] = max(sl, found.get(qid, 0))
        print(f'{kind}{suffix} franja {lo}-{hi}: {len(rows)} (total {len(found)})', flush=True)


def details(kind, qids):
    cprop = KINDS[kind][2]
    out = {}
    for old in load_all(f'det_{kind}_'):  # caché de la versión anterior
        for r in old:
            out[r['id']] = r
    for c in load_all(f'det2_{kind}_'):
        for r in c['rows']:
            out[r['id']] = r
        for q in c['ids']:
            out.setdefault(q, None)
    todo = [q for q in qids if q not in out]

    def fetch(chunk):
        values = ' '.join('wd:' + q for q in chunk)
        q = f'''SELECT ?item (SAMPLE(?en0) AS ?en) (SAMPLE(?es0) AS ?es)
       (MIN(?y0) AS ?y) (SAMPLE(?cr0) AS ?cr) WHERE {{
  VALUES ?item {{ {values} }}
  OPTIONAL {{ ?item rdfs:label ?en0. FILTER(LANG(?en0) = "en") }}
  OPTIONAL {{ ?item rdfs:label ?es0. FILTER(LANG(?es0) = "es") }}
  OPTIONAL {{ ?item wdt:P577 ?dt. BIND(YEAR(?dt) AS ?y0) }}
  OPTIONAL {{ ?item wdt:{cprop} ?c. ?c rdfs:label ?cr0. FILTER(LANG(?cr0) = "en") }}
}} GROUP BY ?item'''
        return [{'id': qid_of(b), 'en': val(b, 'en'), 'es': val(b, 'es'),
                 'y': val(b, 'y'), 'cr': val(b, 'cr')} for b in run(q)]

    print(f'{kind} detalles: {len(out)} en caché, faltan {len(todo)}', flush=True)
    for c in chunked('det2', kind, todo, 300, fetch, 'detalles'):
        for r in c['rows']:
            out[r['id']] = r
    return {k: v for k, v in out.items() if v}


def genres_of(kind, qids):
    """qid -> conjunto de qids de género (P136) y clases animación/documental (P31)."""
    out = {}
    for c in load_all(f'gen_{kind}_'):
        for q in c['ids']:
            out.setdefault(q, set())
        for q, g in c['rows']:
            out.setdefault(q, set()).add(g)
    todo = [q for q in qids if q not in out]

    def fetch(chunk):
        values = ' '.join('wd:' + q for q in chunk)
        q = f'''SELECT ?item ?g WHERE {{
  VALUES ?item {{ {values} }}
  {{ ?item wdt:P136 ?g }} UNION {{ ?item wdt:P31 ?g. FILTER(?g IN (wd:{ANIMATED}, wd:{DOCUMENTARY})) }}
}}'''
        return [[qid_of(b), qid_of(b, 'g')] for b in run(q) if '/Q' in val(b, 'g')]

    print(f'{kind} géneros: faltan {len(todo)}', flush=True)
    for c in chunked('gen', kind, todo, 400, fetch, 'géneros'):
        for q in c['ids']:
            out.setdefault(q, set())
        for q, g in c['rows']:
            out[q].add(g)
    return out


def spanish_names(kind, qids):
    """qid -> nombres en castellano: título del artículo de Wikipedia en español,
    alias y variantes de Latinoamérica (p. ej. «Origen» / «El origen» para Inception)."""
    out = {}
    for c in load_all(f'esn_{kind}_'):
        for q in c['ids']:
            out.setdefault(q, [])
        for q, k, t in c['rows']:
            out.setdefault(q, []).append((k, t))
    todo = [q for q in qids if q not in out]

    def fetch(chunk):
        values = ' '.join('wd:' + q for q in chunk)
        q = f'''SELECT ?item ?k ?t WHERE {{
  VALUES ?item {{ {values} }}
  {{ ?a schema:about ?item; schema:isPartOf <https://es.wikipedia.org/>; schema:name ?t. BIND("w" AS ?k) }}
  UNION {{ ?item skos:altLabel ?t. FILTER(LANG(?t) IN ("es", "es-419", "es-mx", "es-ar", "es-es")) BIND("a" AS ?k) }}
  UNION {{ ?item rdfs:label ?t. FILTER(LANG(?t) IN ("es-419", "es-mx", "es-ar", "es-es")) BIND("a" AS ?k) }}
}}'''
        return [[qid_of(b), val(b, 'k'), val(b, 't')] for b in run(q)]

    print(f'{kind} nombres en castellano: faltan {len(todo)}', flush=True)
    for c in chunked('esn', kind, todo, 400, fetch, 'nombres en castellano'):
        for q in c['ids']:
            out.setdefault(q, [])
        for q, k, t in c['rows']:
            out[q].append((k, t))
    return out


PAREN = re.compile(r'\s*\([^()]*\)\s*$')


def norm(t):
    """Aproximación a normalizeText de la app (solo para comparar)."""
    import unicodedata
    t = unicodedata.normalize('NFKD', (t or '').lower())
    t = ''.join(ch for ch in t if not unicodedata.combining(ch))
    return ' '.join(re.sub(r'[^a-z0-9]+', ' ', t).split())


def pages_of(qids):
    """Libros: número de páginas (P1104)."""
    out = {}
    for c in load_all('pg_b_'):
        for q in c['ids']:
            out.setdefault(q, 0)
        for q, n in c['rows']:
            out[q] = n
    todo = [q for q in qids if q not in out]

    def fetch(chunk):
        values = ' '.join('wd:' + q for q in chunk)
        q = f'''SELECT ?item (MAX(?p) AS ?n) WHERE {{ VALUES ?item {{ {values} }}
  ?item wdt:P1104 ?p }} GROUP BY ?item'''
        rows = []
        for b in run(q):
            try:
                n = int(float(val(b, 'n')))
                if 10 <= n <= 20000:
                    rows.append([qid_of(b), n])
            except Exception:
                pass
        return rows

    print(f'b páginas: faltan {len(todo)}', flush=True)
    for c in chunked('pg', 'b', todo, 400, fetch, 'páginas'):
        for q in c['ids']:
            out.setdefault(q, 0)
        for q, n in c['rows']:
            out[q] = n
    return out


LATIN = re.compile(r"^[A-Za-z0-9\u00C0-\u024F\s'’.,:;!?¡¿()&\-–—/+#\"«»]+$")
NATIVE_PREF = ['fr', 'it', 'pt', 'ca', 'de', 'nl', 'sv', 'da', 'nb', 'fi', 'pl', 'cs', 'ro', 'hu', 'tr', 'id',
               'tl', 'eu', 'gl', 'ja-latn', 'zh-latn-pinyin']


def native_titles(kind, qids):
    """Títulos de los que no tienen nombre en inglés ni castellano: el título original
    (P1476) o una etiqueta en otro idioma con alfabeto latino, para poder buscarlos."""
    out = {}
    for c in load_all(f'nat_{kind}_'):
        for q in c['ids']:
            out.setdefault(q, None)
        for q, t in c['rows']:
            out[q] = t
    todo = [q for q in qids if q not in out]

    def fetch(chunk):
        values = ' '.join('wd:' + q for q in chunk)
        q = f'''SELECT ?item ?t ?l (LANG(?l) AS ?lang) WHERE {{ VALUES ?item {{ {values} }}
  {{ ?item wdt:P1476 ?t }} UNION {{ ?item rdfs:label ?l }} }}'''
        cand = {}
        for b in run(q):
            item = qid_of(b)
            t = val(b, 't')
            if t:
                cand.setdefault(item, {})['_t'] = t
            l = val(b, 'l')
            if l:
                cand.setdefault(item, {})[val(b, 'lang')] = l
        rows = []
        for item, c in cand.items():
            pick = None
            if c.get('_t') and LATIN.match(c['_t']):
                pick = c['_t']
            else:
                for lang in NATIVE_PREF:
                    if lang in c and LATIN.match(c[lang]):
                        pick = c[lang]
                        break
                if pick is None:
                    for lang, t in c.items():
                        if lang != '_t' and LATIN.match(t):
                            pick = t
                            break
            if pick:
                rows.append([item, pick])
        return rows

    print(f'{kind} títulos originales: faltan {len(todo)}', flush=True)
    for c in chunked('nat', kind, todo, 300, fetch, 'títulos originales'):
        for q in c['ids']:
            out.setdefault(q, None)
        for q, t in c['rows']:
            out[q] = t
    return out


def genre_masks(all_genre_ids):
    """qid de género -> máscara de bits, según su etiqueta inglesa."""
    labels = {}
    for c in load_all('glab_'):
        labels.update(c['rows'])
        for q in c['ids']:
            labels.setdefault(q, '')
    todo = sorted(q for q in all_genre_ids if q not in labels)

    def fetch(chunk):
        values = ' '.join('wd:' + q for q in chunk)
        q = f'''SELECT ?g ?l WHERE {{ VALUES ?g {{ {values} }}
  ?g rdfs:label ?l. FILTER(LANG(?l) = "en") }}'''
        return {qid_of(b, 'g'): val(b, 'l') for b in run(q)}

    for c in chunked('glab', 'x', todo, 400, fetch, 'etiquetas de género'):
        labels.update(c['rows'])
    masks = {}
    for q, l in labels.items():
        l = (l or '').lower()
        m = 0
        for bit, rx in enumerate(GENRE_RE):
            if rx.search(l):
                m |= 1 << bit
        masks[q] = m
    masks[ANIMATED] = masks.get(ANIMATED, 0) | (1 << 2)
    masks[DOCUMENTARY] = masks.get(DOCUMENTARY, 0) | (1 << 5)
    return masks


EN_ORDER = ['en', 'en-gb', 'en-ca', 'en-au', 'mul']
ES_ORDER = ['es', 'es-419', 'es-mx', 'es-ar', 'mul']


def tidy(text):
    """Algunas etiquetas vienen TODO EN MAYÚSCULAS: las pasa a formato título."""
    if len(text) > 4 and text.isupper():
        return text.title()
    return text


def apply_labels(d, labels):
    for target, order in (('en', EN_ORDER), ('es', ES_ORDER)):
        if not d[target]:
            for l in order:
                if l in labels:
                    d[target] = labels[l]
                    break


def fill_labels(kind, det, pop, old_ids):
    """Rellena títulos en inglés/castellano vacíos con variantes regionales (en-gb, es-419, mul…)."""
    found = {}
    for rows in load_all(f'lab_{kind}_'):  # versión anterior
        for qid, lang, text in rows:
            found.setdefault(qid, {})[lang] = text
    done = set()
    for c in load_all(f'lab2_{kind}_'):
        done.update(c['ids'])
        for qid, lang, text in c['rows']:
            found.setdefault(qid, {})[lang] = text
    todo = [q for q, d in det.items()
            if (not d['en'] or not d['es']) and q not in old_ids and q not in done
            and (pop.get(q, 0) >= 4 or (not d['en'] and not d['es']))]
    langs = ', '.join('"%s"' % l for l in EN_ORDER + ES_ORDER)

    def fetch(chunk):
        values = ' '.join('wd:' + q for q in chunk)
        q = f'''SELECT ?item (LANG(?l) AS ?lang) ?l WHERE {{
  VALUES ?item {{ {values} }}
  ?item rdfs:label ?l. FILTER(LANG(?l) IN ({langs})) }}'''
        return [[qid_of(b), val(b, 'lang'), val(b, 'l')] for b in run(q)]

    print(f'{kind} etiquetas: faltan {len(todo)}', flush=True)
    for c in chunked('lab2', kind, todo, 400, fetch, 'etiquetas'):
        for qid, lang, text in c['rows']:
            found.setdefault(qid, {})[lang] = text
    for qid, labels in found.items():
        if qid in det:
            apply_labels(det[qid], labels)
    for rows in load_all(f'api_{kind}_'):  # repaso con la API en vivo (versión anterior)
        for qid, labels in rows.items():
            if qid in det:
                apply_labels(det[qid], labels)
    for d in det.values():
        for k in ('en', 'es'):
            if d[k]:
                d[k] = tidy(d[k])


def main():
    qid_re = re.compile(r'^Q\d+$')
    old_ids = {}
    lines = []
    all_gen = {}
    per_kind = {}
    for kind in KINDS:
        pop = list_items(kind)
        order = sorted(pop, key=lambda q: (-pop[q], int(q[1:])))
        old = set()
        for rows in load_all(f'det_{kind}_'):
            old.update(r['id'] for r in rows)
        det = details(kind, order)
        fill_labels(kind, det, pop, old)
        gens = genres_of(kind, order)
        esn = spanish_names(kind, [q for q in order if pop[q] >= 1])
        untitled = [q for q in order if det.get(q) and not det[q]['en'] and not det[q]['es']]
        nat = native_titles(kind, untitled)
        for q, t in nat.items():
            if t and q in det:
                det[q]['en'] = t  # título original (se muestra tal cual)
        pages = pages_of(order) if kind == 'b' else {}
        for s in gens.values():
            for g in s:
                all_gen[g] = 1
        per_kind[kind] = (pop, order, det, gens, esn, pages)
    masks = genre_masks(list(all_gen))
    clean = lambda s: (s or '').replace('\t', ' ').replace('\n', ' ').strip()
    for kind, (pop, order, det, gens, esn, pages) in per_kind.items():
        n = 0
        for q in order:
            d = det.get(q)
            if not d:
                continue
            en, es = d['en'], d['es']
            if en and qid_re.match(en):
                en = None
            if es and qid_re.match(es):
                es = None
            title = en or es
            if not title:
                continue
            if es == en:
                es = None
            names = esn.get(q, [])
            wiki = [PAREN.sub('', t).strip() for k, t in names if k == 'w']
            if en and not es and wiki and norm(wiki[0]) != norm(en):
                es = wiki[0]  # título del artículo de Wikipedia en español
            seen = {norm(en), norm(es)}
            extra = []
            for t in wiki + [t for k, t in names if k == 'a']:
                t = clean(t)
                n_ = norm(t)
                if n_ and n_ not in seen and len(t) <= 80 and len(extra) < 4:
                    seen.add(n_)
                    extra.append(t.replace(';', ','))
            m = 0
            for g in gens.get(q, ()):
                m |= masks.get(g, 0)
            y = d['y']
            year = str(int(float(y))) if y else ''
            lines.append((pop[q], int(q[1:]), '\t'.join([
                kind, year, clean(title), clean(es if en else ''), clean(d['cr']),
                q[1:], str(m) if m else '', ';'.join(extra),
                str(pages[q]) if pages.get(q) else ''])))
            n += 1
        print(f'{kind}: {n} títulos', flush=True)
    lines.sort(key=lambda t: (-t[0], t[1]))
    with open('assets/catalog.tsv', 'w', encoding='utf-8', newline='\n') as f:
        for _, _, line in lines:
            f.write(line + '\n')
    print(f'Listo: {len(lines)} títulos')


if __name__ == '__main__':
    main()
    sys.stdout.flush()
    os._exit(0)  # salir sin esperar a hilos o recursos colgados
