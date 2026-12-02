import 'package:flutter/material.dart';

import 'store.dart';

/// Ajustes de la búsqueda en internet del apartado Ocio (desactivada por defecto).
class OnlineSettingsSection extends StatefulWidget {
  final Store store;
  const OnlineSettingsSection({super.key, required this.store});
  @override
  State<OnlineSettingsSection> createState() => _OnlineSettingsSectionState();
}

class _OnlineSettingsSectionState extends State<OnlineSettingsSection> {
  late final _key = TextEditingController(text: widget.store.tmdbKey);

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Ocio: búsqueda en internet', style: Theme.of(context).textTheme.titleMedium),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: const Icon(Icons.public),
        title: const Text('Buscar también en internet'),
        subtitle: Text(store.onlineSearch
            ? 'Activada: se envía lo que buscas y el identificador de los títulos que ves (para traer carátulas y sinopsis) a Open Library, Wikidata/Wikipedia y TMDB si pones tu clave. Tu lista y tus datos no salen del móvil.'
            : 'Desactivada: la app no usa internet. Solo busca en su catálogo incluido (sin carátulas ni sinopsis).'),
        value: store.onlineSearch,
        onChanged: (v) => store.setOnline(v),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          'El catálogo incluido (con nombres en inglés y castellano y géneros) procede de Wikidata, de dominio público (CC0).',
          style: TextStyle(fontSize: 11, color: cs.outline),
        ),
      ),
      if (store.onlineSearch) ...[
        TextField(
          controller: _key,
          onChanged: (v) => store.setOnline(true, key: v),
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Clave de TMDB (opcional)',
            helperText: 'Mejora películas y series: carátulas y sinopsis en castellano. Es gratis en themoviedb.org → Ajustes → API.',
            helperMaxLines: 3,
            prefixIcon: Icon(Icons.key),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Datos: Open Library (libros), Wikidata (CC0), Wikipedia (textos CC BY-SA) y TMDB. Este producto usa la API de TMDB pero no está respaldado ni certificado por TMDB.',
          style: TextStyle(fontSize: 11, color: cs.outline),
        ),
      ],
    ]);
  }
}

/// Pide permiso para usar internet en Ocio y lo activa. Devuelve true si queda activado.
Future<bool> askEnableOnline(BuildContext context, Store store) async {
  if (store.onlineSearch) return true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.public),
      title: const Text('Carátulas, sinopsis y más títulos'),
      content: const Text(
          'Para ver carátulas y sinopsis y buscar títulos que no están en el catálogo, '
          'la app necesita consultar servicios públicos (Wikidata/Wikipedia y Open Library; '
          'TMDB si pones tu clave).\n\n'
          'Solo se envía el texto que buscas y el identificador de los títulos que ves. '
          'Tu lista, tus notas y el resto de tus datos siguen guardados solo en el móvil.\n\n'
          'Puedes desactivarlo cuando quieras en Ajustes.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Ahora no')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Activar')),
      ],
    ),
  );
  if (ok != true) return false;
  await store.setOnline(true);
  return true;
}
