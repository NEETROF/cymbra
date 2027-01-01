# Fiche store — Français (fr)

Limites de caractères indiquées par champ. Vérifier les comptes avant de coller dans les consoles.

## Nom de l'app / titre  (App Store ≤30 · Play ≤30)

Cymbra Music

## Sous-titre  (App Store ≤30)

Apprends piano et batterie

## Description courte  (Play ≤80)

Apprends le piano et la batterie en jouant de vrais morceaux, à ton rythme.

## Texte promotionnel  (App Store ≤170)

Branche ton clavier ou ta batterie électronique, choisis un morceau et joue. Cymbra t'attend à chaque note, te dit ce qui est juste et t'aide à revoir tes erreurs.

## Mots-clés  (App Store ≤100, séparés par des virgules, sans espaces)

partition,solfège,clavier,MIDI,cours,leçon,débutant,morceau,rythme,musique,notes,portée,percussion

## Description complète  (App Store ≤4000 · Play ≤4000)

Apprends le piano et la batterie en jouant de vrais morceaux. Branche ton instrument, choisis une partition : Cymbra t'attend, t'écoute et te montre tes progrès.

JOUE À TON RYTHME
• « M'attendre » met la musique en pause jusqu'à la bonne note
• Ralentis le morceau, ou travaille une main à la fois
• Choisis quelques mesures et répète-les
• Trois vues pour le piano : les notes qui tombent, la portée qui défile ou la partition entière

TROIS MORCEAUX À LA FOIS
• Garde trois morceaux en cours, pour les finir vraiment
• Dès 60 %, la place se libère pour un nouveau morceau
• Tes morceaux joués restent là, à rejouer quand tu veux

COMPRENDS TES ERREURS
• Un bilan clair à la fin de chaque morceau
• Revois ton jeu note par note sur la partition
• Travaille tout de suite les mesures à reprendre

UN PARCOURS POUR LIRE LA MUSIQUE
• Des leçons courtes, des premières notes jusqu'aux accords
• Une séance du jour, avec des leçons et un morceau
• Un test de deux minutes pour commencer au bon endroit

LA BATTERIE AUSSI
• Une vue en scène, comme assis derrière le kit
• Il te manque une cymbale ou un tom ? Ce n'est pas compté
• Joue sur ta batterie électronique ou sur l'écran

UN GRAND CATALOGUE
• Plus de 1 500 partitions de piano et des rythmes de batterie, avec un compte
• Des filtres par niveau, rythme, tempo ou compositeur
• Ajoute tes propres partitions et range-les en collections
• Des morceaux inclus dans l'app, pour jouer sans Internet

Cymbra marche avec un clavier MIDI ou une batterie électronique en USB. Pas d'instrument sous la main ? Joue sur l'écran.

En français, anglais, espagnol et italien. Thème clair ou sombre.

Conditions d'utilisation (CLUF) : https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Politique de confidentialité : https://cymbra.app/confidentialite/

## Listing URLs

Console-side values — editing one is a listing change, not a build. The paths are
pinned: see `apps/site/src/lib/pinned-routes.ts`.

| Field | Value |
|---|---|
| Marketing URL (ASC) / Website (Play) | `https://cymbra.app/music/` |
| Support URL | `https://cymbra.app/support/` |
| Privacy policy URL | `https://cymbra.app/confidentialite/` |

The marketing URL points at the **product page**, not at `https://cymbra.app` — the
site root is a two-product hub since 2026-09-18, so the root would serve a chooser to
someone who already picked the app.

The support URL must stay a **support page**. macOS 1.32.0 was rejected under
guideline 1.5 for declaring the home page here; never point it at the hub or at the
marketing page, however convenient.

## Catégories

- App Store : principale **Éducation**, secondaire **Musique**
- Google Play : **Éducation**
