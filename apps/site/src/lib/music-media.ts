// The media of Cymbra Music's page (change: add-site-music-showcase): which store
// captures and which showcase video the page shows, and what they say in each language.
//
// One source for the sync script (`scripts/sync-music-media.mjs`), the page component
// (`MusicShowcase.astro`) and the check (`test/music-media.spec.ts`). Every file is a
// copy of one the Music capture harness generated under `apps/music/store/` — never an
// image edited or taken by hand — and the check holds each copy to its source.

import type { Lang } from "./i18n";

/** Where the copies live, relative to `apps/site/`: `<dir>/<lang>/<file>`. */
export const MEDIA_DIR = "src/assets/music";

/** The store captures the page shows: the iPad 13" set, and the iPhone 6.9" one below 820 px. */
export const CAPTURE_SOURCES = { tablet: "ios/ipad_13", phone: "ios/iphone_6.9" } as const;
export type CaptureSize = keyof typeof CAPTURE_SOURCES;
export const CAPTURE_SIZES = Object.keys(CAPTURE_SOURCES) as CaptureSize[];

/** A capture's copy, relative to `<MEDIA_DIR>/<lang>/`. */
export const captureCopy = (size: CaptureSize, file: string) => `${size}/${file}`;

/** Where the showcase video and its poster come from: `apps/music/store/video/<lang>/`. */
export const VIDEO_SOURCE = "video";
export const VIDEO_FILE = "showcase.mp4";
export const POSTER_FILE = "poster.jpg";

/** The site's budget for one video file (spec: site-music-page). */
export const VIDEO_MAX_BYTES = 4 * 1024 * 1024;
export const VIDEO_MAX_SECONDS = 30;

interface Shot {
  /** The capture's file name in `apps/music/store/<CAPTURE_SOURCES[size]>/<lang>/`. */
  file: string;
  /** What the image shows, for a reader who cannot see it. */
  alt: Record<Lang, string>;
}

/** The page's captures, by the block that shows them. */
export const SHOTS = {
  pieces: {
    file: "01_library.png",
    alt: {
      fr: "L’accueil : trois morceaux en cours, avec leurs premières mesures et leur progression.",
      en: "The home screen: three pieces in progress, with their first bars and how far along they are.",
      es: "La pantalla de inicio: tres piezas en curso, con sus primeros compases y su progreso.",
      it: "La schermata iniziale: tre brani in corso, con le prime battute e i progressi.",
    },
  },
  falling: {
    file: "02_synthesia.png",
    alt: {
      fr: "Les notes tombent vers un clavier de piano, bleu pour la main droite et brun pour la gauche.",
      en: "Notes falling towards a piano keyboard, blue for the right hand and brown for the left.",
      es: "Las notas caen hacia un teclado de piano, azul para la mano derecha y marrón para la izquierda.",
      it: "Le note cadono verso una tastiera di pianoforte, blu per la mano destra e marrone per la sinistra.",
    },
  },
  path: {
    file: "04_courses.png",
    alt: {
      fr: "Le parcours, dessiné comme une portée : chaque leçon est une note, verte quand elle est terminée.",
      en: "The learning path, drawn as a staff: each lesson is a note, green once finished.",
      es: "El recorrido, dibujado como un pentagrama: cada lección es una nota, verde cuando está terminada.",
      it: "Il percorso, disegnato come un pentagramma: ogni lezione è una nota, verde quando è completata.",
    },
  },
  passage: {
    file: "05_measures.png",
    alt: {
      fr: "Un passage choisi sur la partition, avec le bouton pour le travailler.",
      en: "A passage picked on the score, with the button to work on it.",
      es: "Un pasaje elegido en la partitura, con el botón para trabajarlo.",
      it: "Un passaggio scelto sulla partitura, con il pulsante per studiarlo.",
    },
  },
  catalogue: {
    file: "07_catalogue.png",
    alt: {
      fr: "Le catalogue : chaque morceau montre ses premières notes et son niveau.",
      en: "The catalogue: each piece shows its first notes and its level.",
      es: "El catálogo: cada pieza muestra sus primeras notas y su nivel.",
      it: "Il catalogo: ogni brano mostra le prime note e il livello.",
    },
  },
  drums: {
    file: "08_drums_stage.png",
    alt: {
      fr: "La batterie vue de derrière le kit : les coups avancent vers les fûts et les cymbales.",
      en: "Drums seen from behind the kit: the hits come towards the drums and cymbals.",
      es: "La batería vista desde detrás: los golpes avanzan hacia los tambores y los platos.",
      it: "La batteria vista da dietro: i colpi avanzano verso i tamburi e i piatti.",
    },
  },
} satisfies Record<string, Shot>;
export type ShotKey = keyof typeof SHOTS;

/** The video's buttons and its description; its heading is the page's (`music-text.ts`). */
export const VIDEO_COPY: Record<Lang, { listen: string; mute: string; label: string }> = {
  fr: {
    listen: "▶ Écouter depuis le début",
    mute: "Couper le son",
    label: "Vidéo : Cymbra Music suit un morceau joué au clavier",
  },
  en: {
    listen: "▶ Listen from the start",
    mute: "Mute",
    label: "Video: Cymbra Music following a piece played on a keyboard",
  },
  es: {
    listen: "▶ Escuchar desde el principio",
    mute: "Silenciar",
    label: "Vídeo: Cymbra Music sigue una pieza tocada con un teclado",
  },
  it: {
    listen: "▶ Ascolta dall’inizio",
    mute: "Disattiva l’audio",
    label: "Video: Cymbra Music segue un brano suonato su una tastiera",
  },
};

/** The share preview: its image file in `MEDIA_DIR/<lang>/` and what it says. */
export const SHARE_FILE = "share.png";
export const SHARE_WIDTH = 1200;
export const SHARE_HEIGHT = 630;
export const SHARE_COPY: Record<Lang, { headline: string; sub: string; alt: string }> = {
  fr: {
    headline: "Apprends le piano et la batterie en jouant de vrais morceaux",
    sub: "Gratuit sur iPhone, iPad, Mac, Android, Windows et Linux",
    alt: "Cymbra Music : une partition de piano sur iPad, qui suit le clavier MIDI.",
  },
  en: {
    headline: "Learn piano and drums by playing real pieces",
    sub: "Free on iPhone, iPad, Mac, Android, Windows and Linux",
    alt: "Cymbra Music: a piano score on iPad, following the MIDI keyboard.",
  },
  es: {
    headline: "Aprende piano y batería tocando piezas de verdad",
    sub: "Gratis en iPhone, iPad, Mac, Android, Windows y Linux",
    alt: "Cymbra Music: una partitura de piano en iPad, que sigue el teclado MIDI.",
  },
  it: {
    headline: "Impara piano e batteria suonando brani veri",
    sub: "Gratis su iPhone, iPad, Mac, Android, Windows e Linux",
    alt: "Cymbra Music: uno spartito per pianoforte su iPad, che segue la tastiera MIDI.",
  },
};
