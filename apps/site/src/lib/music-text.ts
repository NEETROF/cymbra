// The words of Cymbra Music's page, one table per language (change: restyle-music-page). They
// say what the store listings say (`apps/music/store/copy/<lang>.md`), in the app's own terms,
// and speak to the reader as the app does (« tu »). `MusicPage.astro` lays them out.
//
// Plain text only: no markup, so Astro escapes every string. The captures' alternative texts are
// beside the files they describe, in `music-media.ts`.

import type { Lang } from "./i18n";

export interface Point {
  title: string;
  body: string;
}

/** A sentence around one link. */
interface Link {
  before: string;
  link: string;
}

interface Block {
  heading: string;
  points: [Point, Point, Point];
}

export interface MusicPageText {
  title: string;
  description: string;
  hero: { heading: string; body: string; desktop: string };
  /** The opening's staff: what it shows, what the label under the awaited note says, the key's name. */
  staff: { label: string; waiting: string; key: string };
  film: { heading: string; body: string };
  pace: { heading: string; body: string; falling: Point; passage: Point };
  pieces: Block;
  path: Block;
  drums: Block;
  catalogue: { count: string; heading: string; body: string };
  install: {
    /** The section's anchor, which `MUSIC_DESKTOP_DOWNLOADS` (stores.ts) points at. */
    id: string;
    heading: string;
    apple: Point;
    android: Point;
  };
  facts: [Point, Point, Point];
  community: Point & { button: string };
  /**
   * The account card. Absent in Spanish and Italian: the account and code pages it leads to are
   * in English there (changes: extend-site-spanish-locale, add-site-italian-locale).
   */
  account?: { title: string; betas: Link; code: Link };
}

