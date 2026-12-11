import 'workout.dart';

/// Guía de técnica de un movimiento: cómo colocarse, pasos, errores frecuentes,
/// respiración y un consejo para progresar.
class ExGuide {
  final String setup;
  final List<String> steps;
  final List<String> mistakes;
  final String? breath;
  final String? tip;
  const ExGuide(this.setup, this.steps, this.mistakes, {this.breath, this.tip});
}

const _bS = 'Coge aire antes de bajar y suéltalo al hacer el esfuerzo (al subir o empujar). Mantén el abdomen firme.';
const _bHold = 'Respira con calma durante todo el tiempo; no aguantes el aire.';
const _bStretch = 'Respira lento y profundo. En cada espiración, relaja un poco más la zona.';
const _bCardio = 'Respira de forma rítmica. Si no puedes decir una frase corta, baja un poco la intensidad.';
const _bPull = 'Suelta el aire al tirar y cógelo al volver despacio.';

/// Guías por patrón de movimiento (el mismo patrón sirve a varias variantes).
const patternGuides = <String, ExGuide>{
  // ── Piernas ──
  'squat': ExGuide('Barra apoyada en la parte alta de la espalda (no en el cuello), pies a la anchura de los hombros y puntas algo abiertas.', [
    'Coge aire, aprieta el abdomen y saca la barra del soporte con dos pasos cortos atrás.',
    'Baja llevando la cadera atrás y abajo, con las rodillas siguiendo la dirección de los pies.',
    'Desciende hasta que los muslos queden al menos paralelos al suelo, con la espalda neutra.',
    'Sube empujando el suelo con todo el pie, cadera y pecho a la vez.',
  ], [
    'Rodillas que se van hacia dentro al subir.',
    'Levantar los talones o cargar el peso en las puntas.',
    'Redondear la zona lumbar al final de la bajada.',
  ], tip: 'Si te cuesta bajar con la espalda recta, trabaja la movilidad de tobillo y cadera o pon un disco fino bajo los talones.'),
  'squatFront': ExGuide('Barra apoyada sobre los hombros por delante, codos altos y apuntando al frente.', [
    'Mantén los codos arriba durante todo el movimiento.',
    'Baja con el torso lo más vertical posible, rodillas hacia delante y fuera.',
    'Llega a paralelo o algo más y sube sin perder la posición de los codos.',
  ], [
    'Dejar caer los codos (la barra rueda hacia delante).',
    'Inclinar el tronco y convertirlo en un buenos días.',
  ], tip: 'Si las muñecas molestan, agarra la barra solo con dos dedos o cruza los brazos.'),
  'goblet': ExGuide('Sujeta la mancuerna o kettlebell pegada al pecho con ambas manos, codos hacia abajo.', [
    'Pies algo más abiertos que la cadera y puntas un poco hacia fuera.',
    'Baja entre las rodillas con el pecho alto y los codos rozando la cara interna de las rodillas.',
    'Sube empujando el suelo y aprieta los glúteos arriba.',
  ], [
    'Separar la pesa del cuerpo.',
    'Encoger la espalda al bajar.',
  ], tip: 'Es la mejor sentadilla para aprender: el peso delante te ayuda a mantenerte erguido.'),
  'squatBody': ExGuide('De pie, pies a la anchura de los hombros y brazos al frente para equilibrarte.', [
    'Lleva la cadera atrás como si fueras a sentarte en una silla.',
    'Baja hasta donde mantengas la espalda recta y los talones apoyados.',
    'Sube estirando cadera y rodillas a la vez.',
  ], [
    'Rodillas hacia dentro.',
    'Bajar muy rápido y rebotar.',
  ], tip: 'Para progresar: más lento al bajar (3 s), pausa abajo o pasa a sentadilla con peso.'),
  'jumpSquat': ExGuide('De pie, pies a la anchura de la cadera.', [
    'Baja a media sentadilla llevando los brazos atrás.',
    'Salta de forma explosiva estirando todo el cuerpo y subiendo los brazos.',
    'Aterriza suave sobre la parte delantera del pie y baja directamente a la siguiente.',
  ], [
    'Caer con las piernas rectas (golpe en rodillas).',
    'Rodillas hacia dentro al aterrizar.',
  ], breath: 'Suelta el aire en el salto y cógelo al aterrizar.', tip: 'Calidad antes que cantidad: para cuando los aterrizajes dejen de ser suaves.'),
  'wallSit': ExGuide('Espalda apoyada en la pared y pies separados un paso de ella.', [
    'Desliza la espalda hasta que los muslos queden paralelos al suelo.',
    'Rodillas a 90°, justo encima de los tobillos.',
    'Mantén la posición el tiempo marcado.',
  ], [
    'Apoyar las manos en los muslos.',
    'Rodillas por delante de las puntas de los pies.',
  ], breath: _bHold),
  'lunge': ExGuide('De pie, pies a la anchura de la cadera y tronco erguido.', [
    'Da un paso largo al frente.',
    'Baja hasta que ambas rodillas formen unos 90° y la de atrás casi roce el suelo.',
    'Vuelve empujando con el talón del pie delantero.',
  ], [
    'Paso demasiado corto (la rodilla se va muy adelante).',
    'Inclinar el tronco o perder el equilibrio lateral.',
  ], tip: 'Imagina que caminas sobre dos raíles, no sobre una cuerda: así ganas estabilidad.'),
  'splitSquat': ExGuide('Pie trasero apoyado en un banco por el empeine y pie delantero a un paso largo.', [
    'Baja en vertical flexionando la rodilla delantera.',
    'Desciende hasta que el muslo delantero quede paralelo al suelo.',
    'Sube empujando con el pie delantero, sin impulsarte con el de atrás.',
  ], [
    'Pie delantero demasiado cerca del banco.',
    'Rodilla delantera hacia dentro.',
  ], tip: 'Inclinar un poco el tronco carga más el glúteo; recto, más el cuádriceps.'),
  'lateralLunge': ExGuide('De pie con los pies juntos.', [
    'Da un paso amplio hacia un lado.',
    'Lleva la cadera atrás flexionando esa rodilla y deja la otra pierna estirada.',
    'Empuja con el pie para volver al centro.',
  ], [
    'Levantar el talón de la pierna que se flexiona.',
    'Redondear la espalda.',
  ]),
  'stepUp': ExGuide('Frente a un cajón o banco estable a la altura de la rodilla aproximadamente.', [
    'Apoya un pie entero en el cajón.',
    'Sube empujando con esa pierna hasta quedar de pie arriba.',
    'Baja despacio con la misma pierna controlando el movimiento.',
  ], [
    'Impulsarse con la pierna de abajo.',
    'Cajón demasiado alto para tu nivel.',
  ]),
  'legPress': ExGuide('Sentado en la prensa con la espalda bien apoyada y los pies a la anchura de la cadera en la plataforma.', [
    'Quita los seguros y baja la plataforma flexionando las rodillas.',
    'Baja hasta que la cadera empiece a despegarse del respaldo (sin pasar de ahí).',
    'Empuja con todo el pie hasta casi estirar las piernas, sin bloquear las rodillas.',
  ], [
    'Bloquear las rodillas arriba.',
    'Levantar la zona lumbar del respaldo al bajar.',
  ], tip: 'Pies altos en la plataforma: más glúteo e isquios; bajos: más cuádriceps.'),
  'legExt': ExGuide('Sentado en la máquina, rodillas alineadas con el eje y el rodillo sobre los tobillos.', [
    'Agárrate a las asas y mantén la espalda apoyada.',
    'Estira las piernas hasta casi bloquear y aprieta el cuádriceps un segundo.',
    'Baja despacio sin dejar caer el peso.',
  ], [
    'Dar tirones o balancearse.',
    'Bajar de golpe.',
  ]),
  'legCurl': ExGuide('Tumbado o sentado en la máquina, con las rodillas alineadas con el eje y el rodillo por encima de los talones.', [
    'Flexiona las rodillas llevando los talones hacia los glúteos.',
    'Aprieta un instante arriba.',
    'Vuelve despacio hasta casi estirar.',
  ], [
    'Levantar la cadera del banco.',
    'Recorrido corto.',
  ]),
  'hipThrust': ExGuide('Parte alta de la espalda apoyada en un banco, barra sobre la cadera (con protector) y pies apoyados a la anchura de la cadera.', [
    'Empuja con los talones y eleva la cadera hasta que el tronco quede paralelo al suelo.',
    'Aprieta fuerte los glúteos arriba con la barbilla hacia el pecho.',
    'Baja controlando sin apoyar del todo.',
  ], [
    'Arquear la zona lumbar en lugar de extender la cadera.',
    'Pies muy lejos (trabajan más los isquios).',
  ], tip: 'Arriba, las espinillas deberían quedar verticales.'),
  'bridge': ExGuide('Tumbado boca arriba, rodillas flexionadas y pies apoyados cerca de los glúteos.', [
    'Aprieta los glúteos y eleva la cadera.',
    'Forma una línea recta de hombros a rodillas.',
    'Baja despacio.',
  ], [
    'Arquear la espalda arriba.',
    'Empujar con las puntas en vez de con los talones.',
  ], tip: 'Para hacerlo más difícil: a una pierna o con una pausa de 2 s arriba.'),
  'calfRaise': ExGuide('De pie con la parte delantera de los pies en un escalón y los talones fuera.', [
    'Sube todo lo posible poniéndote de puntillas.',
    'Mantén un segundo arriba.',
    'Baja despacio hasta notar el estiramiento.',
  ], [
    'Rebotar abajo.',
    'Doblar las rodillas para ayudarte.',
  ], tip: 'Con las rodillas flexionadas (sentado) trabaja más el sóleo.'),
  'donkey': ExGuide('A cuatro apoyos, manos bajo los hombros y rodillas bajo la cadera.', [
    'Con la rodilla doblada, eleva una pierna empujando el talón hacia el techo.',
    'Aprieta el glúteo arriba sin arquear la espalda.',
    'Baja controlando y repite.',
  ], [
    'Girar la cadera hacia un lado.',
    'Arquear la zona lumbar.',
  ]),
  'abductor': ExGuide('Sentado en la máquina con la espalda apoyada y las almohadillas por fuera de las rodillas.', [
    'Abre las piernas empujando hacia fuera.',
    'Mantén un segundo la apertura máxima.',
    'Cierra despacio sin que choquen las placas.',
  ], ['Balancear el tronco.', 'Dejar caer el peso al cerrar.']),
  'adductor': ExGuide('Sentado en la máquina con las almohadillas por dentro de las rodillas.', [
    'Cierra las piernas apretando hacia dentro.',
    'Aprieta un segundo con las rodillas juntas.',
    'Abre despacio hasta un estiramiento cómodo.',
  ], ['Abrir más de lo cómodo.', 'Usar impulso.']),
  'sideLegRaise': ExGuide('Tumbado de lado, piernas estiradas una sobre otra y cabeza apoyada en el brazo.', [
    'Eleva la pierna de arriba con la punta mirando al frente.',
    'Sube hasta unos 45°.',
    'Baja despacio sin apoyarla del todo.',
  ], ['Girar la punta hacia arriba (trabaja otro músculo).', 'Echar la cadera hacia atrás.']),
  'deadlift': ExGuide('Barra sobre la mitad del pie, pies a la anchura de la cadera, agarre justo por fuera de las piernas.', [
    'Baja la cadera, pecho alto y espalda neutra; tensa los dorsales como si escondieras las axilas.',
    'Empuja el suelo con las piernas manteniendo la barra pegada al cuerpo.',
    'Al pasar las rodillas, lleva la cadera adelante hasta quedar erguido.',
    'Baja invirtiendo el movimiento: cadera atrás primero y luego rodillas.',
  ], [
    'Redondear la espalda.',
    'Separar la barra de las piernas.',
    'Echarse hacia atrás arriba exagerando la extensión.',
  ], breath: 'Coge aire y aprieta el abdomen antes de despegar la barra; suéltalo arriba o al terminar la repetición.',
  tip: 'Aprende primero con poco peso y vídeo de lado: la espalda debe verse igual de recta durante todo el levantamiento.'),
  'rdl': ExGuide('De pie con la barra o mancuernas delante de los muslos y las rodillas ligeramente flexionadas.', [
    'Lleva la cadera atrás deslizando el peso por los muslos.',
    'Baja hasta notar tensión en los isquios (normalmente por debajo de las rodillas).',
    'Vuelve empujando la cadera adelante y aprieta los glúteos.',
  ], [
    'Doblar mucho las rodillas (se convierte en peso muerto normal).',
    'Redondear la espalda para bajar más.',
  ], breath: _bS, tip: 'El movimiento es de bisagra de cadera: imagina que cierras una puerta con el culo.'),
  'goodMorning': ExGuide('Barra sobre la parte alta de la espalda, rodillas ligeramente flexionadas.', [
    'Lleva la cadera atrás inclinando el tronco con la espalda recta.',
    'Baja hasta notar estiramiento en los isquios.',
    'Sube con los glúteos.',
  ], ['Redondear la espalda.', 'Usar demasiado peso.'], tip: 'Empieza con la barra sola o un palo.'),
  'swing': ExGuide('Kettlebell en el suelo un poco por delante, pies algo más abiertos que la cadera.', [
    'Agárrala con las dos manos y llévala atrás entre las piernas (bisagra de cadera).',
    'Extiende la cadera de forma explosiva para lanzarla hasta la altura del pecho.',
    'Déjala caer y vuelve a llevarla atrás para la siguiente.',
  ], [
    'Hacer una sentadilla en lugar de una bisagra.',
    'Subirla con los brazos (los brazos solo guían).',
  ], breath: 'Suelta el aire con fuerza en cada impulso de cadera.'),
  'clean': ExGuide('Barra delante de las espinillas, posición de peso muerto.', [
    'Levanta la barra pegada al cuerpo hasta medio muslo.',
    'Extiende cadera y rodillas de forma explosiva y encoge los hombros.',
    'Mete los codos rápido por debajo y recibe la barra sobre los hombros con las rodillas algo flexionadas.',
  ], ['Tirar con los brazos demasiado pronto.', 'Recibir con los codos bajos.'], tip: 'Técnica compleja: aprende con un entrenador y poco peso.'),
  'thruster': ExGuide('Barra o mancuernas sobre los hombros por delante.', [
    'Haz una sentadilla frontal completa.',
    'Al subir, aprovecha el impulso para empujar el peso por encima de la cabeza.',
    'Baja el peso a los hombros mientras inicias la siguiente sentadilla.',
  ], ['Pararse entre la sentadilla y el empuje.', 'Arquear la espalda arriba.']),
  'backExt': ExGuide('En el banco de hiperextensiones con la cadera apoyada en el borde y los pies sujetos.', [
    'Baja el tronco con la espalda recta.',
    'Sube hasta quedar en línea con las piernas.',
    'Aprieta glúteos y lumbares sin pasar de la horizontal.',
  ], ['Hiperextender (subir de más).', 'Dar tirones.']),
  'superman': ExGuide('Tumbado boca abajo con los brazos estirados al frente.', [
    'Eleva a la vez brazos, pecho y piernas unos centímetros.',
    'Mantén un par de segundos mirando al suelo.',
    'Baja despacio.',
  ], ['Levantar la cabeza mirando al frente.', 'Subir con impulso.']),

  // ── Pecho ──
  'bench': ExGuide('Tumbado en el banco, ojos bajo la barra, pies firmes en el suelo y escápulas juntas y hacia abajo.', [
    'Agarra la barra algo más abierto que los hombros y sácala del soporte con los brazos estirados.',
    'Baja controlando hasta rozar el pecho a la altura del esternón, con los codos a unos 45° del cuerpo.',
    'Empuja hacia arriba y ligeramente hacia atrás hasta estirar los brazos.',
  ], [
    'Abrir los codos a 90° (sufren los hombros).',
    'Rebotar la barra en el pecho.',
    'Levantar los glúteos del banco.',
  ], tip: 'Usa siempre seguros o una persona que te ayude cuando vayas cerca del fallo.'),
  'incline': ExGuide('Banco inclinado a 30-45°, escápulas juntas y pies firmes.', [
    'Saca el peso con los brazos estirados sobre la parte alta del pecho.',
    'Baja hasta la parte alta del pecho con los codos algo por debajo de los hombros.',
    'Empuja hasta estirar los brazos.',
  ], ['Inclinación excesiva (pasa a trabajar el hombro).', 'Arquear la espalda en exceso.']),
  'fly': ExGuide('Tumbado con un peso en cada mano sobre el pecho (o en la máquina o polea), codos ligeramente flexionados.', [
    'Abre los brazos en arco manteniendo la misma flexión de codo.',
    'Baja hasta notar estiramiento en el pecho, sin pasar la línea de los hombros.',
    'Cierra el arco como si abrazaras un árbol.',
  ], ['Estirar del todo los codos.', 'Bajar demasiado y forzar el hombro.']),
  'pullover': ExGuide('Tumbado en el banco sujetando una mancuerna con las dos manos sobre el pecho.', [
    'Lleva la mancuerna hacia atrás por encima de la cabeza con los codos algo flexionados.',
    'Baja hasta notar estiramiento en pecho y dorsales.',
    'Vuelve a la posición inicial.',
  ], ['Flexionar y estirar los codos (se convierte en tríceps).', 'Arquear la espalda.']),
  'pushup': ExGuide('Manos en el suelo algo más abiertas que los hombros y cuerpo en línea recta de cabeza a talones.', [
    'Aprieta abdomen y glúteos.',
    'Baja el pecho hacia el suelo con los codos a unos 45°.',
    'Empuja hasta estirar los brazos sin perder la línea.',
  ], [
    'Hundir la cadera o subirla en pico.',
    'Abrir los codos en cruz.',
  ], tip: 'Si aún no puedes, apoya las manos en un banco; cuanto más alto, más fácil.'),
  'dips': ExGuide('Agarrado a las paralelas con los brazos estirados.', [
    'Baja flexionando los codos con el tronco algo inclinado al frente.',
    'Desciende hasta que el brazo quede paralelo al suelo.',
    'Empuja hasta estirar los brazos.',
  ], ['Bajar demasiado (molestias en el hombro).', 'Encoger los hombros hacia las orejas.'], tip: 'Tronco más vertical: más tríceps; inclinado: más pecho.'),

  // ── Hombros ──
  'ohp': ExGuide('De pie o sentado, peso a la altura de los hombros y abdomen apretado.', [
    'Empuja el peso hacia arriba en línea recta.',
    'Al pasar la cara, mete un poco la cabeza "por la ventana" que forman los brazos.',
    'Estira los brazos arriba y baja controlando.',
  ], ['Arquear mucho la espalda.', 'Empujar el peso hacia delante en lugar de arriba.'], tip: 'Aprieta glúteos para no arquear la espalda.'),
  'frontRaise': ExGuide('De pie con los pesos delante de los muslos.', [
    'Eleva los brazos al frente con los codos ligeramente flexionados.',
    'Sube hasta la altura de los hombros.',
    'Baja despacio.',
  ], ['Balancearse para subir.', 'Subir por encima de la cabeza.']),
  'lateral': ExGuide('De pie, pesos a los lados y ligera inclinación del tronco al frente.', [
    'Eleva los brazos hacia los lados con los codos algo flexionados.',
    'Sube hasta la altura de los hombros, guiando con los codos.',
    'Baja despacio sin dejar caer.',
  ], ['Encoger los hombros (trabaja el trapecio).', 'Usar impulso o demasiado peso.'], tip: 'Mejor poco peso y bien hecho: es un músculo pequeño.'),
  'rearDelt': ExGuide('Tronco inclinado casi paralelo al suelo (o en máquina o polea), brazos colgando.', [
    'Abre los brazos hacia los lados con los codos algo flexionados.',
    'Lleva los codos hacia atrás hasta la altura de los hombros.',
    'Baja controlando.',
  ], ['Juntar las escápulas en exceso (trabaja la espalda media).', 'Levantar el tronco.']),
  'upright': ExGuide('De pie con la barra o mancuernas delante de los muslos, agarre a la anchura de los hombros.', [
    'Sube el peso pegado al cuerpo guiando con los codos.',
    'Para cuando los codos lleguen a la altura de los hombros.',
    'Baja despacio.',
  ], ['Agarre muy cerrado (molestias en hombro y muñeca).', 'Subir los codos más allá de los hombros.']),
  'shrug': ExGuide('De pie con los pesos a los lados o delante.', [
    'Sube los hombros hacia las orejas.',
    'Aprieta un segundo arriba.',
    'Baja despacio.',
  ], ['Hacer círculos con los hombros.', 'Doblar los codos.']),
  'facePull': ExGuide('Polea a la altura de la cara con cuerda.', [
    'Tira de la cuerda hacia la cara separando las manos.',
    'Lleva los codos altos y atrás, rotando los hombros hacia fuera.',
    'Vuelve despacio.',
  ], ['Tirar con la espalda echándose atrás.', 'Codos bajos.'], breath: _bPull),
  'extRot': ExGuide('Codo pegado al costado y doblado a 90°, con banda o polea.', [
    'Gira el antebrazo hacia fuera sin separar el codo del cuerpo.',
    'Llega hasta donde puedas sin mover el tronco.',
    'Vuelve despacio.',
  ], ['Separar el codo.', 'Usar demasiada resistencia.'], tip: 'Ejercicio de salud del hombro: poco peso y muchas repeticiones.'),

  // ── Brazos ──
  'curl': ExGuide('De pie, codos pegados al cuerpo y palmas hacia delante (o según la variante).', [
    'Flexiona los codos subiendo el peso hacia los hombros.',
    'Aprieta el bíceps arriba sin adelantar los codos.',
    'Baja despacio hasta casi estirar.',
  ], ['Balancear el cuerpo.', 'Mover los codos adelante y atrás.', 'Bajar solo a medias.'], tip: 'Bajar en 2-3 segundos es igual de importante que subir.'),
  'wristCurl': ExGuide('Sentado con los antebrazos apoyados en los muslos y las muñecas fuera.', [
    'Deja que el peso baje con la muñeca.',
    'Flexiona la muñeca subiendo el peso.',
    'Baja despacio.',
  ], ['Mover los antebrazos.', 'Demasiado peso.']),
  'triOverhead': ExGuide('De pie o sentado con el peso por encima de la cabeza, codos apuntando al techo.', [
    'Baja el peso por detrás de la cabeza doblando solo los codos.',
    'Desciende hasta notar estiramiento en el tríceps.',
    'Estira los brazos arriba.',
  ], ['Abrir los codos.', 'Arquear la espalda.']),
  'pushdown': ExGuide('Frente a la polea alta, codos pegados al cuerpo.', [
    'Empuja la barra o cuerda hacia abajo hasta estirar los brazos.',
    'Aprieta el tríceps abajo.',
    'Sube despacio hasta que los antebrazos queden paralelos al suelo.',
  ], ['Separar los codos del cuerpo.', 'Echar el peso del cuerpo encima.']),
  'kickback': ExGuide('Inclinado con el tronco casi horizontal y el brazo pegado al cuerpo, codo a 90°.', [
    'Estira el codo llevando la mancuerna hacia atrás.',
    'Aprieta el tríceps con el brazo estirado.',
    'Vuelve despacio a 90°.',
  ], ['Mover el hombro.', 'Balancear el peso.']),
  'skull': ExGuide('Tumbado en el banco con la barra Z sobre el pecho, brazos estirados.', [
    'Baja la barra hacia la frente doblando solo los codos.',
    'Para justo antes de tocar la frente.',
    'Estira los brazos.',
  ], ['Abrir los codos.', 'Mover los hombros.']),

  // ── Espalda ──
  'row': ExGuide('Inclinado con la espalda recta (unos 45°), rodillas algo flexionadas y peso colgando.', [
    'Tira del peso hacia el abdomen llevando los codos atrás.',
    'Junta las escápulas arriba.',
    'Baja controlando hasta estirar los brazos.',
  ], ['Redondear la espalda.', 'Levantar el tronco para ayudarte.'], breath: _bPull),
  'rowSeated': ExGuide('Sentado frente a la polea o máquina, pecho alto y piernas algo flexionadas.', [
    'Tira hacia el abdomen llevando los codos pegados atrás.',
    'Junta las escápulas un segundo.',
    'Estira los brazos dejando que los hombros vayan un poco adelante.',
  ], ['Balancear el tronco atrás.', 'Encoger los hombros.'], breath: _bPull),
  'pulldown': ExGuide('Sentado en la máquina con los muslos bajo los rodillos, agarre algo más abierto que los hombros.', [
    'Saca el pecho y tira de la barra hacia la parte alta del pecho.',
    'Lleva los codos hacia abajo y atrás.',
    'Sube controlando hasta estirar los brazos.',
  ], ['Tirar por detrás de la nuca.', 'Echarse muy atrás.'], breath: _bPull),
  'pullup': ExGuide('Colgado de la barra con los brazos estirados y agarre algo más abierto que los hombros.', [
    'Baja los hombros y junta las escápulas antes de tirar.',
    'Sube llevando los codos hacia las costillas hasta pasar la barbilla de la barra.',
    'Baja despacio hasta estirar los brazos.',
  ], ['Balancearse o patalear.', 'Medias repeticiones.'], breath: _bPull, tip: 'Si aún no puedes, usa una banda elástica o haz solo la bajada lenta (negativas).'),
  'invRow': ExGuide('Tumbado bajo una barra baja o anillas, cuerpo recto y talones apoyados.', [
    'Tira del pecho hacia la barra.',
    'Junta las escápulas arriba.',
    'Baja despacio.',
  ], ['Hundir la cadera.', 'Tirar con el cuello.'], breath: _bPull, tip: 'Cuanto más horizontal estés, más difícil.'),
  'straightArm': ExGuide('De pie frente a la polea alta con los brazos estirados.', [
    'Lleva la barra o cuerda hacia los muslos con los brazos rectos.',
    'Aprieta los dorsales abajo.',
    'Sube despacio.',
  ], ['Doblar los codos.', 'Inclinarse mucho.']),

  // ── Core ──
  'crunch': ExGuide('Tumbado boca arriba, rodillas flexionadas y manos junto a las sienes o cruzadas en el pecho.', [
    'Despega los hombros del suelo acercando las costillas a la cadera.',
    'Aprieta el abdomen un segundo.',
    'Baja despacio sin apoyar la cabeza del todo.',
  ], ['Tirar del cuello con las manos.', 'Subir con impulso.'], breath: 'Suelta el aire al subir.'),
  'situp': ExGuide('Tumbado boca arriba con las rodillas flexionadas y los pies apoyados.', [
    'Sube el tronco completo hasta quedar sentado.',
    'Baja despacio vértebra a vértebra.',
    'Repite sin tirones.',
  ], ['Tirar del cuello.', 'Dejarse caer.'], breath: 'Suelta el aire al subir.'),
  'legRaise': ExGuide('Tumbado boca arriba con las piernas estiradas y las manos bajo los glúteos.', [
    'Eleva las piernas juntas hasta la vertical.',
    'Baja despacio sin tocar el suelo.',
    'Mantén la zona lumbar pegada al suelo.',
  ], ['Arquear la espalda al bajar.', 'Bajar de golpe.'], tip: 'Si la espalda se despega, dobla un poco las rodillas.'),
  'hangLegRaise': ExGuide('Colgado de la barra con los brazos estirados.', [
    'Eleva las rodillas (o las piernas estiradas) hacia el pecho.',
    'Enrolla un poco la pelvis arriba.',
    'Baja controlando sin balancearte.',
  ], ['Balancearse.', 'Subir solo hasta la cadera sin enrollar la pelvis.']),
  'plank': ExGuide('Apoyado en antebrazos y puntas de los pies, codos bajo los hombros.', [
    'Forma una línea recta de cabeza a talones.',
    'Aprieta abdomen y glúteos.',
    'Mantén la posición el tiempo marcado.',
  ], ['Hundir o subir la cadera.', 'Mirar al frente (tensión en el cuello).'], breath: _bHold, tip: 'Mejor 3 series de 30 s perfectas que una de 2 min mal hecha.'),
  'sidePlank': ExGuide('De lado apoyado en un antebrazo, codo bajo el hombro y piernas estiradas.', [
    'Eleva la cadera hasta formar una línea recta.',
    'Mantén sin dejar caer la cadera.',
    'Cambia de lado.',
  ], ['Dejar caer la cadera.', 'Girar el tronco.'], breath: _bHold),
  'twist': ExGuide('Sentado con las rodillas flexionadas y el tronco algo inclinado atrás.', [
    'Gira el tronco hacia un lado llevando las manos o el peso junto a la cadera.',
    'Gira hacia el otro lado.',
    'Mantén la espalda larga.',
  ], ['Mover solo los brazos.', 'Redondear la espalda.']),
  'climber': ExGuide('En posición de flexión con los brazos estirados.', [
    'Lleva una rodilla hacia el pecho.',
    'Cambia rápido de pierna como si corrieras.',
    'Mantén la cadera baja y estable.',
  ], ['Subir la cadera.', 'Apoyar el peso atrás.'], breath: _bCardio),
  'deadBug': ExGuide('Tumbado boca arriba, brazos al techo y rodillas a 90° sobre la cadera.', [
    'Pega la zona lumbar al suelo.',
    'Estira a la vez un brazo atrás y la pierna contraria.',
    'Vuelve y cambia de lado.',
  ], ['Despegar la espalda del suelo.', 'Hacerlo deprisa.']),
  'birdDog': ExGuide('A cuatro apoyos, manos bajo los hombros y rodillas bajo la cadera.', [
    'Estira a la vez un brazo al frente y la pierna contraria atrás.',
    'Mantén un par de segundos sin mover la cadera.',
    'Vuelve y cambia de lado.',
  ], ['Arquear la espalda.', 'Girar la cadera.']),
  'hollow': ExGuide('Tumbado boca arriba con brazos y piernas estirados.', [
    'Pega la zona lumbar al suelo.',
    'Despega hombros y piernas formando una banana.',
    'Mantén la posición.',
  ], ['Despegar la zona lumbar.', 'Aguantar el aire.'], breath: _bHold, tip: 'Más fácil con las rodillas dobladas o los brazos a los lados.'),
  'vup': ExGuide('Tumbado boca arriba con brazos y piernas estirados.', [
    'Sube a la vez tronco y piernas intentando tocar los pies.',
    'Forma una V arriba.',
    'Baja despacio a la vez.',
  ], ['Tirones.', 'Doblar mucho las piernas.']),
  'wheel': ExGuide('De rodillas sujetando la rueda bajo los hombros.', [
    'Rueda hacia delante estirando el cuerpo con el abdomen apretado.',
    'Llega hasta donde mantengas la espalda recta.',
    'Vuelve tirando con el abdomen.',
  ], ['Hundir la zona lumbar.', 'Ir más lejos de lo que controlas.']),
  'woodchop': ExGuide('De lado a la polea (alta o baja) con los brazos estirados.', [
    'Gira el tronco llevando el agarre en diagonal hacia el lado contrario.',
    'Pivota los pies y la cadera acompañando.',
    'Vuelve despacio.',
  ], ['Tirar solo con los brazos.', 'Redondear la espalda.']),
  'pallof': ExGuide('De lado a la polea o banda a la altura del pecho, agarre junto al esternón.', [
    'Empuja las manos al frente hasta estirar los brazos.',
    'Aguanta sin dejar que la polea te gire.',
    'Vuelve las manos al pecho.',
  ], ['Girar el tronco.', 'Colocarse demasiado cerca.'], breath: _bHold),
  'sideBend': ExGuide('De pie con un peso en una mano.', [
    'Inclina el tronco hacia el lado del peso.',
    'Vuelve a la vertical con el oblicuo contrario.',
    'Cambia de lado.',
  ], ['Inclinarse adelante o atrás.', 'Usar un peso en cada mano (se anulan).']),

  // ── Cardio ──
  'run': ExGuide('Postura erguida, mirada al frente y brazos relajados a unos 90°.', [
    'Pisa bajo tu centro de gravedad con zancadas cortas y frecuentes.',
    'Mueve los brazos adelante y atrás, sin cruzarlos.',
    'Mantén un ritmo con el que puedas hablar (continuo) o alterna rápido y suave (series).',
  ], ['Zancadas muy largas golpeando con el talón.', 'Empezar demasiado rápido.'], breath: _bCardio,
  tip: 'Para mejorar: la mayoría de tu semana a ritmo cómodo y 1 día de series. Sube el volumen poco a poco (unos 10 % a la semana).'),
  'walk': ExGuide('Tronco erguido, hombros relajados.', [
    'Apoya talón y rueda hasta la punta.',
    'Balancea los brazos de forma natural.',
    'Mantén un paso con el que respires algo más rápido pero puedas hablar.',
  ], ['Mirar al suelo.', 'Pasos demasiado largos.'], breath: _bCardio),
  'bike': ExGuide('Sillín a la altura de la cadera: con el pedal abajo, la rodilla queda casi estirada.', [
    'Pedalea de forma redonda empujando y tirando.',
    'Mantén el tronco estable y los hombros relajados.',
    'Ajusta la resistencia para mantener la cadencia.',
  ], ['Sillín muy bajo (molestias en rodilla).', 'Balancear la cadera.'], breath: _bCardio),
  'swim': ExGuide('Cuerpo horizontal y alineado en el agua.', [
    'Alarga cada brazada y gira el cuerpo con ella.',
    'Patea desde la cadera con las piernas casi estiradas.',
    'Respira girando la cabeza, sin levantarla.',
  ], ['Levantar la cabeza para respirar.', 'Patear con las rodillas.'], breath: 'Suelta el aire bajo el agua y coge aire al girar.'),
  'rowMachine': ExGuide('Sentado en el remo con los pies sujetos y los brazos estirados.', [
    'Empuja primero con las piernas.',
    'Luego inclina un poco el tronco atrás y tira del mango hacia el abdomen.',
    'Vuelve en orden inverso: brazos, tronco y piernas.',
  ], ['Tirar con los brazos antes que con las piernas.', 'Redondear la espalda.'], breath: _bCardio),
  'rope': ExGuide('De pie, codos cerca del cuerpo y comba detrás.', [
    'Gira la comba con las muñecas.',
    'Salta bajo, sobre las puntas.',
    'Mantén un ritmo constante.',
  ], ['Saltar muy alto.', 'Mover los brazos enteros.'], breath: _bCardio),
  'jack': ExGuide('De pie con los pies juntos y los brazos a los lados.', [
    'Salta abriendo piernas y subiendo los brazos por encima de la cabeza.',
    'Salta de nuevo cerrando piernas y bajando los brazos.',
    'Mantén un ritmo constante.',
  ], ['Caer con las piernas rígidas.', 'Encoger los hombros.'], breath: _bCardio),
  'burpee': ExGuide('De pie.', [
    'Baja en cuclillas y apoya las manos.',
    'Lleva los pies atrás a posición de flexión (y haz una flexión si quieres).',
    'Recoge los pies, levántate y salta con los brazos arriba.',
  ], ['Hundir la cadera en la plancha.', 'Aterrizar con las piernas rectas.'], breath: _bCardio),
  'boxJump': ExGuide('De pie frente a un cajón estable.', [
    'Lleva los brazos atrás y baja un poco.',
    'Salta al cajón y aterriza suave con las rodillas flexionadas.',
    'Ponte de pie arriba y baja andando (no saltando).',
  ], ['Cajón demasiado alto.', 'Aterrizar con las rodillas hacia dentro.']),
  'battleRope': ExGuide('De pie, rodillas flexionadas y un extremo de la cuerda en cada mano.', [
    'Alterna los brazos arriba y abajo creando ondas.',
    'Mantén el abdomen firme y la cadera baja.',
    'Conserva el ritmo durante el intervalo.',
  ], ['Erguirse del todo.', 'Mover solo las muñecas.'], breath: _bCardio),
  'punch': ExGuide('Posición de guardia: pies separados, uno adelantado, manos protegiendo la cara.', [
    'Lanza el golpe girando cadera y hombro.',
    'Estira el brazo sin bloquear el codo.',
    'Recoge rápido la mano a la guardia.',
  ], ['Bajar la otra mano.', 'Golpear solo con el brazo.'], breath: 'Suelta un poco de aire en cada golpe.'),

  // ── Movilidad y yoga ──
  'downDog': ExGuide('A cuatro apoyos con las manos un poco por delante de los hombros.', [
    'Eleva la cadera estirando brazos y piernas (forma una V invertida).',
    'Empuja el suelo y lleva el pecho hacia los muslos.',
    'Acerca los talones al suelo sin forzar.',
  ], ['Redondear la espalda (dobla las rodillas si hace falta).', 'Encoger los hombros.'], breath: _bStretch),
  'warrior': ExGuide('De pie con una pierna adelante y otra atrás, separadas.', [
    'Flexiona la rodilla delantera a 90° sobre el tobillo.',
    'Estira los brazos (arriba o en cruz según la postura).',
    'Mantén la pierna de atrás firme y estirada.',
  ], ['Rodilla delantera hacia dentro.', 'Hundirse en la zona lumbar.'], breath: _bStretch),
  'sunSalute': ExGuide('De pie, pies juntos y manos en el pecho.', [
    'Sube los brazos, inclínate hacia los pies y lleva las piernas atrás a plancha.',
    'Baja a cobra y luego eleva la cadera a perro boca abajo.',
    'Vuelve caminando con los pies a las manos y sube.',
  ], ['Ir deprisa sin respirar.', 'Forzar la espalda en la cobra.'], breath: 'Inspira al abrir o subir y espira al cerrar o bajar.'),
  'tree': ExGuide('De pie sobre una pierna.', [
    'Apoya la planta del otro pie en el tobillo, la pantorrilla o el muslo (nunca en la rodilla).',
    'Junta las manos en el pecho o súbelas.',
    'Fija la mirada en un punto y mantén.',
  ], ['Apoyar el pie sobre la rodilla.', 'Sacar la cadera hacia un lado.'], breath: _bHold),
  'child': ExGuide('De rodillas, siéntate sobre los talones.', [
    'Inclínate al frente hasta apoyar la frente en el suelo.',
    'Estira los brazos al frente o déjalos junto a las piernas.',
    'Relaja la espalda y respira.',
  ], ['Forzar si molestan las rodillas (pon un cojín).'], breath: _bStretch),
  'cobra': ExGuide('Tumbado boca abajo con las manos bajo los hombros.', [
    'Empuja suave el suelo elevando el pecho.',
    'Mantén la cadera apoyada y los hombros lejos de las orejas.',
    'Baja despacio.',
  ], ['Subir más de lo cómodo.', 'Encoger los hombros.'], breath: _bStretch),
  'catCow': ExGuide('A cuatro apoyos.', [
    'Al inspirar, hunde la espalda y mira al frente (vaca).',
    'Al espirar, redondea la espalda hacia el techo (gato).',
    'Alterna despacio siguiendo la respiración.',
  ], ['Moverse deprisa.', 'Mover solo el cuello.'], breath: _bStretch),
  'hamStretch': ExGuide('Sentado con las piernas estiradas (o una pierna en un escalón).', [
    'Inclínate desde la cadera con la espalda larga.',
    'Llega hasta notar estiramiento detrás del muslo.',
    'Mantén sin rebotar.',
  ], ['Redondear la espalda para llegar más lejos.', 'Rebotar.'], breath: _bStretch),
  'quadStretch': ExGuide('De pie, apoyado en una pared si lo necesitas.', [
    'Lleva el talón hacia el glúteo sujetando el pie.',
    'Mantén las rodillas juntas y la cadera adelante.',
    'Mantén y cambia de pierna.',
  ], ['Separar la rodilla.', 'Arquear la espalda.'], breath: _bStretch),
  'chestStretch': ExGuide('De pie.', [
    'Entrelaza las manos detrás de la espalda (o apoya el antebrazo en un marco de puerta).',
    'Abre el pecho llevando los hombros atrás.',
    'Mantén sin forzar el hombro.',
  ], ['Arquear la espalda.', 'Forzar el hombro.'], breath: _bStretch),
  'hipStretch': ExGuide('En posición de zancada con la rodilla de atrás apoyada.', [
    'Lleva la cadera adelante.',
    'Aprieta el glúteo de la pierna de atrás.',
    'Mantén y cambia de lado.',
  ], ['Arquear la zona lumbar.', 'Rodilla delantera por delante del pie.'], breath: _bStretch),

  // ── Funcional y otros ──
  'getup': ExGuide('Tumbado boca arriba con la kettlebell en una mano y el brazo estirado al techo.', [
    'Apóyate en el codo y luego en la mano contraria.',
    'Eleva la cadera, pasa la pierna por debajo y quédate de rodillas.',
    'Ponte de pie sin dejar de mirar la pesa; vuelve en orden inverso.',
  ], ['Doblar el brazo de la pesa.', 'Ir deprisa.'], tip: 'Aprende primero sin peso o con un zapato encima del puño.'),
  'farmer': ExGuide('De pie con una pesa pesada en cada mano.', [
    'Ponte erguido con los hombros atrás.',
    'Camina con pasos cortos y firmes.',
    'Mantén el abdomen apretado durante el recorrido.',
  ], ['Encoger los hombros.', 'Inclinarse hacia un lado.'], breath: _bHold),
  'sled': ExGuide('Inclinado hacia el trineo con los brazos estirados en las barras.', [
    'Empuja con zancadas potentes.',
    'Mantén la espalda recta y el cuerpo inclinado.',
    'Conserva un ritmo constante.',
  ], ['Erguirse.', 'Pasos muy cortos.'], breath: _bCardio),
  'neckFlex': ExGuide('Sentado o de pie con la espalda recta.', [
    'Pon una mano en la frente.',
    'Empuja la cabeza contra la mano sin moverla (isométrico).',
    'Mantén unos segundos y relaja.',
  ], ['Empujar con fuerza máxima.', 'Seguir si duele o marea.'], breath: _bHold),
  'neckExt': ExGuide('Sentado o de pie con la espalda recta.', [
    'Pon las manos detrás de la cabeza.',
    'Empuja hacia atrás contra las manos sin moverte.',
    'Mantén y relaja.',
  ], ['Empujar con fuerza máxima.', 'Echar la cabeza atrás.'], breath: _bHold),
  'toeRaise': ExGuide('De pie con la espalda apoyada en la pared y los talones algo separados de ella.', [
    'Eleva las puntas de los pies manteniendo los talones apoyados.',
    'Sube todo lo posible.',
    'Baja despacio.',
  ], ['Separar la espalda.', 'Rebotar.']),
  'kneeRaise': ExGuide('De pie, erguido.', [
    'Sube una rodilla hasta la altura de la cadera.',
    'Baja controlando.',
    'Alterna las piernas.',
  ], ['Inclinar el tronco atrás.', 'Dejar caer la pierna.']),
  'pushPlus': ExGuide('En posición de flexión con los brazos estirados.', [
    'Sin doblar los codos, junta las escápulas dejando que el pecho baje un poco.',
    'Empuja el suelo separando las escápulas (redondea la espalda alta).',
    'Repite despacio.',
  ], ['Doblar los codos.', 'Mover la cadera.']),
  'bearCrawl': ExGuide('A cuatro apoyos con las rodillas flotando a pocos centímetros del suelo.', [
    'Avanza moviendo a la vez una mano y el pie contrario.',
    'Mantén la espalda plana y la cadera baja.',
    'Pasos cortos y controlados.',
  ], ['Subir la cadera.', 'Mover mano y pie del mismo lado.'], breath: _bCardio),
  'inchworm': ExGuide('De pie con las piernas estiradas.', [
    'Inclínate y apoya las manos en el suelo.',
    'Camina con las manos hasta la plancha.',
    'Vuelve caminando con las manos hasta los pies y ponte de pie.',
  ], ['Hundir la cadera en la plancha.', 'Doblar mucho las rodillas.']),
  'jumpLunge': ExGuide('En posición de zancada.', [
    'Baja un poco y salta.',
    'Cambia de pierna en el aire.',
    'Aterriza suave en la zancada contraria.',
  ], ['Caer con la rodilla de atrás golpeando el suelo.', 'Rodilla delantera hacia dentro.'], breath: _bCardio),
  'skater': ExGuide('De pie sobre una pierna, ligeramente flexionada.', [
    'Salta lateralmente a la otra pierna.',
    'Aterriza con la rodilla flexionada y el tronco algo inclinado.',
    'Lleva la otra pierna por detrás y salta de vuelta.',
  ], ['Aterrizar con la pierna rígida.', 'Rodilla hacia dentro.'], breath: _bCardio),
  'cossack': ExGuide('De pie con las piernas muy abiertas.', [
    'Flexiona una rodilla bajando la cadera hacia ese lado.',
    'Deja la otra pierna estirada con la punta hacia arriba.',
    'Pasa al otro lado sin levantarte del todo.',
  ], ['Levantar el talón de la pierna flexionada.', 'Redondear la espalda.']),
  'boat': ExGuide('Sentado con las rodillas flexionadas.', [
    'Inclina el tronco atrás y eleva las piernas.',
    'Forma una V con los brazos al frente.',
    'Mantén la espalda larga.',
  ], ['Redondear la espalda.', 'Aguantar el aire.'], breath: _bHold),
  'happyBaby': ExGuide('Tumbado boca arriba.', [
    'Lleva las rodillas hacia las axilas.',
    'Agarra los pies por fuera.',
    'Deja caer la cadera y respira.',
  ], ['Levantar la cabeza.', 'Forzar.'], breath: _bStretch),
  'plow': ExGuide('Tumbado boca arriba con los brazos a los lados.', [
    'Eleva las piernas por encima de la cabeza.',
    'Llévalas hasta apoyar los pies en el suelo detrás de ti (o hasta donde llegues).',
    'Vuelve despacio vértebra a vértebra.',
  ], ['Girar el cuello.', 'Forzar si notas presión en el cuello.'], breath: _bStretch),
  'armCircle': ExGuide('De pie con los brazos extendidos en cruz.', [
    'Haz círculos pequeños que se van haciendo amplios.',
    'Gira hacia delante y luego hacia atrás.',
    'Mantén los hombros relajados.',
  ], ['Encoger los hombros.']),
  'deadHang': ExGuide('Agarrado a la barra con los brazos estirados.', [
    'Cuélgate dejando que el cuerpo cuelgue relajado.',
    'Mantén los hombros algo activos (no te hundas del todo).',
    'Aguanta el tiempo marcado.',
  ], ['Balancearse.', 'Soltar de golpe.'], breath: _bHold),
  'scapPull': ExGuide('Colgado de la barra con los brazos rectos.', [
    'Baja y junta las escápulas elevando el cuerpo unos centímetros.',
    'Mantén un segundo sin doblar los codos.',
    'Vuelve a colgarte.',
  ], ['Doblar los codos.', 'Balancearse.']),
  'windmill': ExGuide('Kettlebell en alto con un brazo estirado y pies algo abiertos.', [
    'Empuja la cadera hacia el lado de la pesa.',
    'Baja la otra mano hacia el pie sin dejar de mirar la pesa.',
    'Vuelve a la vertical.',
  ], ['Doblar el brazo de la pesa.', 'Redondear la espalda.']),
};

