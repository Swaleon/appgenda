# Appgenda

Agenda personal para Android, hecha con Flutter, que funciona **sin conexión**: calendario, recordatorios, notas,
entrenamientos, ocio y cuentas en una sola app.

**[Descargar el APK](../../releases/latest)**

<p align="center">
  <img src="docs/screenshots/entrenamiento.png" alt="Entrenamiento: estado muscular sobre el modelo 3D del cuerpo" width="240">
  <img src="docs/screenshots/ocio.png" alt="Ocio: ranking de películas con carátulas y valoraciones" width="240">
  <img src="docs/screenshots/notas.png" alt="Notas de texto y de voz" width="240">
</p>

## Funciones

- **Agenda**: calendario, eventos, medicamentos y recordatorios con notificaciones locales.
- **Notas**: de texto y de voz (grabación y reproducción en la app).
- **Entrenamiento**: planificador semanal flexible (mover, intercambiar y saltar días sin romper la racha), sesiones con
  cronómetro y descansos, registro de entrenamientos ya hechos, metas con gráficos de progreso y fecha estimada.
  Incluye un **modelo 3D del cuerpo** con 30 grupos musculares que se gira con el dedo y una biblioteca de **más de 300
  ejercicios** con pictogramas animados.
- **Ocio**: catálogo incluido de **387.000 películas, series y libros** (Wikidata), con títulos en castellano de
  España y Latinoamérica, lista personal (por ver, en curso, terminados), notas, ranking, géneros y con quién lo viste.
  Búsqueda en internet opcional (Open Library, Wikidata, TMDB), desactivada por defecto.
- **Cuentas**: gastos compartidos con amigos, divididos entre varios y con pagos parciales.
- Buscador global, 37 paletas de color con prueba de contraste, pestañas ocultables y copias de seguridad automáticas
  diarias con restauración desde archivo.

## Detalles técnicos

- Flutter / Dart, sin backend: los datos se guardan en el dispositivo, con escrituras en cola y recuperación
  automática de la última copia si el archivo se daña.
- El catálogo de 387.000 títulos se carga en segundo plano (isolate) en un formato compacto.
- Modelo 3D del cuerpo y pictogramas dibujados por código, sin imágenes externas.
- Tests de widgets, de diseño con letra grande y pantallas pequeñas, y de contraste de paletas.

## Compilar

```bash
flutter pub get
flutter build apk --release
```

`tool/build_catalog.py` regenera `assets/catalog.tsv` a partir de Wikidata.

## Licencia

Código bajo licencia [MIT](LICENSE). Los datos del catálogo proceden de [Wikidata](https://www.wikidata.org/) (CC0).
