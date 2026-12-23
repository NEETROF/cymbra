---
title: "Native Shell (nsh) face à Flutter : le lecteur de mon app de piano réécrit en Rust et mesuré sur 5 appareils"
published: false
description: "Le lecteur d'une app de piano en Flutter et son prototype en Rust construit avec Native Shell (nsh), mesurés sur un Mac, un iPad, un iPhone et deux appareils Android : processeur, processeur graphique, images par seconde, mémoire."
tags: rust, flutter, performance, french
---

<!--
Version française de article-draft.md, phrase pour phrase : toute retouche de
l'une est à reporter dans l'autre. Chiffres et méthode : ../PERF.md (en
anglais).

Les images sont celles de la version anglaise (docs/article/), titres des
graphiques en anglais compris. Elles sont liées par leur adresse complète sur
cette branche du dépôt, pour que dev.to les affiche telles quelles. La branche
n'a pas vocation à être fusionnée : elle doit encore exister quand l'article
sera lu, ne pas la supprimer. (Téléverser chaque image dans l'éditeur de dev.to
et coller l'adresse qu'il donne libérerait l'article de la branche.)

Les deux liens vers le dépôt, à la fin, visent la même branche.

Mis à jour le 2026-12-23 pour nsh 0.10.1 : la note sous l'introduction, la
section « Moins de trois semaines plus tard », la conclusion et une phrase des
limites. Tout le reste est tel que publié d'abord, sur nsh 0.8.0, à dessein.
-->

Je développe une app d'apprentissage du piano en Flutter. Des notes tombent sur
un clavier, une portée défile sous un curseur, une page gravée suit la musique ;
un moteur en Rust lit les partitions et produit le son. Elle fonctionne, elle
est publiée sur téléphones, tablettes et ordinateurs, et je n'avais aucune
raison de quitter Flutter.

Puis j'ai essayé [Native Shell](https://nsh.dev) (nsh), un jeune framework d'interface en Rust
qui pilote les vues natives de chaque plateforme au lieu de tout peindre
lui-même. En deux jours j'avais un prototype des deux écrans principaux de
l'app — la bibliothèque et le lecteur — tournant depuis une seule base de code
Rust sur macOS, iOS et Android. La question suivante allait de soi, celle sur
laquelle finit toute conversation du genre « et si on le réécrivait dans un
autre langage » : **est-ce plus rapide ?**

Je l'ai mesuré. Deux fois. La première réponse était flatteuse et fausse. La
seconde est plus intéressante.

> **Mise à jour du 23 décembre 2026 — nsh 0.10.1.** Cet article a été écrit sur
> nsh 0.8.0. Les mainteneurs de nsh y ont répondu par des correctifs pour
> presque tout ce qu'il avait trouvé, et j'ai refait la mesure des cinq
> appareils sur nsh 0.10.1. Le récit ci-dessous est tel que publié d'abord ; ce
> qui a changé est dans « Moins de trois semaines plus tard », vers la fin, et
> la conclusion est réécrite.

## Ce qui est comparé

Un prototype face à un produit ne dirait rien : l'app embarque des comptes, des
achats, des drapeaux de fonctionnalités, des statistiques d'usage et quatre
langues ; le prototype est une bibliothèque et un lecteur. Le côté Flutter est
donc le lecteur de l'app, construit seul. Pas une réécriture — le même lecteur,
le même état et les mêmes peintres, tout le reste étant remplacé par des
doublures qui ne font rien. Le même code à chaque image, un dixième du produit.
**Chaque chiffre « Flutter » ci-dessous est celui de ce programme.**

## La première réponse : « la moitié du processeur »

Même Mac, même taille de fenêtre, même morceau, les deux compilés en mode
optimisé, pilotés par un script pour que personne ne clique. Le prototype
utilisait **23 % d'un cœur là où Flutter en utilisait environ 60 %**, avec un
tiers de la mémoire. Les deux dessinaient chaque image, à 120 par seconde.

La moitié du processeur, c'est le genre de chiffre qui finit dans une
diapositive. Il avait un trou, et je le savais : **le prototype dessinait
moins.** L'app entoure d'un halo doux chaque note qui tombe et chaque touche
allumée. Le mien avait des rectangles plats.

## Refermer le trou

J'ai porté dans le prototype le dessin qui manquait : les halos, les dégradés,
l'anneau que laisse une touche jugée, la pastille du score. Capture contre
capture, les deux montrent maintenant la même chose.

![Les notes qui tombent : Flutter à gauche, le prototype nsh à droite](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/screens-cascade.png)
*Les notes qui tombent (Cascade). Flutter à gauche, le prototype Rust à droite,
sur le même simulateur d'iPad.*

![La portée défilante : Flutter à gauche, le prototype nsh à droite](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/screens-staff.png)
*La portée défilante.*

![La page gravée : Flutter à gauche, le prototype nsh à droite](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/screens-partition.png)
*La page gravée (Partition).*

Puis trois appareils au lieu d'un — un MacBook Pro (M2 Max, 120 Hz), un iPad
Air 13 pouces (M2, 60 Hz) et une tablette Android de milieu de gamme vieille de
cinq ans (Galaxy Tab S6 Lite) — et deux morceaux : un simple (l'*Ode à la
joie*) et un dense (la première *Arabesque* de Debussy).

## Constat 1 : sur le Mac, Rust gagne encore — de moins loin

![Temps processeur pendant la lecture, sur le Mac](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-cpu-mac.png)

En dessinant la même scène, la « moitié » du prototype est devenue **environ
70 %** du temps processeur de Flutter dans les vues qui bougent sans arrêt
(44 % d'un cœur contre 62 %), et un cinquième sur la page gravée. Un tiers de
la mémoire, 60 ms plus tôt à l'écran. Personne ne distinguait les deux fenêtres
à l'œil.

Si je m'étais arrêté au portable, ceci serait un article sur Rust qui va plus
vite.

## Constat 2 : sur l'iPad, c'est l'inverse — et de loin

![Temps processeur pendant la lecture, sur l'iPad](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-cpu-ipad.png)

Quatre fois plus de pixels, et la vue des notes qui tombent passe à **162 %
d'un cœur pour le prototype contre 34 % pour Flutter**. Les deux livrent
toujours 60 images par seconde, donc l'œil ne voit rien. La batterie, si.

Le morceau simple coûte *plus* que le dense. C'était l'indice : le coût suit la
surface des halos, pas le nombre de notes.

## Constat 3 : sur une tablette Android de milieu de gamme, chacun perd des images quelque part

![Temps processeur pendant la lecture, sur la tablette Android](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-cpu-android.png)

![Images par seconde sur la tablette Android](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-fps-android.png)

C'est l'appareil qui compte, et celui que les portables et les iPad à puce M
cachent. Les deux programmes occupent plus d'un cœur dans toutes les vues. Le
prototype ne tient pas ses notes qui tombent (**46 images par seconde**, dont
un quart en retard). Flutter ne tient pas sa page gravée (**43 à 51**) : il
reconstruit cette page à chaque image, et sur un cœur lent la reconstruction
dépasse à elle seule les 16,7 ms dont il dispose.

Le morceau dense aggrave les deux. Les notes du prototype descendent à **39**.
La page de Flutter descend à **23**, parce qu'une reconstruction prend alors
31 ms. La page du prototype, dessinée une fois puis défilée, reste à 59.

Puis un téléphone plus récent, un Galaxy A53 de 2022 avec un écran à 120 Hz,
qui demande deux fois plus d'images.

![Images par seconde sur le téléphone Android](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-fps-phone.png)

La même histoire, une octave plus haut : les notes de Flutter tiennent 107 à
118 images par seconde sur 120, celles du prototype **une sur deux** (56), et
avec les halos dessinés en contours il remonte à 106. Sur la portée, les deux
sont à égalité sur le morceau simple et le prototype devant sur le dense (79
contre 58). Et le téléphone chauffe : au bout de dix minutes le système le
bride et tous les chiffres baissent d'un dixième à un tiers, raison pour
laquelle les deux ont été lancés tour à tour.

Aucun des deux frameworks « n'est lent sur Android ». Chaque programme a une
vue écrite d'une façon que l'appareil ne pardonne pas.

## Le halo

![Ce que le halo coûte au prototype](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-halo.png)

J'ai ajouté un interrupteur pour ne dessiner aucun halo. Sur l'iPad le
prototype tombe de 162 % à 45 %. Les trois quarts de son coût, c'était un seul
effet visuel.

La raison tient à la façon dont chaque côté dessine. Flutter confie toute
l'image, flou compris, au GPU. Le canevas de nsh — d'après ses sources ; je ne
l'ai pas profilé — rejoue le dessin avec Core Graphics sur les systèmes
d'Apple, sur le processeur. Un flou y est un calcul sur chaque pixel qu'il
couvre, soixante fois par seconde, et un iPad a beaucoup de pixels.

Cela se corrige côté app. Dessiner chaque halo comme six contours empilés, de
plus en plus larges et pâles, au lieu d'un flou, **divise le coût par deux**
(86 %) et se distingue mal du vrai autour d'une note. Sur l'iPad cela ne comble
pas l'écart : même sans aucun halo, le prototype coûte plus que Flutter avec
les siens (45 % contre 34 %).

Sur la tablette Android la même astuce fait autre chose : le temps processeur
ne bouge pas, et les notes qui tombent reviennent à **60 images par seconde**
(58 sur le morceau dense), avec un tiers de la mémoire. Là, le flou n'était pas
un calcul lent, c'était la seule chose que l'appareil n'arrivait pas à finir à
temps. Sans aucun halo la tablette tient aussi ses 60 — une image en retard sur
une série — pour environ 115 % d'un cœur au lieu de 175 %, et 105 Mo au lieu
de 500.

## Sans le halo, des deux côtés

![Notes qui tombent sans halo : temps processeur](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-nohalo-cascade-cpu.png)

![Notes qui tombent sans halo : images par seconde](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-nohalo-cascade-fps.png)

Le halo est une décoration. L'app peut vivre sans, donc l'étape honnête
suivante était de l'enlever des *deux* programmes — un interrupteur dans les
trois peintres Flutter qui floutent quelque chose, le même dans le prototype —
et de tout relancer. La même image des deux côtés, plus dépouillée. Un iPhone
15 Pro Max a rejoint cette passe.

Pendant que les notes tombent, sur le morceau simple :

| | Flutter | Prototype nsh |
|---|---|---|
| Mac, 120 Hz | 57 % d'un cœur, 120 images/s | **30 %**, 120 images/s |
| iPad, 60 Hz | **33 %**, 60 images/s | 45 %, 60 images/s |
| iPhone, 120 Hz | 49 %, 120 images/s | 46 %, 120 images/s |
| Tablette Android, 60 Hz | 60 images/s | 59–60 images/s |
| Téléphone Android, 120 Hz | **116–119 images/s** | 97–99 images/s (119–120 avec une ligne de nsh changée, plus bas) |

Sur les trois appareils d'Apple plus personne ne perd d'image, dans aucune vue.
Le prototype est devant partout sur le Mac, à égalité sur l'iPhone, et derrière
dans une seule vue sur l'iPad. Sur la tablette Android les notes qui tombent
sont à égalité, à la cadence de l'écran, et ce qui y perd encore des images est
à Flutter : sa portée sur le morceau dense (48 images par seconde contre 58) et
sa page gravée (23 contre 58). Seul le téléphone Android à 120 Hz dit encore
non au prototype : une image sur cinq est en retard là où les notes tombent,
flou ou pas. J'en ai accusé le canevas. J'avais tort, et je ne l'ai vu que plus
tard (l'image manquante, plus bas).

Deux choses auxquelles je ne m'attendais pas. Enlever le halo déplace à peine
Flutter sur les systèmes d'Apple (62 % à 57 % sur le Mac, 34 % à 33 % sur
l'iPad) — c'était depuis le début le travail du GPU — mais le déplace sur
Android, où les notes de Flutter passent de 150 % d'un cœur à environ 100 %. Et
sur l'iPhone tous les programmes, dans toutes les vues, atterrissent entre 46
et 51 % d'un cœur, ce qui ressemble à un système qui ajuste l'horloge du cœur à
la charge : un chiffre qui ne peut pas départager grand-chose.

Le canevas n'est donc pas lent, et le Rust derrière non plus. Un effet l'était,
sur le chemin que prend nsh pour le dessiner — et il se trouve que c'était
l'effet dont cette app est faite.

## Puis j'ai donné le GPU à nsh aussi

![Les notes qui tombent dessinées par le GPU](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-gpu.png)

nsh a un second type de vue : une vue que l'app dessine elle-même avec wgpu,
sur un fil de rendu que le framework fait tourner. J'ai réécrit les notes qui
tombent ainsi — chaque note, halo et anneau est un rectangle confié au GPU, un
petit shader calculant pour chaque pixel sa distance au bord de la forme. La
même image, deux cents lignes environ.

Le coût processeur est tombé à **16 % d'un cœur sur l'iPad**. Contre 162 %. La
moitié de celui de Flutter.

Et la vue montrait **40 images par seconde sur un écran à 60 Hz**. Exactement
deux sur trois ; 80 sur le Mac à 120 Hz. Le fil principal demandait chaque
image ; un tiers n'arrivait jamais. La raison est dans le code de nsh : une vue
GPU tourne sur trois surfaces et saute une image quand le serveur de fenêtres
n'en a pas rendu une, ce qui, à une image par rafraîchissement, arrive une fois
sur trois. J'ai mis cette constante à quatre dans une copie locale : toutes les
images arrivent, pour 19 %. C'est une correction que nsh doit faire, pas une
chose qu'une app peut livrer — et sur Android, l'appareil qui en avait le plus
besoin, nsh ne dessine encore rien pour ce type de vue.

Le côté Rust *peut* donc être le moins cher des deux, et de loin, dès qu'il
dessine comme Flutter. Il ne peut simplement pas le faire de façon fluide
aujourd'hui.

Sur Android j'ai essayé l'autre porte de nsh vers le GPU, une *vue shader* :
une fonction WGSL exécutée pour chaque pixel, les notes lui étant passées comme
une liste de nombres. La même image — à **20 images par seconde là où le simple
canevas en donnait 50**.

![Les notes qui tombent en vue shader, sur la tablette Android](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-shader-android.png)

La raison est encore dans le code : sur Android l'image est rendue hors écran,
relue en mémoire, copiée dans un bitmap et dessinée comme n'importe quelle
image. Réduite au quart de ses pixels, la vue donne 36 ; au seizième, 48. Le
GPU était inoccupé les deux tiers du temps. Le travail, c'était le trajet de
retour.

En Flutter, le code naïf était rapide. En nsh, le portage naïf du même code ne
l'était pas, et le rapide demandait d'écrire un shader et de lire les sources
du framework. Cela dit où chaque framework place le travail, et quel âge a
chacun — rien sur Rust et Dart.

## Sur Android, j'ai dessiné sur ma propre surface — et trouvé une image manquante

![Les notes qui tombent sur une surface propre à l'app, tablette Android](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-surface-android.png)

![Les notes qui tombent sur une surface propre à l'app, téléphone Android](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-surface-phone.png)

La question que j'aurais dû poser le premier jour : ne puis-je pas simplement
obtenir une surface et y dessiner depuis Rust, comme une texture en Flutter ?
Sur Android nsh n'en propose pas. Mais il laisse une app enregistrer une vue
native à elle, et Android a exactement cette vue : une `SurfaceView`. Trois
cents lignes plus tard, le prototype confie cette surface à wgpu et dessine les
notes qui tombent avec le shader que j'avais déjà écrit pour l'iPad.

La bonne image, halos compris, 80 % d'un cœur là où le canevas en prenait
168 % — et **48,5 images par seconde**. Pas 60. Avec halos, sans halos, en ne
dessinant rien du tout : 48,5. Mon fil de rendu mettait 3 ms par image et
n'attendait rien.

C'est la trace d'Android qui l'a montré. nsh réveille l'app à chaque image de
l'écran et l'app demande la suivante — par un message ordinaire au fil
principal. Quand une vue vient de demander à être redessinée, Android retient
les messages ordinaires jusqu'à ce que ce redessin ait eu lieu. La demande
attend un rafraîchissement ; l'image arrive un rafraîchissement trop tard. Une
fois sur cinq, sur cette scène.

Ce sont les images bon marché qui perdent. Un canevas qui met quatre
millisecondes à être rejoué demande son redessin *après* que l'app a posté sa
demande, et ne s'aperçoit de rien. C'était la réponse à un chiffre que j'avais
rangé sous « inexpliqué » : la page gravée, la vue la plus légère de toutes,
qui donnait 52 images par seconde sur cette tablette — et 59 dans un paquet
marqué débogable, où Java tourne plus lentement.

Le changement tient en une méthode, dans la moitié Java du backend Android de
nsh :

```java
// nsh 0.8.0, NshView.java — tel que publié
void requestJsFrame() {
    main.post(() -> Choreographer.getInstance().postFrameCallback(jsFrame));
}

// la copie locale
void requestJsFrame() {
    Message request = Message.obtain(main, () -> Choreographer.getInstance().postFrameCallback(jsFrame));
    request.setAsynchronous(true);   // n'est plus retenu derrière un redessin en attente
    main.sendMessage(request);
}
```

Rien d'autre de touché, dans une copie locale de nsh, mêmes appareils, même
après-midi :

| Images par seconde | nsh tel que publié | avec le changement |
|---|---|---|
| Tablette, 60 Hz — page gravée | 49–53 | 60 |
| … ma surface, suivant les images de nsh | 48,5–48,9 | 60 |
| … notes qui tombent sur le canevas, avec leur halo | 50 | 51 |
| Téléphone, 120 Hz — notes qui tombent sur le canevas, sans halo | 97–104 | 119–120 |
| … portée défilante | 87–97 | 118–119 |
| … page gravée | 62–85 | 108–117 |

60 partout où il manquait ; la seule ligne qui ne bouge pas est le flou, qui
n'a jamais été une affaire de message. Et le simple canevas du téléphone, que
j'avais classé à « une image sur cinq en retard », en montre 119 à 120. Il n'a
jamais été trop lent pour 8,3 ms. Il attendait un message.

Cette méthode, c'est à nsh de la livrer. Ce qu'une app peut livrer, c'est de ne
pas en dépendre. Mon fil de rendu recevait une liste de rectangles à chaque
image de nsh ; il reçoit maintenant le jeu lui-même, et calcule où sont les
notes à l'instant où il dessine (simplifié) :

```rust
// avant : à chaque image de nsh, l'app liste ce qu'il faut dessiner
board.show(&cascade_marks(&piano, size, &session));

// maintenant : elle laisse le jeu, et le fil de rendu l'avance du temps écoulé
let left = session.clone();
board.play(move |since| {
    let mut session = left.clone();
    ahead(&mut session, since);
    cascade_marks(&piano, size, &session)
});
```

Avec cela, sur **nsh tel que publié**, les notes qui tombent avec leur halo sur
le morceau simple :

| | Flutter | nsh, canevas | nsh, ma propre surface |
|---|---|---|---|
| Tablette, 60 Hz — images par seconde | 60 | 50 | **60** |
| … processeur, pour cent d'un cœur | 147 | 168 | **85** |
| … mémoire | 150–170 Mo | 550 Mo | **130 Mo** |
| Téléphone, 120 Hz — images par seconde | 115–118 | 40–54 | **118–119** |
| … processeur, pour cent d'un cœur | 107–124 | 140 | **63–69** |
| … mémoire | 155–160 Mo | 480–530 Mo | **135 Mo** |

(Mémoire avec le son coupé des deux côtés ; avec le son, Flutter tient 220 Mo
sur la tablette.) Sur le morceau dense Flutter tombe à 89–99 images par seconde
sur le téléphone pour 135 % d'un cœur ; la surface reste à 118–119 pour
65–74 %. Une réserve : sur le téléphone 1 à 4 % de ses images arrivent en
retard, aucune sur la tablette. Et la logique du jeu bat toujours 49 fois par
seconde en dessous sur la tablette ; je n'ai pas réussi à le voir.

Ce chiffre de mémoire sur le téléphone était d'abord de 200 Mo — plus que
Flutter. wgpu, laissé à lui-même, réserve la mémoire du GPU par blocs de
64 Mo : une habitude d'ordinateur de bureau, pour le demi-mégaoctet dont mes
rectangles ont besoin. Le pilote de la tablette ne facture un bloc que
lorsqu'il sert ; celui du téléphone le facture en entier tout de suite. Une
ligne — `memory_hints: wgpu::MemoryHints::MemoryUsage` — et 65 Mo avaient
disparu, pour les mêmes images. Les réglages par défaut sont faits pour la
machine de quelqu'un ; il vaut la peine de se demander laquelle.

Posséder la surface, c'est aussi posséder sa vie. La première fois que j'ai
quitté l'app et que j'y suis revenu, la moitié de l'écran où tombent les notes
était noire pour de bon : Android avait repris la surface et en avait créé une
autre, et mon fil était mort en préparant l'ancienne. Et sur l'écran d'accueil
le prototype continuait de jouer, pour un demi-cœur : les images de nsh
continuent d'arriver en arrière-plan, là où l'horloge de Flutter s'arrête.
Quelques lignes chacun à corriger. Flutter règle les deux depuis des années
pour que je n'aie jamais eu à le savoir.

La phrase de tout à l'heure est donc à corriger. Sur Android le côté Rust peut
être le moins cher des deux *et* fluide aujourd'hui — si l'app apporte sa
propre surface, son propre shader et sa propre horloge. C'est la façon de
travailler d'un moteur de jeu, plus que celle d'un framework d'interface.

## Et que faisait le GPU pendant tout ce temps ?

![La charge du GPU sur l'iPad](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-gpu-load.png)

Un petit chiffre de processeur ne veut pas dire grand-chose si le travail est
parti à côté, alors je suis revenu lire aussi la charge du GPU — avec ce que
chaque système voulait bien me dire : le compteur par processus du pilote sur
le Mac, une trace Metal System Trace sur l'iPad, deux chiffres du noyau sur la
tablette Samsung. Trois instruments, donc les nombres comparent des programmes
sur un appareil, jamais des appareils entre eux.

Sur l'iPad la réponse est nette. Pendant que les notes tombent :

- Flutter occupe le GPU **18 % du temps**, pour un tiers de cœur.
- Le canevas du prototype l'occupe **4 %** — seulement le système qui met
  l'image finie à l'écran — pour 1,6 cœur.
- La vue GPU du prototype l'occupe **18 %**, pour un sixième de cœur, en
  montrant deux images sur trois.

Les 34 % de Flutter n'ont donc jamais été toute la facture, et les 162 % de nsh
n'ont jamais été non plus un portrait fidèle du travail : chacun avait payé sur
un processeur différent. Et la charge GPU de Flutter est la même, 17 à 18 %,
dans les trois vues, même sur une page qui change à peine : c'est ce que coûte
de redessiner une surface plein écran soixante fois par seconde, quoi qu'il y
ait dessus. La page du prototype coûte 6 %.

Sur le Mac le prototype est plus léger sur les deux processeurs (un tiers du
temps GPU de Flutter). Sur la tablette Android, où le canevas du système
dessine déjà avec le GPU, il est plus lourd sur les deux : occupé aussi souvent
que Flutter ou davantage, à une fréquence d'horloge double.

Une précaution que j'ai dû apprendre : « occupé 18 % du temps » ne veut pas
dire « chargé à 18 % ». Un GPU ralentit son horloge quand on lui demande peu,
et seule la tablette m'a dit la sienne.

## Ce qui reste vrai pour le côté Rust

- **Le démarrage** : 140 ms jusqu'au premier écran sur l'iPad contre 300. Le
  plancher de Flutter, c'est son moteur : il s'agit ici de son lecteur seul, le
  produit déjà retiré.
- **La mémoire** sur les systèmes d'Apple : d'un tiers à la moitié. (Sur
  Android cela dépend de la façon dont les notes sont dessinées. Avec leur halo
  sur le canevas de nsh : 550 Mo contre 160 pour Flutter sur la tablette. Sur
  une surface propre à l'app : 130 Mo là, et 135 contre 155–160 sur le
  téléphone.)
- **Tout ce qui reste le plus souvent immobile** : la vue de la page coûte 10 %
  d'un cœur là où celle de Flutter en coûte 34 %.

## Quatre façons dont j'ai d'abord mesuré la mauvaise chose

Chacune a produit des chiffres propres et plausibles.

1. **Une fenêtre derrière une autre coûte moins.** Lancée depuis un terminal,
   la fenêtre d'une des apps restait à l'arrière-plan. Ma première comparaison
   opposait une fenêtre cachée à une fenêtre visible.
2. **Une app laissée ouverte coûte à la suivante.** Une série ne fermait jamais
   les fenêtres du programme Flutter. À la fin, vingt d'entre elles jouaient
   derrière les autres.
3. **Une tablette verrouillée continue de répondre.** Derrière son écran de
   verrouillage une app se lance, « joue » et déclare chaque image à l'heure,
   pour un tiers du processeur. Des chiffres merveilleux.
4. **Un iPhone à 120 Hz montre 60 images par seconde si l'app ne demande
   rien.** Une clé dans `Info.plist`, que le modèle de Flutter contient et que
   le mien, écrit à la main, n'avait pas. La première série du prototype sur
   iPhone dessinait la moitié des images de Flutter, pour moins de processeur.
   Flatteur, encore.

Une que je craignais et qui n'a presque pas compté : le paquet Android du
prototype était encore marqué débogable. Série pour série contre un paquet qui
ne l'était pas, sur le téléphone, les images étaient les mêmes et le processeur
5 % plus bas. Sur la tablette une vue allait dans l'autre sens — la page gravée
donne 59 images par seconde avec la marque et 52 sans. Il a fallu une trace
système, bien plus tard, pour voir pourquoi (l'image manquante, plus haut).

Et la grande, qui n'est pas un bogue : **le prototype qui dessine moins paraît
plus rapide.** Les 23 % étaient réels. Ce n'était simplement pas une mesure de
la même chose.

## Moins de trois semaines plus tard : nsh 0.10.1

J'ai transmis ces constats aux mainteneurs de nsh. Les versions 0.9.0, 0.10.0
et 0.10.1 ont suivi, et plusieurs de leurs changements citent les chiffres
ci-dessus :

| Ce que j'avais trouvé sur nsh 0.8.0 | Ce que nsh a changé |
|---|---|
| Le halo d'un canevas est flouté par le processeur à chaque image | L'ombre floue d'une forme est floutée une fois, gardée, et redessinée — sur les systèmes d'Apple et sur Android |
| Une vue GPU montre deux images sur trois | Quatre surfaces au lieu de trois |
| Sur Android, la demande de l'image suivante attend derrière un redessin | Elle passe cette barrière |
| Sur Android, une vue GPU ne montre rien | Elle s'affiche |
| Sur Android, l'image d'une vue shader est relue et copiée | Un shader qui remplit sa vue dessine sur une surface à lui |
| Sur Android, l'app continue de jouer en arrière-plan | Les images sont mises en attente tant que la fenêtre est cachée |

J'ai donc tout refait. Le prototype est passé de nsh 0.8.0 à nsh 0.10.1 avec
deux lignes changées, aucune dans son dessin. Sur chacun des cinq appareils
trois programmes se sont relayés dans une même séance : le lecteur de Flutter,
le prototype sur nsh 0.8.0 tel que je l'avais laissé, et le même prototype sur
nsh 0.10.1.

![Les notes qui tombent avec leur halo, sur nsh 0.8.0 et sur nsh 0.10.1](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-0101-cascade.png)

Les notes qui tombent avec leur halo, sur le morceau simple :

| | Flutter | nsh 0.8.0 | nsh 0.10.1 |
|---|---|---|---|
| Mac, 120 Hz | 60 % d'un cœur | 47 % | **31 %** |
| iPad, 60 Hz | **35 %** | 158 % | 59 % |
| iPhone, 120 Hz | 55 %, 120 images/s | 159 %, 102–108 images/s | **47 %**, 120 images/s |
| Téléphone Android, 120 Hz | 107–120 images/s | 39–52 images/s | **118–120 images/s** |
| Tablette Android, 60 Hz | 60 images/s | 20–47 images/s | 58–59,5 images/s |

**Le flou n'est plus la facture.** Sur l'iPad le halo ajoutait 113 points d'un
cœur aux notes qui tombent ; il en ajoute 14. Sur l'iPhone la vue coûte autant
avec son halo que sans. Sur les deux appareils Android le canevas tient le
rythme de l'écran avec son halo, dans un quart de la mémoire ou moins : environ
100 Mo là où il en prenait environ 500, et moins que Flutter.

**La vue GPU montre chaque image**, avec nsh tel que publié : 120 sur 120 sur
le Mac et 60 sur 60 sur l'iPad, pour un quart et un cinquième d'un cœur — moins
de la moitié de Flutter sur le Mac, un peu plus de la moitié sur l'iPad. Sur
l'iPhone elle en montre 112 à 119 sur 120. Elle s'affiche maintenant sur
Android aussi, où elle se révèle la façon la plus chère de dessiner cette
scène : un cœur entier.

**L'image manquante est revenue.** Le canevas du téléphone sans aucun halo
passe de 88 images par seconde à 119–120, et la page gravée de la tablette de
49 à 60 — ce que mon changement d'une méthode avait donné dans une copie
locale.

![Images par seconde sur le téléphone Android, sur nsh 0.8.0 et sur nsh 0.10.1](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-0101-phone.png)

![Images par seconde sur la tablette Android, sur nsh 0.8.0 et sur nsh 0.10.1](https://raw.githubusercontent.com/NEETROF/cymbra/philip/hopeful-fermat-a09528/apps/music-rust-ui/docs/article/perf-0101-tablet.png)

**Sur Android, c'est maintenant Flutter qui perd des images.** Sur le
téléphone, sur le morceau dense, les notes qui tombent de Flutter montrent 61 à
81 images par seconde et sa portée 57 ; celles du prototype en montrent 112 et
110. Sur la tablette la page gravée de Flutter donne toujours 49, et 22 sur le
morceau dense ; le prototype tient 58 à 60 dans les trois vues, sur les deux
morceaux.

**Ma propre surface n'est plus nécessaire.** Elle était le seul chemin vers
120 images par seconde sur le téléphone. Le canevas simple y arrive maintenant,
pour à peu près le même temps de processeur, et occupe le GPU 22 % du temps là
où Flutter l'occupe 52 %. La surface, le shader et l'horloge de la section
précédente sont du code que je pourrais supprimer.

**Ce qui n'a pas bougé.** Les notes qui tombent de l'iPad, sur le canevas,
coûtent toujours plus cher que celles de Flutter : 59 % d'un cœur contre 35 %,
et 45 % contre 34 % sans aucun halo. Un canevas rejoué par le processeur reste
cela ; le GPU est occupé 4 % du temps sous lui. La vue GPU est la réponse
là-bas, à 20 %. Le démarrage et la mémoire sont où ils étaient, à l'avantage du
prototype. Je n'ai pas réessayé de quitter l'app et d'y revenir.

**Et une cinquième façon de mesurer la mauvaise chose.** Le lecteur de Flutter
tient l'écran en paysage. Le prototype suivait la façon dont l'appareil était
posé, et ce jour-là l'iPad et l'iPhone étaient posés en portrait : ma première
série comparait une fenêtre haute à une fenêtre large. Des chiffres propres et
plausibles, une fois de plus. Je les ai jetés, j'ai tenu les deux en paysage et
j'ai refait les deux appareils.

## Alors, est-ce plus rapide ?

Sur nsh 0.8.0 cela dépendait de l'appareil, de la vue, et d'un flou. Sans le
flou le prototype était à égalité ou devant sur quatre appareils sur cinq ; le
cinquième, le téléphone Android à 120 Hz, perdait ses images à cause d'un
message arrivé en retard à l'intérieur du framework, pas à cause du dessin. Et
seule une surface à lui faisait du prototype le moins cher des deux sur
Android, halo compris — au prix d'un code qu'un framework d'interface est censé
m'épargner.

Sur nsh 0.10.1 le flou et le message sont sortis de la réponse. Avec le halo,
sur le canevas, le prototype est à égalité ou devant dans toutes les vues sur
quatre appareils sur cinq, et sur les deux appareils Android il tient des
images que Flutter perd. Le cinquième est l'iPad, où ses notes qui tombent
coûtent toujours plus cher que celles de Flutter — et un peu plus de la moitié
de celles de Flutter en vue GPU. Il démarre plus tôt et pèse moins sur les
cinq.

S'il fallait le résumer : un framework qui pilote des vues natives et calcule
son canevas sur le processeur démarre plus vite, pèse moins, et excelle dans
les interfaces qui restent le plus souvent immobiles ; un framework qui possède
un moteur de rendu sur GPU coûte plus cher à charger, puis se moque du nombre
de pixels qu'on anime. Un lecteur dont les notes tombent à 60 images par
seconde sur une tablette est un problème de la seconde espèce. L'iPad le dit
encore. Les quatre autres disent quelle part de cet écart un framework peut
refermer en trois semaines.

Une chose qu'aucun graphique ne montre : j'ai été très surpris par la facilité
avec laquelle ces deux écrans ont migré vers nsh, et par la maturité de ce très
jeune framework — il en est à la version 0.8.0. Les deux défauts que j'y ai
rencontrés tiennent en une constante et une méthode. Les deux ont été corrigés,
et le flou avec eux, moins de trois semaines après que j'ai écrit cette phrase.

Pour autant, je ne réécris pas l'app. J'ai en revanche appris où se trouve son
propre point faible — cette vue de la page sur Android — ce qu'aucun temps passé à regarder
un MacBook ne m'aurait montré.

## Les limites, dites une fois

Deux jours, quelques séries de 15 secondes chacune, cinq appareils — aucun
téléphone Android haut de gamme — et seulement deux séries sur le morceau
dense. Les images sont comptées là où chaque framework dit qu'elles ont
commencé, pas là où elles ont atteint la vitre. La charge du GPU a été lue de
trois façons différentes sur trois systèmes, et comme un temps d'occupation,
pas comme un travail accompli. Personne n'a mesuré l'énergie. Le délai entre
une touche et son son n'a pas été mesuré. nsh en est à la version 0.8 ; ce que
je dis de son fonctionnement interne vient de la lecture de ses sources, pas
d'un profileur. La vue GPU n'a été essayée que sur le Mac et l'iPad, et ses
images sont comptées là où le fil de rendu les encode ; la vue shader sur la
tablette seulement. La surface propre à l'app n'a jamais été essayée écran
éteint, en écran partagé ou sur un second écran. La mesure sur nsh 0.10.1 tient
en une journée et deux passages par appareil, avec un téléphone chaud ; la
connexion et le passage en arrière-plan n'y ont pas été réessayés.

Les scripts, les deux programmes, les chiffres et les graphiques sont dans
[le dépôt](https://github.com/NEETROF/cymbra/tree/philip/hopeful-fermat-a09528/apps/music-rust-ui) ; le compte rendu complet, avec tous les tableaux et la
méthode, est dans [PERF.md](https://github.com/NEETROF/cymbra/blob/philip/hopeful-fermat-a09528/apps/music-rust-ui/PERF.md) (en anglais).
