# Suivi du développement

Où on en est, ce que le joueur a dit après ses tests sur le Poco F5, et par quoi reprendre.
À mettre à jour à chaque fin de jalon ou de session.

## État au 7 décembre 2026

| Jalon | État |
|---|---|
| J0 Fondations | ✅ validé sur le téléphone |
| J1 Conduite | ✅ validé |
| J2 L'île | ✅ validé |
| J3 Ghetto + Centre-ville vivants | ✅ validé sur le téléphone (voir retours ci-dessous) |
| **J4 Crime et police** | ✅ les 4 étapes sont poussées, **à valider sur le téléphone** |
| J5 Missions et économie | à venir, après les retours sur le J4 |

Dernier commit du J4 : « J4 (4/4) : braquage express », puis la doc. 151 tests, 0 échec.

**Par quoi reprendre** : les retours du joueur sur la liste de tests du J4 (section
« À tester sur le téléphone » plus bas). Critère du jalon : *une poursuite de 5 min est fun et
lisible*. Corriger ce qui gêne, puis démarrer le J5 (section 10 du [`PLAN.md`](PLAN.md)).

## Retours du joueur sur le J3 (Poco F5)

- Soleil noir : corrigé. Performances : « ça tourne bien », chargement correct.
- Passants : « pas mal pour l'instant ». Circulation : OK. Boutiques et menu : « nickel ».
  Blessures et mort : OK. Billets : OK.
- **Priorité donnée par le joueur : le gameplay d'abord.** L'habillage et les graphismes
  seront retravaillés à la fin, une fois le gameplay bon. Ne pas passer de temps sur le visuel
  pendant le J4, sauf pour la lisibilité (étoiles, cibles, sang).

## Bugs connus

Aucun bug connu. Les deux bugs remontés après le J3 (braquer une voiture de la circulation,
roues cachées par la carrosserie) sont corrigés et validés par le joueur.

À surveiller pendant les tests du J4 : l'équilibrage (durée d'un braquage, nombre de policiers,
précision de leurs tirs, montant des amendes) et le comportement des voitures de police dans
les rues étroites du ghetto.

## J4 : avancement

Choix du joueur : une **batte gratuite** posée devant la planque, les armes à feu chez un
vendeur du ghetto (**Ferretería Paco**, à 90 m de la planque, ouvert jour et nuit), toutes
les armes dans le menu Debug. Assets procéduraux pour le J4 (les bibliothèques du MCP Blender
servent pour la passe visuelle finale). Les étapes s'enchaînent, avec un push et un APK à
chacune.

1. ✅ **Armes et combat** (`scripts/combat/`, 115 tests)
   - `Arsenal` (dans `GameState`), `WeaponData` en `.tres` (`data/weapons/`), `Combat` (enfant
     du joueur) : cible auto (cône + ligne de vue), verrouillage au toucher ou Tab, tir par
     rayon + capsules analytiques des cibles, mêlée, munitions et rechargement.
   - Interface commune des cibles (groupe `Combat.TARGET_GROUP`) : `is_target_valid()`,
     `can_take_hit()`, `aim_point()`, `hit_capsule()`, `take_hit()`, `is_threat()`,
     `aimed_at()` facultatif. Les policiers du J4 (3/4) devront la suivre (`is_threat()` vrai).
   - Arme en main : `CharacterPoses` recopie les calculs du shader pour placer la main droite
     (un test compare les constantes au texte du shader).
   - Délits émis (personne ne les écoute encore) : `coups_de_feu` (2), `agression` (1),
     `meurtre` (3), `menace` (1), `racket` (1). Stimuli : `coup_de_feu`, `racket`.
   - Le menu Debug fait 698 px de haut sur 720 : passer à 3 colonnes avant d'y ajouter
     des entrées (étoiles).