/// Notas según el material.
const equipmentNotes = <String, String>{
  'Barra': 'Pon cierres a los discos y, si vas a ir pesado, usa seguros o una persona que te ayude.',
  'Mancuernas': 'Con mancuernas cada lado trabaja por su cuenta: corrige si uno se queda atrás.',
  'Mancuerna': 'Con mancuernas cada lado trabaja por su cuenta: corrige si uno se queda atrás.',
  'Máquina': 'Ajusta asiento y respaldo antes de empezar para que la articulación quede alineada con el eje de la máquina.',
  'Polea': 'Colócate a una distancia en la que la tensión no se pierda en ningún punto del recorrido.',
  'Kettlebell': 'Agarra la kettlebell firme pero sin estrujarla y mantén la muñeca recta.',
  'Banda elástica': 'La banda cuesta más cuanto más se estira: controla sobre todo la vuelta.',
  'Peso corporal': 'Se puede hacer en cualquier sitio; ajusta la dificultad con la palanca o el ritmo.',
  'Barra Z': 'La barra Z es más cómoda para las muñecas que la recta.',
  'Disco': 'Sujeta el disco por los bordes con fuerza.',
};

/// Guía de un ejercicio: la de su patrón, con respiración por defecto según el tipo.
ExGuide? guideFor(ExerciseDef d) {
  final g = patternGuides[d.pattern];
  if (g == null) return null;
  return g;
}

/// Respiración recomendada (la del patrón o una general según el tipo de ejercicio).
String breathFor(ExerciseDef d, ExGuide? g) {
  if (g?.breath != null) return g!.breath!;
  if (d.isCardio) return _bCardio;
  if (d.cat == ExCat.movilidad) return _bStretch;
  if (d.metric == Metric.tiempo) return _bHold;
  return _bS;
}
