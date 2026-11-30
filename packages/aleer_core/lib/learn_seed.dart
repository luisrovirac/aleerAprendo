// Contenido inicial de vocales, abecedario y sílabas. Se guarda en la base de
// datos (SQLite y PostgreSQL) la primera vez; a partir de ahí manda la BD.
import 'learn.dart';
import 'syllables.dart';

typedef LearnContent = ({List<LearnGroup> groups, List<LearnItem> items});

final LearnContent learnSeed = _build();

/// Palabras de [learnWords] que ninguna lección cubre (las pruebas exigen 0).
List<String> uncoveredLearnWords() {
  final used = {
    for (final i in learnSeed.items)
      if (i.isWord) i.text,
  };
  return _lexicon().keys.where((w) => !used.contains(w)).toList();
}

const _v = ['a', 'e', 'i', 'o', 'u'];

// De la consonante más fácil a la menos frecuente.
const _onsets = [
  'p', 'm', 'l', 's', 't', 'n', 'd', 'f', 'b', 'v', 'r', 'c', 'g', 'j', //
  'ñ', 'ch', 'll', 'rr', 'h', 'y', 'z',
];
const _rareOnsets = ['k', 'x', 'w'];
const _clusters = [
  'pr', 'pl', 'br', 'bl', 'tr', 'dr', 'cr', 'cl', 'fr', 'fl', 'gr', 'gl', //
  'tl',
];

/// Escribe consonante + resto con la ortografía correcta (ca, que, qui…).
String _join(String onset, String rest) {
  final ei = rest.startsWith('e') || rest.startsWith('i');
  if (onset == 'c' && ei) return 'qu$rest';
  if (onset == 'g' && ei) return 'gu$rest';
  if (onset == 'g' && (rest.startsWith('ue') || rest.startsWith('ui'))) {
    return 'gü${rest.substring(1)}';
  }
  if (onset == 'z' && ei) return 'c$rest';
  return '$onset$rest';
}

/// Letra → nombre (el primero es el que dice la voz; los demás se aceptan).
const _letters = {
  'a': 'a', 'b': 'be|be larga|be grande', 'c': 'ce', 'd': 'de', 'e': 'e', //
  'f': 'efe', 'g': 'ge', 'h': 'hache', 'i': 'i', 'j': 'jota', 'k': 'ka',
  'l': 'ele', 'm': 'eme', 'n': 'ene', 'ñ': 'eñe', 'o': 'o', 'p': 'pe',
  'q': 'cu', 'r': 'erre|ere', 's': 'ese', 't': 'te', 'u': 'u',
  'v': 'uve|ve|ve corta|ve chica', 'w': 'uve doble|doble ve|doble v|doble u',
  'x': 'equis', 'y': 'ye|i griega', 'z': 'zeta',
};

String _plainSyl(String s) => s
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u');

