# Scheda store — Italiano (it)

Limiti di caratteri indicati per campo. Verificare i conteggi prima di incollare nelle console.

## Nome dell'app / titolo  (App Store ≤30 · Play ≤30)

Cymbra Music

## Sottotitolo  (App Store ≤30)

Impara piano e batteria

## Descrizione breve  (Play ≤80)

Impara piano e batteria suonando brani veri, al tuo ritmo.

## Testo promozionale  (App Store ≤170)

Collega la tastiera o la batteria elettronica, scegli un brano e suona. Cymbra ti aspetta a ogni nota, ti dice cosa è giusto e ti aiuta a rivedere gli errori.

## Parole chiave  (App Store ≤100, separate da virgole, senza spazi)

spartito,solfeggio,tastiera,MIDI,lezioni,principianti,brani,ritmo,musica,note,percussioni

## Descrizione completa  (App Store ≤4000 · Play ≤4000)

Impara piano e batteria suonando brani veri. Collega il tuo strumento e scegli una partitura: Cymbra ti aspetta, ti ascolta e ti mostra i tuoi progressi.

SUONA AL TUO RITMO
• «Aspettami» ferma la musica finché non suoni la nota giusta
• Rallenta il brano, o studia una mano alla volta
• Scegli qualche battuta e ripetila
• Tre viste per il piano: le note che cadono, il pentagramma che scorre o la partitura intera

TRE BRANI ALLA VOLTA
• Tieni tre brani in corso, per finirli davvero
• Dal 60%, il posto si libera per un nuovo brano
• I brani che hai suonato restano lì, da risuonare quando vuoi

CAPISCI I TUOI ERRORI
• Un riepilogo chiaro alla fine di ogni brano
• Rivedi nota per nota come hai suonato, sulla partitura
• Studia subito le battute da migliorare

UN PERCORSO PER LEGGERE LA MUSICA
• Lezioni brevi, dalle prime note agli accordi
• Una sessione del giorno, con lezioni e un brano
• Un test di due minuti per iniziare dal punto giusto

ANCHE LA BATTERIA
• Una vista dal palco, come seduti dietro la batteria
• Ti manca un piatto o un tom? Non viene contato
• Suona la tua batteria elettronica, o sullo schermo

UN GRANDE CATALOGO
• Oltre 1500 partiture per piano e ritmi di batteria, con un account
• Filtri per livello, ritmo, tempo o compositore
• Aggiungi le tue partiture e ordinale in raccolte
• Brani inclusi nell'app, per suonare senza Internet

Cymbra funziona con una tastiera MIDI o una batteria elettronica via USB. Non hai uno strumento a portata di mano? Suona sullo schermo.

In italiano, inglese, francese e spagnolo. Tema chiaro o scuro.

Condizioni d'uso (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Informativa sulla privacy: https://cymbra.app/it/privacy/

## Listing URLs

Console-side values — editing one is a listing change, not a build. The paths are
pinned: see `apps/site/src/lib/pinned-routes.ts`.

| Field | Value |
|---|---|
| Marketing URL (ASC) / Website (Play) | `https://cymbra.app/it/music/` |
| Support URL | `https://cymbra.app/it/assistenza/` |
| Privacy policy URL | `https://cymbra.app/it/privacy/` |

The marketing URL points at the **product page**, not at `https://cymbra.app` — the
site root is a two-product hub since 2026-09-18, so the root would serve a chooser to
someone who already picked the app.

The support URL must stay a **support page**. macOS 1.32.0 was rejected under
guideline 1.5 for declaring the home page here; never point it at the hub or at the
marketing page, however convenient.

## Categorie

- App Store: principale **Istruzione**, secondaria **Musica**
- Google Play: **Istruzione**
