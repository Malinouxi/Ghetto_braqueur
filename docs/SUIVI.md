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
| **J4 Crime et police** | **prochaine étape** |

Dernier commit du J3 : vitrines, tags et épaves (« J3 (3/3b) »), puis la doc. 92 tests, 0 échec.

## Retours du joueur sur le J3 (Poco F5)

- Soleil noir : corrigé. Performances : « ça tourne bien », chargement correct.
- Passants : « pas mal pour l'instant ». Circulation : OK. Boutiques et menu : « nickel ».
  Blessures et mort : OK. Billets : OK.
- **Priorité donnée par le joueur : le gameplay d'abord.** L'habillage et les graphismes
  seront retravaillés à la fin, une fois le gameplay bon. Ne pas passer de temps sur le visuel
  pendant le J4, sauf pour la lisibilité (étoiles, cibles, sang).

## Bugs connus (à traiter au début de la prochaine session)

1. **Braquer une voiture de la circulation ne marche pas sur le téléphone.** Diagnostic
   probable, pas encore vérifié en jeu :
   - `TrafficCar.can_be_carjacked()` (`scripts/world/life/traffic_car.gd`) exige une vitesse
     < 2,5 m/s ;
   - `Player._update_nearby_vehicle()` (`scripts/actors/player.gd`) exige d'être à moins de
     `ENTER_DISTANCE` (1,6 m) de la carrosserie.

   Une voiture ne s'arrête qu'aux carrefours, et brièvement, ou quand l'héroïne lui barre la
   route. Dès qu'elle s'écarte vers la portière, elle n'est plus un obstacle et la voiture
   repart. En pratique le bouton « Braquer » n'apparaît presque jamais.

   Piste de correction :
   - le conducteur pile quand l'héroïne s'approche à moins de 4 m environ, ou se plante
     devant lui ;
   - il reste arrêté tant qu'elle est près de la portière ;
   - tolérer une vitesse un peu plus haute ;
   - avec une arme braquée sur lui (J4), il lève les mains.

   Faire un test qui reproduit le cas réel : la voiture roule et l'héroïne vient du trottoir.
2. **« Problème sur les roues de certains véhicules »**, sans plus de détails. Demander au
   joueur :
   - quels véhicules : garés, de la circulation, conduits par Marisol ? Quels modèles ?
   - quel symptôme : roues qui flottent, qui s'enfoncent dans le sol, qui ne tournent pas, mal
     placées, qui clignotent ?
   
   Pistes : le placement des voitures garées sur un sol en pente (`scripts/world/parked_cars.gd`)
   et l'animation des roues sur rails (`Vehicle.set_on_rails`, `scripts/vehicles/vehicle.gd`).

## J4 : crime et police (à faire)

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