/// Lecciones de sílabas en orden de dificultad: (etapa, sílabas).
List<(String, List<String>)> _syllableGroups() {
  final out = <(String, List<String>)>[];
  final seen = <String>{};
  void add(String level, Iterable<String> syls) {
    final fresh = [
      for (final s in syls)
        if (seen.add(s)) s,
    ];
    if (fresh.isNotEmpty) out.add((level, fresh));
  }

  const l1 = '1. Sílabas directas (pa, ma…)';
  for (final o in _onsets) {
    add(l1, _v.map((v) => _join(o, v)));
  }
  add(l1, ['ge', 'gi', 'güe', 'güi']);
  for (final o in _rareOnsets) {
    add(l1, _v.map((v) => '$o$v'));
  }
  add(l1, ['ze', 'zi']);

  const l2 = '2. Sílabas inversas (al, en…)';
  for (final c in 'n l r s m d z c p b g t f x y'.split(' ')) {
    add(l2, [
      for (final v in _v)
        if (!(c == 'y' && v == 'i')) '$v$c',
    ]);
  }

  const l3 = '3. Tres letras: trabadas (pra, pla…)';
  for (final o in _clusters) {
    add(l3, _v.map((v) => '$o$v'));
  }

  const l4 = '4. Tres letras: cerradas (pan, sol…)';
  for (final c in 'n l r s m d z'.split(' ')) {
    for (final o in [..._onsets, ..._rareOnsets]) {
      add(l4, _v.map((v) => _join(o, '$v$c')));
    }
    add(l4, ['ge$c', 'gi$c']);
  }
  // Finales menos frecuentes.
  for (final c in 'c p b g t x'.split(' ')) {
    for (final o in _onsets) {
      add(l4, _v.map((v) => _join(o, '$v$c')));
    }
  }
  for (final o in _onsets) {
    add(l4, ['a', 'e', 'o', 'u'].map((v) => _join(o, '${v}y')));
  }

  const l5 = '5. Diptongos (pia, pue, pai…)';
  const series = [
    ['ia', 'ie', 'io', 'iu'],
    ['ua', 'ue', 'ui', 'uo'],
    ['ai', 'ei', 'oi', 'au', 'eu'],
  ];
  const palatal = {'ñ', 'll', 'ch', 'y'};
  for (final s in series) {
    add(l5, s);
    for (final o in [..._onsets, ..._rareOnsets]) {
      if (s.first == 'ia' && palatal.contains(o)) continue;
      add(l5, s.map((d) => _join(o, d)));
    }
    if (s.first == 'ia') add(l5, ['gia', 'gie', 'gio', 'giu']);
  }
  add(l5, ['buey', 'guay', 'güey']);

  const l6 = '6. Trabadas cerradas (tren, flor…)';
  for (final c in 'n l r s m d z c p b'.split(' ')) {
    for (final o in _clusters.where((o) => o != 'tl')) {
      add(l6, _v.map((v) => '$o$v$c'));
    }
  }

  const l7 = '7. Diptongos cerrados (cien, puer…)';
  for (final c in 'n l r s m d z'.split(' ')) {
    for (final o in _onsets) {
      add(l7, [
        for (final d in ['ia', 'ie', 'io', 'ua', 'ue'])
          if (!(palatal.contains(o) && d.startsWith('i'))) _join(o, '$d$c'),
      ]);
    }
    add(l7, ['gia$c', 'gie$c', 'gio$c']);
  }
  for (final c in 'n s'.split(' ')) {
    for (final o in _onsets) {
      add(l7, series[2].map((d) => _join(o, '$d$c')));
    }
  }

  const l8 = '8. Sílabas complejas (true, trans…)';
  final clusters = _clusters.where((o) => o != 'tl').toList();
  for (final s in series) {
    for (final o in clusters) {
      add(l8, s.map((d) => '$o$d'));
    }
  }
  for (final c in 'n l r s'.split(' ')) {
    for (final o in clusters) {
      add(l8, ['ia', 'ie', 'io', 'ua', 'ue'].map((d) => '$o$d$c'));
    }
  }
  add(l8, ['train', 'trein', 'plais', 'claus', 'craus']);
  add(l8, ['ins', 'cons', 'trans', 'pers', 'mons']);
  add(l8, ['abs', 'obs', 'subs', 'ads', 'ist']);
  return out;
}

