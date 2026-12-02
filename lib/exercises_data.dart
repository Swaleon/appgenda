import 'workout.dart';

const _pe = Muscle.pecho;
const _da = Muscle.deltoidesAnt;
const _dl = Muscle.deltoidesLat;
const _dp = Muscle.deltoidesPost;
const _bi = Muscle.biceps;
const _tr = Muscle.triceps;
const _an = Muscle.antebrazos;
const _ab = Muscle.abdomen;
const _ob = Muscle.oblicuos;
const _tp = Muscle.trapecio;
const _dr = Muscle.dorsales;
const _rm = Muscle.espaldaMedia;
const _lu = Muscle.lumbar;
const _gl = Muscle.gluteos;
const _gm = Muscle.gluteoMedio;
const _cu = Muscle.cuadriceps;
const _iq = Muscle.isquios;
const _ad = Muscle.aductores;
const _ge = Muscle.gemelos;
const _so = Muscle.soleo;
const _ps = Muscle.pechoSup;
const _sr = Muscle.serrato;
const _mg = Muscle.manguito;
const _ts = Muscle.trapecioSup;
const _ex = Muscle.extensores;
const _bq = Muscle.braquial;
const _cl = Muscle.cuello;
const _fc = Muscle.flexoresCadera;
const _tb = Muscle.tibial;
const _vm = Muscle.vastoMedial;

const _pr = Metric.pesoReps;
const _re = Metric.reps;
const _ti = Metric.tiempo;
const _ca = Metric.cardio;

const _kPe = ExCat.pecho;
const _kEs = ExCat.espalda;
const _kHo = ExCat.hombros;
const _kBr = ExCat.brazos;
const _kPi = ExCat.piernas;
const _kCo = ExCat.core;
const _kCa = ExCat.cardio;
const _kMo = ExCat.movilidad;
const _kFu = ExCat.funcional;

ExerciseDef _e(ExCat c, String id, String name, Metric m, List<Muscle> p,
        List<Muscle> s, String eq, String pat,
        [double k = 1.0]) =>
    ExerciseDef(c, id, name, m, p, s, eq, pat, k);