export const MUSIC_TEXT: Record<Lang, MusicPageText> = {
  fr: {
    title: "Cymbra Music — apprends le piano et la batterie",
    description:
      "Apprends le piano et la batterie en jouant de vrais morceaux. Branche ton instrument, choisis une partition : Cymbra Music t'attend à chaque note et te montre tes progrès.",
    hero: {
      heading: "Apprends le piano et la batterie en jouant de vrais morceaux",
      body: "Branche ton instrument et choisis une partition. Cymbra Music t’attend à chaque note et te montre tes progrès.",
      desktop: "Windows et Linux",
    },
    staff: {
      label: "Le début de La Lettre à Élise, arrêté sur un la",
      waiting: "Cymbra attend ton la",
      key: "La",
    },
    film: {
      heading: "Regarde Cymbra suivre un morceau",
      body: "La Lettre à Élise, jouée au clavier. Le son est celui de l’app.",
    },
    pace: {
      heading: "Joue à ton rythme",
      body: "« M’attendre » arrête la musique jusqu’à la bonne note. Tu peux aussi ralentir le morceau ou ne jouer qu’une main.",
      falling: {
        title: "Les notes qui tombent",
        body: "Pour jouer sans savoir lire une partition. Une couleur par main.",
      },
      passage: {
        title: "Le passage qui bloque",
        body: "Choisis quelques mesures et répète-les, au tempo que tu veux.",
      },
    },
    pieces: {
      heading: "Trois morceaux à la fois, pour les finir vraiment",
      points: [
        { title: "À 60 %, une place se libère", body: "Tu choisis alors un nouveau morceau." },
        { title: "Tes morceaux joués restent là", body: "Rejoue-les quand tu veux et bats ton score." },
        {
          title: "Tu revois tes erreurs",
          body: "À la fin, un bilan montre les mesures à reprendre, et tu les travailles tout de suite.",
        },
      ],
    },
    path: {
      heading: "Un parcours pour apprendre à lire",
      points: [
        { title: "Des leçons courtes", body: "Des premières notes jusqu’aux accords." },
        { title: "Une séance chaque jour", body: "Des leçons et un morceau, choisis pour toi." },
        { title: "Un test de deux minutes", body: "Tu sais déjà lire un peu ? Commence au bon endroit." },
      ],
    },
    drums: {
      heading: "La batterie, comme assis derrière",
      points: [
        { title: "Une vue en scène", body: "Les coups avancent vers ton kit. Tu frappes quand ils arrivent." },
        { title: "Ton kit, pas un autre", body: "Il te manque une cymbale ou un tom ? Ce n’est pas compté." },
        { title: "Pas encore de batterie ?", body: "Joue directement sur l’écran." },
      ],
    },
    catalogue: {
      count: "1 500",
      heading: "partitions de piano, et des rythmes de batterie",
      body: "Du premier air au concert : cherche par niveau, rythme, tempo ou compositeur. Le catalogue s’ouvre avec un compte gratuit. Des morceaux sont inclus dans l’app, pour jouer sans Internet, et tu peux ajouter tes propres partitions.",
    },
    install: {
      id: "telecharger",
      heading: "Installe Cymbra Music",
      apple: { title: "iPhone, iPad et Mac", body: "Une seule app pour les trois." },
      android: { title: "Android", body: "Téléphone et tablette." },
    },
    facts: [
      {
        title: "Ton instrument",
        body: "Un clavier MIDI ou une batterie électronique en USB. Rien sous la main ? Joue sur l’écran.",
      },
      { title: "Ta langue", body: "Français, anglais, espagnol et italien. En thème clair ou sombre." },
      { title: "Tes données", body: "Hébergées en France, jamais revendues, sans pisteur publicitaire." },
    ],
    community: {
      title: "Viens en parler",
      body: "Questions, idées, bugs et nouveautés : tout se passe sur le serveur Discord de Cymbra.",
      button: "Rejoindre le Discord",
    },
    account: {
      title: "Déjà un compte Cymbra ?",
      betas: { before: "Cymbra Music est gratuit. Retrouve tes bêtas sur", link: "ton compte" },
      code: { before: "Tu as reçu un code d’accès ?", link: "Utilise-le ici" },
    },
  },
  en: {
    title: "Cymbra Music — learn piano and drums",
    description:
      "Learn piano and drums by playing real pieces. Plug in your instrument and pick a score: Cymbra Music waits for you at every note and shows you your progress.",
    hero: {
      heading: "Learn piano and drums by playing real pieces",
      body: "Plug in your instrument and pick a score. Cymbra Music waits for you at every note and shows you your progress.",
      desktop: "Windows and Linux",
    },
    staff: {
      label: "The opening of Für Elise, stopped on an A",
      waiting: "Cymbra is waiting for your A",
      key: "A",
    },
    film: {
      heading: "Watch Cymbra follow a piece",
      body: "Für Elise, played on a keyboard. The sound is the app’s own.",
    },
    pace: {
      heading: "Play at your own pace",
      body: "“Wait for me” pauses the music until you play the right note. You can also slow the piece down or play one hand only.",
      falling: { title: "Falling notes", body: "Play before you can read a score. One colour per hand." },
      passage: { title: "The passage that trips you up", body: "Pick a few bars and repeat them, at the tempo you like." },
    },
    pieces: {
      heading: "Three pieces at a time, so that you really finish them",
      points: [
        { title: "At 60%, a place is free", body: "You then pick a new piece." },
        { title: "The pieces you have played stay there", body: "Replay them whenever you like and beat your score." },
        {
          title: "You review your mistakes",
          body: "At the end, a summary shows the bars to improve, and you work on them straight away.",
        },
      ],
    },
    path: {
      heading: "A path to learn to read music",
      points: [
        { title: "Short lessons", body: "From your first notes to chords." },
        { title: "A session every day", body: "Lessons and a piece, chosen for you." },
        { title: "A two-minute test", body: "Can you already read a little? Start in the right place." },
      ],
    },
    drums: {
      heading: "Drums, as if you were sitting behind them",
      points: [
        { title: "A stage view", body: "The hits come towards your kit. You strike when they arrive." },
        { title: "Your kit, not another one", body: "Missing a cymbal or a tom? It does not count against you." },
        { title: "No drum kit yet?", body: "Play right on the screen." },
      ],
    },
    catalogue: {
      count: "1,500",
      heading: "piano scores, and drum grooves",
      body: "From a first tune to the concert: search by level, rhythm, tempo or composer. The catalogue opens with a free account. Some pieces are included in the app, to play without Internet, and you can add your own scores.",
    },
    install: {
      id: "download",
      heading: "Install Cymbra Music",
      apple: { title: "iPhone, iPad and Mac", body: "One app for all three." },
      android: { title: "Android", body: "Phone and tablet." },
    },
    facts: [
      {
        title: "Your instrument",
        body: "A USB MIDI keyboard or electronic drum kit. Nothing at hand? Play on the screen.",
      },
      { title: "Your language", body: "English, French, Spanish and Italian. Light or dark theme." },
      { title: "Your data", body: "Hosted in France, never sold, no advertising trackers." },
    ],
    community: {
      title: "Come and talk about it",
      body: "Questions, ideas, bugs and news: it all happens on the Cymbra Discord server.",
      button: "Join the Discord",
    },
    account: {
      title: "Already have a Cymbra account?",
      betas: { before: "Cymbra Music is free. Your betas are on", link: "your account" },
      code: { before: "Got an access code?", link: "Use it here" },
    },
  },
  es: {
    title: "Cymbra Music — aprende piano y batería",
    description:
      "Aprende piano y batería tocando piezas de verdad. Conecta tu instrumento y elige una partitura: Cymbra Music te espera en cada nota y te muestra tus progresos.",
    hero: {
      heading: "Aprende piano y batería tocando piezas de verdad",
      body: "Conecta tu instrumento y elige una partitura. Cymbra Music te espera en cada nota y te muestra tus progresos.",
      desktop: "Windows y Linux",
    },
    staff: {
      label: "El comienzo de Para Elisa, detenido en un la",
      waiting: "Cymbra espera tu la",
      key: "La",
    },
    film: {
      heading: "Mira cómo Cymbra sigue una pieza",
      body: "Para Elisa, tocada con un teclado. El sonido es el de la app.",
    },
    pace: {
      heading: "Toca a tu ritmo",
      body: "«Espérame» detiene la música hasta que tocas la nota correcta. También puedes ralentizar la pieza o tocar con una sola mano.",
      falling: { title: "Las notas que caen", body: "Para tocar sin saber leer una partitura. Un color por mano." },
      passage: { title: "El pasaje que se resiste", body: "Elige unos compases y repítelos, al tempo que quieras." },
    },
    pieces: {
      heading: "Tres piezas a la vez, para terminarlas de verdad",
      points: [
        { title: "Al 60 %, un sitio queda libre", body: "Entonces eliges otra pieza." },
        { title: "Las piezas que has tocado siguen ahí", body: "Repítelas cuando quieras y supera tu puntuación." },
        {
          title: "Repasas tus errores",
          body: "Al final, un resumen muestra los compases que hay que mejorar, y los trabajas enseguida.",
        },
      ],
    },
    path: {
      heading: "Un recorrido para aprender a leer música",
      points: [
        { title: "Lecciones cortas", body: "Desde las primeras notas hasta los acordes." },
        { title: "Una sesión cada día", body: "Lecciones y una pieza, elegidas para ti." },
        { title: "Una prueba de dos minutos", body: "¿Ya sabes leer un poco? Empieza en el lugar adecuado." },
      ],
    },
    drums: {
      heading: "La batería, como sentado detrás",
      points: [
        { title: "Una vista de escenario", body: "Los golpes avanzan hacia tu batería. Tocas cuando llegan." },
        { title: "Tu batería, no otra", body: "¿Te falta un plato o un tom? No cuenta." },
        { title: "¿Aún no tienes batería?", body: "Toca directamente en la pantalla." },
      ],
    },
    catalogue: {
      count: "1500",
      heading: "partituras de piano, y ritmos de batería",
      body: "De la primera melodía al concierto: busca por nivel, ritmo, tempo o compositor. El catálogo se abre con una cuenta gratuita. Hay piezas incluidas en la app, para tocar sin Internet, y puedes añadir tus propias partituras.",
    },
    install: {
      id: "descargar",
      heading: "Instala Cymbra Music",
      apple: { title: "iPhone, iPad y Mac", body: "Una sola app para los tres." },
      android: { title: "Android", body: "Teléfono y tableta." },
    },
    facts: [
      {
        title: "Tu instrumento",
        body: "Un teclado MIDI o una batería electrónica por USB. ¿Nada a mano? Toca en la pantalla.",
      },
      { title: "Tu idioma", body: "Español, inglés, francés e italiano. Con tema claro u oscuro." },
      { title: "Tus datos", body: "Alojados en Francia, nunca revendidos, sin rastreadores publicitarios." },
    ],
    community: {
      title: "Ven a comentarlo",
      body: "Preguntas, ideas, errores y novedades: todo ocurre en el servidor de Discord de Cymbra.",
      button: "Unirse al Discord",
    },
  },
  it: {
    title: "Cymbra Music — impara piano e batteria",
    description:
      "Impara piano e batteria suonando brani veri. Collega il tuo strumento e scegli una partitura: Cymbra Music ti aspetta a ogni nota e ti mostra i tuoi progressi.",
    hero: {
      heading: "Impara piano e batteria suonando brani veri",
      body: "Collega il tuo strumento e scegli una partitura. Cymbra Music ti aspetta a ogni nota e ti mostra i tuoi progressi.",
      desktop: "Windows e Linux",
    },
    staff: {
      label: "L’inizio di Per Elisa, fermo su un la",
      waiting: "Cymbra aspetta il tuo la",
      key: "La",
    },
    film: {
      heading: "Guarda Cymbra seguire un brano",
      body: "Per Elisa, suonata su una tastiera. Il suono è quello dell’app.",
    },
    pace: {
      heading: "Suona al tuo ritmo",
      body: "«Aspettami» ferma la musica finché non suoni la nota giusta. Puoi anche rallentare il brano o suonare con una sola mano.",
      falling: { title: "Le note che cadono", body: "Per suonare senza saper leggere una partitura. Un colore per mano." },
      passage: { title: "Il passaggio difficile", body: "Scegli qualche battuta e ripetila, al tempo che vuoi." },
    },
    pieces: {
      heading: "Tre brani alla volta, per finirli davvero",
      points: [
        { title: "Al 60%, un posto si libera", body: "Allora scegli un nuovo brano." },
        { title: "I brani che hai suonato restano lì", body: "Risuonali quando vuoi e batti il tuo punteggio." },
        {
          title: "Rivedi i tuoi errori",
          body: "Alla fine, un riepilogo mostra le battute da migliorare, e le studi subito.",
        },
      ],
    },
    path: {
      heading: "Un percorso per imparare a leggere la musica",
      points: [
        { title: "Lezioni brevi", body: "Dalle prime note agli accordi." },
        { title: "Una sessione ogni giorno", body: "Lezioni e un brano, scelti per te." },
        { title: "Un test di due minuti", body: "Sai già leggere un po’? Inizia dal punto giusto." },
      ],
    },
    drums: {
      heading: "La batteria, come seduti dietro",
      points: [
        { title: "Una vista dal palco", body: "I colpi avanzano verso la tua batteria. Suoni quando arrivano." },
        { title: "La tua batteria, non un’altra", body: "Ti manca un piatto o un tom? Non viene contato." },
        { title: "Non hai ancora una batteria?", body: "Suona direttamente sullo schermo." },
      ],
    },
    catalogue: {
      count: "1500",
      heading: "partiture per piano, e ritmi di batteria",
      body: "Dalla prima melodia al concerto: cerca per livello, ritmo, tempo o compositore. Il catalogo si apre con un account gratuito. Alcuni brani sono inclusi nell’app, per suonare senza Internet, e puoi aggiungere le tue partiture.",
    },
    install: {
      id: "scarica",
      heading: "Installa Cymbra Music",
      apple: { title: "iPhone, iPad e Mac", body: "Una sola app per tutti e tre." },
      android: { title: "Android", body: "Telefono e tablet." },
    },
    facts: [
      {
        title: "Il tuo strumento",
        body: "Una tastiera MIDI o una batteria elettronica via USB. Niente a portata di mano? Suona sullo schermo.",
      },
      { title: "La tua lingua", body: "Italiano, inglese, francese e spagnolo. Con tema chiaro o scuro." },
      { title: "I tuoi dati", body: "Ospitati in Francia, mai rivenduti, senza tracker pubblicitari." },
    ],
    community: {
      title: "Vieni a parlarne",
      body: "Domande, idee, bug e novità: succede tutto sul server Discord di Cymbra.",
      button: "Unisciti al Discord",
    },
  },
};