LearnContent _build() {
  final groups = <LearnGroup>[];
  final items = <LearnItem>[];
  var pos = 0;

  void addGroup(
    LearnSection section,
    String key,
    String level,
    List<LearnItem> list,
  ) {
    groups.add(
      LearnGroup(
        key: key,
        section: section,
        level: level,
        title: list.where((i) => !i.isWord).map((i) => i.text).join(' · '),
        position: pos++,
        itemCount: list.length,
      ),
    );
    items.addAll(list);
  }

  LearnItem letter(String group, String l, int i) {
    final names = _letters[l]!.split('|');
    return LearnItem(
      key: '$group/$l',
      groupKey: group,
      isWord: false,
      text: l,
      speech: names.first,
      accept: names.skip(1).join('|'),
      position: i,
    );
  }

  addGroup(LearnSection.vowels, 'v-a', 'Las vocales', [
    for (var i = 0; i < _v.length; i++) letter('v-a', _v[i], i),
  ]);

  // Bloques de 5; el último lleva las que quedan (evita un bloque de 2).
  final abc = _letters.keys.toList();
  for (var i = 0; i + 5 <= abc.length; i += 5) {
    final end = abc.length - (i + 5) < 5 ? abc.length : i + 5;
    final key = 'l-${abc[i]}';
    addGroup(LearnSection.letters, key, 'El abecedario', [
      for (var j = i; j < end; j++) letter(key, abc[j], j - i),
    ]);
  }

  final sylGroups = _syllableGroups();
  final groupOfSyl = <String, int>{
    for (final v in _v) v: 0,
    for (var g = 0; g < sylGroups.length; g++)
      for (final s in sylGroups[g].$2) s: g,
  };
  // Cada palabra va a la primera lección en la que ya se conocen todas sus
  // sílabas; nunca antes de la segunda (hacen falta al menos dos familias).
  final wordsOf = <int, List<String>>{};
  final lexicon = _lexicon();
  for (final w in lexicon.keys) {
    final at = [for (final s in syllabify(w)) groupOfSyl[_plainSyl(s)]];
    if (at.contains(null)) continue;
    final g = at.cast<int>().reduce((a, b) => a > b ? a : b);
    (wordsOf[g < 1 ? 1 : g] ??= []).add(w);
  }
  final placed = <String>[];
  for (var g = 0; g < sylGroups.length; g++) {
    final (level, syls) = sylGroups[g];
    final key = 's-${syls.first}';
    var words = wordsOf[g] ?? <String>[];
    if (words.isNotEmpty) {
      placed.addAll(words);
    } else if (g >= 1) {
      // Sin palabras nuevas para estas sílabas: repaso de las ya leídas.
      final similar = placed.where((w) => w[0] == syls.first[0]).toList();
      final pool = similar.length >= 3 ? similar : placed;
      words = [for (var i = 0; i < 3; i++) pool[(g * 3 + i) % pool.length]];
    }
    addGroup(LearnSection.syllables, key, level, [
      for (var i = 0; i < syls.length; i++)
        LearnItem(
          key: '$key/${syls[i]}',
          groupKey: key,
          isWord: false,
          text: syls[i],
          speech: syls[i],
          position: i,
        ),
      for (var i = 0; i < words.length; i++)
        LearnItem(
          key: '$key/w/${words[i]}',
          groupKey: key,
          isWord: true,
          text: words[i],
          speech: words[i],
          syllables: syllabify(words[i]).join('-'),
          emoji: lexicon[words[i]]!,
          position: syls.length + i,
        ),
    ]);
  }
  return (groups: groups, items: items);
}

Map<String, String> _lexicon() {
  final out = <String, String>{};
  for (final w in learnWords.trim().split(RegExp(r'\s+'))) {
    final i = w.indexOf(':');
    out.putIfAbsent(
      i < 0 ? w : w.substring(0, i),
      () => i < 0 ? '' : w.substring(i + 1),
    );
  }
  return out;
}