final builtinExercises = <ExerciseDef>[
  // ── Pecho ──
  _e(_kPe, 'press_banca', 'Press de banca con barra', _pr, [_pe], [_da, _tr], 'Barra', 'bench'),
  _e(_kPe, 'press_banca_inclinado', 'Press de banca inclinado con barra', _pr, [_ps, _pe], [_da, _tr], 'Barra', 'incline'),
  _e(_kPe, 'press_banca_declinado', 'Press de banca declinado', _pr, [_pe], [_tr, _da], 'Barra', 'bench'),
  _e(_kPe, 'press_inclinado', 'Press inclinado con mancuernas', _pr, [_ps, _pe], [_da, _tr], 'Mancuernas', 'incline'),
  _e(_kPe, 'press_mancuernas', 'Press de pecho con mancuernas', _pr, [_pe], [_tr, _da], 'Mancuernas', 'bench'),
  _e(_kPe, 'press_declinado_mancuernas', 'Press declinado con mancuernas', _pr, [_pe], [_tr, _da], 'Mancuernas', 'bench'),
  _e(_kPe, 'press_agarre_cerrado', 'Press de banca agarre cerrado', _pr, [_tr, _pe], [_da], 'Barra', 'bench'),
  _e(_kPe, 'press_suelo', 'Press de suelo (floor press)', _pr, [_pe, _tr], [_da], 'Mancuernas', 'bench'),
  _e(_kPe, 'press_maquina_pecho', 'Press de pecho en máquina', _pr, [_pe], [_tr, _da], 'Máquina', 'bench'),
  _e(_kPe, 'aperturas', 'Aperturas con mancuernas', _pr, [_pe], [_da], 'Mancuernas', 'fly'),
  _e(_kPe, 'aperturas_inclinadas', 'Aperturas inclinadas', _pr, [_ps, _pe], [_da], 'Mancuernas', 'fly'),
  _e(_kPe, 'cruce_poleas', 'Cruce de poleas alto', _pr, [_pe], [_da], 'Polea', 'fly'),
  _e(_kPe, 'cruce_poleas_bajo', 'Cruce de poleas bajo', _pr, [_ps, _da], [_pe], 'Polea', 'fly'),
  _e(_kPe, 'peck_deck', 'Mariposa en máquina (pec deck)', _pr, [_pe], [_da], 'Máquina', 'fly'),
  _e(_kPe, 'pullover_mancuerna', 'Pullover con mancuerna', _pr, [_pe, _dr], [_tr, _sr], 'Mancuerna', 'pullover'),
  _e(_kPe, 'flexiones', 'Flexiones', _re, [_pe], [_tr, _da, _ab, _sr], 'Peso corporal', 'pushup'),
  _e(_kPe, 'flexiones_pies_elevados', 'Flexiones con pies elevados', _re, [_ps, _pe, _da], [_tr, _ab, _sr], 'Peso corporal', 'pushup'),
  _e(_kPe, 'flexiones_rodillas', 'Flexiones de rodillas', _re, [_pe], [_tr, _da], 'Peso corporal', 'pushup'),
  _e(_kPe, 'flexiones_diamante', 'Flexiones diamante', _re, [_tr, _pe], [_da], 'Peso corporal', 'pushup'),
  _e(_kPe, 'fondos', 'Fondos en paralelas', _re, [_pe, _tr], [_da], 'Peso corporal', 'dips'),

  // ── Espalda ──
  _e(_kEs, 'dominadas', 'Dominadas', _re, [_dr], [_bi, _bq, _an, _rm, _tp], 'Peso corporal', 'pullup'),
  _e(_kEs, 'dominadas_supinas', 'Dominadas supinas (chin-ups)', _re, [_dr, _bi], [_rm, _an], 'Peso corporal', 'pullup'),
  _e(_kEs, 'dominadas_neutras', 'Dominadas agarre neutro', _re, [_dr], [_bi, _rm, _an], 'Peso corporal', 'pullup'),
  _e(_kEs, 'dominadas_asistidas', 'Dominadas asistidas', _pr, [_dr], [_bi, _rm], 'Máquina', 'pullup'),
  _e(_kEs, 'jalon', 'Jalón al pecho', _pr, [_dr], [_bi, _rm, _an], 'Polea', 'pulldown'),
  _e(_kEs, 'jalon_estrecho', 'Jalón agarre estrecho', _pr, [_dr], [_bi, _rm], 'Polea', 'pulldown'),
  _e(_kEs, 'jalon_supino', 'Jalón supino', _pr, [_dr, _bi], [_rm], 'Polea', 'pulldown'),
  _e(_kEs, 'remo_barra', 'Remo con barra', _pr, [_dr, _rm], [_bi, _lu, _dp, _tp, _an], 'Barra', 'row'),
  _e(_kEs, 'remo_pendlay', 'Remo Pendlay', _pr, [_dr, _rm], [_bi, _lu, _dp], 'Barra', 'row'),
  _e(_kEs, 'remo_mancuerna', 'Remo con mancuerna a una mano', _pr, [_dr], [_rm, _bi, _dp], 'Mancuerna', 'row'),
  _e(_kEs, 'remo_t', 'Remo en barra T', _pr, [_dr, _rm], [_bi, _dp, _lu], 'Barra', 'row'),
  _e(_kEs, 'remo_polea', 'Remo en polea baja', _pr, [_dr, _rm], [_bi, _tp, _dp], 'Polea', 'rowSeated'),
  _e(_kEs, 'remo_maquina', 'Remo en máquina', _pr, [_dr, _rm], [_bi, _dp], 'Máquina', 'rowSeated'),
  _e(_kEs, 'remo_invertido', 'Remo invertido', _re, [_dr, _rm], [_bi, _dp, _ab], 'Peso corporal', 'invRow'),
  _e(_kEs, 'pullover_polea', 'Pullover en polea (brazos rectos)', _pr, [_dr], [_tr, _sr, _pe], 'Polea', 'straightArm'),
  _e(_kEs, 'peso_muerto', 'Peso muerto convencional', _pr, [_iq, _gl, _lu], [_tp, _cu, _an, _dr, _rm], 'Barra', 'deadlift'),
  _e(_kEs, 'peso_muerto_sumo', 'Peso muerto sumo', _pr, [_gl, _cu, _ad], [_iq, _lu, _tp, _an], 'Barra', 'deadlift'),
  _e(_kEs, 'peso_muerto_rumano', 'Peso muerto rumano', _pr, [_iq, _gl], [_lu, _an, _tp], 'Barra', 'rdl'),
  _e(_kEs, 'peso_muerto_una_pierna', 'Peso muerto a una pierna', _pr, [_iq, _gl], [_lu, _gm, _an], 'Mancuerna', 'rdl'),
  _e(_kEs, 'buenos_dias', 'Buenos días (good morning)', _pr, [_lu, _iq, _gl], [_ab], 'Barra', 'goodMorning'),
  _e(_kEs, 'hiperextensiones', 'Hiperextensiones', _re, [_lu], [_gl, _iq], 'Banco', 'backExt'),
  _e(_kEs, 'extension_lumbar_maquina', 'Extensión lumbar en máquina', _pr, [_lu], [_gl], 'Máquina', 'backExt'),
  _e(_kEs, 'superman', 'Superman', _ti, [_lu], [_gl, _iq, _dp], 'Peso corporal', 'superman'),
  _e(_kEs, 'encogimientos', 'Encogimientos con mancuernas', _pr, [_ts], [_an, _rm, _tp], 'Mancuernas', 'shrug'),
  _e(_kEs, 'encogimientos_barra', 'Encogimientos con barra', _pr, [_ts], [_an, _rm, _tp], 'Barra', 'shrug'),
  _e(_kEs, 'face_pull', 'Face pull', _pr, [_dp, _mg], [_tp, _rm, _dl], 'Polea', 'facePull'),

  // ── Hombros ──
  _e(_kHo, 'press_militar', 'Press militar con barra', _pr, [_da, _dl], [_tr, _tp, _ab], 'Barra', 'ohp'),
  _e(_kHo, 'press_militar_mancuernas', 'Press de hombros con mancuernas', _pr, [_da, _dl], [_tr, _tp], 'Mancuernas', 'ohp'),
  _e(_kHo, 'press_arnold', 'Press Arnold', _pr, [_da, _dl], [_tr], 'Mancuernas', 'ohp'),
  _e(_kHo, 'press_hombro_maquina', 'Press de hombros en máquina', _pr, [_da, _dl], [_tr], 'Máquina', 'ohp'),
  _e(_kHo, 'push_press', 'Push press', _pr, [_da, _dl, _tr], [_cu, _tp], 'Barra', 'ohp'),
  _e(_kHo, 'press_landmine', 'Press landmine', _pr, [_da, _pe], [_tr, _sr], 'Barra', 'ohp'),
  _e(_kHo, 'elev_laterales', 'Elevaciones laterales', _pr, [_dl], [_da, _tp], 'Mancuernas', 'lateral'),
  _e(_kHo, 'elev_laterales_polea', 'Elevaciones laterales en polea', _pr, [_dl], [_da, _tp], 'Polea', 'lateral'),
  _e(_kHo, 'elev_frontales', 'Elevaciones frontales', _pr, [_da], [_dl, _pe], 'Mancuernas', 'frontRaise'),
  _e(_kHo, 'elev_frontales_disco', 'Elevaciones frontales con disco', _pr, [_da], [_dl, _pe], 'Disco', 'frontRaise'),
  _e(_kHo, 'pajaros', 'Pájaros (deltoides posterior)', _pr, [_dp], [_mg, _rm, _tp], 'Mancuernas', 'rearDelt'),
  _e(_kHo, 'pajaros_maquina', 'Pájaros en máquina (reverse fly)', _pr, [_dp], [_mg, _rm, _tp], 'Máquina', 'rearDelt'),
  _e(_kHo, 'remo_menton', 'Remo al mentón', _pr, [_dl, _ts], [_da, _bi, _tp], 'Barra', 'upright'),
  _e(_kHo, 'rotacion_externa', 'Rotación externa con polea', _pr, [_mg, _dp], [_rm], 'Polea', 'extRot'),
  _e(_kHo, 'elevaciones_y', 'Elevaciones en Y', _pr, [_dp, _tp], [_dl], 'Mancuernas', 'frontRaise'),

  // ── Brazos ──
  _e(_kBr, 'curl_barra', 'Curl con barra', _pr, [_bi], [_an], 'Barra', 'curl'),
  _e(_kBr, 'curl_barra_z', 'Curl con barra Z', _pr, [_bi], [_an], 'Barra Z', 'curl'),
  _e(_kBr, 'curl_alterno', 'Curl alterno con mancuernas', _pr, [_bi], [_an], 'Mancuernas', 'curl'),
  _e(_kBr, 'curl_martillo', 'Curl martillo', _pr, [_bq, _bi], [_an], 'Mancuernas', 'curl'),
  _e(_kBr, 'curl_predicador', 'Curl predicador', _pr, [_bi], [_an], 'Barra Z', 'curl'),
  _e(_kBr, 'curl_concentrado', 'Curl concentrado', _pr, [_bi], [_an], 'Mancuerna', 'curl'),
  _e(_kBr, 'curl_inclinado', 'Curl inclinado con mancuernas', _pr, [_bi], [_an], 'Mancuernas', 'curl'),
  _e(_kBr, 'curl_polea', 'Curl en polea', _pr, [_bi], [_an], 'Polea', 'curl'),
  _e(_kBr, 'curl_arana', 'Curl araña', _pr, [_bi], [_an], 'Barra Z', 'curl'),
  _e(_kBr, 'curl_cruzado', 'Curl martillo cruzado', _pr, [_bq, _bi], [_an], 'Mancuernas', 'curl'),
  _e(_kBr, 'press_frances', 'Press francés', _pr, [_tr], [], 'Barra Z', 'skull'),
  _e(_kBr, 'press_frances_mancuernas', 'Press francés con mancuernas', _pr, [_tr], [], 'Mancuernas', 'skull'),
  _e(_kBr, 'ext_polea', 'Extensión de tríceps en polea (cuerda)', _pr, [_tr], [], 'Polea', 'pushdown'),
  _e(_kBr, 'ext_polea_barra', 'Extensión de tríceps con barra recta', _pr, [_tr], [], 'Polea', 'pushdown'),
  _e(_kBr, 'ext_sobre_cabeza', 'Extensión sobre la cabeza con mancuerna', _pr, [_tr], [], 'Mancuerna', 'triOverhead'),
  _e(_kBr, 'ext_polea_cabeza', 'Extensión sobre la cabeza en polea', _pr, [_tr], [], 'Polea', 'triOverhead'),
  _e(_kBr, 'fondos_banco', 'Fondos en banco', _re, [_tr], [_da, _pe], 'Peso corporal', 'dips'),
  _e(_kBr, 'patada_triceps', 'Patada de tríceps', _pr, [_tr], [], 'Mancuernas', 'kickback'),
  _e(_kBr, 'curl_muneca', 'Curl de muñeca', _pr, [_an], [], 'Mancuernas', 'wristCurl'),
  _e(_kBr, 'curl_muneca_inverso', 'Curl de muñeca inverso', _pr, [_ex], [_an], 'Barra', 'wristCurl'),

  // ── Piernas y glúteos ──
  _e(_kPi, 'sentadilla', 'Sentadilla con barra', _pr, [_cu, _gl], [_vm, _iq, _ad, _lu, _ab], 'Barra', 'squat'),
  _e(_kPi, 'sentadilla_frontal', 'Sentadilla frontal', _pr, [_cu, _vm], [_gl, _ad, _ab, _lu], 'Barra', 'squatFront'),
  _e(_kPi, 'sentadilla_goblet', 'Sentadilla goblet', _pr, [_cu, _gl], [_ad, _ab], 'Mancuerna', 'goblet'),
  _e(_kPi, 'sentadilla_sumo', 'Sentadilla sumo', _pr, [_gl, _ad, _cu], [_iq, _gm], 'Mancuerna', 'goblet'),
  _e(_kPi, 'sentadilla_hack', 'Sentadilla hack', _pr, [_cu, _vm], [_gl, _ad], 'Máquina', 'squat'),
  _e(_kPi, 'sentadilla_smith', 'Sentadilla en máquina Smith', _pr, [_cu, _gl], [_iq, _ad], 'Máquina', 'squat'),
  _e(_kPi, 'sentadilla_caja', 'Sentadilla a la caja', _pr, [_gl, _cu], [_iq, _lu], 'Barra', 'squat'),
  _e(_kPi, 'sentadilla_peso_corporal', 'Sentadilla con peso corporal', _re, [_cu, _gl], [_ad, _ab], 'Peso corporal', 'squatBody'),
  _e(_kPi, 'sentadilla_salto', 'Sentadilla con salto', _re, [_cu, _gl], [_ge, _so, _ab], 'Peso corporal', 'jumpSquat'),
  _e(_kPi, 'sentadilla_pared', 'Sentadilla isométrica en pared', _ti, [_cu], [_gl, _so], 'Peso corporal', 'wallSit'),
  _e(_kPi, 'prensa', 'Prensa de piernas', _pr, [_cu, _gl], [_vm, _iq, _ad], 'Máquina', 'legPress'),
  _e(_kPi, 'prensa_unilateral', 'Prensa a una pierna', _pr, [_cu, _gl], [_iq, _gm], 'Máquina', 'legPress'),
  _e(_kPi, 'zancadas', 'Zancadas', _pr, [_cu, _gl], [_iq, _ad], 'Mancuernas', 'lunge'),
  _e(_kPi, 'zancadas_inversas', 'Zancadas inversas', _pr, [_gl, _cu], [_iq, _ad], 'Mancuernas', 'lunge'),
  _e(_kPi, 'zancadas_caminando', 'Zancadas caminando', _pr, [_cu, _gl], [_iq, _ad, _ge], 'Mancuernas', 'lunge'),
  _e(_kPi, 'zancada_lateral', 'Zancada lateral', _pr, [_cu, _gl, _ad], [_gm, _iq], 'Mancuerna', 'lateralLunge'),
  _e(_kPi, 'bulgara', 'Sentadilla búlgara', _pr, [_cu, _gl], [_iq, _ad, _gm], 'Mancuernas', 'splitSquat'),
  _e(_kPi, 'step_up', 'Subida al cajón (step-up)', _pr, [_cu, _gl], [_vm, _ge, _gm], 'Cajón', 'stepUp'),
  _e(_kPi, 'ext_cuadriceps', 'Extensión de cuádriceps', _pr, [_cu, _vm], [], 'Máquina', 'legExt'),
  _e(_kPi, 'curl_femoral', 'Curl femoral tumbado', _pr, [_iq], [_ge], 'Máquina', 'legCurl'),
  _e(_kPi, 'curl_femoral_sentado', 'Curl femoral sentado', _pr, [_iq], [_ge], 'Máquina', 'legCurl'),
  _e(_kPi, 'curl_nordico', 'Curl nórdico', _re, [_iq], [_ge, _gl], 'Peso corporal', 'legCurl'),
  _e(_kPi, 'hip_thrust', 'Hip thrust', _pr, [_gl], [_iq, _ad, _gm], 'Barra', 'hipThrust'),
  _e(_kPi, 'puente_gluteo', 'Puente de glúteo', _re, [_gl], [_iq, _gm], 'Peso corporal', 'bridge'),
  _e(_kPi, 'puente_una_pierna', 'Puente de glúteo a una pierna', _re, [_gl], [_iq, _gm, _ab], 'Peso corporal', 'bridge'),
  _e(_kPi, 'patada_gluteo_polea', 'Patada de glúteo en polea', _pr, [_gl], [_iq, _gm], 'Polea', 'donkey'),
  _e(_kPi, 'patada_burro', 'Patada de burro', _re, [_gl], [_iq, _gm], 'Peso corporal', 'donkey'),
  _e(_kPi, 'abduccion_maquina', 'Abducción de cadera en máquina', _pr, [_gm, _gl], [], 'Máquina', 'abductor'),
  _e(_kPi, 'elev_lateral_pierna', 'Elevación lateral de pierna', _re, [_gm], [_gl, _ob], 'Peso corporal', 'sideLegRaise'),
  _e(_kPi, 'aductores_maq', 'Máquina de aductores', _pr, [_ad], [], 'Máquina', 'adductor'),
  _e(_kPi, 'elev_gemelos', 'Elevación de gemelos de pie', _pr, [_ge], [_so, _tb], 'Máquina', 'calfRaise'),
  _e(_kPi, 'elev_gemelos_sentado', 'Elevación de gemelos sentado', _pr, [_so], [_ge], 'Máquina', 'calfRaise'),
  _e(_kPi, 'gemelos_prensa', 'Gemelos en prensa', _pr, [_ge, _so], [], 'Máquina', 'calfRaise'),
  _e(_kPi, 'gemelos_unilateral', 'Elevación de gemelos a una pierna', _re, [_ge, _so], [], 'Peso corporal', 'calfRaise'),

  // ── Core ──
  _e(_kCo, 'plancha', 'Plancha', _ti, [_ab], [_da, _lu, _gl, _ob, _sr], 'Peso corporal', 'plank'),
  _e(_kCo, 'plancha_lateral', 'Plancha lateral', _ti, [_ob], [_ab, _gm, _da], 'Peso corporal', 'sidePlank'),
  _e(_kCo, 'plancha_elevacion_brazo', 'Plancha con elevación de brazo', _ti, [_ab], [_da, _lu, _ob], 'Peso corporal', 'plank'),
  _e(_kCo, 'crunch', 'Crunch abdominal', _re, [_ab], [_ob], 'Peso corporal', 'crunch'),
  _e(_kCo, 'crunch_bicicleta', 'Crunch bicicleta', _re, [_ab, _ob], [], 'Peso corporal', 'crunch'),
  _e(_kCo, 'crunch_inverso', 'Crunch inverso', _re, [_ab, _fc], [_ob], 'Peso corporal', 'legRaise'),
  _e(_kCo, 'sit_up', 'Abdominales completos (sit-up)', _re, [_ab], [_ob, _cu], 'Peso corporal', 'situp'),
  _e(_kCo, 'elev_piernas', 'Elevación de piernas tumbado', _re, [_ab, _fc], [_cu, _ob], 'Peso corporal', 'legRaise'),
  _e(_kCo, 'elev_piernas_colgado', 'Elevación de piernas colgado', _re, [_ab, _fc], [_cu, _ob, _an], 'Barra', 'hangLegRaise'),
  _e(_kCo, 'elev_rodillas_colgado', 'Elevación de rodillas colgado', _re, [_fc, _ab], [_ob, _an], 'Barra', 'hangLegRaise'),
  _e(_kCo, 'rueda_abdominal', 'Rueda abdominal', _re, [_ab], [_ob, _dr, _da, _lu], 'Rueda', 'wheel'),
  _e(_kCo, 'russian_twist', 'Giros rusos', _re, [_ob, _ab], [_lu], 'Peso corporal', 'twist'),
  _e(_kCo, 'escaladores', 'Escaladores (mountain climbers)', _ti, [_ab, _fc], [_da, _cu, _ob, _sr], 'Peso corporal', 'climber'),
  _e(_kCo, 'dead_bug', 'Dead bug', _re, [_ab], [_ob], 'Peso corporal', 'deadBug'),
  _e(_kCo, 'bird_dog', 'Bird dog', _re, [_lu, _gl], [_ab, _da, _dp], 'Peso corporal', 'birdDog'),
  _e(_kCo, 'pallof', 'Press Pallof', _ti, [_ob, _ab], [_da], 'Polea', 'pallof'),
  _e(_kCo, 'lenador', 'Leñador con polea', _pr, [_ob, _ab], [_da, _gl], 'Polea', 'woodchop'),
  _e(_kCo, 'flexion_lateral', 'Flexión lateral con mancuerna', _pr, [_ob], [_ab, _lu], 'Mancuerna', 'sideBend'),
  _e(_kCo, 'v_up', 'V-ups', _re, [_ab, _fc], [_cu, _ob], 'Peso corporal', 'vup'),
  _e(_kCo, 'hollow', 'Hollow hold', _ti, [_ab, _fc], [_cu, _ob], 'Peso corporal', 'hollow'),

  // ── Cardio y deportes ──
  _e(_kCa, 'correr', 'Correr', _ca, [_cu, _iq, _ge, _so, _gl], [_ab], 'Cardio', 'run', 1.0),
  _e(_kCa, 'trotar', 'Trotar suave', _ca, [_cu, _iq, _ge, _so], [_gl], 'Cardio', 'run', .8),
  _e(_kCa, 'sprints', 'Series de velocidad (sprints)', _ca, [_cu, _iq, _gl, _ge], [_so, _ab], 'Cardio', 'run', 1.4),
  _e(_kCa, 'cuestas', 'Carrera en cuesta', _ca, [_cu, _gl, _ge, _so], [_iq], 'Cardio', 'run', 1.2),
  _e(_kCa, 'cinta', 'Cinta de correr', _ca, [_cu, _iq, _ge, _so], [_gl], 'Cardio', 'run', 1.0),
  _e(_kCa, 'caminar', 'Caminar', _ca, [_ge, _so, _cu, _gl], [], 'Cardio', 'walk', .35),
  _e(_kCa, 'caminata_rapida', 'Caminata rápida', _ca, [_ge, _so, _cu, _gl], [_iq], 'Cardio', 'walk', .5),
  _e(_kCa, 'senderismo', 'Senderismo', _ca, [_cu, _gl, _ge, _so], [_iq], 'Cardio', 'walk', .5),
  _e(_kCa, 'bici', 'Bicicleta', _ca, [_cu, _gl, _ge], [_iq, _so], 'Cardio', 'bike', .8),
  _e(_kCa, 'bici_estatica', 'Bicicleta estática', _ca, [_cu, _gl, _ge], [_iq], 'Cardio', 'bike', .8),
  _e(_kCa, 'spinning', 'Spinning', _ca, [_cu, _gl, _ge, _iq], [_so], 'Cardio', 'bike', 1.0),
  _e(_kCa, 'mtb', 'Bicicleta de montaña', _ca, [_cu, _gl, _iq], [_ge, _lu, _da], 'Cardio', 'bike', 1.0),
  _e(_kCa, 'eliptica', 'Elíptica', _ca, [_cu, _gl, _iq], [_ge, _da], 'Cardio', 'walk', .7),
  _e(_kCa, 'escaladora', 'Escaladora (stepper)', _ca, [_cu, _gl], [_ge, _gm], 'Cardio', 'stepUp', .8),
  _e(_kCa, 'remo_maq', 'Máquina de remo', _ca, [_dr, _cu, _iq], [_bi, _gl, _lu, _rm], 'Cardio', 'rowMachine', 1.0),
  _e(_kCa, 'natacion', 'Natación (crol)', _ca, [_dr, _da, _pe], [_tr, _ab, _cu, _dp], 'Cardio', 'swim', .8),
  _e(_kCa, 'natacion_braza', 'Natación (braza)', _ca, [_pe, _dr, _cu], [_ad, _gl, _tr], 'Cardio', 'swim', .7),
  _e(_kCa, 'aquagym', 'Aquagym', _ca, [_cu, _gl, _da], [_ab, _ad], 'Cardio', 'jack', .5),
  _e(_kCa, 'comba', 'Comba', _ca, [_ge, _so, _cu], [_da, _an], 'Cardio', 'rope', 1.0),
  _e(_kCa, 'jumping_jacks', 'Saltos de tijera', _ca, [_ge, _so, _dl, _gm], [_cu], 'Cardio', 'jack', 1.0),
  _e(_kCa, 'burpees', 'Burpees', _ca, [_cu, _pe, _gl], [_tr, _da, _ab, _ge], 'Cardio', 'burpee', 1.3),
  _e(_kCa, 'hiit', 'HIIT', _ca, [_cu, _gl, _ge, _pe], [_ab, _da], 'Cardio', 'burpee', 1.2),
  _e(_kCa, 'tabata', 'Tabata', _ca, [_cu, _gl, _pe], [_ab, _da, _ge], 'Cardio', 'burpee', 1.2),
  _e(_kCa, 'box_jump', 'Saltos al cajón', _ca, [_cu, _gl, _ge], [_so, _ab], 'Cajón', 'boxJump', 1.2),
  _e(_kCa, 'battle_ropes', 'Cuerdas de batalla', _ca, [_da, _dl, _ab], [_bi, _tr, _an, _dr], 'Cuerdas', 'battleRope', 1.2),
  _e(_kCa, 'boxeo_saco', 'Boxeo (saco)', _ca, [_da, _pe, _tr], [_ob, _ab, _ge], 'Saco', 'punch', 1.1),
  _e(_kCa, 'boxeo_sombra', 'Boxeo de sombra', _ca, [_da, _tr], [_ob, _ab, _ge], 'Cardio', 'punch', 1.0),
  _e(_kCa, 'patinaje', 'Patinaje', _ca, [_gm, _cu, _gl], [_ad, _ab], 'Cardio', 'walk', .7),
  _e(_kCa, 'baile', 'Baile', _ca, [_cu, _gl, _ge], [_ab, _da], 'Cardio', 'jack', .6),
  _e(_kCa, 'esqui_fondo', 'Esquí de fondo', _ca, [_cu, _gl, _dr, _tr], [_iq, _ab], 'Cardio', 'walk', 1.0),
  _e(_kCa, 'futbol', 'Fútbol', _ca, [_cu, _iq, _ge, _gl], [_ad, _gm, _ab], 'Deporte', 'run', .8),
  _e(_kCa, 'baloncesto', 'Baloncesto', _ca, [_cu, _ge, _so, _gl], [_da, _tr], 'Deporte', 'run', .8),
  _e(_kCa, 'tenis', 'Tenis', _ca, [_cu, _ge, _da], [_ob, _tr, _an], 'Deporte', 'run', .6),
  _e(_kCa, 'padel', 'Pádel', _ca, [_cu, _ge, _da], [_ob, _tr, _an], 'Deporte', 'run', .55),

  // ── Movilidad y yoga ──
  _e(_kMo, 'yoga', 'Yoga (sesión)', _ca, [_ab, _lu], [_iq, _da], 'Movilidad', 'warrior', .2),
  _e(_kMo, 'saludo_sol', 'Saludo al sol', _ti, [_da, _iq, _lu], [_ab, _gl, _sr], 'Movilidad', 'sunSalute'),
  _e(_kMo, 'perro_boca_abajo', 'Perro boca abajo', _ti, [_iq, _ge, _da], [_dr, _tr], 'Movilidad', 'downDog'),
  _e(_kMo, 'guerrero', 'Postura del guerrero', _ti, [_cu, _gl, _da], [_ad, _ab], 'Movilidad', 'warrior'),
  _e(_kMo, 'arbol', 'Postura del árbol', _ti, [_gm, _ab], [_cu, _so], 'Movilidad', 'tree'),
  _e(_kMo, 'postura_nino', 'Postura del niño', _ti, [_lu, _dr], [_gl], 'Movilidad', 'child'),
  _e(_kMo, 'cobra', 'Postura de la cobra', _ti, [_lu, _ab], [_gl, _pe], 'Movilidad', 'cobra'),
  _e(_kMo, 'gato_vaca', 'Gato-vaca', _re, [_lu, _ab], [_dr], 'Movilidad', 'catCow'),
  _e(_kMo, 'est_isquios', 'Estiramiento de isquiotibiales', _ti, [_iq], [_ge, _lu], 'Movilidad', 'hamStretch'),
  _e(_kMo, 'est_cuadriceps', 'Estiramiento de cuádriceps', _ti, [_cu], [], 'Movilidad', 'quadStretch'),
  _e(_kMo, 'est_pecho', 'Estiramiento de pecho', _ti, [_pe, _ps], [_da, _bi], 'Movilidad', 'chestStretch'),
  _e(_kMo, 'est_cadera', 'Estiramiento de flexores de cadera', _ti, [_cu, _gl], [_ad], 'Movilidad', 'hipStretch'),
  _e(_kMo, 'paloma', 'Postura de la paloma', _ti, [_gl, _gm], [_ad], 'Movilidad', 'hipStretch'),
  _e(_kMo, 'puente_yoga', 'Postura del puente', _ti, [_gl, _lu], [_iq], 'Movilidad', 'bridge'),
  _e(_kMo, 'pilates_cien', 'Pilates: los cien', _ti, [_ab], [_ob, _cu], 'Movilidad', 'hollow'),

  // ── Funcional y halterofilia ──
  _e(_kFu, 'clean', 'Cargada (power clean)', _pr, [_gl, _cu, _iq, _tp], [_da, _lu, _an, _bi], 'Barra', 'clean'),
  _e(_kFu, 'thruster', 'Thruster', _pr, [_cu, _gl, _da], [_tr, _ab, _iq], 'Barra', 'thruster'),
  _e(_kFu, 'clean_press', 'Clean and press', _pr, [_gl, _cu, _da, _tr], [_tp, _iq, _lu], 'Barra', 'thruster'),
  _e(_kFu, 'wall_ball', 'Wall ball', _re, [_cu, _gl, _da], [_tr, _ab], 'Balón', 'thruster'),
  _e(_kFu, 'swing', 'Swing con kettlebell', _pr, [_gl, _iq, _lu], [_da, _ab, _an, _cu], 'Kettlebell', 'swing'),
  _e(_kFu, 'turkish', 'Turkish get-up', _pr, [_ab, _da, _gl], [_ob, _tr, _cu], 'Kettlebell', 'getup'),
  _e(_kFu, 'farmer', 'Paseo del granjero', _pr, [_an, _ex, _ts], [_ab, _gl, _cu, _ob], 'Mancuernas', 'farmer'),
  _e(_kFu, 'sled', 'Empuje de trineo', _pr, [_cu, _gl], [_ge, _da, _tr, _ab], 'Trineo', 'sled'),
  _e(_kFu, 'sled_pull', 'Arrastre de trineo', _pr, [_iq, _gl, _dr], [_cu, _bi, _ab], 'Trineo', 'sled'),
  _e(_kFu, 'snatch_kb', 'Arrancada con kettlebell', _pr, [_gl, _iq, _da], [_tr, _lu, _an], 'Kettlebell', 'swing'),
  _e(_kFu, 'cargada_colgada', 'Cargada desde la rodilla (hang clean)', _pr, [_gl, _tp, _cu], [_iq, _da, _bi], 'Barra', 'clean'),
  _e(_kFu, 'lanzamiento_balon', 'Lanzamiento de balón medicinal', _re, [_cu, _gl, _da], [_pe, _tr, _ab], 'Balón', 'thruster'),
  _e(_kFu, 'sentadilla_sandbag', 'Sentadilla con saco de arena', _pr, [_cu, _gl], [_ab, _lu, _an], 'Saco', 'goblet'),
  _e(_kFu, 'zancada_sandbag', 'Zancada con saco de arena', _pr, [_cu, _gl], [_ab, _iq], 'Saco', 'lunge'),

  // ── Más pecho, espalda y hombros ──
  _e(_kPe, 'press_neutro', 'Press con mancuernas agarre neutro', _pr, [_pe, _tr], [_da], 'Mancuernas', 'bench'),
  _e(_kPe, 'squeeze_press', 'Press hexagonal (squeeze press)', _pr, [_pe], [_tr, _da], 'Mancuernas', 'bench'),
  _e(_kPe, 'cruce_poleas_medio', 'Cruce de poleas medio', _pr, [_pe], [_da], 'Polea', 'fly'),
  _e(_kPe, 'flexiones_arquero', 'Flexiones arquero', _re, [_pe, _tr], [_da, _ab], 'Peso corporal', 'pushup'),
  _e(_kPe, 'fondos_asistidos', 'Fondos asistidos en máquina', _pr, [_pe, _tr], [_da], 'Máquina', 'dips'),
  _e(_kEs, 'rack_pull', 'Peso muerto parcial (rack pull)', _pr, [_gl, _lu, _tp], [_iq, _an, _dr, _rm], 'Barra', 'deadlift'),
  _e(_kEs, 'peso_muerto_trap', 'Peso muerto con barra hexagonal', _pr, [_cu, _gl, _iq], [_lu, _tp, _an], 'Barra', 'deadlift'),
  _e(_kEs, 'remo_gorila', 'Remo gorila', _pr, [_dr, _rm], [_bi, _dp, _lu], 'Kettlebell', 'row'),
  _e(_kEs, 'remo_yates', 'Remo Yates (supino)', _pr, [_dr, _bi], [_rm, _lu], 'Barra', 'row'),
  _e(_kEs, 'remo_trx', 'Remo en suspensión (TRX)', _re, [_dr, _rm], [_bi, _dp, _ab], 'TRX', 'invRow'),
  _e(_kEs, 'remo_unilateral_polea', 'Remo unilateral en polea', _pr, [_dr, _rm], [_bi, _dp], 'Polea', 'rowSeated'),
  _e(_kEs, 'jalon_unilateral', 'Jalón a una mano', _pr, [_dr], [_bi, _rm], 'Polea', 'pulldown'),
  _e(_kEs, 'dominadas_lastradas', 'Dominadas con lastre', _pr, [_dr], [_bi, _an, _rm], 'Peso corporal', 'pullup'),
  _e(_kHo, 'elev_laterales_inclinado', 'Elevaciones laterales inclinado', _pr, [_dl], [_tp], 'Mancuernas', 'lateral'),
  _e(_kHo, 'pajaros_polea', 'Pájaros en polea cruzada', _pr, [_dp], [_rm, _tp], 'Polea', 'rearDelt'),
  _e(_kHo, 'press_bradford', 'Press Bradford', _pr, [_da, _dl], [_tr, _tp], 'Barra', 'ohp'),
  _e(_kHo, 'elev_frontales_polea', 'Elevaciones frontales en polea', _pr, [_da], [_dl, _pe], 'Polea', 'frontRaise'),
  _e(_kHo, 'remo_menton_mancuernas', 'Remo al mentón con mancuernas', _pr, [_dl, _ts], [_da, _bi, _tp], 'Mancuernas', 'upright'),

  // ── Más brazos ──
  _e(_kBr, 'curl_zottman', 'Curl Zottman', _pr, [_bi, _bq], [_an, _ex], 'Mancuernas', 'curl'),
  _e(_kBr, 'curl_banda', 'Curl con banda elástica', _pr, [_bi], [_an], 'Banda', 'curl'),
  _e(_kBr, 'curl_inverso_barra', 'Curl inverso con barra', _pr, [_bq, _ex], [_bi, _an], 'Barra', 'curl'),
  _e(_kBr, 'curl_polea_detras', 'Curl en polea por detrás del cuerpo', _pr, [_bi], [_an], 'Polea', 'curl'),
  _e(_kBr, 'press_jm', 'Press JM', _pr, [_tr], [_pe, _da], 'Barra', 'skull'),
  _e(_kBr, 'ext_banda_triceps', 'Extensión de tríceps con banda', _pr, [_tr], [], 'Banda', 'pushdown'),
  _e(_kBr, 'fondos_entre_bancos', 'Fondos entre dos bancos', _re, [_tr], [_da, _pe], 'Peso corporal', 'dips'),

  // ── Más piernas y glúteos ──
  _e(_kPi, 'sentadilla_zercher', 'Sentadilla Zercher', _pr, [_cu, _gl], [_ab, _lu, _bi], 'Barra', 'squatFront'),
  _e(_kPi, 'sentadilla_overhead', 'Sentadilla con barra sobre la cabeza', _pr, [_cu, _gl, _da], [_ab, _lu, _tr], 'Barra', 'thruster'),
  _e(_kPi, 'prensa_45', 'Prensa inclinada a 45°', _pr, [_cu, _gl], [_iq, _ad], 'Máquina', 'legPress'),
  _e(_kPi, 'zancadas_barra', 'Zancadas con barra', _pr, [_cu, _gl], [_iq, _ad, _lu], 'Barra', 'lunge'),
  _e(_kPi, 'peso_muerto_rigido', 'Peso muerto con piernas rígidas', _pr, [_iq, _gl], [_lu, _an], 'Barra', 'rdl'),
  _e(_kPi, 'hip_thrust_unilateral', 'Hip thrust a una pierna', _pr, [_gl], [_iq, _gm, _ab], 'Peso corporal', 'hipThrust'),
  _e(_kPi, 'puente_banda', 'Puente de glúteo con banda', _re, [_gl, _gm], [_iq], 'Banda', 'bridge'),
  _e(_kPi, 'abduccion_banda', 'Abducción de cadera con banda', _re, [_gm], [_gl], 'Banda', 'sideLegRaise'),
  _e(_kPi, 'extension_cadera_polea', 'Extensión de cadera en polea', _pr, [_gl], [_iq], 'Polea', 'donkey'),
  _e(_kPi, 'curl_femoral_pie', 'Curl femoral de pie', _pr, [_iq], [_ge], 'Polea', 'legCurl'),
  _e(_kPi, 'gemelos_escalon', 'Gemelos en escalón', _re, [_ge, _so], [], 'Peso corporal', 'calfRaise'),
  _e(_kPi, 'sentadilla_copa', 'Sentadilla copa con kettlebell', _pr, [_cu, _gl], [_ab, _ad], 'Kettlebell', 'goblet'),
  _e(_kPi, 'sentadilla_lateral_banda', 'Paso lateral con banda', _re, [_gm, _gl], [_ad, _cu], 'Banda', 'lateralLunge'),

  // ── Más core ──
  _e(_kCo, 'plancha_toques_hombro', 'Plancha con toques de hombro', _ti, [_ab, _ob], [_da, _gm], 'Peso corporal', 'plank'),
  _e(_kCo, 'plancha_rodillas', 'Plancha de rodillas', _ti, [_ab], [_da, _lu], 'Peso corporal', 'plank'),
  _e(_kCo, 'crunch_polea', 'Crunch en polea alta', _pr, [_ab], [_ob], 'Polea', 'crunch'),
  _e(_kCo, 'crunch_declinado', 'Abdominales en banco declinado', _re, [_ab], [_ob, _cu], 'Banco', 'situp'),
  _e(_kCo, 'tijeras_abdominales', 'Tijeras abdominales', _re, [_ab, _fc], [_cu, _ob], 'Peso corporal', 'legRaise'),
  _e(_kCo, 'giro_ruso_balon', 'Giros rusos con balón', _re, [_ob, _ab], [_lu], 'Balón', 'twist'),
  _e(_kCo, 'toques_talon', 'Toques de talón', _re, [_ob], [_ab], 'Peso corporal', 'crunch'),

  // ── Más cardio y deporte ──
  _e(_kCa, 'rodillas_altas', 'Rodillas altas', _ca, [_cu, _gl, _ab], [_ge, _so], 'Cardio', 'run', 1.1),
  _e(_kCa, 'talones_gluteos', 'Talones al glúteo', _ca, [_iq, _cu], [_ge, _gl], 'Cardio', 'run', 1.0),
  _e(_kCa, 'intervalos_carrera', 'Intervalos de carrera', _ca, [_cu, _iq, _gl, _ge], [_so, _ab], 'Cardio', 'run', 1.3),
  _e(_kCa, 'natacion_espalda', 'Natación (espalda)', _ca, [_dr, _da, _gl], [_tr, _ab, _cu], 'Cardio', 'swim', .8),
  _e(_kCa, 'senderismo_nordico', 'Marcha nórdica', _ca, [_cu, _gl, _dr], [_tr, _ge, _ab], 'Cardio', 'walk', .6),
  _e(_kCa, 'step_aerobico', 'Step aeróbico', _ca, [_cu, _gl], [_ge, _gm], 'Cardio', 'stepUp', .8),
  _e(_kCa, 'crossfit_wod', 'Entrenamiento tipo CrossFit (WOD)', _ca, [_cu, _gl, _da, _dr], [_ab, _tr, _bi], 'Cardio', 'burpee', 1.3),
  _e(_kCa, 'zumba', 'Zumba', _ca, [_cu, _gl, _ge], [_ab, _ob], 'Cardio', 'jack', .6),
  _e(_kCa, 'kickboxing', 'Kickboxing', _ca, [_da, _cu, _ob], [_pe, _tr, _gl, _ab], 'Cardio', 'punch', 1.1),
  _e(_kCa, 'bici_hiit', 'Bicicleta (intervalos HIIT)', _ca, [_cu, _gl, _ge], [_iq, _so], 'Cardio', 'bike', 1.2),
  _e(_kCa, 'voleibol', 'Voleibol', _ca, [_cu, _ge, _da], [_gl, _ab, _tr], 'Deporte', 'jack', .5),

  // ── Más movilidad ──
  _e(_kMo, 'est_gemelos', 'Estiramiento de gemelos', _ti, [_ge, _so], [], 'Movilidad', 'hamStretch'),
  _e(_kMo, 'est_hombros', 'Estiramiento de hombros', _ti, [_dp, _da], [_rm], 'Movilidad', 'chestStretch'),
  _e(_kMo, 'est_triceps', 'Estiramiento de tríceps', _ti, [_tr], [_dl], 'Movilidad', 'chestStretch'),
  _e(_kMo, 'est_aductores', 'Estiramiento de aductores', _ti, [_ad], [_gm], 'Movilidad', 'hipStretch'),
  _e(_kMo, 'torsion_espinal', 'Torsión de columna sentado', _ti, [_ob, _lu], [_gl], 'Movilidad', 'hamStretch'),
  _e(_kMo, 'postura_triangulo', 'Postura del triángulo', _ti, [_ob, _iq], [_gm, _ad], 'Movilidad', 'warrior'),
  _e(_kMo, 'postura_silla', 'Postura de la silla', _ti, [_cu, _gl], [_lu, _da], 'Movilidad', 'squatBody'),
  _e(_kMo, 'estiramiento_espalda', 'Estiramiento lumbar (rodillas al pecho)', _ti, [_lu, _gl], [_iq], 'Movilidad', 'child'),

  // ── Nuevos: cuello, manguito, serrato y hombros ──
  _e(_kHo, 'flexion_cuello_iso', 'Flexión de cuello isométrica', _ti, [_cl], [], 'Peso corporal', 'neckFlex'),
  _e(_kHo, 'extension_cuello_iso', 'Extensión de cuello isométrica', _ti, [_cl, _ts], [], 'Peso corporal', 'neckExt'),
  _e(_kHo, 'inclinacion_cuello_iso', 'Inclinación lateral de cuello isométrica', _ti, [_cl], [_ts], 'Peso corporal', 'neckFlex'),
  _e(_kHo, 'rotacion_interna', 'Rotación interna con polea', _pr, [_mg], [_da], 'Polea', 'extRot'),
  _e(_kHo, 'rotacion_externa_mancuerna', 'Rotación externa tumbado de lado', _pr, [_mg, _dp], [_rm], 'Mancuerna', 'extRot'),
  _e(_kHo, 'pull_apart', 'Apertura con banda (pull-apart)', _pr, [_dp, _rm], [_mg, _tp], 'Banda', 'rearDelt'),
  _e(_kHo, 'elevaciones_t', 'Elevaciones en T', _pr, [_dp, _tp, _rm], [_mg], 'Mancuernas', 'rearDelt'),
  _e(_kHo, 'press_pino', 'Press en pino (handstand push-up)', _re, [_da, _dl, _tr], [_ts, _ab, _sr], 'Peso corporal', 'ohp'),
  _e(_kHo, 'press_hombro_sentado', 'Press de hombros sentado con mancuernas', _pr, [_da, _dl], [_tr, _ts], 'Mancuernas', 'ohp'),
  _e(_kHo, 'elev_lateral_unilateral', 'Elevación lateral a una mano', _pr, [_dl], [_ts], 'Mancuerna', 'lateral'),
  _e(_kHo, 'elev_frontales_alternas', 'Elevaciones frontales alternas', _pr, [_da], [_dl, _pe], 'Mancuernas', 'frontRaise'),
  _e(_kHo, 'pajaros_sentado', 'Pájaros sentado inclinado', _pr, [_dp], [_mg, _rm], 'Mancuernas', 'rearDelt'),
  _e(_kMo, 'circulos_brazos', 'Círculos de brazos', _ti, [_da, _dl, _dp], [_mg], 'Peso corporal', 'armCircle'),
  _e(_kPe, 'flexion_serrato', 'Flexión con protracción (push-up plus)', _re, [_sr, _pe], [_tr, _da], 'Peso corporal', 'pushPlus'),
  _e(_kPe, 'empuje_serrato_polea', 'Empuje de serrato con polea', _pr, [_sr, _pe], [_da], 'Polea', 'punch'),
  _e(_kHo, 'deslizamiento_pared', 'Deslizamiento en pared (wall slide)', _re, [_sr, _ts], [_dp, _mg], 'Peso corporal', 'sunSalute'),

  // ── Nuevos: pecho ──
  _e(_kPe, 'press_inclinado_neutro', 'Press inclinado agarre neutro', _pr, [_ps, _pe], [_tr, _da], 'Mancuernas', 'incline'),
  _e(_kPe, 'flexiones_manos_elevadas', 'Flexiones con manos elevadas', _re, [_pe], [_tr, _da, _sr], 'Peso corporal', 'pushup'),
  _e(_kPe, 'press_banca_smith', 'Press de banca en máquina Smith', _pr, [_pe], [_tr, _da], 'Máquina', 'bench'),
  _e(_kPe, 'press_pecho_polea', 'Press de pecho en polea', _pr, [_pe, _ps], [_tr, _da, _sr], 'Polea', 'bench'),

  // ── Nuevos: espalda ──
  _e(_kEs, 'remo_pecho_apoyado', 'Remo con pecho apoyado', _pr, [_dr, _rm], [_bi, _dp], 'Mancuernas', 'row'),
  _e(_kEs, 'remo_polea_alta', 'Remo en polea alta', _pr, [_rm, _dp, _tp], [_dr, _bi], 'Polea', 'rowSeated'),
  _e(_kEs, 'jalon_ancho', 'Jalón agarre ancho', _pr, [_dr], [_rm, _bi, _an], 'Polea', 'pulldown'),
  _e(_kEs, 'dominadas_ancho', 'Dominadas agarre ancho', _re, [_dr], [_rm, _bi, _an, _tp], 'Peso corporal', 'pullup'),
  _e(_kEs, 'remo_banda', 'Remo con banda elástica', _pr, [_dr, _rm], [_bi, _dp], 'Banda', 'rowSeated'),
  _e(_kEs, 'peso_muerto_mancuernas', 'Peso muerto con mancuernas', _pr, [_gl, _iq, _lu], [_tp, _cu, _an], 'Mancuernas', 'deadlift'),
  _e(_kEs, 'peso_muerto_deficit', 'Peso muerto con déficit', _pr, [_iq, _gl, _lu], [_cu, _tp, _an], 'Barra', 'deadlift'),
  _e(_kEs, 'superman_alterno', 'Superman alterno', _ti, [_lu, _gl], [_dp, _iq], 'Peso corporal', 'superman'),
  _e(_kEs, 'nadador_suelo', 'Nadador en el suelo', _ti, [_lu, _gl, _dp], [_rm, _iq], 'Peso corporal', 'superman'),
  _e(_kEs, 'dead_hang', 'Colgarse de la barra (dead hang)', _ti, [_an, _ex, _dr], [_dp, _mg, _tp], 'Barra', 'deadHang'),
  _e(_kEs, 'encogimiento_escapular', 'Encogimiento escapular colgado', _re, [_tp, _dr], [_an, _rm], 'Barra', 'scapPull'),
  _e(_kEs, 'pullover_barra', 'Pullover con barra', _pr, [_dr, _pe], [_tr, _sr], 'Barra', 'pullover'),

  // ── Nuevos: brazos ──
  _e(_kBr, 'curl_ancho', 'Curl con barra agarre ancho', _pr, [_bi], [_bq, _an], 'Barra', 'curl'),
  _e(_kBr, 'curl_estrecho', 'Curl con barra agarre estrecho', _pr, [_bi], [_bq, _an], 'Barra', 'curl'),
  _e(_kBr, 'curl_polea_alta', 'Curl en polea alta (doble bíceps)', _pr, [_bi], [_bq, _an], 'Polea', 'curl'),
  _e(_kBr, 'curl_21', 'Curl 21 (siete + siete + siete)', _pr, [_bi], [_bq, _an], 'Barra Z', 'curl'),
  _e(_kBr, 'curl_martillo_polea', 'Curl martillo en polea con cuerda', _pr, [_bq, _bi], [_an], 'Polea', 'curl'),
  _e(_kBr, 'curl_braquial', 'Curl con agarre pronado (braquial)', _pr, [_bq, _ex], [_bi], 'Barra', 'curl'),
  _e(_kBr, 'ext_tras_nuca_barra', 'Extensión de tríceps tras nuca con barra', _pr, [_tr], [], 'Barra Z', 'triOverhead'),
  _e(_kBr, 'patada_triceps_polea', 'Patada de tríceps en polea', _pr, [_tr], [], 'Polea', 'kickback'),
  _e(_kBr, 'extension_muneca', 'Extensión de muñeca', _pr, [_ex], [_an], 'Mancuernas', 'wristCurl'),
  _e(_kBr, 'paseo_maleta', 'Paseo de maleta (a una mano)', _pr, [_an, _ex, _ob], [_ts, _gm, _ab], 'Mancuerna', 'farmer'),

  // ── Nuevos: piernas y glúteos ──
  _e(_kPi, 'sentadilla_banda', 'Sentadilla con banda en las rodillas', _re, [_cu, _gl, _gm], [_ad], 'Banda', 'squatBody'),
  _e(_kPi, 'sentadilla_pistol', 'Sentadilla pistol', _re, [_cu, _vm, _gl], [_gm, _ab, _so], 'Peso corporal', 'squatBody'),
  _e(_kPi, 'sentadilla_cossack', 'Sentadilla cossack', _re, [_ad, _cu, _gl], [_gm, _iq], 'Peso corporal', 'cossack'),
  _e(_kPi, 'sentadilla_sissy', 'Sentadilla sissy', _re, [_cu, _vm], [_fc], 'Peso corporal', 'squatBody'),
  _e(_kPi, 'sentadilla_talones_elevados', 'Sentadilla con talones elevados', _pr, [_cu, _vm], [_gl, _ab], 'Barra', 'squat'),
  _e(_kPi, 'ext_cuadriceps_unilateral', 'Extensión de cuádriceps a una pierna', _pr, [_cu, _vm], [], 'Máquina', 'legExt'),
  _e(_kPi, 'terminal_knee', 'Extensión terminal de rodilla con banda', _re, [_vm, _cu], [], 'Banda', 'legExt'),
  _e(_kPi, 'zancadas_salto', 'Zancadas con salto', _re, [_cu, _gl], [_ge, _so, _ab], 'Peso corporal', 'jumpLunge'),
  _e(_kPi, 'zancada_deficit', 'Zancada con déficit', _pr, [_cu, _gl], [_vm, _iq, _ad], 'Mancuernas', 'lunge'),
  _e(_kPi, 'zancada_cruzada', 'Zancada cruzada (curtsy)', _pr, [_gm, _gl, _cu], [_ad, _vm], 'Mancuernas', 'lunge'),
  _e(_kPi, 'step_up_lateral', 'Subida lateral al cajón', _pr, [_gm, _cu, _gl], [_ad, _vm], 'Cajón', 'stepUp'),
  _e(_kPi, 'pull_through', 'Pull-through en polea', _pr, [_gl, _iq], [_lu], 'Polea', 'rdl'),
  _e(_kPi, 'hip_thrust_maquina', 'Hip thrust en máquina', _pr, [_gl], [_iq, _gm, _ad], 'Máquina', 'hipThrust'),
  _e(_kPi, 'puente_pie_elevado', 'Puente de glúteo con pies elevados', _re, [_gl, _iq], [_gm], 'Peso corporal', 'bridge'),
  _e(_kPi, 'abduccion_polea', 'Abducción de cadera en polea', _pr, [_gm, _gl], [], 'Polea', 'sideLegRaise'),
  _e(_kPi, 'clamshell', 'Almeja (clamshell)', _re, [_gm], [_gl], 'Banda', 'sideLegRaise'),
  _e(_kPi, 'skater_saltos', 'Saltos de patinador', _re, [_gm, _gl, _cu], [_ad, _ob], 'Peso corporal', 'skater'),
  _e(_kPi, 'elevacion_puntas', 'Elevación de puntas de pie', _re, [_tb], [], 'Peso corporal', 'toeRaise'),
  _e(_kPi, 'elevacion_rodillas_pie', 'Elevación de rodillas de pie', _re, [_fc, _ab], [_cu], 'Peso corporal', 'kneeRaise'),
  _e(_kPi, 'marcha_rodillas', 'Marcha elevando rodillas', _ti, [_fc, _ab], [_cu, _gl], 'Peso corporal', 'kneeRaise'),
  _e(_kPi, 'caminar_talones', 'Caminar sobre los talones', _ti, [_tb], [_ge], 'Peso corporal', 'walk'),
  _e(_kPi, 'curl_femoral_unilateral', 'Curl femoral a una pierna', _pr, [_iq], [_ge], 'Máquina', 'legCurl'),

  // ── Nuevos: core ──
  _e(_kCo, 'plancha_alta', 'Plancha alta (brazos extendidos)', _ti, [_ab], [_da, _sr, _gl, _ob], 'Peso corporal', 'plank'),
  _e(_kCo, 'bear_crawl', 'Gateo del oso (bear crawl)', _ti, [_ab, _da, _cu], [_sr, _ob, _tr], 'Peso corporal', 'bearCrawl'),
  _e(_kCo, 'inchworm', 'Gusano (inchworm)', _re, [_ab, _da, _iq], [_sr, _pe, _tr], 'Peso corporal', 'inchworm'),
  _e(_kCo, 'boat', 'Postura del barco (boat hold)', _ti, [_ab, _fc], [_cu, _ob], 'Peso corporal', 'boat'),
  _e(_kCo, 'windmill', 'Molino con kettlebell', _pr, [_ob, _ab, _da], [_gl, _iq, _ts], 'Kettlebell', 'windmill'),
  _e(_kCo, 'tijeras_horizontales', 'Tijeras horizontales', _re, [_ab, _fc], [_cu], 'Peso corporal', 'legRaise'),
  _e(_kCo, 'toques_pies', 'Toques de pies tumbado', _re, [_ab, _ob], [], 'Peso corporal', 'crunch'),
  _e(_kCo, 'crunch_cruzado', 'Crunch cruzado', _re, [_ob, _ab], [], 'Peso corporal', 'crunch'),
  _e(_kCo, 'elevacion_cadera_inversa', 'Elevación de cadera inversa', _re, [_ab, _fc], [_ob], 'Peso corporal', 'legRaise'),

  // ── Nuevos: cardio y deporte ──
  _e(_kCa, 'subir_escaleras', 'Subir escaleras', _ca, [_cu, _gl, _ge], [_vm, _so], 'Cardio', 'stepUp', .9),
  _e(_kCa, 'cuerda_doble', 'Comba doble (double unders)', _ca, [_ge, _so, _cu], [_da, _an], 'Cardio', 'rope', 1.3),
  _e(_kCa, 'burpees_sin_salto', 'Burpees sin salto', _ca, [_cu, _pe, _gl], [_tr, _da, _ab], 'Cardio', 'burpee', 1.1),
  _e(_kCa, 'aquarunning', 'Carrera acuática (aquarunning)', _ca, [_cu, _iq, _gl], [_ge, _ab], 'Cardio', 'run', .8),
  _e(_kCa, 'natacion_mariposa', 'Natación (mariposa)', _ca, [_pe, _dr, _da], [_ab, _tr, _gl], 'Cardio', 'swim', 1.1),
  _e(_kCa, 'bici_cuestas', 'Bicicleta en cuestas', _ca, [_cu, _gl, _vm], [_iq, _ge, _lu], 'Cardio', 'bike', 1.1),
  _e(_kCa, 'caminata_inclinada', 'Caminar en cinta inclinada', _ca, [_gl, _cu, _ge], [_iq, _so], 'Cardio', 'walk', .6),
  _e(_kCa, 'patinaje_hielo', 'Patinaje sobre hielo', _ca, [_gm, _cu, _gl], [_ad, _ab], 'Deporte', 'walk', .7),
  _e(_kCa, 'esqui_alpino', 'Esquí alpino', _ca, [_cu, _gl, _gm], [_ab, _lu, _ge], 'Deporte', 'squatBody', .7),
  _e(_kCa, 'artes_marciales', 'Artes marciales', _ca, [_cu, _da, _ob], [_gl, _ab, _tr], 'Deporte', 'punch', 1.0),
  _e(_kCa, 'remo_intervalos', 'Remo en máquina (intervalos)', _ca, [_dr, _cu, _iq], [_bi, _gl, _lu, _rm], 'Cardio', 'rowMachine', 1.2),
  _e(_kCa, 'trail', 'Trail running', _ca, [_cu, _gl, _ge, _so], [_iq, _tb, _ab], 'Cardio', 'run', 1.1),
  _e(_kCa, 'kayak', 'Kayak', _ca, [_dr, _ob, _da], [_bi, _tr, _ab], 'Deporte', 'rowMachine', .8),
  _e(_kCa, 'escalada', 'Escalada deportiva', _ca, [_dr, _an, _bi], [_ex, _ab, _cu, _rm], 'Deporte', 'pullup', .9),

  // ── Nuevos: movilidad y yoga ──
  _e(_kMo, 'postura_arado', 'Postura del arado', _ti, [_lu, _iq], [_gl, _cl], 'Movilidad', 'plow'),
  _e(_kMo, 'bebe_feliz', 'Postura del bebé feliz', _ti, [_ad, _gl], [_lu], 'Movilidad', 'happyBaby'),
  _e(_kMo, 'estiramiento_cuello', 'Estiramiento de cuello', _ti, [_cl, _ts], [], 'Movilidad', 'neckFlex'),
  _e(_kMo, 'rotacion_toracica', 'Rotación torácica a cuatro apoyos', _re, [_ob, _dr], [_rm], 'Movilidad', 'catCow'),
  _e(_kMo, 'sentadilla_profunda', 'Sentadilla profunda (movilidad)', _ti, [_ad, _gl], [_cu, _so, _tb], 'Movilidad', 'squatBody'),
  _e(_kMo, 'apertura_pecho_pared', 'Apertura de pecho en la pared', _ti, [_pe, _ps], [_da], 'Movilidad', 'chestStretch'),
  _e(_kMo, 'est_antebrazos', 'Estiramiento de antebrazos', _ti, [_an, _ex], [], 'Movilidad', 'chestStretch'),
  _e(_kMo, 'est_dorsales_colgado', 'Estiramiento de dorsales colgado', _ti, [_dr], [_tr, _sr], 'Movilidad', 'deadHang'),
  _e(_kMo, 'cadera_90_90', 'Movilidad de cadera 90/90', _ti, [_gm, _gl], [_ad], 'Movilidad', 'hipStretch'),

  // ── Nuevos: funcional ──
  _e(_kFu, 'press_sandbag', 'Press con saco de arena', _pr, [_da, _tr], [_sr, _ab, _ts], 'Saco', 'ohp'),
  _e(_kFu, 'carga_saco', 'Carga de saco al hombro', _pr, [_gl, _cu, _lu], [_tp, _da, _ab], 'Saco', 'clean'),
  _e(_kFu, 'slam_balon', 'Lanzamiento de balón al suelo (slam ball)', _re, [_ab, _dr, _da], [_tr, _gl, _sr], 'Balón', 'straightArm'),
  _e(_kFu, 'high_pull', 'High pull con kettlebell', _pr, [_ts, _dl, _gl], [_da, _bi, _cu], 'Kettlebell', 'upright'),
];

final _builtinById = {for (final e in builtinExercises) e.id: e};
ExerciseDef? builtinExercise(String id) => _builtinById[id];