2. ✅ **Témoins, chaleur et étoiles** (`scripts/police/`, 126 tests)
   - `Wanted` (dans `GameState`) : chaleur, étoiles, zone de recherche ; barème `Wanted.CRIMES`
     (coups de feu et meurtre : deux étoiles d'un coup, la chaleur fait monter ensuite).
   - `Police` (nœud de l'île) : témoins dans un rayon de 30 m avec ligne de vue (45 m sans vue
     pour les coups de feu), chance d'appeler selon la richesse du quartier, au plus 3 appels ;
     ils courent à la cabine la plus proche (160 m, en ligne droite sans immeuble), appellent
     5 à 8 s. Pastille jaune au-dessus d'eux (`shaders/phone_marker.gdshader`), point jaune sur
     le radar. Un délit n'est compté qu'une fois. Témoin hors de la zone simulée : l'appel
     aboutit quand même.
   - Semer : sortir de la zone (70 à 190 m selon les étoiles) et y rester 10 à 30 s.
     `Wanted.seen` (la zone suit l'héroïne) est prévu pour les policiers de l'étape 3.
   - Morte : plus d'étoiles. Menu Debug en 3 colonnes : « Étoiles +1 », « Étoiles : effacer ».
   - Corrigé en passant : sur PC, un clic dans un menu tirait (souris retirée de la table des
     actions). Sur le téléphone, un toucher ne tirait pas (test ajouté).
3. ✅ **Police** (`scripts/police/`, `scripts/world/services/`, 141 tests)
   - Commissariat et hôpital au centre-ville (`Services`, `IslandMap.services`), deux
     patrouilles garées devant. Mort : réveil à l'hôpital. Arrêtée : sortie du commissariat,
     amende (`GameState.ARREST_COST` 15 %, 25 $ au moins), armes confisquées.
   - `PoliceUnits` : patrouilles dans la circulation (`PoliceCar`, tâches PATROL, PURSUIT,
     PARKED, BLOCK), agents à pied (`Cop`, cibles qui ripostent), renforts selon les étoiles et
     le quartier, barrages de 2 voitures à partir de 3 étoiles, tirs à partir de 2.
   - Poursuite : itinéraire par les routes, puis droit sur elle (`DIRECT_RANGE`), tamponnage
     seulement si elle roule (`RAM_MIN_SPEED`) ; à pied ou presque arrêtée, la voiture pile à
     côté d'elle et l'équipage descend. Bloquée par une autre voiture à moins de 24 m :
     l'équipage finit à pied.
   - Arrestation : un agent à portée remplit la jauge des menottes. En voiture, « coincée »
     (arrêtée, une patrouille à moins de 20 m) : un agent à sa portière l'en sort en 2,4 s.
   - Menu Debug : ligne « Police » dans les stats (voitures, poursuite, barrages, agents, la plus
     proche) et « Police : une patrouille ».
4. ✅ **Braquage express** (`scripts/world/shops/`, 151 tests)
   - Vendeur = `ShopClerk` (cible du combat). Le viser lance `Holdup` : jauge d'intimidation
     (viser la fait monter jusqu'à 0,6 ; crier +0,3 ; coup de feu en l'air +0,45), sac qui se
     remplit en 8 à 12 s en visant seulement, moins en criant. Montant : `ShopData.robbery_cash`
     × richesse du quartier (Super 24 : 150 à 250 $).
   - Plus visé : la jauge baisse, il lorgne le bouton, alarme en 1 à 3 s (ou si elle s'éloigne à
     plus de 9 m) : 2 étoiles (`braquage`), sonnerie 25 s, boutique fermée pendant l'alarme,
     elle garde le sac. Sac plein : appel 6 s plus tard (`braquage_express`, 1 étoile), retardé
     tant qu'elle le tient en joue. Caisse vide 5 min.
   - Tué : la moitié de la caisse au sol, remplaçant au bout de 150 s (quand elle est loin).
     Paco refuse (`ShopData.refuse_line`).
   - Bouton Action → « Crier » pendant le braquage ; panneau `HoldupHud` en haut au centre.
   - Debug : « Boutique : <nom> · <lieu> » téléporte au comptoir suivant.
   - Vérifié en jeu (éditeur, MCP) : jauge, cri, coup de semonce, sac plein (+175 $), alarme et
     2 étoiles.

## À tester sur le téléphone (J4)

Liste envoyée au joueur à la fin du J4 ; reporter ici ses réponses.

1. La batte devant la planque, puis la Ferretería Paco : acheter le pistolet et des munitions.
2. Visée auto et changement de cible au toucher ; changer d'arme en touchant le panneau.
3. Frapper et tirer sur des passants : sang, fuite, mains en l'air, morts.
4. Un témoin court à une cabine : pastille jaune, appel, étoiles, zone bleue sur le radar.
5. Semer la police à 1 et 2 étoiles (sortir de la zone et attendre).
6. Poursuite en voiture à 3 étoiles ou plus : tamponnage, barrages, lisibilité.
7. À pied : les voitures pilent à côté, les policiers descendent et courent ; arrestation.
8. S'arrêter en voiture près de la police : on se fait sortir de la voiture ; redémarrer à temps.
9. Mourir : réveil à l'hôpital.
10. Braquage du Super 24 en visant seulement, puis en criant et en tirant en l'air.
11. Baisser l'arme pendant un braquage : alarme, 2 étoiles, sonnerie.
12. Braquer un stand (Tacos Loco, Frita...), tenter Paco.
13. La poursuite de 5 min : fun ? lisible ? FPS ?

## J4 : crime et police (plan de départ)

Extrait du plan (section 10) : armes et visée automatique, réactions des PNJ, témoins,
chaleur et étoiles de 1 à 5, poursuites, barrages, zone de recherche, arrestation et hôpital,
**braquage express**. Critère de fin : *une poursuite de 5 min est fun et lisible.* Détails :
sections 5.4 (combat), 5.7 (police) et 5.10 (braquages) de [`PLAN.md`](PLAN.md).

Le joueur a confirmé qu'**il n'y a encore aucune arme dans le jeu** : c'est le cœur du J4.

Découpage proposé, à valider avec le joueur :

1. **Armes et combat**
   - Armes : poings ou batte, pistolet, pistolet-mitrailleur, fusil à pompe.
   - Bouton Tirer et changement d'arme ; visée automatique sur la menace la plus proche, toucher
     pour changer de cible.
   - Passants : blessés, sang, morts, fuite, mains en l'air (les poses existent déjà).
   - Munitions.
   - Il faut décider comment Marisol obtient sa première arme : dans la planque, chez un
     vendeur du ghetto, ou par le menu Debug en attendant.
2. **Témoins, chaleur et étoiles**
   - Brancher `EventBus.crime_committed` (déjà émis pour `braquage_voiture` et
     `pieton_renverse`, personne ne l'écoute).
   - Un délit ne compte que s'il est vu.
   - Un témoin court à une cabine téléphonique pour appeler (les cabines existent).
   - Étoiles dans le HUD ; elles redescendent quand on se cache.
3. **Police**
   - Patrouilles dans la circulation et policiers à pied ; poursuite (graphe routier puis
     direction directe), tamponnage, tirs à partir de 2 étoiles, barrages à partir de 3.
   - Zone de recherche sur le radar.
   - Arrestation à pied (sortie au commissariat, armes perdues) et mort (hôpital au lieu de la
     planque, comme prévu dans le plan).
4. **Braquage express**
   - Cibles : supérette SUPER 24 et stands.
   - On braque le caissier ; une jauge d'intimidation (viser, crier, tirer en l'air) remplit le
     sac ; si on relâche la pression, il déclenche l'alarme. Une à deux étoiles.
   - Brancher aussi le braquage de voiture sous la menace d'une arme (bug 1).

Systèmes déjà là sur lesquels s'appuyer :

- Passants : stimuli `accident`, `mort` et `agression`, fuite et panique, poses (mains en
  l'air, à terre).
- Circulation : sur rails, bascule en physique au choc, klaxon, obstacles.
- `GameState` : argent, vie, mort, réveil avec −10 %.
- HUD : barre de vie, flash rouge, bannière de mort.
- Radar et carte, dont `Radar.draw_shop_icon` comme modèle pour de nouvelles icônes.
- Billets au sol (`Pickups.drop_cash`).
- Menu Debug, pour ajouter des raccourcis : donner des armes, ajouter ou retirer une étoile.

## Méthode de travail avec le joueur

- Il teste sur le Poco F5 avec l'APK « dev », environ 7 à 8 h par semaine, et répond à une liste
  numérotée de points à vérifier.
- Il veut que ce soit **fun** avant tout. Chaque étape doit se jouer sur le téléphone.
- Tout se fait en français : jeu, commits, docs et échanges.