/// Palabras del recorrido (`palabra:emoji`), más o menos en orden de dificultad.
const learnWords = '''
papá:👨 mamá:👩 mapa:🗺️ pipí pupú pepo puma:🐆 mimo mopa
pala pelo lupa:🔍 lima:🍋 loma:⛰️ mula pila:🔋 ola:🌊 ala paloma:🕊️
sapo:🐸 mesa sopa:🍲 oso:🐻 piso peso masa sala suma
pata:🐾 pato:🦆 moto:🏍️ tomate:🍅 pelota:⚽ lata:🥫 seta:🍄 maleta:🧳 tío patata:🥔
nene:👶 mono:🐒 luna:🌙 pino:🌲 lana:🧶 mano:✋ nota:🎵 uno:1️⃣
dado:🎲 dedo:☝️ moneda:🪙 nudo:🪢 nido dama día:🌞
foto:📷 sofá:🛋️ teléfono:☎️ fila feo fideo:🍜
bebé:👶 bola:🎱 bota:👢 bate nube:☁️ lobo:🐺 beso:💋 sábado boda:💒
vaso:🥛 uva:🍇 ave:🐦 vela:🕯️ pavo:🦃 nave:🚀 vida avena
rosa:🌹 rata:🐀 ropa:👕 rana:🐸 río loro:🦜 toro:🐂 pera:🍐 ramo:💐 faro
casa:🏠 cama:🛏️ copa:🏆 foca:🦭 vaca:🐄 queso:🧀 boca:👄 camisa:👔 coco:🥥 paquete:📦 raqueta:🎾 máquina café:☕
gato:🐱 gota:💧 gorila:🦍 amigo lago goma gusano:🐛 oruga:🐛 águila:🦅 guiso:🍲
jugo:🧃 jirafa:🦒 ojo:👁️ caja:📦 conejo:🐰 abeja:🐝 rojo:🔴 tijera:✂️ juguete:🧸 ajo:🧄 oveja:🐑
niño:👦 piña:🍍 uña:💅 muñeca:🪆 moño:🎀 araña:🕷️ baño:🛁 año
leche:🥛 noche:🌃 coche:🚗 cuchara:🥄 mochila:🎒 techo ducha:🚿 lechuga:🥬 chocolate:🍫
llave:🔑 silla:🪑 pollo:🐔 gallo:🐓 gallina:🐔 olla:🍲 camello:🐫 caballo:🐴 botella:🍾 llama:🦙
perro:🐶 gorro burro carro:🚗 jarra torre:🗼 guitarra:🎸 gorra:🧢
hada:🧚 hilo:🧵 hijo hoja:🍃 helado:🍦 hora:⏰ humo hamaca búho:🦉
yoyo:🪀 yate:🛥️ payaso:🤡 yema rayo:⚡ joya:💎 yuca ayuda
zapato:👞 taza:☕ cereza:🍒 cine:🎬 cena cocina:🍳 cebolla:🧅 cabeza cepillo:🪥 lazo:🎀
gemelo página:📄 gelatina:🍮 cigüeña mágico gema:💎 agüita:💧
kilo kimono:👘 karate:🥋 koala:🐨 kaki
taxi:🚕 saxo:🎷 boxeo:🥊 máximo oxígeno
kiwi:🥝 wifi:📶
zeta
antena:📡 once onda ancho león:🦁 unta
alto elfo:🧝 alma olmo:🌳 alga baúl último
arpa arco:🏹 orca urna ardilla:🐿️ arte:🎨
isla:🏝️ espada escoba:🧹 estufa espejo:🪞 oscuro asno
embudo empanada:🥟 ampolla ombú
admira admite
azteca maíz:🌽 raíz
activo octavo acné
óptica apto
objeto obtuso
ignora
atleta:🏃 étnico
afgano uf
excava expone
ay
prado primo profe prisa pradera primero capricho promesa
plato:🍽️ pluma:🪶 playa:🏖️ planeta:🪐 plaza soplo
brazo:💪 libro:📕 cebra:🦓 cabra:🐐 bruja:🧙 abrigo:🧥 brocha:🖌️
tabla blusa:👚 bloque cable roble:🌳 habla
trapo trigo:🌾 letra:🔤 potro litro trofeo:🏆 estrella:⭐ astro maestro otro extra
madre:👩 padre:👨 ladrillo:🧱 drama ladra madrina cedro
crema crudo secreto:🤫 cromo cría escribe:✍️
clavo clase:🏫 clima chicle bicicleta:🚲 tecla ancla:⚓
fresa:🍓 frío:🥶 fruta:🍎 frase cofre África:🌍
flecha:➡️ flaco flota flama:🔥 inflo chifla
grillo:🦗 grupo tigre:🐯 negro grito grúa:🏗️ alegre:😀 milagro
globo:🎈 regla:📏 siglo iglú arregla
pan:🍞 pantalón:👖 punta panda:🐼 tapón pincel:🖌️
montaña:⛰️ manta mundo:🌎 menta limón:🍋 jamón mango:🥭
lento melón:🍈 balón:⚽ salón lince ensalada:🥗
sandía:🍉 tinta ratón:🐭 botón tango tonto
candado:🔒 banco banda bandera:🚩 ventana:🪟 fondo fin funda
diván dentista:🦷 donde ronda rincón camarón:🦐 tiburón avanza nunca
conde cinco:5️⃣ canta:🎤 cañón corazón:❤️ zanco
gancho ganso jabón:🧼 piñón chancho:🐷 chinche sillón llanta turrón hincha yunque
gente gigante pingüino:🐧 dragón:🐉
sal:🧂 sol:☀️ gol:🥅 mil papel:📄 árbol:🌳 caracol:🐌 hotel:🏨 mantel farol túnel
pulpo:🐙 salto falda palmera:🌴 polvo volcán:🌋 delfín:🐬 selva bolso:👜 toalla dulce:🍬 caldo golpe
silbato colmena azul:🔵 panal coral corral chal móvil:📱 fácil gel girasol:🌻 vegetal:🥬
mar:🌊 barco:⛵ carta:✉️ cerdo:🐷 jardín tortuga:🐢 hormiga:🐜 verde:🟢 sardina lagarto:🦎 circo:🎪
corbata:👔 persona mercado martillo:🔨 comer dormir:😴 perla torta:🎂 norte gordo azúcar collar:📿 señor correr horno hermano yogur
marca forma firma nervio sartén:🍳
pasta:🍝 lista mosca bosque:🌲 disco:💿 vestido:👗 cesta:🧺 cascada pescado:🐟 susto gusto casco castillo:🏰
canasta:🧺 máscara:🎭 justo chiste chispa tos dos:2️⃣ mes gas bus:🚌 revista rosca
pastel:🍰 gesto nosotros
bombero:🚒 tambor:🥁 campana:🔔 lámpara:💡 bombilla:💡 sombra sombrero:👒 compra:🛒 rombo nombre hombre:👨 hambre sombrilla:☂️ álbum
red sed edad pared usted verdad césped mitad salud amistad
luz:💡 pez:🐟 paz voz nariz:👃 lápiz:✏️ feliz:😀 arroz:🍚 tapiz vez
doctor:👨‍⚕️ pacto cactus:🌵 lector insecto:🐞 reptil:🦎 helicóptero:🚁 submarino ritmo texto magneto
rey:🤴 ley hoy soy voy muy jersey
piano:🎹 pie:🦶 lluvia:🌧️ novia:👰 media:🧦 familia:👪 premio:🏆 radio:📻 labio:👄 indio rubio nieve:❄️ cielo hielo:🧊 hiena siete:7️⃣
fiera tierra:🌍 piedra estudio armario iglesia:⛪ genio:🧞 limpia cambio galaxia:🌌 quieto ciudad:🏙️ colegio:🏫 gimnasio magia
agua:💧 cuadro:🖼️ cuatro:4️⃣ huevo:🥚 huella hueso:🦴 rueda abuela:👵 fuego:🔥 juego:🎮 jueves escuela:🏫 suelo nueve:9️⃣ pueblo muela:🦷
ruido cuida suave guapo iguana:🦎 lengua:👅 yegua:🐴 ciruela
aire:💨 baile:💃 peine reina:👸 aceite boina gaita jaula autobús:🚌 causa pausa deuda Europa:🌍 neutro paisaje:🏞️
buey:🐂 Uruguay Paraguay
tren:🚂 planta:🌱 blanco:⚪ brinco grande trompa trampa príncipe:🤴 frente plancha profesor:👨‍🏫 tres:3️⃣ trenza cruz:✝️ flor:🌸
trébol:🍀 inglés disfraz:🎭 cristal fresco frasco trompeta:🎺 avestruz ajedrez:♟️ lombriz plástico hombros actriz
camión:🚚 avión:✈️ diente:🦷 viento:🌬️ cuento:📖 puente:🌉 fuente:⛲ fiesta:🎉 puerta:🚪 cuerda pierna:🦵 siesta miel:🍯 piel
ciervo:🦌 duende guante:🧤 tiempo tienda:🏪 huerta cien bien también canción:🎶 nuez diez:🔟 juez muerde izquierdo
seis:6️⃣ veinte
prueba flauta trueno:⛈️ grueso grieta patria vidrio industria aplauso:👏 pleito cliente cruel treinta
instante transporte construye:🏗️ perspectiva monstruo:👾 obstáculo
''';
