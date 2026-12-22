# Suivi du développement

Où on en est, ce que le joueur a dit après ses tests sur le Poco F5, et par quoi reprendre.
À mettre à jour à chaque fin de jalon ou de session.

## État au 22 décembre 2026

| Jalon | État |
|---|---|
| J0 Fondations | ✅ validé sur le téléphone |
| J1 Conduite | ✅ validé |
| J2 L'île | ✅ validé |
| J3 Ghetto + Centre-ville vivants | ✅ validé sur le téléphone (voir retours ci-dessous) |
| J4 Crime et police | ✅ validé sur le téléphone (« nickel sur portable ») |
| Ville dense (graphismes, densité, véhicules, casse) | ✅ validé sur le téléphone (« Tout va bien dans le jeu ») |
| J5 Missions et économie | ✅ terminé, à tester sur le téléphone (liste plus bas) |
| J6 Toute l'île | ✅ terminé (6 étapes), à tester sur le téléphone (liste plus bas) |
| J7 Mer et air | ✅ terminé (6 étapes), à tester sur le téléphone (liste plus bas) |
| Modèles (refonte dans Blender) | ✅ terminé (6 étapes), à tester sur le téléphone (liste plus bas) |
| Acte 2 « Le Port » | ✅ terminé (6 étapes, 10 missions), à tester sur le téléphone (liste plus bas) |
| J8 Braquages | ✅ terminé (6 étapes, acte 3 allégé : 5 missions), à tester sur le téléphone (liste plus bas) |
| J9 Finitions → v1.0 | ✅ terminé (6 étapes, **version 1.0.0**), à tester sur le téléphone (liste plus bas) |
| v1.1 Armes lourdes (demandé après la v1.0.6) | ✅ terminé (3 étapes, **version 1.1.0**), à tester sur le téléphone (liste plus bas) |
| Rétro (refonte « console des années 90 + Miami 1986 ») | ✅ terminé (5 étapes, **version 1.2.0**), à tester sur le téléphone (liste commune avec Vie, plus bas) |
| Vie (plan « Puerto Ghetto vivant ») | ✅ terminé (6 étapes, **version 1.3.0**), à tester sur le téléphone (liste plus bas) |
| Monde (plan « Évolution du monde », phases 1 et 2) | ✅ terminé (6 étapes, **version 1.4.0** sur une branche parallèle, rejointe en 1.6.0), à tester sur le téléphone (liste plus bas) |
| Intérieurs (même plan, phases 3 et 4) | ✅ terminé (7 étapes, **version 1.5.0**, même branche), à tester sur le téléphone (liste plus bas) |
| Bitume (plan « Fun », [`PLAN_FUN.md`](PLAN_FUN.md)) | ✅ terminé (6 étapes, **version 1.4.0**), à tester sur le téléphone (liste plus bas) |
| Les Affaires (plan « Fun ») | ✅ terminé (6 étapes, **version 1.5.0**), à tester sur le téléphone (liste plus bas) |
| Cabines (plan « Fun ») | ✅ terminé (6 étapes, **version 1.6.0**, avec la fusion de Monde et Intérieurs), à tester sur le téléphone (liste plus bas) |
| Rues (densité du réseau routier, demandé après la 1.6.0) | ✅ terminé (**version 1.7.0**), à tester sur le téléphone (liste plus bas) |
| Retours (demandes du joueur après la 1.7.0) | ✅ terminé (5 étapes, **version 1.8.0**), à tester sur le téléphone (liste plus bas) |
| Retours d'après la 1.9 (police, magasins, appareils de fuite, intérieurs) | ✅ terminé (4 étapes, dans la version 1.9.0), à tester sur le téléphone (liste plus bas) |
| Conduite revue (demandé pendant l'acte 4) | ✅ terminé (dans la version 1.9.0), à tester sur le téléphone (liste plus bas) |
| Relief (demandé pendant l'acte 4) | ✅ terminé (dans la version 1.9.0), à tester sur le téléphone (liste plus bas) |
| Rues vivantes (palmiers, mobilier, casse ; demandé pendant l'acte 4) | ✅ terminé (dans la version 1.9.0), à tester sur le téléphone (liste plus bas) |
| Acte 4 « Les Hauts » (plan « Fun ») | 🔨 en cours : étapes 1 à 5 sur 6 faites (version 1.9.0 à la fin) |

Dernier commit : « Acte 4 (5/6) : la fête sur La Dolce Mafia ».
997 tests, 0 échec. **Prochaine étape : Acte 4 (6/6)**, Marraine et la villa sur la falaise
([`PLAN_FUN.md`](PLAN_FUN.md), partie 4).

## Rues vivantes (22 décembre 2026)

Demande du joueur : revoir les palmiers et le mobilier urbain, en ajouter, tout rendre
destructible, et ne plus pouvoir monter dans un véhicule qui a explosé. Ses choix : low-poly
détaillé ; les quatre familles d'objets ; tout casse, en voiture et avec les armes ; un palmier
« tombe pour de bon ».

- **Palmiers** : quatre espèces selon le quartier (cocotier penché, palmier royal, palmier
  éventail, dattier), palmes qui bougent au vent, version simple au-delà de 150 m.
- **Mobilier** : matières (bois, métal, rouille, pierre, feuillage), modèles par quartier pour
  les lampadaires, bancs et poubelles ; 24 objets nouveaux, environ 3 600 exemplaires.
- **Casse** : tout le mobilier, sauf les poteaux électriques (leurs fils), les perrons et les
  rampes des ruelles (elles servent à sauter). Petits objets : balles et coups aussi ; ils
  s'envolent. Fûts rouges : ils explosent, en chaîne. Parcmètres, distributeurs et cabines
  lâchent des pièces.
- **Palmier abattu** : à partir d'environ 40 km/h en berline (moins en camion, plus à moto) ; il
  écrase passants et voitures, lâche ses noix de coco, reste couché, repousse au loin.
- **Véhicule explosé** : on n'y monte plus ; si elle est dedans, elle est éjectée.
- Corrigé au passage : le petit mobilier disparaissait parfois à côté d'elle (distance
  d'affichage mesurée au centre de morceaux de 256 m ; ils font maintenant 128 m).

À tester sur le téléphone :
1. Fluidité au centre-ville, à la plage et dans Les Hauts : comme avant ?
2. Les palmiers : la plage, Les Hauts, le ghetto. Plus beaux ? Les palmes bougent ?
3. Foncer dans un palmier à 30 km/h (il tient), puis à 70 (il tombe). La chute, le bruit ?
4. Un palmier sur une voiture ou un passant.
5. Rouler sur un trottoir du centre-ville : parcmètres, bornes, journaux qui volent.
6. Tirer et taper à la batte sur les poubelles, distributeurs, glacières.
7. Au port, tirer sur les fûts rouges (de loin).
8. La plage : cabines rayées, douches, longues-vues, transats, vélos.
9. Le ghetto la nuit : les braseros.
10. Faire exploser une voiture : plus moyen d'y monter.
11. Y a-t-il trop d'objets quelque part, ou un objet mal placé (devant une porte...) ?

## Relief (22 décembre 2026)

Demande du joueur : du relief et une côte plus accidentée. Ses choix : côte nord et nord-est ;
relief au volcan, dans la campagne, Les Hauts, les Palmiers et le ghetto ; « marqué mais
roulable » ; criques et grotte, tremplins de falaise, pont et points de vue.

- **Côte** du volcan aux Hauts : caps, calanques, falaises de 15 à 30 m, sept criques de sable
  (tentes, pêcheurs, chalutiers échoués), aiguilles et arche en mer.
- **Collines** : six dans les quartiers (11 à 24 m, rues en marches d'escalier, carrefours
  plats ; 22 % au plus, sur un pâté de l'Avenida Central), crêtes, ravines et un ravin dans la
  campagne, colline du Mirador del Cerro (une route en lacets y monte).
- **Pont** de la corniche au-dessus d'une calanque ; on passe dessous en bateau.
- **Grotte marine** (côte nord, en bateau ou à la nage) : 2 500 $ une fois.
- **Cinq miradors** (100 $ chacun, 1 500 $ pour les cinq), trois pistes vers les caps.
- **Cinq tremplins de falaise** (400 $) : quatre plongeons en mer, un saut de ravin.

La grande plage, le port, les boutiques, les magasins et les bâtiments publics n'ont pas bougé,
sauf la station du volcan (49 m). Des immeubles, places de parking, cassettes et sauts
uniques ont changé de place dans les quartiers à collines : une partie en cours garde ses
compteurs. La vie des rues, les missions et les courses sont vérifiées par les tests, pas
jouées de bout en bout.

À tester sur le téléphone :

1. FPS sur la corniche, au pont et au Mirador del Cerro (toute la ville visible) ?
2. Avenida Central entre le ghetto et les Palmiers, à fond : les bosses font-elles décoller ?
   Agréable, ou trop raide ?
3. La montée en lacets du Mirador : passe-t-elle en berline ? en camion ?
4. La grotte (GPS : Puente de la Calanque, puis la côte vers l'est en bateau) : on trouve
   l'entrée ? On y voit assez la nuit ?
5. Un tremplin de falaise (au bout du Cap Loco) : le saut est compté en touchant l'eau ?
6. Le saut du ravin, près de la corniche à l'ouest du volcan : il passe à quelle vitesse ?
7. Les poursuites et la circulation dans les rues en pente : des voitures coincées ?
8. Une crique à pied ou à la nage : peut-on toujours en ressortir ?

## Conduite revue (22 décembre 2026)

Demande du joueur : une conduite « plus agréable ». Mesuré avant de toucher (11 véhicules) :
à 100 km/h, 25 % ou 100 % de joystick donnaient le même virage ; au frein à main, l'angle
allait de 3° à 134° selon le véhicule et la moitié de la vitesse partait ; une bosse gaz tenus
faisait piquer du nez de 40° (tour complet pour le quad et la moto).

Maintenant, pour l'héroïne seulement (`Vehicle.assisted`, réglage « Aide à la conduite ») :
volant dosé sur l'adhérence (sol et pluie compris), adhérence +20 %, contre-braquage
automatique, dérapage entretenu (frein à main en virage puis gaz ; le joystick règle l'angle ;
14° à 48° pour une propulsion, environ 22° pour un camion), freinage qui laisse tourner, nez
tenu en l'air (relâcher puis rappuyer sur les gaz pour piloter l'assiette), camions qui ne se
couchent plus, caméra qui regarde dans le virage et recule avec la vitesse. Police et
circulation : inchangées. Mesuré sur sol plat en simulation : le ressenti au doigt reste à juger.

À tester sur le téléphone :

1. Avenue à 100 km/h : un petit coup de joystick change de file sans embardée ?
2. Un carrefour en ville à 50 : l'angle droit passe-t-il bien, joystick à fond ?
3. Frein à main une demi-seconde en virage, puis gaz : elle dérape tant qu'on braque ?
   Se redresse-t-elle bien joystick lâché ? Trop facile, trop long ?
4. Freiner fort en tournant : elle tourne encore ?
5. Tremplin ou bosse, gaz à fond : elle retombe sur ses roues ? En quad et à moto aussi ?
6. Caméra : agréable en virage et en dérapage, ou elle donne le tournis ?
7. Semer la police : devenu trop facile ?
8. Réglages, « Aide à la conduite : non » : la conduite d'avant, pour comparer.

## Jalon « Acte 4 : Les Hauts » (en cours, version 1.9.0 à la fin)

1. ✅ **Casino *Le Flamant Rose*, Enzo, roulette** : bâtiment `LandmarkModel.CASINO`
   (`CasinoModel`), dernier de `L.SERVICES`, sur l'Avenida Central des Hauts (l'avenue du
   Flamant Rose est trop en pente ou prise par le golf) ; on entre dans la salle, comme à la
   banque. Nœud `Casino` (table de roulette, table d'Enzo, sa décapotable garée devant,
   volable). Roulette : `RouletteGame` (règles, 5 000 $ de gain net par jour au plus,
   `flags["casino"]`) et `RoulettePanel`. Voiture `fantasia_rosa` (`shape` `cabrio`).
   Mission `enzo_1` « Le rendez-vous » (après `chucho_7`, 5 000 $, rang Capo) :
   `StepDinner`, `StepDuel` (rival `SuitorCar`, qui la laisse gagner), `StepPaparazzo`
   (la pellicule), retour. Le duel a été roulé en entier dans l'île complète, sans rendu ;
   la conduite au doigt reste à juger sur le téléphone. Tests `test_casino.gd`.
   Captures : `--casino[=salle|table|roulette]`, `--mission=enzo_1[,n]`.
2. ✅ **Vols de contrebande** : `enzo_2` « Livraison par les airs » (6 000 $, plus 200 $ par
   colis dans le mille) : le Pelícano attend à l'aérodrome (`StepAircraft`), neuf colis pour
   cinq clients (carrière, cabane, pont de *La Dolce Mafia*, chalutier, toit de l'hôpital),
   bouton « LARGUER », viseur au sol orange, vert sur une cible (`StepDrop`, `Airdrop`), puis
   atterrir. `enzo_3` « La vedette des douanes » (7 000 $) : hélicoptère rose garé sur le trou
   n° 3, trois caisses à treuiller sur une barge au large de la Corniche (3 s sans bouger,
   la caméra plonge), deux étoiles et une vedette de garde-côtes (`StepWinch`), semer les
   douanes, se reposer sur le green. Vérifié dans l'île complète sans rendu, l'appareil placé
   à l'approche de chaque cible : cinq colis au viseur, trois caisses. Le trajet entier au
   doigt et le danger de la vedette restent à juger sur le téléphone. Tests
   `test_smuggling.gd`. Captures : `--mission=enzo_2,1`, `--mission=enzo_3,1` (en vol).
3. ✅ **Partie de golf avec le Don** : `enzo_4` (8 000 $, plus 250 $ par balle rentrée). On
   suit la voiturette rose de Fortuna sur cinq trous ; à chaque green il joue, puis elle
   (jauge de force, bouton Action). Au cinquième il téléphone et s'en va : hélicoptère noir
   et deux voiturettes de tueurs. Mettre 600 m, ou abattre l'hélicoptère (3 000 $) ; la
   décapotable d'Enzo attend au club-house ; le Caddie, si ses missions sont finies, donne
   le Fer 7 et prête un lance-roquettes. Reprise à l'embuscade si elle meurt. Vérifié dans
   l'île complète sans rendu : les cinq trous en moins de 4 min, aucun obstacle sur le chemin
   du Don ; à pied au milieu du green sans riposter, elle tient environ 40 s (dégâts des
   voiturettes baissés depuis). La fuite au doigt et la difficulté restent à juger sur le
   téléphone. Tests `test_golf_round.gd`. Captures : `--mission=enzo_4,1` (sur le green),
   `--mission=enzo_4,2` (embuscade).
   Corrigé en passant : des bouffées noires au premier dérapage de chaque voiture.

   À tester sur le téléphone :
   1. Suivre le Don en voiturette : allure, attente, répliques lisibles en roulant.
   2. Le putt : jauge lisible, zone verte ni trop facile ni trop dure.
   3. L'embuscade : le temps de réagir, la fuite en voiture, par la mer ou en hélicoptère.
   4. Abattre l'hélicoptère au lance-roquettes (avec le sac du Caddie).
   5. Plus de bouffées noires derrière les roues.
4. ✅ **L'équipe de braquage, préparer la fête** : cinq missions après `enzo_4`. Trois
   recrues, au choix et dans n'importe quel ordre : `fredo_5` (5 000 $, Concha conduit jusqu'au
   port pendant qu'elle tire sur les berlines), `chatarra_5` (5 000 $, le Minitel de Luz aux
   scellés du commissariat), `leboeuf_4` (5 500 $, El Mudo couvre du haut des conteneurs).
   Elles attendent ensuite près de la planque et se recrutent comme ses gars (deux places en
   tout) ; abattues, elles sont blessées jusqu'au lendemain. `chucho_8` « Les invitations »
   (6 000 $, la nuit, villa du traiteur, deux caméras que Luz coupe) puis `chucho_9` « La
   serveuse » (6 000 $, repérage du yacht, quatre arrêts sous l'œil des gardes en smoking).
   Vérifié dans l'île complète, sans rendu : le trajet de Concha en entier (95 à 105 s, tueurs
   à 20 à 60 m), les trois recrues accessibles, la navette et les gardes en place, la reprise
   après « démasquée ». Le reste des trajets a été sauté, pas joué. Tests
   `test_heist_crew.gd`. Captures : `--recrues[=tir]`, `--mission=fredo_5,1`,
   `leboeuf_4,1`, `chucho_8,1`, `chucho_9,4`.

   À tester sur le téléphone :
   1. « La chauffeuse » : viser par la fenêtre avec « Tirer », caméra, difficulté des berlines.
   2. Concha recrutée, dans n'importe quelle voiture : bouton « CONCHA, AU VOLANT ! », puis
      reprendre le volant ; avec un repère GPS, elle y va.
   3. Luz : braquer avec elle, les témoins ne téléphonent plus et les caméras sont noires.
   4. El Mudo : « Le tireur », puis « Reste ici » pour qu'il couvre de loin.
   5. « Les invitations » : passer entre les deux caméras, sans Luz puis avec.
   6. « La serveuse » : l'échelle de la poupe, les soupçons (courir les fait monter), trop dur
      ou trop facile ?
5. ✅ **La fête sur *La Dolce Mafia*** : `chucho_10` « Fiesta en el yate » (15 000 $, de nuit,
   après « La serveuse »). Servir, éteindre le yacht (Luz le fait toute seule), fusillade dans
   le noir, un hélicoptère noir cueille le Don sur sa terrasse. Trois fins : l'abattre (4 000 $
   de prime), le rattraper avec *Il Padrino* et sauter sur ses patins (idem, et on garde
   l'appareil), ou le cueillir à l'aérodrome avant son avion (quatre minutes). Démasquée trop
   tôt : la fusillade commence en pleine lumière. Concha amène un hors-bord, El Mudo tire
   depuis un chalutier. Écart au plan : *Il Padrino* reste à la poupe pour elle, le Don part
   dans un autre appareil. Vérifié dans l'île complète, sans rendu, elle placée à la main : les
   trois fins jusqu'au bout. Le pilotage de la poursuite n'a pas été joué. Tests
   `test_fiesta.gd`. Captures : `--mission=chucho_10,2` à `,5`.

   À tester sur le téléphone :
   1. La fusillade dans le noir : lisible ? Trop dure seule ?
   2. Le lance-roquettes sur l'hélicoptère du Don, juste après l'envol.
   3. Décoller avec *Il Padrino*, le rattraper, bouton « SAUTER SUR SES PATINS ».
   4. Le laisser filer : a-t-on le temps d'arriver à l'aérodrome ?
   5. Avec et sans l'équipe : la différence se sent-elle ?

## Retours d'après la 1.9 (dans la version 1.9.0)

Demandes du joueur, en quatre étapes :

1. ✅ **Police adoucie** : arrestations plus lentes, chocs des voitures de patrouille moins violents.
2. ✅ **Magasins** : armureries et boutiques de vêtements où l'on entre, pièces d'armes, gilets,
   tenues et incognito (`StoreFittings`, `WeaponMods`, `Outfits`, tests `test_stores.gd`).
3. ✅ **Appareils de fuite** : toits, coins dégagés et hydravions en plus sur la carte ; les
   passants s'écartent du souffle, des curieux restent (`AircraftWatch`, tests
   `test_aircraft_life.gd`).
4. ✅ **Intérieurs** : mairie, musée, école et bunker refaits (lumière peinte, matières, vrais
   meubles) ; nouveaux : commissariat, hôpital, église, laverie et studio de la planque,
   discothèque Saturno. On y dort, s'habille, se fait recoudre, se confesse, reprend ses armes
   confisquées (`InteriorActions`). Corrigé au passage : un bloc de collision invisible faisait
   un mur au pied des escaliers des intérieurs, et la porte blindée ouverte du bunker bouchait
   l'armurerie. `test_interiors.gd` marche de l'entrée à chaque endroit utile des neuf plans.

À tester sur le téléphone :

1. Une arrestation à une ou deux étoiles : le temps de réagir est-il juste ? Et les chocs en voiture ?
2. Une armurerie : entrer, acheter un silencieux et un gilet, tirer sans être entendue.
3. Recherchée, hors de vue, se changer dans une boutique : la police perd-elle la trace ?
4. S'enfuir par un toit : échelle jaune, panneau « H », décollage.
5. Poser un hélicoptère sur la Grande Plage : la foule s'écarte, des curieux restent.
6. Entrer dans la laverie (porte vitrée à côté de la planque), monter, dormir, ouvrir l'armoire.
7. Se faire arrêter avec une arme, puis la reprendre aux scellés du commissariat et ressortir.
8. Hôpital (60 $) et confessionnal de l'église (100 $, une étoile de moins, une fois par jour).
9. Monter les escaliers de la mairie et de l'école, descendre au hangar du bunker.
10. La fluidité et la caméra dans les intérieurs, surtout l'église et la discothèque (en musique).

## Refonte des aéronefs (dans la version 1.9.0)

Demande du joueur : refaire les véhicules aériens et en ajouter.

- Les 7 d'avant ont chacun leur silhouette (`VehicleData.shape`) : Colibrí 500 en bulle et
  poutre treillis, Ángel en hélico sanitaire, Halcón de la police, Il Padrino à rotor de
  queue caréné et train à roues, Gaviota, Pelícano de brousse à moteur en étoile, Tucán de
  voltige.
- 7 nouveaux : Mastín Loco (base militaire), El Camello (birotor, aérodrome), La Abeja
  (biplan), La Abuela del Aire (bimoteur, avant un décor), Flecha Dorada (jet, son de
  réacteur), Pato Borracho (hydravion, bout du ponton nord de la marina), El Murciélago (ULM,
  Grande Plage). Tous au menu Debug.
- Pilotage : roulette de queue (biplan, bimoteur : assis sur la queue), plusieurs hélices,
  deux rotors à contresens, hydravion (`Seaplane` : flotte, déjauge, mouille, on y monte à la
  nage), avions lourds qui ne dépassent plus leur cap en roulant.
- Tests : `test_aircraft_fleet.gd` (tous tiennent garés, freinent, décollent), `test_models.gd`.

À tester sur le téléphone :

1. Allure des appareils (de près, en vol, la nuit) : lequel est le moins réussi ?
2. Le jet : décollage sur la piste, vitesse, virages, atterrissage. Trop vif ?
3. L'hydravion : monter depuis le ponton ou à la nage, décoller, se reposer sur l'eau.
4. Le birotor et l'hélico militaire (à voler sous le nez des soldats).
5. Le biplan et le bimoteur au roulage : faciles à diriger ?
6. L'ULM depuis la plage : décolle-t-il avant les palmiers ?
7. Son du jet ; FPS à l'aérodrome.

## Refonte des animations (dans la version 1.9.0)

- Marche et course refaites : talon, pied à plat, pointe ; hanches et épaules en
  opposition ; vraie phase de vol en courant ; démarches homme, femme, costaud ; petits
  pas à petite allure ; cheveux et jupes qui suivent.
- Passants : attentes variées (poches, bras croisés, main sur la hanche, mains dans le
  dos), appui qui change de jambe, quatre façons de s'asseoir, trois danses, discussion et
  téléphone plus vivants, un fuyard sur trois court les bras au ciel ; conducteurs qui
  tournent le volant.
- Marisol : élan au démarrage et au freinage, saut (montée, chute, réception), coups de
  poing gauche et droit, batte armée derrière la tête, recul des armes, recharge, choc
  encaissé, grimpe à l'échelle, surplace dans l'eau.
- Fondu direct d'une pose à l'autre. Tests : `test_animation.gd`.
- À surveiller sur le téléphone : le coût de calcul des sommets a augmenté (non mesurable ici).

## Refonte « Matières » (graphismes, dans la version 1.9.0)

Demande du joueur : améliorer les graphismes. Tout est dans les shaders : ni texture, ni objet,
ni appel de dessin en plus. Sols (herbe, sable, béton, strates), chaussée (gravier, fissures,
rapiéçages, peinture usée, dalles du trottoir), façades (encadrements, corniches, rideaux,
fenêtres allumées de plusieurs couleurs), nuages et lune, nuits plus claires, néons reflétés
sur la route mouillée, image moins délavée le jour. Bug corrigé au passage : les émetteurs de
particules jamais utilisés pouvaient couvrir le ciel d'un triangle noir (`ParticleBuffer`).
Pas de surcoût visible en rendu logiciel (mesure bruitée) : **FPS à vérifier sur le téléphone**.

Suite : **personnages et voitures**. Corps arrondis à huit pans au lieu de boîtes (moins de
3 000 sommets, un seul appel de dessin comme avant), visages peints (yeux qui clignent,
maquillage, barbes, bouches), cheveux en mèches, jeans délavés à coutures, plis, ceintures,
lacets, chemises à fleurs ou à carreaux, tee-shirts imprimés, cravates, insignes et cravates
des policiers, bandes réfléchissantes des pompiers et des éboueurs. Voitures : laque et
chromes qui reflètent le ciel du moment, une ligne d'immeubles et, la nuit, des néons ;
galbe lissé, poussière au bas de caisse (lavée par la pluie), phares striés ; vitres et
vitrines pareil. En studio logiciel, les gros plans de personnages coûtent plus cher au
rendu (mesure bruitée) : **FPS dans une rue pleine de monde à vérifier sur le téléphone**.

## Jalon « Retours » (version 1.8.0)

Demande du joueur : « Je ne comprends pas le garage. Ajoute une légende à la map. Où sont
les bornes arcades avec mini-jeux ? L'écriture sur les bâtiments dépasse les bords. Il faut
ajouter d'autres types de véhicules (coccinelle, 2CV, 4L...) et avoir une circulation qui
s'adapte au créneau horaire (migration pendulaire). » Ses choix : le garage de la planque ;
bornes jouables sans acheter l'arcade ; une fournée années 80 ; flux et heures de pointe.

1. ✅ **Légende de la carte, enseignes** : `MapLegend` (bouton « Légende » de `MapScreen`,
   `draw_icon(ci, at, clé)` reprend les icônes du radar et de la carte ; `--map=legende`).
   `SignFit` (`text_width`, `pixel_size`, `fit`) : enseignes des boutiques, vitrines,
   bâtiments publics et business à la largeur de leur façade ; panneaux des business
   plaqués sur la façade (plus de panneau face caméra qui traversait les murs).
2. ✅ **Garage de la planque** : panneau « GARAGE n/m » au-dessus de l'anneau, places tracées
   au sol (lignes orange, numéros, « 5000 $ » sur les places à acheter), astuce `garage`
   (`EventBus.tip_requested`, à moins de `TIP_RADIUS`), icône et compte sur la carte.
3. ✅ **Borne d'arcade** : la borne du trottoir (`LandmarkModel.arcade_cabinet_local`) se joue
   sans acheter : `Businesses.CABINET_PRICE` (1 $, `ArcadePanel.open(prix)`), gratuite à
   elle ; `--near=borne`. La caisse de l'arcade achetée reste vidée au comptoir.
4. ✅ **Huit voitures des années 80** (`data/vehicles` : `escarabajo`, `dos_caballos`,
   `cuatro_ele`, `minimo`, `tiburon_diosa`, `golfo_gti`, `kombi_paz`, `meharito`), modèles
   Blender (`VehicleData.shape` choisit la silhouette dans `cars.py` : `bug`, `deuche`,
   `cuatro`, `mini`, `ds`, `hatch`, `combi`, `mehari`), réparties par quartier
   (`vehicle_weights` des `data/zones`). Test `test_classic_cars_have_a_model_and_a_district`.
5. ✅ **Circulation pendulaire** : `Commute` (statique, d'après `DayNight.clock`) : densité
   par quartier et par heure (`density` : 0,12 à 0,18 la nuit, jusqu'à 1,55 à la pointe ;
   `NIGHTLIFE` = centre, plage, marina gardent du monde le soir), plafond `max_cars` (14 →
   `RUSH_CARS` 22 à la pointe), allure `pace` (× 0,78), flux `goal_zones` : le matin vers
   le centre et le port, le soir vers le ghetto et les Palmiers ; 80 % des voitures
   (`FLOW_SHARE`) partent dans le sens du flux (`TrafficCar.commute_to`, `commuting`) et
   préfèrent aux carrefours la route qui y mène (`GOAL_PULL`). Stationnement :
   `Commute.occupancy` (ghetto et Palmiers 95 % la nuit, 50 % le jour ; centre et port 95 %
   le jour, 40 % la nuit) et `ParkedCars.spot_used` (seuil fixe par place : ce sont
   toujours les mêmes qui partent). Midi garde la circulation d'avant.
   Captures : 18 voitures en file à 8 h au centre-ville (588 appels de dessin, 539 à midi),
   une seule à 3 h devant la planque.

### À tester sur le téléphone (Retours, version 1.8.0)

1. Carte plein écran, bouton « Légende » : toutes les icônes ont un nom ; toucher la légende
   la ferme.
2. Enseignes : supérettes, Paco, stands, bâtiments publics, business : le texte tient dans la
   façade, plus rien ne dépasse ni ne traverse un mur.
3. Garage de la planque : le panneau « GARAGE 0/2 », les places tracées et numérotées,
   l'astuce en s'approchant ; ranger une voiture, le compte passe à 1/2 (et sur la carte).
4. Arcade Galaxia sans l'avoir achetée : la borne sur le trottoir, « Jouer à la borne : 1 $ »,
   une partie de chaque jeu ; achetée, la borne est gratuite.
5. Les nouvelles voitures en ville : coccinelle et deuche au ghetto, Diosa dans Les Hauts,
   combi et Meharito à la plage. En voler une de chaque : conduite, roues visibles, phares la
   nuit, garage, atelier de Fredo.
6. 8 h au centre-ville : beaucoup plus de voitures, qui arrivent du ghetto, bouchons aux
   feux ; toujours 60 images par seconde ?
7. 18 h : le flux s'inverse (vers le ghetto et les Palmiers).
8. 3 h du matin : ghetto presque vide, un peu de monde au centre et sur le front de mer.
9. Voitures garées : le ghetto à moitié vide en journée, plein la nuit ; l'inverse au
   centre-ville.

## Jalon « Rues » (version 1.7.0)

Demande du joueur : « il faut ajouter de la densité de réseau routier. Un travail avait déjà
commencé mais je trouve que ce n'est pas visible. » Le jalon Monde (choix « routes ajoutées
sans rien déplacer ») n'avait ajouté que trois ronds-points et un viaduc : aucune rue. Les
pâtés du ghetto et des Palmiers faisaient 150 à 250 m de côté (jusqu'à 200 × 230 m).

- **Onze rues** (`"added": true` en fin de `L.ROADS`, nœuds insérés dans les rues d'avant
  là où elles les croisent, toutes du type `rue`) : Calle de la Siesta (z = −20, de la Rue du
  Garage à la Rue de la Mairie), Calle del Tiburón (x = −655, de la Rue des Docks à la Rue
  de la Laverie), Calle del Gallo (x = −470, de la Rue des Docks à la Rue de la Laverie,
  elle coupe le pâté de la planque à l'écart de sa porte), Pasaje de la Sardina et Calle de
  los Mangos (ghetto), Calle del Loro, de la Piña, del Coco et de la Guayaba (Palmiers, de la
  Rue des Docks à la Calle de las Palmas), Paseo de la Iglesia (z = 165, entre les Palmiers
  et le centre-ville), Calle del Sol (z ≈ 575, du bas du ghetto à la Rue de la Banque).
  Routes : 30,3 → 35,8 km ; plus grand pâté du
  rectangle ghetto-Palmiers-centre : plus de 40 000 → 18 700 m² (celui de la planque, côté
  ouest, gardé exprès). Bâtiments 2 752 → 2 656 (des cœurs d'îlots deviennent des rues ;
  bien plus d'immeubles sur rue).
- **Rien ne bouge** : boutiques et services se placent sur le réseau d'avant
  (`IslandGenerator._build_legacy`, `_legacy_roads`, `_legacy_junctions`) : mêmes places
  candidates, même tirage. Sans ça, l'hôpital partait à 360 m, la caserne à 580 m, l'école
  à 400 m. La Calle de la Siesta, d'abord à z = −50, passait sur la casse du ferrailleur et la
  supérette des Palmiers : remontée à z = −20. Test `test_added_streets_move_nothing`
  (positions de la 1.6.0). Changent : immeubles et places de stationnement le long des
  nouvelles rues (les modèles des voitures garées, tirés au numéro de place), 7 cassettes
  sur 30 et 12 flamants sur 40 (déjà ramassés : comptés par numéro).
- **Coût** : chaque voiture garée coûte une dizaine d'appels de dessin ; on se gare deux fois
  moins dans les rues ajoutées (`ADDED_PARKING`). Mesures `--bench=10 --new-game` sous
  Xvfb (avant → après) : planque 522 → 564 appels de dessin, Quartier des Palmiers 383 →
  539 (comme le centre-ville : 18 voitures garées au lieu de 12, plus de façades et de
  circulation en vue), centre-ville 571 → 554.
- **Corrigé en chemin** : une voiture garée par la circulation (`TrafficCar._stop`) et
  poussée en arrière repartait à reculons sans fin : au-delà de 1 m/s en arrière, le frein
  fait reculer (`Vehicle._apply_tire_forces`) ; c'est maintenant l'accélérateur qui freine.
  Le camion des pompiers du test `test_firefighters_put_out_a_bin_fire`, heurté une fois
  sur huit, sortait du sol du test. Test `test_parked_truck_pushed_back_stops`. Et un
  gradin d'immeuble (`BuildingMassing.add_tier`) ne déborde plus dans le quartier voisin.

### À tester sur le téléphone (Rues, version 1.7.0)

1. Carte : au ghetto et aux Palmiers, les pâtés sont deux fois plus petits (nouvelles rues
   grises entre les anciennes).
2. Planque, garage de Fredo, Paco, supérettes, hôpital, mairie, école, casse, business :
   tous à leur place habituelle.
3. Rouler dans les nouvelles rues (Calle de la Siesta, Calle del Gallo, Paseo de la
   Iglesia...) : chaussée, trottoirs, lampadaires, immeubles des deux côtés, rien qui
   dépasse sur la route, pas de marche aux carrefours.
4. Circulation et GPS : les voitures tournent dans les nouvelles rues ; le GPS les prend
   quand c'est plus court.
5. Une poursuite au ghetto à trois étoiles : on peut semer la police par les petites rues.
6. Fluidité aux Palmiers (le quartier le plus changé) et à la planque, de jour et de nuit :
   toujours 60 images par seconde ?
7. Courses de rue (Carrera del Ghetto, del Puerto) et territoires : rien de cassé.
8. Pompiers ou ambulance garés, heurtés par une voiture : ils ne repartent plus à reculons.


**Correctif après la 1.6.0** (signalé par le joueur) : on ne pouvait pas viser un témoin au
téléphone. Il se met au fond de la cabine, dont la collision est une boîte pleine
(1 × 2,4 × 1 m) : le rayon de visée et les balles s'arrêtaient sur la paroi. Le passant au
téléphone a maintenant une « coque » (`Pedestrian.aim_hull`, 1 m, lue par `Combat._hull`
comme celle des cibles en l'air) : la paroi tout près de lui ne le cache plus, ni de la
visée ni des balles ; un vrai mur devant, si. Et la visée automatique préfère un témoin qui
court appeler (ou qui appelle) aux autres passants (`Combat.CALLER_BONUS`). Test
`test_witness_in_a_booth_can_be_shot`.

**Fusion du 21 décembre** : les jalons Monde et Intérieurs (versions 1.4.0 et 1.5.0, branche
`claude/cool-goodall-yp9yj5`) et ceux du plan « Fun » (Bitume 1.4.0, Les Affaires 1.5.0,
Cabines) étaient partis tous deux de la v1.3.0 sans jamais se rejoindre : la session de
Cabines a démarré sur la ligne « Fun », sans le correctif du bas des bâtiments. Tout est
fusionné dans `claude/sharp-archimedes-zdiupd` (commit « Fusion : jalons Monde et
Intérieurs... ») : bâtiments publics à la suite (business puis musée et base), passes du
générateur (volumes, ruelles, ronds-points, chantiers, puis la collection, sel 179 au lieu
de 163, pris par `BuildingMassing`) ; la porte d'un intérieur passe avant les comptoirs.
Conséquence : **cassettes et flamants changent de place** (ceux déjà ramassés restent
comptés par numéro). Les deux anciennes listes « À tester » (Monde, Intérieurs) restent plus
bas.

**Prochain plan** : [`PLAN_FUN.md`](PLAN_FUN.md) : Bitume, Les Affaires et Cabines faits ;
ensuite les actes 4 et 5 (v2.0). D'abord : les retours du joueur sur les listes « Cabines »,
« Intérieurs », « Monde », « Les Affaires » et « Bitume ». Réponses du joueur au plan :
partie 8.

## Cabines : avancement

Troisième jalon du plan « Fun » ([`PLAN_FUN.md`](PLAN_FUN.md), partie 3), lancé le 21
décembre : défis, collection, carnet, donneurs annexes.

1. ✅ **Les cabines qui sonnent.** Après la première mission de Chucho, quand elle passe à
   moins de 15 m d'une cabine qui marche, une fois sur 2,5 elle sonne (sonnerie en 3D,
   combiné blanc qui clignote sur le radar, « Le téléphone de la cabine sonne... ») ;
   au plus une fois par cabine et par jour, jamais en mission, en service, recherchée, ni
   dans les 2 minutes après un défi ; elle raccroche si on s'éloigne (45 m) ou au bout de
   30 s. « Décrocher » : une voix propose un défi (panneau Accepter / Plus tard, son record).
   Huit défis (`data/challenges`, `ChallengeData`) : **Carnage** à la batte (six Requins
   *eux aussi à la batte*, deux minutes : une bande `GangCrew.melee` qui frappe de près,
   trois à la fois) ou au fusil à pompe (cinq Barracudas), l'arme prêtée puis reprise, un
   gangster tombé avec une autre arme ou en voiture = raté (`StepKillCount`) ;
   **Démolition** (cinq voitures qui sautent en deux minutes, grenades de l'assureur,
   `StepDestroy`, `Vehicle.explosions`) ; **le type en chemise jaune** (`StepMark` : il
   attend dans sa Sedanita, démarre quand elle approche et file chez sa mère ; voiture
   criblée, braquée ou coincée, il court : l'abattre) ; **Livraison intacte** (une valise de
   porcelaine dans une Sedanita fournie, jauge « Porcelaine » dans l'objectif : sous 82 %
   d'état, crac) ; **Contre la montre** (l'hôpital : « ma femme accouche », ou une pizza à
   livrer ; chrono d'après la distance, prime aussi) ; **Les flics m'ennuient** (trois
   étoiles d'un coup, les garder deux minutes : les semer trop tôt, c'est raté). Primes de
   200 à 1 500 $, pas de « Réessayer », record par défi (`flags["record_cabine_<id>"]`,
   meilleur temps) et nombre de réussites. Capture `--cabine` (une cabine qui sonne devant
   elle) ou `--cabine=<défi>` (lancé). 25 tests (`test_payphones`), 706 en tout.
2. ✅ **Cassettes et flamants.** Nouvelle passe du générateur `Collectibles` (sel 163, puis 179 après la fusion, en
   dernier, graine par endroit ; index des immeubles par carré de 64 m) : **30 cassettes
   pirates** (`map.cassettes`) : huit places choisies (toit de l'hôpital par l'échelle de
   façade, pont du cargo, fond du cratère, sous le dernier ponton de la marina (à la nage),
   pied du phare de l'îlot, cascade, tour de contrôle, sommet du volcan), puis à tour de rôle
   deux par sorte de coin (carrière, cabane de la jungle, départ du rallye, cabane et ponton
   de l'îlot, grues, postes de maîtres-nageurs, paillotes, bunkers du golf, piscines des
   villas, bout des tremplins, fond des parkings, pied des panneaux) et six ruelles derrière
   les immeubles, écartées de 70 m (moins s'il en manque). Écart au plan : pas de toits par
   les escaliers de secours (on ne peut pas y monter), seulement celui de l'hôpital. Elles
   flottent, tournent et luisent la nuit (×7, une couleur d'étiquette sur quatre) ; ramassées
   en passant dessus (à pied, à la nage ou en voiture) : « Cassette pirate 12/30 »,
   sauvegarde (`flags["cassettes"]`). **Toutes les six, une chanson pour l'autoradio**
   (`MusicSynth.SONGS` : « Amore Turbo » italo-disco, « Bloque Nueve » hip-hop, « Merengue
   del Muelle », « Lágrimas de Neón » ballade synthé, « Puerto Ghetto Nights »), calculée
   dans un fil seulement une fois débloquée ; bouton « RADIO : ... » au volant d'une voiture
   à autoradio (`Settings.radio`, Ambiance puis les chansons). **40 flamants roses de Don
   Fortuna** (`map.fortuna_flamingos`, couronne d'or) : pelouses des villas et des
   pavillons, autour des greens, quai de la marina, promenade ; cassés en les touchant à
   pied ou en voiture lancée (« crac », +50 $, jamais réparés : `flags["flamants"]`). Le
   quarantième : bipeur de Don Fortuna, six hommes en costume à abattre (`StepEliminate.clear`
   : ils arrivent à 14 m, quand elle est dans la rue), puis le **Pistolet plaqué or**
   (dégâts ×1,5, munitions chez Paco) ; ratée, la vengeance revient 5 minutes plus tard.
   Captures `--near=cassette`, `--near=flamant`, `--cassettes=N` (les N premières trouvées).
   13 tests (`test_collection`).
3. ✅ **Le carnet et les codes de triche.** Bouton « Carnet » du menu pause : **jeu complété
   en %** (`Completion` : missions 40, territoires 10, cassettes 8, courses 8, business 8,
   défis 6, sauts uniques 6, flamants et Don Fortuna 4 ; une ligne à moitié faite compte à
   moitié), chaque ligne « fait / total », puis les compteurs (`Stats`, nœud « Carnet »,
   `flags["stat_*"]`) : kilomètres à pied (et à la nage), sur la route, en bateau, dans les
   airs, véhicules « empruntés » (chacun une fois), « Gens renversés : 214. Excuses
   présentées : 0. », passants tués, policiers abattus, polices semées, arrestations,
   hôpital, boutiques braquées, véhicules partis en fumée, plus gros combo. **Cadran des
   cabines** : devant une cabine qui marche (pas recherchée avec Lebœuf joignable : le pot-
   de-vin passe d'abord), « Composer un numéro » ouvre le `PhoneDial` (jeu en pause, touches
   avec les lettres, Effacer, Appeler, Raccrocher ; chiffres et Entrée au clavier).
   `Cheats` (« Triche ») : **555-PLUIE** (la pluie, encore une fois : le temps normal),
   **555-TANK** (le véhicule le plus blindé devant elle), **555-FLAMANT** (24 flamants qui
   tombent du ciel), **555-PIOU** (les passants ont des armes : un coup de feu, et les quatre
   plus proches sortent un pistolet ; encore une fois : plus), **555-ZEN** (plus aucune
   étoile) ; faux numéro : « n'est pas attribué », 911 : musique d'attente. Une triche marque
   la partie : « Tricheuse » dans le carnet, rien n'est bloqué. Captures `--carnet`,
   `--cadran`. 14 tests (`test_notebook`), 732 en tout.
4. ✅ **Mamie Paulette et le Prophète.** Deux donneurs annexes (missions « annexes », acte 0,
   panneau « Mission annexe »). **Mamie Paulette** (permanente bleutée, devant son portillon
   au Quartier des Palmiers, après « chatarra_1 ») : *La haie* (la haie de Monsieur Gomez,
   d'en face, déborde sur le trottoir devant son muret : six bouts à raser en roulant à plus
   de 3 m/s, en voiture ou avec la voiturette mauve de Mamie garée à côté ; `StepSmash`,
   feuilles et « crac ») → **rouleau à pâtisserie** (`WeaponData.stun` : le passant tombe,
   reste à terre 8 s et se relève, jamais tué : `Pedestrian.knock_out`) ; *Le chat
   insolent* (Général Moustache, chat roux avec le dentier dans la gueule : `AlleyCat`,
   attend sur un trottoir à 30 m, fuit par à-coups de 3,2 s à 7,2 m/s quand elle approche
   à 14 m, puis s'arrête 1,6 s pour la narguer ; par les rues et les trottoirs seulement,
   jamais dans un mur ni à l'eau, pas plus de 45 m de chez lui ; attrapé à pied à 1,3 m,
   2 min 30 ; l'écraser fait rater ; `StepCatch`. Écart au plan : pas de toits ni de
   murets, il reste au sol) ; *Le club de bridge* (quatre Grosso couleur dragée garées vers
   les Palmiers, à cabosser sous 60 % d'état : `StepDestroy` avec `vehicle_model`) →
   **fusil de chasse de feu Gérard** (deux coups, recharge 3,2 s, neuf plombs de 24).
   **Le Prophète du parking** (frère Ezequiel, au coin du carrefour du centre-ville, après
   « chucho_3 ») : *Les conserves* (trois supérettes Super 24 en 5 minutes, la plus proche
   d'elle à chaque fois : `StepRob.time_limit` et `shared_clock`) ; *L'abri* (une
   **bétonnière**, nouveau véhicule de service « Hormigonera Tremenda » à toupie qui tourne
   (`MixerDrum`), à voler au port et livrer en 3 min 30 avant que le béton prenne) ; *Le
   signe* (trois bûchers sur la Grande Plage, `Pyre` : cible qui ne prend que le feu ;
   lance-flammes prêté par `WeaponLoan`, rendu à la fin de l'étape ou quoi qu'il arrive ;
   `StepIgnite`) → **cocktails Molotov** (projectile en cloche qui se brise au premier
   contact : `FirePool`, flaque de feu de 3 m pendant 7 s qui met le feu aux gens
   (`Burning`), allume les bûchers et abîme les voitures ; six au plus). Les trois armes
   sont ensuite revendues chez Paco (munitions après une arrestation). 19 tests
   (`test_neighbours`).
5. ✅ **Le Pêcheur Philosophe et le Caddie.** Deux autres donneurs annexes. **Le Pêcheur
   Philosophe** (Aristide, ciré jaune, sur le quai des pontons de la marina, après
   « morue_1 » ; cite Sénèque) : *La pêche à la dynamite* (six grenades prêtées, trois bancs
   de mérous qui tournent au bout des pontons sous deux mouettes : `FishShoal`,
   `StepDynamite` ; une grenade qui tombe à l'eau **coule et explose au fond** (grande
   gerbe, boum sourd, `EventBus.underwater_blast`), à moins de 7 m d'un banc il remonte le
   ventre en l'air ; plus de grenades : raté) ; *Le dauphin* (le jet-ski Delfín 900 du
   Pêcheur, et Fidel, un dauphin qui porte sa casquette de capitaine : `Dolphin`, fuit par
   bonds de 4 s à 54 km/h en sautant hors de l'eau, toujours en eau profonde, puis fait le
   malin 2,2 s ; l'accoster à 6 m en bateau (ou 1,8 m à la nage), 3 minutes ; `StepDolphin`)
   ; *Le trésor* (trois coffres au fond, par 2,7 à 4,2 m d'eau au nord des pontons, une
   bouée rouge au-dessus de chacun : `StepCollect.on_floor`, `floor_spot` ; on les prend en
   plongeant) → **fusil-harpon « Moby Chispa »** (`WeaponData.underwater` : il tire aussi à
   la nage et en plongée, 70 de dégâts, cloue la victime au sol, presque sans bruit). **Le
   Caddie** (Ramón, polo vert et visière, devant le club-house du golf, après
   « chatarra_2 ») : *Le parcours* (sa voiturette verte, les six drapeaux dans l'ordre en
   3 minutes sans renverser de golfeur : lieux `golf:1` à `golf:6` et `golf:club` dans
   `MissionRun.resolve`, `StepGoTo.no_hit_text` (compté par `Stats.RUN_OVER`)) ; *Le
   recouvrement* (le **Fer 7 de la Mort** donné : corps à corps qui fait décoller (recul
   14) ; trois mauvais payeurs sur les greens 2, 4 et 6 : `Debtor`, il s'éloigne quand elle
   approche, deux coups au corps à corps et il paie les mains en l'air ; une balle ou une
   explosion le tue : raté ; `StepConvince`) ; *Le 19e trou* (deux vagues de six hommes de
   Don Fortuna au club-house, la seconde aux pistolets-mitrailleurs) → **balles de golf
   explosives** (frappées presque à plat, elles rebondissent beaucoup et explosent sur la
   première personne touchée ou au bout de 2,2 s ; à l'eau, comme la grenade). Les trois
   armes ensuite chez Paco. Correction en passant : une arme prêtée est rendue tout de suite
   quand la mission est reprise (« Réessayer » effaçait la nouvelle). Écart au plan : pas de
   lancer depuis un bateau (elle lance du bout des pontons). 20 tests (`test_fisher_caddie`), 771 en tout.

6. ✅ **Le Notaire, Doña Pilar et les bornes de l'arcade.** **Le Notaire** (Maître Plumeau,
   costume gris, au coin d'une avenue du centre-ville, après « chucho_4 ») : trois
   contrats. *Le contrat Aérobic* (`StepJogger`, `Jogger` : Rick Sueur, survêtement rose et
   turquoise, trottine à 3 m/s sur la promenade du front de mer, parti du point le plus
   proche de la Grande Plage ; à 22 m il la reconnaît, crie et sprinte à 7 m/s à l'opposé
   pendant 6 s, puis souffle 2,5 s mains sur les genoux ; 45 points de vie ; 4 minutes),
   *Le contrat Béton* (`StepHeliHit`, `PromoterHeli` : l'hélicoptère doré de Don Ladrillo
   sur l'hélistation du toit de l'hôpital, dont l'hélicoptère garé s'efface (`AircraftSpots.held` :
   rien n'y revient tant que la mission l'occupe) ; il décolle quand elle approche à 45 m,
   au premier coup reçu ou au bout de 75 s, monte de 60 m et file à 22 m/s ; cible en l'air
   de 160 points, une explosion compte double ; abattu, il tombe en vrille et explose ; à
   650 m, envolé : raté) et *Le contrat Gastronomique* (camionnette blanche du traiteur à
   voler au centre-ville, détour par la pharmacie de l'hôpital pour le « sel », puis le
   dîner au club-house du golf en 2 min 30 : Gaston Fourchette tombe le nez dans le
   soufflé). 2 500, 4 000 et 3 000 $. **Doña Pilar** (food truck de la Grande Plage, après
   « chucho_2 ») : *Les livraisons brûlantes* : son scooter, trois livraisons (Mairie,
   centre-ville, Saturno), jauge « Plat chaud » qui baisse avec le temps (`StepGoTo.cool_time` :
   70 s par livraison) et les bosses (sous 75 % d'état : raté) → **hachoir** (mêlée,
   rapide, puis chez Paco) et le **Cubano piquant** au stand Coco Loco (25 $, soin et
   3 minutes de sprint ; écart au plan : au Coco Loco, pas au comptoir du food truck, qui
   sert déjà le cubano gratuit quand il est à elle). **Bornes de l'Arcade Galaxia** :
   quand l'arcade est à elle et la caisse vide, « Jouer aux bornes » au comptoir ouvre
   `ArcadePanel` (jeu en pause ; flèches à gauche, Tir à droite ; clavier : flèches ou A/D,
   Espace, Échap) : **Mouettes Invaders** (`InvadersGame` : 28 mouettes qui descendent en
   zigzag et lâchent des fientes, canon à churros, trois vies, vagues de plus en plus
   rapides) et **Tío Racer** (`RacerGame` : trois voies, voitures en face de plus en plus
   vite, pesos à ramasser, un choc et c'est fini). Records `flags["record_arcade_*"]`,
   affichés sur un tableau dans la salle. Captures `--arcade[=mouettes|racer]`. 16 tests
   (`test_contracts`).

## Les Affaires : avancement

Deuxième jalon du plan « Fun » ([`PLAN_FUN.md`](PLAN_FUN.md), partie 2), lancé le 20
décembre. Changement du joueur au lancement : les business ont une **caisse à vider sur
place** (récupération), plus de versement automatique (le port garde le sien).

1. ✅ **Acheter des business, vider la caisse.** Cinq business : Taller Tío Fredo (associée,
   4 000 $, 200 $ par jour, −20 % sur le tuning), Arcade Galaxia (8 000 $, 400 $, Rue de
   l'Arcade), VHS Paradiso (12 000 $, 600 $, Rue du Vidéo-Club, receleur à 20 %), Food truck
   Cubano (5 000 $, 250 $, Grande Plage, cubano gratuit = soin complet), Discothèque Saturno
   (25 000 $, 1 200 $, centre-ville, un alibi par jour = une étoile de moins). Quatre
   nouveaux bâtiments en boîtes (`LandmarkModel`, en fin de `L.SERVICES` : seuls les
   immeubles autour d'eux ont bougé), lieux du GPS. Panneau « SE VENDE » et son prix, puis
   « ¡ DE LA CHISPA ! » en rose ; caisse remplie chaque jour à partir du lendemain de
   l'achat, plafond trois jours, toast quand les caisses se remplissent ; carte : dollar
   rose (et la caisse) ou gris barré. Capture `--affaire=<id>[,achete]`. 11 tests
   (`test_businesses`), 633 en tout.
2. ✅ **Raids des Requins, bipeur.** Un jour sur deux (pas le premier), à une heure tirée
   pour le jour (9 h à 22 h), si elle n'est pas en mission ni à plus de deux étoiles : le
   bipeur sonne (`Pager`, écran vert en haut, deux salves de bips) et les Requins (4 à 6)
   rackettent un de ses business qui a de l'argent en caisse (le plus plein, le plus
   souvent), le gérant mains en l'air. Trois minutes au moins pour y aller (plus si c'est
   loin), puis chasser la bande : prime de 300 $, caisse intacte. Trop tard, morte ou
   arrêtée : pas de « Réessayer », les Requins repartent avec la caisse et le néon reste
   éteint jusqu'au lendemain. Capture `--raid=<id>`. 7 tests (`test_business_raids`), 640 en tout.
3. ✅ **Territoires.** Douze secteurs (`L.TURFS`) : Chez Chucho (à elle), cinq aux Requins
   (ghetto, Plaza Mayor, Calle del Arcade), six aux Barracudas (port, Las Galerías, La
   Banca). Dans un secteur ennemi, trois guetteurs au coin de la rue (arme à la main, ils
   la surveillent à 14 m) ; abattus : la **guerre**, sans seconde chance : trois vagues
   (4, 5 puis 6 gars, la dernière en rafales) qui arrivent à 45-100 m, puis 45 s à tenir le
   secteur (dix secondes dehors au plus) ; gagnée : 500 $, le secteur en rose. Chaque
   secteur pris rapporte 100 $ par jour, mis de côté par Chucho (plafond trois jours),
   payés quand elle dort à la planque. Ses gars en blouson rose sur les perrons et contre
   les murs de ses secteurs ; pas de racket de ses business chez elle. Contre-attaque
   quatre jours sur dix (10 h à 23 h, à moins de 300 m d'un secteur pris, pas en mission
   ni à plus de deux étoiles) : bipeur, cinq minutes pour chasser cinq gars, sinon le
   secteur est perdu. Tout prendre : « Reine du ghetto », 5 000 $. Carte : secteurs aux
   couleurs des bandes, noms en zoomant. Capture `--turf=N[,guerre|,carte]`. 18 tests
   (`test_turf`), 658 en tout.
4. ✅ **Son équipe.** Dans ses secteurs, « Recruter » près d'un de ses gars en rose (perron,
   mur) : il la suit (deux au plus, chacun son prénom : Ramón, Yoyo, Flaco...). Ils marchent
   à côté d'elle (derrière, ou à côté quand elle a le dos au mur), rattrapent au sprint,
   reviennent hors de vue s'ils sont semés à plus de 80 m. En voiture : ils montent s'il y a
   une place (deux dans une voiture fermée, une dans une voiture ouverte, aucune sur une
   moto, un quad, un bateau ou ce qui vole ; sinon ils attendent) et descendent avec elle.
   Ils tirent sur les bandes hostiles et les policiers quand elle est recherchée (à pied et
   par la fenêtre), jamais sur un passant ; la visée automatique ne les prend jamais ; une
   balle de Requin sur deux va à l'équipier plus près du tireur qu'elle. « Reste ici /
   Suis-moi » près de l'un d'eux. Tué : perdu (« Pobre Ramón... ») ; morte ou arrêtée :
   l'équipe rentre au quartier. Pas sauvegardée. Pas encore : se mettre à couvert, les
   policiers qui les visent. Capture `--equipe=N[,voiture]`. 12 tests (`test_squad`), 670 en
   tout.
5. ✅ **L'élection du Maire Probité.** Nouveau donneur devant la mairie, après « Les vitrines
   d'Oro Puro » : « Affiches » (six panneaux publicitaires autour de la mairie en cinq
   minutes, à pied, arrêtée deux secondes devant chacun), « Le caniche » (voler la voiture
   rose de Limpio dans Les Hauts, Fifi dedans, la ramener à la mairie à plus de 80 %),
   « Bourrage d'urnes » (deux étoiles en prenant les cartons, puis l'école, la poste,
   l'église San Judas, semer la police), « Le débat » (poser une bombe sous la camionnette
   de Limpio devant la mairie sans être vue de ses trois gardes en chemise sable, 3 s,
   puis s'éloigner : elle saute 8 s plus tard ; restée à moins de 12 m : ratée). Probité
   élu : amendes de moitié à l'arrestation, zone de recherche de la police −20 %. Nouvelle
   étape `StepPlant`. Capture `--mission=offre:probite[,vue]` (les missions requises
   comptées faites). 10 tests (`test_election`), 680 en tout. Le rang « Lieutenant » était
   déjà donné à la fin de l'acte 2 : pas de promotion.
6. ✅ **Équilibrage, version 1.5.0.** Revenus comme au plan (partie 6) : business 200 à
   1 200 $ par jour (54 000 $ pour tout acheter), secteurs 100 $ par jour (1 100 $ pour les
   onze), guerre 500 $, raid 300 $, contre-attaque 200 $, Reine 5 000 $, élection 1 200 à
   3 000 $ par mission. Probité élu : l'hôpital aussi à moitié prix. Endurance
   (`--endurance=30` sans rendu) avec tous les business, deux secteurs, deux équipiers, un
   raid toutes les sept étapes et une guerre toutes les huit : 45 lieux, 13 jours de jeu,
   11 relevés en plein raid ou en pleine guerre ; aucune erreur de script, aucun nœud
   orphelin, ressources 472 → 473, objets 38 292 → 38 957 (39 431 au plus), mémoire 382 →
   421 Mo, de moins en moins vite (414 à 18 min, 418-421 les dix dernières), comme à la
   v1.4. Centre-ville sans rendu (`--bench=10`) : jeu 2,9 ms et physique 5,7 ms au calme,
   2,4 et 5,9 ms en pleine guerre avec deux équipiers (le bruit de la mesure). Version
   1.5.0 (code 21).

## Bitume : avancement

Premier jalon du plan « Fun » ([`PLAN_FUN.md`](PLAN_FUN.md)), lancé le 20 décembre avec les
choix par défaut, sauf : business en versement automatique, cascades payées en argent,
ralenti sans réglage.

1. ✅ **Score de cascades.** `StuntScore` (`world/stunt_score.gd`, nœud « Cascades » de l'île)
   suit le véhicule qu'elle conduit (pas les bateaux ni ce qui vole : `watches`). Figures
   continues (`add_points`, dans `live` tant qu'elles durent) : **drift** (`drift_rate` :
   plus de 20° entre le cap et la vitesse au-dessus de 40 km/h, 100 points par seconde à
   30°, jusqu'à ×2), **vol plané** (toutes les roues en l'air plus de 0,6 s, 50 par seconde,
   puis « atterrissage parfait » sur ses roues : la moitié en plus), **deux roues**
   (`on_two_wheels` : les deux roues d'un même côté, penchée de 12°, après 1 s), **contresens**
   (`Traffic.lane_side` : décalage depuis l'axe de l'avenue, de la route ou de la rue la plus
   proche, en travers ou dans un carrefour : rien ; plus de 1 m du mauvais côté au-dessus de
   60 km/h, après 0,5 s). Figures d'un coup (`trick`) : **frôlé** (`track_pass` : une voiture
   de la circulation, `Traffic.car_velocity` pour celles sur rails, à moins de 1,2 m entre les
   flancs à plus de 50 km/h de vitesse relative, compté à la fin du passage s'il n'y a pas eu
   de choc entre-temps ; pas deux fois la même voiture en 3 s), **entre deux flics**
   (`between` : deux `PoliceCar` de part et d'autre, centres à moins de 6,5 m), **barrage
   forcé** (à moins de 5 m du centre d'un barrage de `PoliceUnits.roadblocks`), **tonneau**
   (roulis cumulé de 0,85 tour en l'air, retombée sur les roues). Chaque nouvelle figure fait
   monter le multiplicateur (×1 à ×5, son `SoundKit` « cascade ») ; 2,5 s sans figure
   (`chain_left`, qui ne s'écoule pas tant qu'une figure dure) : encaissé (`cash_in` : points
   × multiplicateur, 1 $ pour 10 points, 1 500 $ au plus, rien sous 100 ; son « caisse »).
   Un choc casse tout : nouveau signal `Vehicle.impacted(change)` émis par `_check_impact`,
   au-delà de 5 m/s à plat (un atterrissage, vertical, ne casse rien). En mission (et dans
   les jobs et courses) : rien n'est payé, le record compte. Record
   `flags["record_cascade"]`. Affichage : `StuntHud` (enfant du HUD, au-dessus du
   compteur) : figures en cyan, « 1 240 × 3 » en jaune, « ¡ CASCADA ! +124 $ » en vert,
   « NOUVEAU RECORD ! », « ¡ CHOCADO ! » en rouge. Capture : `--combo` (berline lancée à
   90 km/h sur sa voie, combo en cours). Pas fait : les figures du jet-ski dans le même
   combo (elles restent payées à part, comme avant).
   À surveiller : `test_ambulance_picks_up_a_patient` a raté une fois dans la suite complète
   (« chargé », « repart sirène hurlante »), jamais seul (deux passages).
2. ✅ **Ralenti, arrêts sur image, caméra de saut.** `SlowMotion` (`core/slow_motion.gd`,
   statique) : seul à toucher `Engine.time_scale`. Demandes nommées (`request(id, vitesse,
   secondes réelles, priorité, cinema)`, `release`), la plus forte priorité l'emporte puis
   la plus lente ; durées en temps réel, retirées par `update()` (nœud « Ralenti » de l'île,
   `SlowMotion.Ticker`, qui tourne même en pause) ; `reset()` à la sortie de l'île et dans
   `TestSuite.cleanup`. Ralentis « de cinéma » espacés de `COOLDOWN` (4 s) et jamais par-dessus
   un autre : explosion d'une voiture à moins de 25 m d'elle (0,35 pendant 0,8 s), dernier
   gangster d'une bande qui tombe (`GangCrew.on_member_hit` : 0,3 pendant 1 s), barrage forcé
   (0,4 pendant 0,8 s). Sauts uniques et tremplins flottants passent par lui (priorité 20,
   sans limite). Menu Debug : demande `DEBUG` permanente, priorité 100. Son plus grave
   pendant un vrai ralenti (`AudioServer.playback_speed_scale`), inchangé pendant un arrêt
   sur image. Arrêts sur image (`hit_stop(ms)`, vitesse 0,05, un toutes les 0,5 s au plus) :
   choc de sa voiture au-delà de 12 m/s (`Vehicle.HIT_STOP_IMPACT`, 70 ms), coup qui porte
   (`Combat.MELEE_STOP_MS` 45 ms, 80 ms s'il tue). Caméra de saut : `CameraRig.stunt_cam`
   (de côté à 105°, plus basse, un côté au hasard ; un geste du joueur la rend), appelée par
   `StuntScore` après 1 s en l'air et jusqu'à 0,5 s après l'atterrissage ; puis elle revient
   derrière en douceur. Pas de réglage (choix du joueur). Pas de capture : à juger sur le
   téléphone.
3. ✅ **Tuning chez Fredo.** `VehicleTuning` (`vehicles/vehicle_tuning.gd`) : six pièces,
   `apply(base)` travaille sur une copie des données (le `.tres` partagé ne bouge pas).
   Moteur 1 à 3 (puissance et poussée ×1,12 / ×1,25 / ×1,4, pointe ×1,06 à ×1,2 ; 800,
   2 000, 4 500 $), pneus (route, sport, tout-terrain : on fait le tour, 300 $), freins 1 et 2
   (×1,2, ×1,45 ; 500, 1 200 $), suspension sport (plus ferme, moins de roulis) ou rehaussée
   (plus haute, plus souple ; 600 $), blindage 1 et 2 (+0,3, +0,6, plafonné à 0,85, et plus
   lourd ; 3 000, 6 000 $), hydrauliques (1 500 $). Refus : police, services, bateaux et ce qui
   vole (`refusal`), ni blindage ni hydrauliques sur deux-roues (`part_refusal`).
   `Vehicle.retune(t)` : `base_data` garde les données d'origine, `data` devient la copie
   préparée, masse et ressorts recalculés (`_apply_data_physics`, tiré de `_ready`) ;
   `model_data()` pour reconnaître le modèle (liste d'export : une copie n'a pas de
   `resource_path`). `Workshop.tune(v, pièce)` : choix suivant, payé, réplique de Fredo ; la
   revente compte les pièces (`value()`). Menu de l'atelier : bouton « Préparer » → page de six
   boutons (où en est la pièce, le choix suivant et son prix), « Partir » revient à la page
   principale. Hydrauliques : bouton « ¡ HOP ! » rose du HUD (`Vehicle.hop` : la caisse saute,
   l'avant puis l'arrière, toutes les 0,45 s, au moins deux roues au sol). `to_dict`/`from_dict`
   prêts pour le garage. Capture : `--atelier=preparer` (9 000 $, moteur 1 et pneus sport déjà
   montés, page des pièces). Une berline moteur 3 ne démarre pas beaucoup plus fort (ses roues
   patinent déjà) : la différence se fait au-delà de 70 km/h (+3 m/s au bout de 10 s).
4. ✅ **Nitro.** Septième pièce chez Fredo (`VehicleTuning.NITRO`, 2 500 $, gardée dans
   `to_dict`). `Nitro` (`vehicles/nitro.gd`, enfant « Nitro » du véhicule, mis ou retiré par
   `Vehicle.retune` → `Nitro.fit`) : trois charges, une charge pousse 2,5 s (`ACCEL` 7 m/s²
   × la masse, une force au centre : même quand les roues patinent déjà), seulement la
   moitié des roues au sol au moins, jusqu'à 1,25 × la vitesse de pointe (la poussée
   s'efface sur les derniers 15 %) ; une charge revient toutes les 20 s, une par une. Flammes
   bleues aux échappements : `CPUParticles3D` des fumées de roues (même matériau, donc
   aucune compilation : pas besoin de `ShaderWarmup`), attachées à la voiture. Souffle
   `SoundKit` « nitro » (préparé au chargement avec les bruits courts), en 3D sur la voiture.
   Champ de vision : `CameraRig.fov_kick(12°, 2,5 s)`. Bouton « NITRO ●●● » bleu du HUD (à
   gauche du bouton « Sortir », sous « ¡ HOP ! » qui y est passé aussi), « ¡ NITRO ! ●●○ »
   pendant la charge. Cascades : une figure faite sous nitro ajoute « NITRO ! » (200 points,
   une fois par charge, `Nitro.shots`). Capture : `--combo=nitro`.
5. ✅ **Garage de la planque.** `Garage` (`world/garage.gd`, nœud « GarageDeLaPlanque »,
   créé avec la planque) : anneau orange « GARAGE » sur la place de stationnement la plus
   proche de la porte de Chucho ; les places du garage sont tracées le long de la même voie
   (`curb_slots` : tous les 7 m de part et d'autre, même distance au bord de la chaussée que
   l'anneau, donc ni carrefour ni autre rue) : il n'y avait qu'une place de la ville du bon
   côté à moins de 30 m. Les places de la ville qui tombent dessus sont réservées
   (`ParkedCars.reserve`). Arrêtée sur l'anneau : « Ranger au garage (n/2) », Action → fiche
   dans `flags["garage"]` (`modele`, `couleur` en « rrggbb », `pieces` = `VehicleTuning.to_dict`,
   `etat`, `jour`, `place`), la voiture conduite disparaît et réapparaît sur sa place, frein à
   main serré, puis la partie est sauvegardée. Deux places ; plein : « Garage plein :
   agrandir (5 000 $) », Action paie et passe à quatre (`flags["garage_places"]`). Refus : police,
   bateaux, ce qui vole, services, voiture de mission, épave. Voitures présentes à moins de
   110 m, effacées au-delà de 150 m (la fiche reste). Reprise : elle roule avec à plus de 6 m de
   sa place → la fiche s'efface. Carrossier : une voiture abîmée rangée avant aujourd'hui
   est réparée quand elle réapparaît, contre la moitié du prix de Fredo
   (`overnight_price`), si elle a l'argent (message). Les bosses ne sont pas gardées, seul
   l'état (fumée, moteur). Sauvegarde : `SaveGame.VERSION` 2, `migrate` donne un garage
   vide aux parties de version 1. Capture : `--garage` (deux voitures rangées, elle sur
   l'anneau). Pas fait : une vraie porte de garage dans la façade (la laverie est étroite,
   vitrine sur toute la largeur) ; les bateaux et ce qui vole auront leur place à la villa
   (acte 4).
6. ✅ **Courses de rue la nuit, version 1.4.0.** `IslandLayout.STREET_RACES` : Carrera del
   Ghetto (QG des Requins → planque → centre-ville, 950 m, mise 100 $, niveau 0), del Puerto
   (port → planque → Palmiers, 1 230 m, 500 $, niveau 1), del Malecón (Grande Plage →
   marina, 1 190 m, 2 000 $, niveau 2). `StreetRace` (hérite de `Race`, nœuds
   « CourseDeRue1 » à 3) : parcours = itinéraire du GPS (`map.graph.route`) entre départ,
   points de passage et arrivée, une porte tous les 150 m (`build_course`), rayon 14 m ;
   ouvert de 21 h à 4 h (`is_open(DayNight.clock)` : le jour, ni bouton ni damier sur la
   carte). Grille : trois `RacerCar` (hérite de `ResponderCar`, `Traffic.add_free_car`)
   derrière la ligne, une voie de chaque côté, apparus quand elle est à moins de 140 m, partis
   au-delà de 190 m ou au lever du jour ; voitures par niveau (`RIVAL_MODELS` : familiale,
   berline, fourgon ; puis berline, 4x4, buggy moteur 2 ; puis deux Vendetta et une berline
   moteur 2, pneus sport). Bouton « Courir : mise N $ » : la mise est retirée (refusé sans
   l'argent), mission de course (`Race.compose`, allure 8 m/s + 45 s, prime 0), rivaux lancés.
   `RacerCar` : porte suivante à 15 m, vise un point fixe 18 m après la porte dans l'axe du
   tronçon (sinon nouvel itinéraire à chaque image), vitesse visée = pointe × 0,62 / 0,72 /
   0,8 selon le niveau × élastique (`band` : ±15 % à 250 m d'écart avec elle), lui cède le
   passage les 5 premières secondes (ils la percutaient sur la ligne), puis la contourne
   (`ResponderCar.yields_to_heroine`, `max_speed()` devenue redéfinissable). « POSITION 2/4 »
   en haut (`current_rank` : rivaux arrivés et plus avancés qu'elle, `progress_at`).
   Arrivée : première → 3 × la mise ; sinon rien ; meilleur temps dans
   `flags["record_rue_<n>"]`. Abandon, temps dépassé, mort : mise perdue ; les rivaux
   repartent (`leave`) et la circulation les efface. Un policier qui la voit pendant la
   course (`PoliceUnits.witnessed`) : délit `course_de_rue` (une étoile), une fois par
   course. Capture : `--rue=N[,depart]`. Pas fait : l'attroupement de spectateurs autour de
   la grille (seulement les voitures, phares allumés), le compte à rebours. Endurance de 10
   minutes (`--endurance=10`, sans rendu, 15 lieux) : aucune erreur de script, aucun nœud
   orphelin, ressources 443 → 444, objets 38 015 → 38 974, mémoire 374 → 400 Mo (comme à la
   v1.3). Version 1.4.0 (code 20).
   À surveiller (comme l'ambulance à l'étape 1) : `test_firefighters_put_out_a_bin_fire` a
   raté une fois dans la suite complète, jamais seul (deux passages) ; les deux tests des
   urgences roulent 150 s de jeu, sans doute sensibles à la charge de la machine.

## Jalon « Intérieurs » (plan « Évolution du monde », phases 3 et 4)

Choix du joueur : intérieurs **comme le plan**, sous l'île (Y = −500), base militaire à ciel
ouvert avec un bunker dessous, dans un second jalon après « Monde ». Adapté au projet : pas
de scènes `.tscn` par intérieur ni de chargement, tout est construit en code
(`InteriorKit`) au lancement, sous le bâtiment (mêmes x, z) ; la ville suit la porte
(`Interiors.surface`) pendant qu'elle est dedans.

1. ✅ **Portes et mairie.** `Interiors` (portes « Entrer : ... », fondu, `inside`,
   `surface()`), `Interior` (corps statique, lumières, gens), `InteriorPlan` (pièces,
   endroits, portes de sortie), `InteriorKit` (dalles, murs à ouvertures, escaliers,
   plafonniers, panneaux). Mairie : hall à damier, portiques, guichets, archives, salle des
   mariages, escalier double, bureau du maire et son portrait. Radar et carte : plan de
   l'étage. Ni pluie ni bruits de rue dedans ; musique et lumière d'intérieur.
2. ✅ **Musée** (`LandmarkModel.MUSEE`, ajouté en fin de `L.SERVICES`) : atrium,
   galeries, salle du Masque d'or et ses lasers, sous-sol (sécurité, réserves, quai de
   chargement = seconde porte sur la rue de derrière).
3. ✅ **École** (`EcolePlan`) : deux étages, gymnase double hauteur, labo de chimie,
   porte de service des vestiaires.
4. ✅ **Base militaire Punta Pólvora** (`LandmarkModel.BASE`, à côté de l'aérodrome, rien
   d'autre n'a bougé) : grillage double et barbelés, portail, miradors, casernement,
   armurerie, hangar 2 ; **bunker** (`BasePlan`) par le monte-charge : sas, poste de
   commandement, armurerie, dortoir, bureau du général, hangar secret au niveau −2, rampe
   qui remonte au hangar 2.
5. ✅ **Gardes et police.** `InteriorPlan.guards` → `SiteGuards` posés sur les planchers
   (`GangCrew.solid_floors`, `floor_below`) ; soldats (`&"soldat"`, `strict` : dans
   l'enceinte (`zone`), ils tirent dès qu'ils la voient). Police : agents à pied qui entrent
   (`PoliceUnits._maintain_raid` : après `RAID_DELAY` s, par la porte ou une autre),
   dehors on attend à la porte ; arrestation et tirs seulement du même côté.
6. ✅ **Missions** (`StepInterior` : porte → endroit et pourcentage → sortie ; à la prise,
   alarme et gardes) : « Nitro scolaire » (Fredo, acte 1), « Le dossier du maire »
   (Lebœuf, acte 3), « Le Masque d'or » (Chatarra, acte 3, de nuit), « Surplus de
   l'armée » (Morue, acte 3).
7. ✅ **Compteurs et mesures.** Menu Debug (F1) : ligne « Intérieur » (bâtiment, étage,
   pièce, gardes, policiers entrés), appels de dessin marqués au-delà de 350, entrée
   « Intérieur : ... » qui fait visiter les intérieurs à la suite. Corrigé en mesurant :
   la première voiture de chaque modèle qui apparaissait figeait le jeu (relire un
   maillage importé attend le fil de rendu : 430 ms sous lavapipe, partout sur l'île) ;
   tous les modèles de véhicules sont maintenant lus sous l'écran de chargement
   (`VehicleModel.preload_models`).

Mesures (`--bench=10 --new-game`, Xvfb + lavapipe, avant le jalon → après) :

| Lieu | Appels de dessin | Physique (ms) |
|---|---|---|
| Planque | 509 → 519 | 4,8 → 4,3 |
| Centre-ville | 524 → 539 | 6,7 → 6,1 |
| Aérodrome | 291 → 304 | 2,8 → 3,2 |
| Base militaire (cour) | 375 | 4,3 |
| Mairie (dedans) | 140 | 5,8 à 6,6 |
| Musée (dedans) | 148 | 6,2 à 6,7 |
| École (dedans) | 149 | 4,0 |
| Bunker | 164 | 4,4 |

Dedans, la ville ne se dessine plus (on est 500 m sous elle) : les appels de dessin
tombent à 140-164. L'objectif de 350 du plan n'est tenu qu'en intérieur et dans les
quartiers peu bâtis ; en ville, on reste autour de 500 comme à la v1.4 (mesure sous
lavapipe, sans les fusions propres au GPU du téléphone). Version 1.5.0 (code 21).

## Jalon « Monde » (plan « Évolution du monde », phases 1, 2 et mesures)

Plan du joueur du 16 décembre (« Plan d'architecture et de développement : évolution du
monde »). Ses choix : routes **ajoutées sans rien déplacer** (ronds-points, voie rapide
surélevée sur un tronçon, ruelles ; missions, boutiques et services restent où ils sont),
intérieurs **comme le plan** (sous l'île, Y = −500) mais dans un **second jalon** après ses
retours. Adapté au projet : pas de « grammaire de façades » par scène ni de kit de
`.tscn` : tout reste généré (`BuildingMassing`, `BuildingDetails` en MultiMesh), tirages
locaux, nouvelles passes en fin de générateur ; les virages en courbe existaient déjà
(Chaikin, 3 passes) ; les feux cassés et la priorité à droite aussi.

1. ✅ **Immeubles en gradins et kit architectural.** `BuildingMassing` (sel 163, avant-
   dernière passe) : retraits (`add_tier` : étage supérieur plus petit, reculé de la rue,
   ajouté en fin de `map.buildings`, `Building.base` = index du socle, `upper` = son
   empreinte sur le toit du socle), couronnements (`ROOF_PYRAMID`, `ROOF_DOME`,
   `ROOF_SPIRE`), sheds (`ROOF_SAWTOOTH`), et le kit de toits et de façades (`DETAIL_MARQUEE`
   marquise, `HVAC`, `HELIPAD`, `MAST`, `PIPES`, `CHIMNEY`, `DOCK`, `SILOS`) par quartier
   (`ZoneData`, groupe « Architecture »). Dessin dans `BuildingDetails` ; collisions des
   cheminées, silos et quais (`IslandBuilder.solid_parts`). Ni néon ni bruit de rue sur un
   étage en retrait (`base >= 0`).
2. ✅ **Ruelles et mobilier qui se renverse.** `AlleyClutter` (sel 167, hérite de
   `StreetClutter`) : bennes (3 couleurs), palettes et caisses, rampes de planches (sauts)
   dans les passages entre immeubles (`find_alleys`), selon `ZoneData.alley_clutter` et
   `alley_ramps`. `Breakables.FURNITURE` : terrasses, étals, palettes, cartons se
   renversent (`_scattered`) au lieu de bloquer la voiture.
3. ✅ **Ronds-points.** `L.ROUNDABOUTS` (m_a4, r_a1, plage_2 ; rayon 15 m, anneau
   `RING_WIDTH`) : `Junction.island`, `ring_lane()`, pas de feux ; `_build_roundabouts`
   (bordure rouge et blanche, pelouse, fleurs, fontaine, palmiers `_plant_roundabouts`).
   Circulation : `Traffic.junction_path` → `ring_curve` (on tourne l'îlot à gauche),
   `may_enter` (céder à ceux qui tournent, `RING_CAPACITY`), `RING_SPEED`. GPS :
   `RoadGraph.rings`, `around_rings`. **Boutiques et services ne bougent pas** : ils sont
   placés avec les rayons et rognures d'avant les ronds-points (`_before_rings`,
   `_plain_radius`, `_plain_trims`) — leurs tirages suivent la liste des places candidates.
4. ✅ **Voie rapide surélevée.** « Autopista del Sol » (type `voie_rapide`, `bare`,
   `elevated`), de r_c1 (bout de la Calle de las Palmas) à riche_ne (Corniche), par vr_1 à
   vr_3 : `_raise_viaduct` (hauteur libre `VIADUCT_CLEARANCE` au-dessus des routes croisées
   sur `VIADUCT_PLATEAU` m, rampes à `VIADUCT_GRADE`, palier raccourci si la rampe n'a pas
   la place), `Road.lift` = hauteur au-dessus du terrain naturel (recalculée après le
   raccord aux carrefours), `raised(i)` au-delà de `RAISED_FROM` (1,5 m ; en deçà : remblai
   aplani). Terrain non aplani sous le tablier ; `road_clearance_at` l'ignore (on marche
   dessous) ; `deck_above(x, z)` (index à part) ; rien n'est posé dessous (`_put_prop`).
   `ViaductBuilder` : tablier, parapets à bande orange, dessous, murs de soutènement sous
   `WALL_BELOW`, piles (`pillars()`, jamais sur une route), lampadaires du groupe
   `STREET_LIGHTS`. Premier essai entre m_c4 et r_a2 abandonné : l'escarpement des Hauts
   (8 m → 24 m) rendait la rampe trop raide ; puis riche_e : carrefour trop encombré pour
   une quatrième branche (feux sur la chaussée voisine).
5. ✅ **Chantiers, changements de voie, sirènes.** `Roadworks` (sel 173, dernière passe) :
   voie de droite fermée sur une avenue sur trois environ (`CHANCE`), loin des carrefours,
   des passages piétons et des voitures garées ; `map.roadworks` (`Roadworks.Site`),
   objets `cone`, `barriere` (lampe allumée la nuit), `panneau_travaux` (renversables).
   `TrafficCar.change_lane` (glisse par `offset`), `Traffic.works_ahead`, `lane_free`,
   `try_change_lane` : on se rabat à `WORKS_MERGE` m, on double un lent
   (`OVERTAKE_GAP`, `OVERTAKE_RATIO`). Sirène derrière à moins de `YIELD_RANGE` :
   `yield_time`, allure `YIELD_SPEED`, décalage `YIELD_SHIFT` vers le trottoir ; une voiture
   à sirène ne s'arrête pas derrière celles qui se rangent. Obstacles à plus de 3 m de
   hauteur ignorés (viaduc).
6. ✅ **Mesures, version 1.4.0.** Voir ci-dessous.

**Mesures** (`--bench=10`, machine de dev, rendu logiciel : comparer, pas lire) :

| Lieu | Avant le jalon | Après |
|---|---|---|
| Planque (Ghetto) | 515 appels, physique 4,7 ms, 890k triangles | 504 appels, 4,8 ms, 910k |
| Centre-ville | 532 appels, 6,0 ms, 797k | 506 appels, 5,7 ms, 830k |
| Grande Plage | 382 appels, 4,9 ms, 480k | 388 appels, 4,5 ms, 508k |
| Les Hauts (sous le viaduc) | 336 appels, 3,6 ms, 451k | 368 à 376 appels, 4,0 à 4,3 ms, 465k |

Mesurées dans la même configuration avant et après (les repères du CLAUDE.md, plus bas,
venaient d'une autre configuration). Les appels de dessin ne bougent presque pas en ville
(le kit architectural est dans les MultiMesh des détails) ; dans Les Hauts, +10 % : détails
des étages en retrait (+18), le rond-point (+5), le viaduc (+10, un seul maillage). Les
triangles augmentent de 2 à 4 %. L'objectif du plan (moins de 350 appels partout) n'est
pas tenu au centre-ville et au ghetto, mais il ne l'était pas avant le jalon non plus ; à
surveiller sur le téléphone (point 18).

## Rétro : avancement

Demandé par le joueur après la v1.1 : son plan « Refonte esthétique PS1 / Vice City »
(rendu de console des années 90, direction artistique Miami 1986). Ses choix : rendu
**hybride** (640 × 360 environ, tremblement léger, ombres en disques plus tard), rendu et
ambiance dans la même première étape, **fort contraste** entre quartiers (ghetto et port
bruts, plage et marina en pastel et néons). Adapté au projet : pas d'asset externe (ni
police, ni atlas de textures, ni sprites : tout dans les shaders), pas de copie de GTA (ni
la police Pricedown, ni le logo) ; la déformation des textures « affine » n'a presque rien
sur quoi jouer (couleurs par sommet), elle attend.

- (1/5) **Image rétro, ciel, HUD.** `RetroRenderer` (autoload, `scripts/core/retro_renderer.gd`) :
  `SubViewport` « ImageRetro » qui partage le monde de la fenêtre (`find_world_3d()`), sa
  `Camera3D` recopie à chaque image la caméra en cours de la fenêtre (`copy_camera`,
  `process_priority` 1000 : après la caméra de l'héroïne et celle du titre) ; la fenêtre ne
  dessine plus de 3D (`disable_3d`). Image affichée par un `TextureRect` en
  `TEXTURE_FILTER_NEAREST` sur un `CanvasLayer` à −100 (derrière toute l'interface), shader
  `retro_screen.gdshader` (32 niveaux par canal, Bayer 4 × 4). `Settings.retro` (Non,
  Hybride, PS1 : `HEIGHTS` 0, 360, 240 lignes ; `internal_size` garde la forme de l'écran :
  800 × 360 sur le Poco F5) ; en rétro, résolution 3D et anti-aliasing ne servent plus.
  Tremblement : globale `retro_snap` (`snap_grid` : une case de 1 pixel en hybride, 2 en
  PS1), macro `RETRO_VERTEX` à la fin de `vertex()` (`shaders/include/retro.gdshaderinc` :
  écrit toujours `POSITION`, n'arrondit pas la vue orthographique des ombres) dans les
  bâtiments, véhicules, vitres, personnages, mobilier, grillages, feux, cascade ; **pas**
  dans le terrain, les routes, le sang ni la mer (arrondis différemment, le terrain perçait
  les routes au loin). Mesures : `RetroRenderer.render_viewports()` (temps GPU et rendu des
  deux images), `describe()` dans les statistiques. Ciel : `shaders/sky.gdshader` remplace
  le `ProceduralSkyMaterial` (bande rose au-dessus de l'horizon, grand soleil rayé quand il
  est bas : `DayNight.sunset_amount`, coupé par l'horizon ; halo ; étoiles la nuit ; les
  reflets n'ont que le dégradé). `DayNight.KEYS` : huit valeurs (bande, teinte de la brume),
  brume `FOG_CLEAR` plus présente (200 à 1 400 m, 25 %), rose pâle le jour, violette la
  nuit. HUD : `UiStyle.MONEY`/`HEALTH`/`ENERGY`/`GOLD`, `retro_font()` (police du moteur
  penchée et grasse, `FontVariation`) sur les titres et les chiffres ; `WantedHud.star_color`
  (gyrophare rose et bleu), contour cyan des étoiles vides. Capture : `--retro=0|1|2`.
- (2/5) **Néons et couleurs des quartiers.** Palettes (même nombre de couleurs, les tirages
  ne bougent pas) : plage, marina et Les Hauts en pastel (flamant, lagon, citron, lavande,
  menthe) ; ghetto et port bruts (béton, rouille, sarcelle passée). `NeonSigns`
  (`world/island/neon_signs.gd`, sel 139, graine par bâtiment) : enseignes en lame au coin
  des bâtiments sur rue (au-dessus de `BLADE_BOTTOM` pour laisser les enseignes des
  boutiques, sous le toit), lettres des deux côtés ; rubans de néon sous le toit des hôtels
  (`neon_strips`, bâtiments d'au moins 9 m). `shaders/neon.gdshader` : une lettre par carré,
  police 5 × 7 dans le shader (lettre et état codés dans les UV : `u + 2 × lettre`,
  `v + 2 × état`, graine en alpha de la couleur), tubes de verre teinté le jour, allumés la
  nuit (`lights_on`, groupe STREET_LIGHTS) ; lettres qui grésillent ou mortes
  (`neon_broken` : ghetto 35 %, port 30 %). `ZoneData` : `neon_signs`, `neon_words`,
  `neon_colors`, `neon_broken`, `neon_strips`, `lamp_tint`, `palm_spots`. Flaques des
  lampadaires teintées par quartier (couleur d'instance du MultiMesh, `light_pool.gdshader`) :
  sodium orange au ghetto, au port et à l'aérodrome, rosé à la plage et à la marina. Spots
  colorés au pied des palmiers (`IslandBuilder.palm_spots`, couleurs des néons, plus petits :
  `PALM_SPOT_SCALE`).
- (3/5) **Décor des rues** (axe 1 du plan « Puerto Ghetto vivant »). `StreetClutter`
  (`world/island/street_clutter.gd`, **dernière passe** du générateur, sel 149, graine par
  vitrine, immeuble, route ou échelle) ajoute du mobilier (`IslandMap.props`, nouveaux types
  de `PropMeshes`, `StreetClutter.KINDS`) : devant les vitrines (`ZoneData.stall_chance`,
  `terrace_chance`, `kiosk_chance`) un étal de fruits sous l'auvent, une terrasse sous
  parasol délavé (`TERRACE_ROOM` devant la façade) ou des tables sous l'auvent
  (« bistrot »), un kiosque à journaux ; contre les façades des quartiers sales (`grime`)
  cartons et sacs (jamais devant une vitrine), herbes folles au pied des murs ; linge en
  façade (`ZoneData.laundry`, fil à 5 m au moins, loin des coins où sont les néons) :
  toile à part, `shaders/laundry.gdshader` (alpha de la couleur = combien ça pend, le vent
  balance d'autant, phase par instance) ; voitures sur parpaings au ghetto et au port
  (`cales`, solides, posées par `_put_prop` dans la grille d'occupation) ; au port, caisses
  de poisson, filets et pneus sur la dalle du quai, au pied des échelles. Rien sur le
  trottoir (`KEEP_OFF_WALK`), ni sur un objet, un point de scénario, une boutique, un
  bâtiment public, une pub ou une échelle (`_free`, grille de 4 m). Étals, kiosques et
  voitures sur cales ont une collision. Captures : `--near=etal`, `kiosque`, `terrasse`,
  `bistrot`, `linge`, `cales`, `caisses_poisson`... Pas fait : climatiseurs qui gouttent
  (petit effet, coûteux en particules : plus tard s'il manque).
- (4/5) **Ombres en disques, feux la nuit, explosions, reflets.** `BlobShadow`
  (`world/blob_shadow.gd`, `shaders/blob_shadow.gdshader` : disque en trois paliers, plus
  pâle la nuit) sous les personnages (`CharacterVisual.blob`, sauf ceux qui n'ont pas
  d'ombre portée : chauffeurs de la circulation ; caché au volant, à moto, à la nage :
  `NO_BLOB_POSES`) et sous les voitures et deux-roues (`Vehicle.blob`) ; en rendu rétro il
  remplace leur ombre portée (`BlobShadow.set_enabled`, appelé par
  `RetroRenderer.apply_settings`, rend le réglage d'origine sans rétro). `CarLights`
  (`vehicles/car_lights.gd`, `shaders/car_lights.gdshader`, un maillage par modèle) : halos
  des phares et des feux arrière tournés vers la caméra (plus forts vus de face, en
  paliers), traînées rouges qui s'allongent avec la vitesse (`trail_for`, huit paliers : un
  envoi au rendu par palier) ; caché quand les feux sont éteints (pas d'appel de dessin de
  jour). Explosions : boule de feu en gros pixels (`shaders/fireball.gdshader`, 18 pixels
  de côté, jaune, orange, rouge puis fumée trouée ; `Explosion.fireball`, 1,6 s). Reflets
  peints : bandes claires en biais et haut de vitre plus clair sur les fenêtres des
  immeubles (`building.gdshader`, rose le jour, violet la nuit) et sur les vitres des
  voitures et des vitrines (`glass.gdshader`). `ShaderWarmup` (`world/shader_warmup.gd`) :
  ces shaders sont dessinés sous l'écran de chargement (pas de compilation en jeu). Coût :
  522 appels de dessin au centre-ville à midi (508 avant ; 535 sans le rendu rétro, avec
  les ombres portées).
- (5/5) **Musique synthwave, autoradio, version 1.2.0.** `MusicSynth.SONGS` : `octave`
  (basse grave, aiguë, grave, aiguë en croches au calme, en doubles-croches en mission),
  `gated` (caisse claire accentuée à réverbération coupée net à 0,28 s : `_gated_snare`),
  `duck` (nappe rendue à part et creusée après chaque grosse caisse : `_mix_ducked`,
  « pompage »). Autoradio : `SoundKit` « radio » (souffle en bande, craquements, sifflement
  qui glisse, `RADIO_TIME` 0,7 s) joué par `MusicDirector._on_vehicle_entered` (voitures
  fermées seulement : `radio_in`) ; la musique s'efface le temps du grésillement puis
  reprend d'un endroit au hasard de la boucle. Version 1.2.0 (code 18).

## Jalon « Vie » (plan « Puerto Ghetto vivant », après Rétro)

Second plan du joueur (12 décembre). Ses choix : animations **par le shader actuel** (pas
de squelette : pas de pieds posés sur les marches), services **camion poubelle, pompiers,
ambulance, bagarres avec la police**, plus des **événements au hasard sur la carte qui
racontent de petites histoires** ; véhicules de service **volables, avec petits boulots**
(comme le taxi). Adapté au projet : pas de navmesh ni de `NavigationAgent3D` (l'île est
générée ; les passants gardent les trottoirs et les points existants), pas de `.tscn` par
personnage, pas de `SoftBody3D` ni d'`OmniLight3D` par néon.

1. ✅ **Marisol plus vivante.** `PlayerIdle` (`actors/player_idle.gd`, appelé par
   `Player._animate`) : immobile `IDLE_DELAY` (5 s), une attente à la fois (`ACTIONS` :
   poses 20 à 23 du shader, mains sur les hanches, s'évente (au chaud : `hot()`), regarde
   autour la main en visière, ajuste son haut), pauses entre deux ; un passant tranquille à
   moins de `GREET_RANGE` : elle se tourne et le salue (pose 24 `WAVE`), il s'arrête et
   répond (`Pedestrian.can_greet`/`greet`), un salut toutes les `GREET_COOLDOWN` s.
   Inclinaison dans les virages (vitesse de rotation × vitesse, `MAX_LEAN`) et épaules
   rentrées à deux passants ou plus à moins de `CROWD_RADIUS` : nouvel uniform d'instance
   `body` de `character.gdshader` (`CharacterVisual.set_body`, envoyé s'il change).
   Inertie plus douce : `ground_acceleration` 24 (35), `ground_deceleration` 30 (45),
   `turn_sharpness` 10 (14). Pas fait : la main contre un mur (il faudrait trouver le mur
   et son côté ; à voir si ça manque).
2. ✅ **La vie des trottoirs.** `StreetLife` (`island/street_life.gd`, hérite de
   `StreetClutter` pour sa grille d'obstacles, passe juste après, sel 151, graine par route
   ou par immeuble) : groupes de deux à quatre qui discutent (points `groupe`, pose TALK,
   tournés vers le centre), tables de dominos sur touret de câble (objet `dominos`, quatre
   points assis), perrons de béton contre les façades (objet `perron`, un ou deux assis),
   gens adossés au mur (point `mur`, nouvelle pose 25 `LEAN_WALL` : bras croisés, un pied
   contre la façade), boombox sur caisse de lait avec deux danseurs (objet `boombox`, pose
   DANCE). Jamais sur le trottoir ni devant une boutique, rue bien devant (`_faces_street`).
   Probabilités par quartier : `ZoneData.talk_groups`, `domino_tables`, `stoops`,
   `wall_leaners`, `boomboxes` (ghetto plein, marina presque rien). La pluie vide groupes,
   dominos, perrons et boombox (`RAIN_SHY_POINTS`). Musique : `Boomboxes` (une source 3D sur
   la boombox la plus proche à moins de 38 m, de 9 h à 23 h, pas sous la pluie) joue la
   boucle « salsa » de `MusicSynth` (`EXTRA`, calculée dans un fil par `MusicDirector`).
   Environ 340 points de groupes, 16 tables, 110 perrons, 75 murs, 8 boombox. 447 appels de
   dessin à la planque (428 avant).
3. ✅ **Camion poubelle.** Pas de Blender dans l'environnement de travail : modèle en boîtes
   dans `VehicleModel` (`body_style` `garbage` : caisse à nervures, bande orange, marchepieds,
   trémie arrière à part, nœud « Benne », lettrage « LIMPIEZA MUNICIPAL ») ; à refaire dans
   Blender plus tard si le joueur veut (`models/vehicles/basurero.glb` serait pris tout seul).
   Véhicules des services à part (`VehicleCatalog.SERVICE_PATHS`, `VehicleData.is_service()`,
   `is_emergency()` : gyrophare et lettrage) : `basurero`, et déjà `bomba_furiosa` et
   `ambulancia_milagro` (étape 4) ; ni garés, ni à l'export, au menu Debug. `GarbageRound`
   (nœud « Eboueurs ») : un camion de 6 h à 20 h, sur les avenues et rues, entre 70 et 160 m
   d'elle hors de vue, un autre 45 s après sa disparition. `GarbageCar` (hérite de
   `TrafficCar`, sur rails) : arrêt tous les 45 à 85 m (`TrafficCar.stop_gap`, jamais dans un
   carrefour), un à trois sacs posés sur le trottoir à 35 m avant, deux éboueurs (tenue
   `eboueur`) qui descendent du marchepied, ramassent (pose COWER), jettent (WAVE), remontent ;
   la trémie se lève et le compacteur geint (`SoundKit` « compacteur », 2,4 s). Volé ou cogné :
   chauffeur et éboueurs s'enfuient (`release_crew`). Tenues `pompier` et `ambulancier`
   ajoutées pour l'étape 4. Capture : `--eboueurs`. Passants installés plafonnés à
   `Pedestrians.MAX_SEATED` (22) : les points de l'étape 2 vidaient les trottoirs du centre.
4. ✅ **Urgences.** `Emergencies` (`world/emergencies/`, nœud « Urgences ») : toutes les 70
   à 160 s, une urgence entre 40 et 90 m d'elle, hors de sa vue (`Incident`, posée là, ses
   personnages en `CharacterVisual` du monde) : **feu** (`FireIncident` : poubelle qui flambe,
   ou l'épave d'une voiture qui a sauté, la sienne comprise : `EventBus.vehicle_exploded`),
   **malaise** (`MedicalIncident` : quelqu'un à terre, un témoin au téléphone ; aussi, une
   fois sur deux, un passant qu'elle a tué), **contrôle de police** (`ArrestIncident` : sur un
   point « mur » ou « perron », voiture de patrouille garée de travers gyrophares allumés
   (`Vehicle.set_beacons`), suspect mains en l'air contre le mur, il détale, l'agent le
   rattrape, mêlée, tout le monde en voiture ; une réplique s'affiche si elle est tout près ;
   un coup de feu à 30 m et chacun s'enfuit ; jamais quand elle est recherchée). Secours :
   `ResponderCar` (hérite de `TrafficCar`, en physique, itinéraire du GPS comme la police,
   sirène, pile devant elle, se gare à 12 m) part de 110 à 190 m 5 s après l'appel ;
   pompiers (tenue `pompier`) : deux lances (gouttes en `CPUParticles3D`), le feu faiblit
   en 7 s, fumée blanche, ils remballent ; ambulanciers : civière, à genoux, la victime
   passe sur la civière (le vrai passant disparaît), chargée, départ sirène hurlante.
   Camion de pompiers « Bomba Furiosa » et ambulance « Ambulancia Milagro » en boîtes
   (pas de Blender ici) ; volables (l'équipe s'enfuit). Capture :
   `--urgence=feu|malaise|bagarre` (devant elle, elle regarde depuis le trottoir).
5. ✅ **Histoires et petits boulots.** `StreetStory` (`world/emergencies/`, hérite
   d'`Incident`, sans secours) : toutes les 80 à 170 s, une petite scène sur un trottoir hors
   de sa vue (deux au plus) : **voleur** (une dame se fait arracher son sac quand elle
   approche ; le voleur détale, vrai passant ; abattu, le sac tombe : 60 à 150 $),
   **montres** (vendeur de « Rolux » en imperméable : rester 2,5 s devant lui coûte 20 $,
   il file ; le rattraper rend l'argent), **mariage** (les mariés, quatre invités qui
   dansent), **prédicateur** (frère Ezequiel sur sa caisse, la fin du monde pour 1987),
   **tournage** d'une télénovela (réalisateur, caméra sur trépied) ; pas de mariage ni de
   tournage la nuit ; répliques en bulles à moins de 24 m ; un coup de feu à côté et tout
   le monde s'enfuit (`Incident.disturb`). Petits boulots (bouton du HUD, comme le taxi) :
   **ambulancière** (un blessé allongé à charger, puis l'hôpital San Judas au chrono ;
   `Jobs.hospital_curb`) et **pompière** (`StepExtinguish` : une à trois poubelles en feu,
   arrêtée à moins de 16 m la lance du toit l'éteint en 6 s, le feu reprend si elle s'en va ;
   chrono) ; sirène allumée pendant le service. Records `record_ambulance`,
   `record_pompier`. Captures : `--urgence=voleur|montres|mariage|predicateur|tournage`,
   `--job=ambulance|pompier`.
6. ✅ **Sons de la rue, mesures, version 1.3.0.** `StreetSounds` (`life/street_sounds.gd`,
   nœud « BruitsDeRue », trois lecteurs en tout, déplacés vers ce qui est le plus près
   d'elle) : la boucle « salsa » derrière une façade sur cinq des quartiers à néons
   (`WINDOW_SHARE`, sel 157, à l'étage, de 18 h 30 à 2 h 30, filtrée à 650 Hz : on
   l'entend à travers la vitre) ; le bourdonnement des néons la nuit (`SoundKit` « neon » :
   120 Hz et harmoniques, grésillements ; plus fort sur une enseigne qui grésille) ; une
   sirène au loin toutes les 70 à 160 s, la nuit en ville, quand elle n'est pas recherchée.
   Endurance de 12 minutes (`--endurance=12`, sans rendu, 18 lieux, toutes les météos,
   véhicules de service compris) : aucune erreur de script, aucun nœud orphelin,
   ressources stables (435 → 436), objets 37 959 → 38 184 ; mémoire 372 → 397 Mo, de moins
   en moins vite (392, 392, 396, 395, 397 les cinq dernières minutes), comme au J6 (réserve
   de passants, urgences et histoires qui se remplissent). Version 1.3.0 (code 19).

## À tester sur le téléphone (Cabines et fusion, version 1.6.0)

Les numéros servent pour répondre (« 4 : trop dur »...). Commandes de Debug utiles (F1 ou le
bouton Debug) : téléporter aux lieux, argent, recherche ; les captures `--cabine`,
`--cassettes=N`, `--arcade` sont pour le PC.

**La fusion**

1. Le bas des bâtiments n'est plus masqué : maisons et immeubles sans boutique ont des
   fenêtres au rez-de-chaussée, les immeubles à boutiques gardent leur pied sombre.
2. Tours en gradins, ruelles, ronds-points, voie rapide, intérieurs (mairie, musée, école,
   base) sont là ; les business (arcade, vidéo-club, food truck, Saturno) aussi, et à
   leur place.
3. La partie se garde à la mise à jour (argent, missions, business, territoires) ; les
   cassettes et flamants ont changé de place.

**Cabines qui sonnent et collection**

4. Une cabine sonne de temps en temps en passant : trop souvent, pas assez ? Les défis
   (batte, fusil à pompe, démolition, chemise jaune, porcelaine, contre la montre, flics) :
   trop durs, trop faciles ?
5. Cassettes : visibles de loin ? Les places difficiles (toit de l'hôpital, sous le ponton,
   sommet du volcan) sont-elles atteignables ? Les chansons de l'autoradio (bouton
   « RADIO »).
6. Flamants de Don Fortuna : se cassent-ils bien à pied et en voiture ? La vengeance au
   quarantième et le pistolet plaqué or.

**Carnet et triche**

7. Carnet (menu pause) : pourcentage et compteurs crédibles ?
8. Cadran d'une cabine : 555-PLUIE, 555-TANK, 555-FLAMANT, 555-PIOU, 555-ZEN.

**Donneurs annexes**

9. Mamie Paulette (haie, chat, club de bridge) et le rouleau à pâtisserie, le fusil de
   chasse.
10. Le Prophète (conserves, bétonnière, bûchers) et les cocktails Molotov.
11. Le Pêcheur (dynamite au bout des pontons, dauphin en jet-ski, coffres au fond) et le
    fusil-harpon sous l'eau.
12. Le Caddie (tournée du golf sans renverser personne, mauvais payeurs au Fer 7, défense
    du club-house) et les balles de golf explosives.
13. Le Notaire : Rick Sueur sur la promenade (le retrouver, le rattraper) ; l'hélicoptère
    doré (a-t-on le temps de l'abattre ? au pistolet, au fusil, à la roquette ?) ; le dîner
    du critique (2 min 30 : assez ?).
14. Doña Pilar : les plats refroidissent-ils trop vite (70 s par livraison) ? Le scooter
    trop fragile (75 %) ? Le hachoir, le Cubano piquant au Coco Loco.

**Arcade**

15. « Jouer aux bornes » à l'Arcade Galaxia (à elle, caisse vidée) : Mouettes Invaders et
    Tío Racer jouables au pouce ? Trop durs, trop faciles ? Le tableau des records dans la
    salle.

**Version**

16. L'écran titre affiche 1.6.0, la mise à jour s'installe par-dessus.
17. Images/s au centre-ville, au port, sur le viaduc et à la plage ; 30 min sans plantage.

## À tester sur le téléphone (Les Affaires, version 1.5.0)

Les numéros servent pour répondre (« 4 : trop dur »...). Commandes de Debug utiles :
téléporter, heure, argent. Pour faire passer les jours : dormir à la planque.

**Business (étapes 1 et 2)**

1. Les quatre nouveaux bâtiments (Arcade Galaxia, VHS Paradiso, Discothèque Saturno au
   centre-ville, Food truck Cubano à la Grande Plage) : se trouvent-ils facilement (GPS,
   carte) ? Panneaux « SE VENDE » lisibles, ni trop grands ni trop petits ?
2. Acheter un business (de l'argent par le menu Debug), dormir, revenir : la caisse s'est
   remplie ? Le toast « Tes affaires ont rempli leurs caisses » et le dollar rose sur la carte
   (avec la somme) aident-ils à savoir où passer ?
3. Les avantages : tuning moins cher chez Fredo, receleur à 20 % au vidéo-club, cubano
   gratuit (soin), alibi au Saturno (une étoile de moins). Utiles ? Trop forts ?
4. Un raid (à partir du jour 2, un jour sur deux, entre 9 h et 22 h, s'il y a de l'argent en
   caisse) : le bipeur s'entend et se lit ? Trois minutes suffisent pour arriver ? Perdre la
   caisse et le néon éteint : juste ou trop punitif ?

**Territoires (étape 3)**

5. Carte : les secteurs colorés (bleu, turquoise, rose) se lisent sans gêner le reste ?
6. Les trois guetteurs au coin d'un secteur ennemi : se repèrent-ils ? Les abattre lance la
   guerre : trois vagues puis 45 s à tenir. Difficulté (seule, puis avec l'équipe) ?
7. Après une guerre gagnée : ses gars en rose sur les perrons et contre les murs, Chucho qui
   paie la part des quartiers en dormant. Ça se remarque ?
8. Une contre-attaque (bipeur, cinq minutes) : arrive-t-elle trop souvent, ou jamais ?

**Équipe (étape 4)**

9. « Recruter » un de ses gars en rose : il suit bien (à pied, en courant, dans les
   escaliers, sans se coincer dans les murs) ? Revient-il quand il est semé ?
10. En voiture : ils montent et descendent avec elle ? Ils tirent par la fenêtre ?
11. Dans une fusillade : ils aident vraiment ? Ils meurent trop vite, ou jamais ? « Reste
    ici / Suis-moi » pratique ?

**Élection (étape 5)**

12. Le Maire Probité devant la mairie (après « Les vitrines d'Oro Puro ») : « Affiches » en
    cinq minutes, trop court, trop long ? Les panneaux se trouvent (repère, radar) ?
13. « Le caniche » : ramener la voiture rose à plus de 80 % : faisable ?
14. « Bourrage d'urnes » à deux étoiles et « Le débat » (bombe sans être vue, s'éloigner
    avant l'explosion) : clairs ? Les gardes en chemise sable te voient trop tôt ?
15. Après l'élection : amendes et hôpital à moitié prix, la police perd ta trace plus vite.
    Ça se sent ?
16. Fluidité : une guerre de territoire avec l'équipe au centre-ville, à 60 images par
    seconde ?

## À tester sur le téléphone (Bitume, version 1.4.0)

Les numéros servent pour répondre (« 4 : trop lent »...). Commandes de Debug utiles :
téléporter, heure, argent.

**Cascades (étapes 1 et 2)**

1. Rouler 10 minutes sans mission en cherchant les figures : drift, saut, deux roues,
   contresens, frôler les voitures. Est-ce que ça rapporte assez (ou trop) ? Les textes
   au-dessus du compteur se lisent-ils en roulant ?
2. « ENTRE DEUX FLICS » et « BARRAGE FORCÉ » pendant une poursuite : arrivent-ils de temps en
   temps, ou jamais ?
3. Un choc qui casse le combo (« ¡ CHOCADO ! ») : juste, ou trop sévère (petits frottements) ?
4. Ralentis (voiture qui saute à côté, dernier gangster, barrage forcé) et petits arrêts sur
   image aux gros chocs et aux coups de poing : agréables, trop fréquents, trop longs ?
5. Caméra de côté pendant les grands sauts (tremplins du volcan) : spectaculaire ou gênante ?

**Tuning et nitro (étapes 3 et 4)**

6. Chez Fredo, « Préparer » : la page des sept pièces tient-elle sur l'écran, les prix se
   lisent-ils ? Les répliques de Fredo font-elles sourire ?
7. Moteur 3, freins, suspension sport : la différence se sent-elle au volant ? Pneus
   tout-terrain sur la plage et au volcan ?
8. Hydrauliques : le bouton « ¡ HOP ! » fait-il bien sauter la voiture ?
9. Nitro : poussée, flammes bleues, souffle, champ de vision ; une charge aide-t-elle à semer
   la police ? Le bouton gêne-t-il un autre bouton ?

**Garage (étape 5)**

10. Devant la planque, l'anneau orange « GARAGE » : ranger une voiture préparée, dormir,
    revenir le lendemain : même couleur, mêmes pièces ? Les voitures sont-elles bien garées
    le long du trottoir (pas au milieu de la route) ?
11. Garage plein : l'agrandissement à 5 000 $ ; une voiture abîmée réparée le lendemain
    (message du cousin de Chucho) ?

**Courses de rue (étape 6)**

12. La nuit, les damiers sur la carte et les trois voitures sur la grille, phares allumés ;
    « Courir : mise N $ » au départ.
13. Les rivaux : trop forts, trop faibles, trop collants ? La course du Malecón (2 000 $)
    se gagne-t-elle sans tuning ? avec ?
14. « POSITION 2/4 » : juste pendant toute la course ? Les rivaux se coincent-ils quelque part ?
15. Une étoile quand un flic voit passer la course : trop souvent ?
16. Images/s pendant une course de nuit (trois rivaux en physique) et après 20 minutes.

## À tester sur le téléphone (Intérieurs, version 1.5.0)

Les numéros servent pour répondre. Commandes de Debug utiles (F1 ou le bouton Debug) :
« Intérieur : ... » entre directement dans le bâtiment suivant ; téléporter à « Mairie »,
« Musée d'Art et d'Histoire », « École », « Base militaire Punta Pólvora ».

**Entrer et sortir**

1. Devant la mairie, le musée, l'école : « Entrer : ... », fondu au noir, on est dedans ;
   « Sortir » à la porte ramène dehors, face à la rue. Pas de chute, pas de mur dans le
   dos.
2. Les secondes portes : quai de chargement du musée (rue de derrière), porte de service
   des vestiaires de l'école, rampe du hangar secret du bunker (sort au hangar 2 de la
   cour). On ressort bien là où on pense.
3. Le radar et la carte montrent le plan de l'étage, le nom de la pièce et les portes ;
   changer d'étage (escaliers de la mairie, de l'école, du musée, grand escalier du
   bunker) change le plan.
4. Dedans : lumière correcte de jour comme de nuit, ni pluie ni bruit de rue ; dehors, la
   rue devant la porte a continué de vivre.

**Les bâtiments**

5. Mairie : hall à damier, portiques, archives, salle des mariages, escalier double,
   bureau du maire. Musée : atrium, galeries, lasers du Masque d'or, sous-sol. École :
   couloir des casiers, cantine, gymnase, labo de chimie à l'étage. Quelque chose de raté
   (objet qui flotte, porte murée, pièce vide) ?
6. La base militaire à côté de l'aérodrome : grillage, barbelés, miradors, portail,
   hangar 2 ; le monte-charge au milieu de la cour descend au bunker (sas, poste de
   commandement, armurerie, dortoir, bureau du général, hangar secret et son prototype).
7. Images/s dedans (devraient être meilleures que dehors) et dans la cour de la base.

**Gardes et police**

8. Les vigiles de la mairie, du musée et de l'école : arme à la main près d'eux, ou un
   délit sous leur nez, et ils tirent ; sinon ils la laissent passer.
9. La base : dans la rue devant, les soldats la laissent tranquille ; dès qu'elle passe
   le grillage (ou saute dedans) et qu'ils la voient, ils tirent, miradors compris. Pareil
   dans le bunker. Trop dur ? Pas assez ?
10. Recherchée, entrer dans un bâtiment : les voitures attendent dehors, et quelques
    secondes plus tard « La police entre dans le bâtiment ! », des agents à pied la
    cherchent dedans (plus nombreux avec les étoiles). Ressortir par l'autre porte pour
    leur échapper.
11. Plus jamais arrêtée de l'intérieur par un agent resté sur le trottoir.

**Missions**

12. « Nitro scolaire » (Tío Fredo, acte 1) : les bonbonnes du labo de l'école, à ramener
    au garage.
13. « Le dossier du maire » (Commissaire Lebœuf, acte 3) : le coffre derrière le portrait,
    à l'étage de la mairie.
14. « Le Masque d'or » (Don Chatarra, acte 3, la nuit) : les lasers, le socle, sortie par
    l'entrée ou le quai, puis la casse.
15. « Surplus de l'armée » (Capitaine Morue, acte 3) : la cour sous le feu, l'armurerie du
    bunker, sortie par le monte-charge ou la rampe, livraison au port.
16. Dans chacune : le repère mène à la porte, puis à l'endroit (avec un pourcentage), puis
    à la sortie ; à la prise, alarme et étoiles.

**Debug et version**

17. Menu Debug : la ligne « Intérieur » (bâtiment, étage, pièce, gardes, policiers), et
    les appels de dessin marqués « (> 350) » quand ils dépassent.
18. Plus de petit gel quand une voiture d'un modèle pas encore vu apparaît (en roulant
    vers un nouveau quartier, ou devant le musée). Le chargement de l'île n'est pas
    sensiblement plus long.
19. L'écran titre affiche 1.5.0 ; la mise à jour garde la partie.

## À tester sur le téléphone (Monde, version 1.4.0)

Les numéros servent pour répondre (« 4 : trop raide »...). Commandes de Debug utiles :
téléporter (« Les Hauts » est juste sous le viaduc, « Grande Plage » à 100 m d'un
rond-point), heure.

**Immeubles et ruelles (Monde 1 et 2)**

1. Au centre-ville et sur le front de mer : des tours en gradins (étages en retrait),
   pyramides, dômes et flèches sur les plus hautes, marquises au-dessus des entrées,
   climatiseurs, hélistations et antennes sur les toits. Ça fait plus « ville » ? Une
   silhouette ratée (étage qui flotte, flèche démesurée) ?
2. Au port et à l'aérodrome : toits en sheds, tuyaux, cheminées, silos, quais de
   chargement ; on se cogne dans les cheminées et les silos.
3. Dans les passages entre les immeubles (ghetto, port surtout) : bennes, palettes, et
   parfois une rampe de planches pour sauter. Trop chargé, ou pas assez ?
4. Foncer dans une terrasse, un étal, des palettes ou des cartons : ils se renversent et la
   voiture passe (au lieu de s'arrêter net).

**Ronds-points (Monde 3)**

5. Les trois ronds-points (sur l'Avenida entre les Palmiers et Les Hauts, à l'entrée des
   Hauts, sur le front de mer de la Grande Plage) : fontaine, fleurs, palmiers ; de nuit
   aussi.
6. La circulation en fait le tour dans le bon sens (l'îlot à gauche), cède le passage à
   ceux qui tournent, ressort sans couper l'îlot ; pas de bouchon qui dure.
7. Le GPS fait le tour (la ligne contourne l'îlot) ; on peut monter sur la pelouse en
   voiture sans rester coincée.
8. Boutiques, services et donneurs de missions sont toujours à leur place (Poste,
   déchetterie, bijouterie, Plaza Las Palmeras...).

**Voie rapide (Monde 4)**

9. L'« Autopista del Sol » (téléporter « Les Hauts », elle passe au-dessus) : rampes, piles,
   parapets, lampadaires allumés la nuit. Belle à voir de loin, d'en dessous, en
   hélicoptère ?
10. La prendre à fond en voiture et à moto : la rampe n'est pas trop raide, pas de marche
    au bout du tablier, les parapets retiennent ; sauter du viaduc fait mal.
11. Passer dessous (Avenida) en voiture et à pied, et marcher sur le terrain sous le
    tablier : rien de bizarre (passants qui volent, voitures qui freinent pour rien).
12. Les voitures de la circulation y roulent plus vite ; la police y poursuit ; le GPS la
    prend entre le golf et la Corniche du nord-est.

**Circulation (Monde 5)**

13. Les chantiers (Avenida au ghetto et aux Palmiers, front de mer près de la marina) :
    panneau triangulaire, cônes en biseau, barrières rayées, lampe orange la nuit ;
    foncer dedans renverse barrières et panneau.
14. Les voitures se rabattent sur l'autre voie avant le chantier (en glissant, pas d'un
    coup) et ne passent pas dans les cônes ; si l'autre voie est prise, elles attendent.
15. Sur les avenues, une voiture plus rapide double une lente. Trop souvent ? Des
    queues de poisson ?
16. Devant une sirène (service d'ambulancière ou de pompière, police qui poursuit) : les
    voitures devant ralentissent et se rangent à droite, puis repartent.

**Version**

17. L'écran titre affiche 1.4.0, la mise à jour s'installe par-dessus et garde la partie
    (la planque, l'argent, les missions faites).
18. Images/s au centre-ville, au port et sur le viaduc ; une session de 30 min sans
    plantage ni ralentissement qui s'installe.

## À tester sur le téléphone (Rétro et Vie, version 1.3.0)

Une seule liste pour les deux plans (Rétro 1 à 5, Vie 1 à 6). Les numéros servent pour
répondre (« 7 : trop fort »...). Commandes de Debug utiles : téléporter, heure, météo.

**Rendu rétro (Réglages, « Rétro »)**

1. Images/s en Hybride (affichage des statistiques : « rétro 800×360 », temps GPU) au
   ghetto, au centre-ville de jour et la nuit sur le front de mer ; chaleur après 20 min.
2. Lisibilité en Hybride (passants, voitures, panneaux au loin) ; le mode PS1 est-il
   jouable ? « Rétro : Non » rend-il exactement l'ancien rendu (avec les vraies ombres) ?
3. Tremblement des bâtiments et voitures quand la caméra tourne, et tramage du ciel (grain
   fin plutôt que des bandes) : agréable ou fatigant ?
4. Coucher de soleil (17 h 30 à 18 h, face à l'ouest) : grand soleil rayé, bande rose ; nuit
   violette et étoiles ; brume rose le jour, trop forte ?
5. HUD : argent vert fluo, vie rose, heure dorée, italique gras, étoiles rose et bleu ;
   lisible en plein soleil ?
6. Néons la nuit (HOTEL, CLUB, DISCO... au front de mer, au centre, à la marina ; BODEGA,
   TACOS fatigués au ghetto, lettres qui grésillent) ; lampadaires orange sodium au ghetto,
   rosés en bord de mer ; spots colorés au pied des palmiers.
7. Couleurs de jour : pastel à la plage, à la marina, dans Les Hauts ; béton et rouille au
   ghetto et au port. Contraste assez fort ?
8. Décor : cartons, herbes, linge qui bouge au vent, voitures sur parpaings au ghetto ;
   étals, terrasses, kiosques devant les boutiques ; caisses de poisson au port. On passe
   toujours sur le trottoir, aucune porte bloquée ?
9. Ombres en disques sous les personnages et les voitures ; la nuit, halos des phares et
   traînées rouges à vive allure ; explosion en gros pixels sans saccade ; reflets peints
   sur les vitres.
10. Musique synthwave (au calme, en mission, en poursuite) et grésillement de l'autoradio en
    montant en voiture (pas à moto, en bateau ni en avion). Trop forte, répétitive ?

**Marisol et les passants**

11. Lâcher le joystick 5 s : mains sur les hanches, s'évente (de jour), regarde autour,
    ajuste son haut. Naturel ? Trop souvent ?
12. Immobile près d'un passant qui se promène : elle le salue, il répond.
13. En courant : elle penche dans les virages, rentre les épaules dans la foule ; départs et
    arrêts plus doux, toujours assez nerveuse ?
14. Groupes qui discutent sur les trottoirs ; dominos (ghetto, port) ; assis sur les perrons,
    adossés aux murs ; personne devant une porte de boutique.
15. Boombox : deux danseurs et de la salsa en s'approchant (le jour) ; sous la pluie, tout ce
    monde rentre ; le centre-ville garde assez de gens qui marchent ?

**Services et urgences**

16. Camion poubelle (le jour, en ville) : arrêts, deux éboueurs ramassent et jettent les
    sacs, la benne se lève et grince. Le voler : tout le monde s'enfuit ; il est lourd.
17. Feu de poubelle : le camion de pompiers arrive sirène hurlante, deux lances, fumée
    blanche. Faire sauter une voiture : les pompiers viennent éteindre l'épave.
18. Malaise : quelqu'un à terre, un témoin au téléphone ; l'ambulance, la civière, départ en
    trombe. Un passant abattu : l'ambulance vient parfois le chercher.
19. Contrôle de police contre un mur : le suspect détale, se fait plaquer, tout le monde
    monte. Tirer à côté : tout le monde s'enfuit.
20. Les secours freinent devant elle au lieu de l'écraser ? Ils se volent (l'équipe fuit) ?
21. Fréquence des urgences (une toutes les 1 à 3 minutes) : trop, pas assez ?

**Histoires et petits boulots**

22. Vol de sac : en s'approchant, la dame crie, le voleur détale ; l'abattre fait tomber le
    sac (60 à 150 $).
23. Vendeur de « Rolux » : rester devant lui coûte 20 $ et il file ; le rattraper rend
    l'argent.
24. Mariage qui danse (le jour), frère Ezequiel sur sa caisse, tournage d'une télénovela
    (le jour) : les répliques font-elles sourire ? Fréquence des histoires ?
25. Ambulancière : au volant de l'ambulance, « Ambulancière » ; charger le blessé allongé,
    l'hôpital au chrono, sirène ; « Fin du service » coupe la sirène.
26. Pompière : au volant du camion, « Pompière » ; arrêtée près de la poubelle en feu, la
    lance du toit arrose et le feu baisse ; partir : il reprend.

**Sons de la rue (Vie 6)**

27. Le soir (après 18 h 30) au centre-ville, au front de mer, à la marina : de la musique
    latine étouffée derrière certaines fenêtres en passant devant. Trop fort, trop rare ?
28. La nuit, tout près d'une enseigne : le bourdonnement du néon (plus fort si elle
    grésille). Gênant ?
29. La nuit en ville, sans être recherchée : une sirène au loin de temps en temps.

**Version**

30. L'écran titre affiche 1.3.0, la mise à jour s'installe par-dessus et garde la partie.
31. Une longue session (30 min) : pas de plantage, pas de ralentissement qui s'installe.

## v1.1 « Armes lourdes » : avancement

Demandé par le joueur après la v1.0.6 (« ajoute quelques armes de destruction massive ») ;
ses choix : les quatre armes proposées, vendues très cher chez Paco et débloquées par des
missions, la police réagit comme aux autres armes (seuls les morts comptent en plus),
destruction des véhicules, des gens, du mobilier, et traces noires au sol.

- (1/3) Grenades et lance-roquettes. `WeaponData` : `projectile` (`&"roquette"`,
  `&"grenade"`), `projectile_speed`, `blast_radius`, `ammo_word`. `Projectile` : rayon de
  l'ancienne position à la nouvelle à chaque image de physique ; la roquette explose au
  premier obstacle (décor, véhicule, capsule d'une cible, l'eau) ; la grenade (lancée par
  `Combat.throw_velocity`, un peu court : `GRENADE_SHORT`) rebondit (`BOUNCE`, `SLIDE`),
  explose au bout de `FUSE`, coule dans l'eau. `Explosion` : `radius`, `offender` (ses morts
  = `meurtre`), souffle = `blast_weapon()` (corps projetés), voitures de la circulation
  passées en physique (`TrafficCar.to_physics`). `ScorchMarks` (« Brulures », créé au
  chargement par `IslandWorld`) : 24 taches dans un MultiMesh, `LIFE` 120 s. Boutique :
  `ShopItem.unlock` (drapeau), `ShopMenu.shown_items`, deux colonnes au-delà de
  `GRID_FROM` articles, annonce `Shops.unlock_messages` à la mission réussie. HUD : arme à
  un coup = le total. Capture : `--arme=<id>[,tir[=secondes]]`.
- (2/3) Lance-flammes et minigun. `WeaponData.flame` : `Combat._flame_puff` à chaque
  `interval` (cône `spread_deg`, `reach`, ligne de vue), `Burning` (enfant de la cible,
  `DAMAGE` toutes les `TICK` s pendant `DURATION`, au plus `MAX_BURNING`), véhicules
  `FLAME_VEHICLE` par bouffée ; jet en `CPUParticles3D` (matériau des fumées de roues),
  grondement en boucle. `spin_up` (minigun, son `moulinet`) et `fire_slow`
  (`Combat.speed_factor`, lu par `Player`). Les explosions appellent
  `Breakables.smash_around` (groupe `Breakables.GROUP`).
- (3/3) Version 1.1.0, documentation.

Déblocages : grenades après `morue_4`, lance-flammes après `morue_6`, lance-roquettes
après `morue_8`, minigun après `chucho_6`.

## À tester sur le téléphone (v1.1)

1. Après « Le rhum de l'Îlot », un message annonce les grenades chez Paco ; le magasin
   passe sur deux colonnes et reste lisible.
2. Grenades : le lancer (vers la cible, ou devant elle), les rebonds, l'explosion au bout
   de trois secondes ; la portée est-elle bonne ?
3. Lance-roquettes : la roquette part bien d'où elle vise, explose au contact ; voitures
   soufflées, passants projetés, lampadaires et vitres cassés.
4. Traces noires au sol après une explosion : visibles, pas trop claires, elles
   disparaissent au bout de deux minutes.
5. Lance-flammes : le jet est-il beau et lisible vu de derrière ? Les gens qui brûlent
   (flammes sur eux, ils fuient), les voitures arrosées qui finissent par sauter.
6. Minigun : la demi-seconde de lancement, la rafale, elle ralentit en tirant ; le son.
7. Les prix (1 200 $, 3 500 $, 6 000 $, 9 000 $ et les munitions) : trop chers ? pas assez ?
8. Les images/s pendant une grosse explosion ou un long jet de flammes.
9. Se faire sauter avec sa propre roquette contre un mur proche : elle est blessée (voulu).

## Retours du joueur sur la v1.0

- « ça lag à 30 FPS » (11 décembre 2026). Sur le PC, rien n'a bougé côté processeur
  depuis le J8 (`--bench=10` de nuit : jeu 2,7 ms et physique 2,6 ms à la planque contre
  2,5 et 8,9 avant le J9 ; 2,8 et 3,0 au centre-ville contre 2,7 et 9,4). Seule nouveauté
  lourde pour un GPU de téléphone : la lueur et la correction des couleurs (passes sur
  toute l'image), allumées par défaut en Moyen. Corrigé en 1.0.1 : seulement en Haut
  (`QUALITY_PRESETS`, `Settings.PRESETS_VERSION` 2 : les réglages enregistrés sur un
  préréglage le reprennent, `upgrade_presets`). `--bench` donne aussi le temps GPU.
  **À confirmer** : les chiffres de l'affichage des statistiques sur le téléphone
  (CPU jeu / physique / rendu, GPU), où et quand ça rame, et si « Qualité : Bas » aide.
- **Plantage audio : corrigé en 1.0.6, confirmé par le joueur** (« Corrigé. »).
- « Le jeu plante » en moto (v1.0.1) : pile Android dans le fil audio (OpenSL →
  mélangeur de Godot → lecture d'un son), sans symboles. Pas reproduit sur le PC avec le
  vrai pilote audio (île à pied, endurance de 10 min, moto détruite sous elle, circuit
  d'essai). Avant, toutes les captures et mesures tournaient avec `--audio-driver Dummy` :
  le mélange des sons du J9 n'avait jamais vraiment tourné. Corrigé par précaution en
  1.0.2 (sans preuve que c'est la cause) : les fils de `MusicDirector` n'écrivent plus
  dans un dictionnaire partagé (une `SoundJob` par calcul) ; un lecteur est arrêté avant
  de changer de son (fondus de musique, fanfares, clics `SoundKit.ui`, pas et portières).
  **À confirmer** : quand exactement (à quel moment de la course, chute, explosion, menu,
  téléphone mis en veille ?), à chaque fois ou une fois, et la ligne « Fatal signal ...
  fault addr » du rapport.
  Replanté en 1.0.3 (même pile, mêmes adresses : `#00 2f8f814`, `#01 34c1db4`,
  `#02 349d77c`) dans « Le coup de sa vie » (morue_8), à l'approche du camion. Pas
  reproduit sur le PC avec le vrai son (mission lancée, elle marche jusqu'au camion et
  monte dedans). Point commun possible : le moteur du véhicule conduit (générateur
  partagé de `VehicleAudio`, depuis le J1). En 1.0.4, pour trancher sur le téléphone :
  musique ou ambiance « coupée » dans les réglages = lecteurs arrêtés (plus rien à
  mélanger), ambiances inaudibles arrêtées (`MusicDirector._steer_ambience`,
  `SILENT_DB`), repartent d'un point au hasard de la boucle. **À essayer** : Musique et
  Ambiance coupées, puis la même mission ; si ça ne plante plus, c'est le son du J9.
  Replanté en 1.0.4, musique et ambiance coupées, à pied jusqu'au camion puis **dès qu'elle
  accélère** : pas le son du J9, mais le moteur du véhicule conduit. Son générateur
  (`AudioStreamGenerator` partagé, rempli à chaque image par `EngineSynth`) date du J6,
  jamais validé sur le téléphone. Remplacé en 1.0.5 : `EngineLoops` enregistre une fois
  par moteur des boucles (`ralenti`, `charge` à `LOAD_RPM` × le ralenti, `rotor` ;
  `crissement` et `gravier` communs), préparées dans un fil au chargement
  (`MusicDirector`, 0,3 s sur le PC, `EngineLoops.cancel` à la sortie) ; `VehicleAudio`
  les joue en fondu selon les gaz, plus ou moins aiguës selon le régime
  (`pitch_ratio`). Plus aucun générateur dans le jeu, et plus de synthèse à chaque
  image. **À confirmer** sur le téléphone : plus de plantage en conduisant, et le son
  du moteur (moins riche qu'avant : deux boucles au lieu d'une synthèse continue).
  Replanté en 1.0.5. Séance avec le téléphone en débogage sans fil (`adb pair`, puis
  `adb connect`, `adb logcat`) : faute à `0x…000` (début de page) dans le fil AudioTrack ;
  les chaînes d'erreur compilées autour des adresses de la pile situent #01 dans
  `AudioStreamPlaybackResampled::mix` et #00 dans `audio_stream_wav.cpp`
  (`AudioStreamPlaybackWAV::_mix_internal`). Les symboles publiés par Godot sont ceux du
  modèle « release » ; la CI exporte en debug (BuildId différent). Cause, lue dans les
  sources de la 4.7.2 : une boucle est lue jusqu'à `loop_end` **compris** et les données
  n'ont plus de marge ; toutes nos boucles finissaient pile au bout de leurs données →
  un échantillon lu hors du tampon à chaque tour, fatal quand le tampon touche une page
  protégée (grands blocs de l'allocateur d'Android). Corrigé en 1.0.6 : `SoundKit.loop`
  (marge de `LOOP_PAD` échantillons qui reprennent le début), utilisé par toutes les
  boucles. Le générateur du J6 n'y était probablement pour rien.
- « Les pieds des PNJ sont enfoncés dans le trottoir » : le trottoir qu'on voit est la
  bordure du maillage des routes (`IslandBuilder`, `SHOULDER` 1,6 m, en pente du bord de
  l'asphalte jusqu'à 3 cm au-dessus du terrain, lui-même enfoncé de `ROAD_SINK` sous les
  routes) ; les passants étaient posés sur le terrain (`height_at`) : 4 à 11 cm sous la
  surface (mesuré par rayon sur les collisions, médiane 6 cm au centre-ville). Corrigé en
  1.0.3 : `IslandMap.walk_height_at` (terrain, chaussée ou bordure), utilisé par les
  passants et par `ground_at` (policiers, gangsters, missions). Écart médian 0 ; pas de
  surcoût mesurable (`--bench=10` de nuit au centre-ville : jeu 2,7 à 2,9 ms).

**Par quoi reprendre** : les retours du joueur sur la liste « Rétro et Vie » (version 1.3.0) ; ensuite, le plan « Fun » ([`PLAN_FUN.md`](PLAN_FUN.md), demandé le 20 décembre : jalons Bitume, Les Affaires, Cabines, actes 4 et 5), après les réponses du joueur à ses questions (partie 8) ; puis sur les listes « À tester » plus anciennes (J9 d'abord, puis
J8, Acte 2, Modèles, J7, J6, J5) passent avant tout : sons et musique (que je ne peux pas
entendre), équilibrage (prix, récompenses, perçage de la banque, police). Les
personnages (nouveau modèle Blender, même animation par shader) restent à refaire, plus tard,
comme le joueur l'a choisi.

## J9 « Finitions → v1.0 » : avancement

Choix du joueur : musique d'ambiance synthétisée qui suit la situation (calme, mission,
poursuite), pas de radio ; dégâts des voitures cabossés + pièces qui tombent, épave qui peut
exploser ; tutoriel en bulles dans l'acte 1 (désactivables) ; personnages refaits après la v1.0.

1. ✅ **Menus** : `TitleScreen` (`ui/title_screen.gd`, par-dessus l'île chargée : caméra en
   orbite au-dessus de l'héroïne, Continuer / Jouer, Nouvelle partie confirmée, Réglages,
   Quitter ; montré au lancement sans argument ou avec `--titre`, et depuis la pause ;
   `IslandWorld.show_title`, `_leave_title`). `PauseMenu` (`ui/pause_menu.gd`, enfant du HUD :
   bouton « II » en haut à droite, Échap / Start / bouton Retour d'Android
   (`quit_on_go_back` coupé) ; ne s'ouvre pas si le jeu est déjà en pause). `SettingsPanel`
   (`ui/settings_panel.gd`, commun). Réglages : préréglages `Settings.quality` (Bas, Moyen,
   Haut, Perso dès qu'on touche à la résolution, aux ombres ou à l'anti-aliasing :
   `QUALITY_PRESETS`, `set_quality`, `matches_preset`), `master_volume`, `debug_tools`
   (bouton Debug, décalé à gauche de la pause). Style commun : `UiStyle`. Captures :
   `--pause`, `--reglages`.
2. ✅ **Audio** : `MusicSynth` (`audio/music_synth.gd` : boucles de huit mesures, basse,
   nappe, arpège, mélodie, boîte à rythmes ; humeurs `calme`, `mission`, `poursuite` dans
   `SONGS`), `SoundKit` (`audio/sound_kit.gd` : ambiances `ville`, `mer`, `jungle`,
   `grillons` ; pas `pas_dur`/`pas_mou`, portières, `clic` des boutons `UiStyle`, fanfares
   `reussite`/`echec`). `MusicDirector` (`audio/music_director.gd`, nœud « Musique » de
   l'île) : boucles calculées dans des fils (`WorkerThreadPool`, 2 s sur le PC, attendues
   à la sortie), humeur `mood_for` (poursuite tenue `CHASE_HOLD` s après les étoiles),
   fondu `FADE`, ambiances `ambience_mix` (rivage, densité de passants du quartier, nuit,
   en voiture), fanfares qui coupent la musique `DUCK_TIME`. Bus `Musique` et `Ambiance`
   (`Settings.music_volume`, `ambience_volume`). Joueur : `foley` (pas à chaque
   demi-foulée de `CharacterVisual.phase`, `hard_ground()`, portières des voitures
   fermées). À écouter sur le téléphone : je ne peux pas entendre le résultat.
3. ✅ **Dégâts visibles** : shader à part `vehicle.gdshader` (`MeshKit.vehicle_material`, toutes
   les carrosseries de `VehicleModel` ; vitres : `glass.gdshader`), dégâts dans
   `include/vehicle_damage.gdshaderinc` : paramètres d'instance `dent_a`..`dent_d` (creux :
   sommets enfoncés vers l'axe, froissés), `cut_z` (pare-chocs arrachés : sommets ramenés à
   plat), `scorch` (brûlée). `Vehicle` : `shows_damage()` (voitures fermées seulement),
   `dent_from(direction, dv)` appelé par `_check_impact`, `add_dent` (`MAX_DENTS`,
   `DENT_MAX_DEPTH`), `lose_bumper` au-delà de `BUMPER_IMPACT` (pièce `VehicleDebris` qui
   tombe, `MAX` 10 sur l'île, `LIFE` 40 s), `catch_fire` à l'épave (feu, `BURN_TIME` 7 s,
   éteint dans l'eau) puis `explode()` : `Explosion` (`vehicles/explosion.gd` : boule de feu,
   éclair, fumée, détonation `CombatSounds` `explosion` préparée au chargement ; blesse à
   moins de `RADIUS`, abîme et pousse les véhicules voisins, fait fuir les passants).
   `repair()` efface tout. Capture : `--degats[=boum]`.
4. ✅ **Effets visuels** : `DayNight` règle au chargement les couleurs (`SATURATION`,
   `CONTRAST`) et la lueur (`glow`, seuil HDR 1 : seulement ce qui brille ; intensité
   `glow_for(night)` de `GLOW_DAY` à `GLOW_NIGHT`) ; réglage `Settings.glow` (« Lueurs »,
   dans les préréglages, coupé en Bas). `Sparks` (`combat/sparks.gd`, réserve de `POOL`
   gerbes au matériau lumineux du combat) : balle sur une voiture (`Combat`), choc de
   voiture au-delà de `Vehicle.SPARKS_IMPACT`.
5. ✅ **Astuces et réglages de jeu** : `Tutorial` (`ui/tutorial.gd`, enfant du HUD) : bulles
   `TIPS` (titre, texte tactile, texte clavier) la première fois (bouger, mission, voler,
   conduire, étoiles, arme, blessée, carte, nuit, argent, raté), une à la fois
   (`SHOW_TIME`, touchée : fermée), retenues dans `flags["astuce_<id>"]`, en attente tant
   que le HUD est caché ; réglage `Settings.tips`. Secousse de caméra
   (`CameraRig.trauma`, `shake`, `shake_near` : explosions, gros chocs au volant).
   Banque : l'alarme silencieuse ne part qu'après `StepBank.alarm_delay` (8 s) de
   perçage. Le reste de l'équilibrage attend les retours du téléphone.
6. ✅ **Version 1.0** : `1.0.0` (code 10) dans `project.godot` et `export_presets.cfg`
   (test `test_version_matches_export`), affichée sur l'écran titre
   (`TitleScreen.version_text`). Icône : la cagoule de `icon.svg` (inchangée). Endurance :
   `--endurance` fait aussi sauter une voiture toutes les cinq étapes (feu, explosion,
   débris, étincelles). **Test de 30 minutes** (sans rendu, 45 lieux, 13 jours de jeu, toutes
   les météos, neuf voitures qui sautent) : aucune erreur, aucun orphelin, ressources
   stables (401 → 402), objets 35 175 → 34 992 (36 152 au plus), nœuds 5 113 → 4 857.
   Mémoire 357 → 389 Mo (+21 les 10 premières minutes, +5, puis +6) : même allure qu'au J7
   (303 → 322), plus haut de la musique et des ambiances calculées (gardées en mémoire).
   Pas de fuite trouvée ; la chaleur et les images/s se jugent sur le téléphone (point 12).

## À tester sur le téléphone (J9)

1. **Écran titre** au lancement : la caméra tourne au-dessus de Marisol ; « Continuer »
   reprend la partie, « Nouvelle partie » demande confirmation. La version (v1.0.0) est en
   bas à droite.
2. **Pause** : le bouton « II » et le bouton **Retour** du téléphone ouvrent la pause (le
   jeu ne se ferme plus) ; Reprendre, Carte, Réglages, Écran titre.
3. **Réglages** : les boutons sont-ils assez grands pour le doigt ? Qualité Basse /
   Moyenne / Haute : quelle différence d'images/s et de chaleur sur le Poco F5 ?
4. **Musique** : agréable ou agaçante à la longue ? Passe-t-elle bien en « poursuite » avec
   des étoiles, puis revient au calme ? Volume par rapport aux moteurs ?
5. **Ambiances et bruitages** : ville, vagues au bord de mer, jungle, grillons la nuit ; pas
   (dur sur le trottoir, mou sur le sable), portières, clic des boutons, fanfares de
   réussite et d'échec.
6. **Voitures cabossées** : percuter un mur, des voitures ; les creux sont-ils au bon
   endroit ? Le pare-chocs tombe-t-il aux gros chocs ? L'atelier efface tout ?
7. **Explosions** : une épave qui fume prend feu puis saute au bout de quelques secondes ;
   blessures, voitures voisines poussées, caméra qui tremble. Images/s pendant
   l'explosion ?
8. **Nuit** : les néons, phares et gyrophares rayonnent-ils (sans baver sur tout l'écran) ?
   Les couleurs vous plaisent-elles, de jour comme de nuit ? Images/s en Moyen avec et
   sans « Lueurs » ?
9. **Étincelles** : tirer sur une voiture, frotter un mur fort.
10. **Astuces** (nouvelle partie) : les bulles arrivent-elles au bon moment, se lisent-elles
    bien sous le radar, ne gênent-elles pas ? Le réglage « Astuces : non » les coupe-t-il ?
11. **Banque** : le perçage est-il maintenant faisable avant l'arrivée de la police ?
12. **Partie longue** (30 min et plus) : chaleur du téléphone, images/s à la fin, batterie.

## J8 « Braquages » : avancement

Choix du joueur : intérieurs pour la banque et la bijouterie, acte 3 allégé (les quatre coups
reliés par une courte histoire, l'élection plus tard), complices écrits (Chucho et les autres,
pas de recrutement), butin marqué revendu chez le receleur Don Chatarra (commission, trajet
risqué).

1. ✅ **Bâtiments** : `LandmarkModel.BANQUE` (« Banque Centrale », 26 × 26 m, près du
   centre-ville) et `BIJOUTERIE` (« Bijouterie Oro Puro »), ajoutés en fin de `L.SERVICES`.
   Banque : portique à colonnes, perron, hall de marbre, comptoir des guichets vitré et son
   portillon (`BANK_GATE`), cloison du fond (`BANK_PARTITION`) avec le bureau du directeur,
   le couloir vers la sortie de secours (`bank_back_door`) et la chambre forte
   (`vault_rect`, murs `VAULT_WALL`). Porte ronde : `BankVault` (`world/services/bank_vault.gd`,
   posée par `Services`, `BankVault.current`, `open()` en `OPEN_TIME`, `close()`).
   Bijouterie : vitrines de façade vitrées (on voit dedans), vitrines intérieures
   (`jewel_cases()`), comptoir, arrière-boutique et coffre (`jewel_safe()`). Murs :
   `_wall_x` (avec ou sans porte). Points `guichetier`, `client_banque`, `bijoutier`,
   `client_bijou` à l'intérieur (`IslandGenerator._place_heist_points`, en dernier).
   Tests : `test_heist.gd`.
2. ✅ **Cadre du braquage, bijouterie** : `HeistSite` (un par bâtiment, posé par `Services`,
   `HeistSite.named(nom)`) porte les vitrines `JewelCase` (verre et bijoux à part du bâtiment,
   cibles du combat seulement quand `armed`, un coup les casse, `VALUE` 1 000 $) et les caméras
   `SecurityCamera` (`sees` : champ et rayon ; cassables). Désarmé tout seul quand aucune
   mission ne tourne. `StepHeist` (`building`, `need`, `guards` : `SiteGuards` aux postes
   `LandmarkModel.heist_guards`) : butin marqué `run.vars["butin"]`, alarme à la première
   vitrine ou arme sortie sous une caméra (`alarm_stars`, +1 si une caméra en état la filme),
   fini dehors avec le sac. `StepFence` : chez le receleur (donneur `chatarra`), sans étoile,
   payé moins `commission` (30 %), `flags["butin_ecoule"]`. Planchers où l'on marche :
   `Service.floor_rect` lu par `IslandMap.building_floor_at` (dans `ground_at`).
   Mission `chucho_5` « Les vitrines d'Oro Puro » (acte 3, après `chucho_4`), orateur
   `bijoutier` (Señor Ortega). `--mission=<id>,<n>` sait aussi aller au `building` d'une étape.
3. ✅ **Fourgon blindé** : `blindado.tres` (« Fortaleza Blindado », style `blinde`, hors de
   `VehicleCatalog.PATHS` : jamais dans la circulation ordinaire), modèle Blender
   (`cars.py`, `armored()`). `VehicleData.armor` (part des dégâts arrêtée, 0,85).
   `ArmoredVan` (`missions/armored_van.gd`) : voiture de la circulation (`Traffic.add_car`,
   meta « mission » : `Traffic._tick` et `refresh_now` ne la retirent pas), arrêtée quand
   elle roule à moins de `STOP_SPEED` pendant `STOP_TIME` près d'elle, chauffeur parti ou
   moteur sous `STALL_HEALTH` ; alors le chauffeur s'enfuit et les convoyeurs (`SiteGuards`)
   tirent ; perçage collée aux portes arrière (`rear_point`, `drill`). Retirée de la
   circulation avec la mission (`_exit_tree`). `StepArmoredVan` (alarme, `loot` dans le
   butin, semée à `ESCAPE` une fois approchée). Mission `fredo_3` « Le fourgon Fortaleza »
   (après `chucho_5`).
4. ✅ **Villa de nuit** : `Villas.heist_villa(map)` (la villa à piscine la plus proche du lieu
   « Les Hauts », toujours la même) et `heist_spots` (portail, coffre sur la terrasse du côté
   sans piscine, trois postes de vigiles hors de vue du coffre de nuit). Lieu de mission
   `villa:<nom>` (`MissionRun.resolve`). `HeistSafe` (`missions/heist_safe.gd`, coffre qu'on
   perce à pied devant sa porte, `drill_time`, reprend où il en était). `StepVilla` : vigiles
   `SiteGuards` de la sécurité privée qui font les cent pas (`PACE`), vue en cône
   (`CONE`, `SIGHT_NIGHT` 9 m / `SIGHT_DAY` 18 m, rayon), alarme si vue ou délit près d'eux,
   butin au coffre ouvert, fini à `LEAVE` m. Mission `chatarra_3` « La villa du juge »
   (de 21 h à 5 h, après `fredo_3`). `--mission=<id>,<n>` va à la cible de l'étape faute de lieu.
5. ✅ **La banque** : `StepBank` (perçage devant la porte ronde, côté guichets :
   `drill_point`, `drill_time` 15 s ; alarme silencieuse à la perceuse ou à une arme sortie
   sous une caméra, `alarm_stars` 2 (+1 filmée) ; `BankVault.open()` ; sacs posés dans la
   chambre forte (`bags` × `bag_value`) ; dehors, `exit_stars` 4). Sacs sur le dos :
   `Player.set_loot_bags`, `load_factor` (−`BAG_SLOW` par sac à pied), retirés par
   `StepFence` et par `MissionRun.clear_vehicles` (échec, abandon). Mission `chucho_6`
   « Le casse de la Banque Centrale » (après `chatarra_3`) : chargeurs, break bleu nuit à
   voler et garer devant la banque, le casse, les pontons, hors-bord noir, ponton de l'îlot,
   semer la police, Don Chatarra. À régler sur le téléphone : le perçage immobile laisse le
   temps à la police d'arriver (arrestation si on ne se défend pas).
6. ✅ **Fin de l'acte 3** : mission `chucho_7` « Le partage » (après `chucho_6`, 10 000 $) :
   rendez-vous à la casse, scène du partage, appel de Don Fortuna (orateur `fortuna` dans
   `MissionCatalog.SPEAKERS`), retour à la planque. README, PLAN, HISTOIRE à jour.

## À tester sur le téléphone (J8)

Menu Debug : « Téléporter » pour aller vite. Il faut avoir fini l'acte 2 (« Règlement de
comptes sur le cargo ») : la suite se débloque chez Chucho, devant la planque.

1. La Banque Centrale (près du centre-ville) et la Bijouterie Oro Puro : entrer à pied,
   marcher dans le hall, derrière les guichets, dans l'arrière-boutique. Les murs, les
   portes, le sol : rien de traversé, rien où l'on reste coincée ?
2. « Les vitrines d'Oro Puro » : casser les vitrines au poing et à la batte, les caméras
   (on peut les casser avant), l'alarme, l'étoile de plus si filmée. Les vigiles sont-ils
   trop forts ?
3. Chez Don Chatarra : « Écouler » refusé tant qu'on est recherchée, puis la somme moins
   30 %. Est-ce clair que le butin ne compte qu'une fois écoulé ?
4. « Le fourgon Fortaleza » : le trouver, l'arrêter (le pousser, lui couper la route), le
   chauffeur qui s'enfuit, percer les portes arrière sous les tirs. Trop long, trop court ?
5. « La villa du juge », la nuit : approcher par le côté sans piscine, percer le coffre de la
   terrasse sans être vue. Les vigiles qui font les cent pas : on comprend où ils regardent ?
   Se faire voir exprès : l'alarme et les deux étoiles.
6. « Le casse de la Banque Centrale » : le break bleu nuit, le garer devant la banque, entrer,
   passer les guichets, percer la porte ronde (15 s) pendant que la police arrive. **Point à
   régler** : a-t-on le temps de percer, ou se fait-on arrêter ? (Je peux raccourcir ou
   retarder la police.)
7. Les trois sacs sur le dos : visibles ? La lenteur se sent-elle, sans être pénible ?
8. La fuite à quatre étoiles jusqu'aux pontons, le hors-bord noir, l'îlot, semer la police :
   faisable ? Trop facile ?
9. « Le partage » à la casse : les répliques, l'appel de Don Fortuna, le retour à la planque.
10. Fluidité dans la banque et la bijouterie (FPS affichés au Debug) : toujours 60 ?

## Acte 2 « Le Port » : avancement

Lancé le 10 décembre (« Attaque la suite du programme »). Choix du joueur :

- **8 à 10 missions** d'histoire (environ une heure, comme l'acte 1) ;
- une **nouvelle bande** de contrebandiers rivale (chef, look, hors-bords) ;
- fin de l'acte : Marisol reprend le port, qui lui verse un **revenu quotidien**, et un
  hors-bord de course à elle ;
- le Commissaire Lebœuf : **pot-de-vin** pour effacer les étoiles, de plus en plus cher.

Découpage :

1. ✅ **Ouverture** : rangs (`MissionCatalog.RANKS`, `GameState.flags["rang"]`,
   `MissionData.promotes` : « Promotion : Soldat ! ») ; étape `StepCollect` (caisses de
   contrebande posées au sol ou flottant sur la houle, prises en passant tout près, à pied,
   en voiture ou en bateau, compteur dans la consigne) ; donneur **Commissaire Lebœuf**
   devant le commissariat ; pot-de-vin `Bribe` (après « La part du Commissaire » : recherchée,
   devant une cabine qui marche, bouton Action « Appeler Lebœuf : N $ » ; 300 $ l'étoile,
   +25 % par appel payé, `flags["pots_de_vin"]`). Missions `morue_2` « Du poisson très sec »
   (Marisol rembourse Morue avec l'argent de Kévin ; caisses de rhum entre les conteneurs du
   quai du cargo, livrées aux entrepôts ; promue Soldat) et `leboeuf_1` « La part du
   Commissaire » (voler le fourgon des pièces à conviction avant l'inventaire du fédéral
   Dupont-Smith, semer la police, le cacher chez Morue). Capture : `--mission=morue_2,2`
   (directement à l'étape 3, à son lieu).
2. ✅ **Contrebande en mer** : `StepSteal` avec un bateau (`model.is_boat()`) le met à flot
   dans l'eau la plus proche du lieu (`MissionRun.spawn_afloat`) ; `StepCollect.wanted_stars`
   (et sa réplique) quand la dernière caisse est prise. Missions `morue_3` « Tombé du cargo »
   (le Delfín de Morue, cinq caisses de cigares larguées au large du port, flottant sur la
   houle, ramenées au pied du quai) et `morue_4` « Le rhum de l'Îlot » (traversée jusqu'au
   ponton de l'Îlot, quatre caisses à pied, deux étoiles : les garde-côtes ; les semer, puis
   rentrer). Morue soupçonne une nouvelle bande (étape 4).
3. ✅ **Le port et Lebœuf** : `morue_5` « Magnétoscopes de Yokohama » (fourgon blanc
   « Électro Yoko », cartons entre les conteneurs du quai du cargo, un vigile appelle la
   police : une étoile, Lebœuf téléphone « je suis à la pêche », livraison à la casse de Don
   Chatarra) ; `leboeuf_2` « Le fédéral à pied » (voler la berline noire du fédéral devant le
   commissariat, à la presse de la casse en 2 min 30 pendant que Lebœuf le retient en
   réunion).
4. ✅ **Poursuites en hors-bord** : les **Barracudas** (chemises à fleurs turquoise, short
   blanc ; chef : « la Barracuda », par radio, locutrice `barracuda`). `RivalBoat`
   (`gangs/rival_boat.gd`) : Delfín turquoise, pilote et tireur, piloté avec les sondes de
   `CoastGuard` ; `FLEE` (80 % de sa vitesse, l'attend au-delà de 110 m, pas plus de 380 m de
   son départ ; éperonné, `RAM_DAMAGE`, sous `STALL_HEALTH` le moteur cale, on l'aborde :
   l'équipage saute à l'eau) ou `CHASE` (sur elle, 92 %). `StepBoatChase` (rattraper,
   éperonner, aborder : le bateau pris devient véhicule de mission) ; `StepGoTo.chasers` (N
   hors-bords lancés 140 m derrière elle). Missions `morue_6` « La Barracuda » et `morue_7`
   « Cigares sous escorte » (livraison au large de la Grande Plage, deux Barracudas aux
   trousses ; Morue annonce « le coup de sa vie »).
5. ✅ **La trahison** (comme dans HISTOIRE : Morue la vend à la police) : `morue_8` « Le
   coup de sa vie » (tout le stock dans un fourgon, livraison aux pontons de la marina ; à
   l'arrivée, `StepGoTo.arrival_stars` = 4 ; la Barracuda révèle que Morue lui a vendu le
   port ; Lebœuf ne répond pas : `MissionData.no_bribe`, sa réplique de répondeur ; semer
   la police, rentrer chez Chucho). `MissionData.promised` : la récompense annoncée (5 000 $)
   n'est pas la vraie (0 $).
6. ✅ **Finale sur le cargo** : `chucho_4` « Règlement de comptes sur le cargo » (Chucho,
   après la trahison : le PM du cousin Paco, six Barracudas au pied de la passerelle
   (`StepEliminate.style` = `&"barracudas"`, `open_ground` : `GangCrew.open_spots` sur le
   terre-plein, hors des conteneurs), monter sur le pont (`StepGoTo.height_tolerance` : pas
   depuis le quai en contrebas), l'explication avec Morue, Lebœuf et la Barracuda (`StepTalk`),
   le hors-bord de course de Morue, la poursuite et l'abordage, retour au quai ; promue
   **Lieutenant**). `PortBusiness` (« AffairesDuPort ») : 1 000 $ par nouveau jour
   (`flags["port_jour"]`, rien le jour même), *Cigarro Veloz* rose à flot près du port, remis
   en place quand elle est à plus de 150 m (coulé, dérivé, laissé ailleurs).

## À tester sur le téléphone (Acte 2)

Menu Debug : « Téléporter » pour aller vite. Il faut avoir fini l'acte 1 (« Le Grand
Kévin ») : la suite se débloque chez Morue, au port.

1. « Du poisson très sec » (Morue) : les quatre caisses de rhum se voient-elles bien entre
   les conteneurs ? Le compteur (n/4) dans la consigne, le toast « Promotion : Soldat ! ».
2. Lebœuf devant le commissariat (chemise bleue, casquette, moustache, lunettes) : « La
   part du Commissaire », le fourgon blanc à voler, semer deux étoiles.
3. Le pot-de-vin : recherchée, à pied devant une cabine qui marche, « Appeler Lebœuf : N $ ».
   Le bouton apparaît-il au bon endroit ? Le prix monte-t-il à chaque appel ? Les répliques
   font-elles rire ?
4. « Tombé du cargo » : le Delfín de Morue au pied du quai, les cinq caisses qui flottent au
   large ; les trouve-t-on facilement (repère, GPS) ? En passer une sans la prendre, la
   reprendre.
5. « Le rhum de l'Îlot » : accoster au ponton, monter sur l'Îlot à pied, les deux étoiles et
   les garde-côtes, les semer en mer.
6. « Magnétoscopes de Yokohama » puis « Le fédéral à pied » : 2 min 30 pour la presse de la
   casse, est-ce trop serré ou trop large ?
7. « La Barracuda » : la poursuite en hors-bord. Le rival est-il trop rapide, trop lent ?
   Combien d'éperonnages pour qu'il cale (trois ou quatre prévus) ? « Braquer » pour sauter
   à bord, l'équipage qui plonge.
8. « Cigares sous escorte » : les deux Barracudas aux trousses. Trop durs, trop faciles ? Le
   tireur touche-t-il trop souvent ?
9. « Le coup de sa vie » : la récompense promise (5 000 $), le piège aux pontons (quatre
   étoiles d'un coup), Lebœuf qui ne répond plus. Arrive-t-on à semer la police ?
10. « Règlement de comptes sur le cargo » (Chucho) : les six Barracudas au pied de la
    passerelle, monter sur le pont, la scène, sauter à l'eau jusqu'au hors-bord de course, la
    dernière poursuite. Toast « Promotion : Lieutenant ! ».
11. Après la finale : le lendemain (dormir à la planque), « Le port te verse ta part :
    1 000 $ » ; le hors-bord de course rose au pied du quai.
12. FPS pendant les poursuites en mer (deux Barracudas, garde-côtes, hélicoptère).

## Retours du joueur sur « Modèles »

- 10 décembre : « Les embranchements de type de route (asphalte/terre) sont bloquants, le
  rebord est trop haut. » **Corrigé** : le disque d'un carrefour est plat, à la hauteur du
  nœud, mais une route qui y arrivait en pente était déjà plus haute ou plus basse à son bord
  (marche de 18 à 50 cm : Cap, aérodrome, Brousse, Volcan) ; deux pistes qui partent en V
  (v_2, v_3 sur le volcan) se chevauchaient à 1 à 1,3 m d'écart ; et dans les coins, la
  chaussée commençait hors du disque (rebord de 15 à 25 cm sur le côté de la voie).
  Maintenant chaque route part à plat du bord du disque et rejoint son profil sur une rampe
  qui ajoute au plus 2,5 % de pente (`IslandGenerator._ease_into_junction`), deux routes qui
  se chevauchent suivent la moyenne de leurs profils, la chaussée commence sous le disque sur
  toute sa largeur, et le terrain est aplani au plus près de ces raccords (`_chord_error`).
  Plus grande marche à l'entrée d'un carrefour : 3 cm (test
  `test_roads_meet_junctions_without_step`). En contrepartie, deux pentes passent un peu
  au-dessus des anciennes limites des tests : Quai des Yachts 12,6 % (au lieu de 12),
  Piste du Volcan 28,4 % (au lieu de 28).
- 10 décembre : « Quelques difficultés à faire décoller les avions. » **Corrigé** : partie de
  sa place, une avionnette tournée vers l'est roulait sur l'aire (à côté de la piste) et
  percutait le bimoteur garé, avec un vigile posté dans le passage ; le bimoteur, le vigile et
  un mécano sont maintenant au fond de l'aire. Et sur un joystick, il n'est plus nécessaire de
  tenir « Monter » en roulant : poussé à fond, l'avion décolle tout seul passé 1,1 fois sa
  vitesse de décrochage et grimpe jusqu'à 20 m (`Airplane.auto_takeoff`) ; « Monter » sert
  toujours à grimper plus vite (deux joysticks : inchangé). Tests
  `test_takes_off_by_itself_at_full_power`, `test_planes_take_off_from_their_spots`.

## Modèles : avancement

Demandé par le joueur le 10 décembre, PC branché (MCP Blender et Godot) : refaire le cargo et
*La Dolce Mafia* dans Blender, et « améliorer les modélisations d'une manière générale » : son
Poco F5 tient 60 FPS stables, « tu peux y aller dans les détails ». Ses choix :

- style **low-poly détaillé** : couleurs franches, formes nettes, beaucoup plus de détails
  (pas de textures réalistes) ;
- ordre : cargo et yacht, puis **véhicules**, **bâtiments**, **mobilier et décor** ; les
  personnages plus tard, avec un nouveau modèle Blender mais **la même animation par shader** ;
- bibliothèques libres (Poly Haven, Poly Pizza) et générateur Tripo autorisés.

Chaîne : chaque modèle est un script Python de `models/sources/` (outils communs :
`lowpoly.py`), exécuté dans Blender par le MCP, exporté en `.glb` dans `models/` ; en jeu,
`BlenderModel` recopie ses triangles dans les MeshKit du morceau d'île (même nombre d'appels de
dessin qu'avant). Couleur = couleur de base du matériau ; matériaux `lumiere*` allumés la nuit,
`vitre*` = verre.

1. ✅ **Cargo et yacht**
   - *Santa Chatarra* (`models/ships/cargo.glb`, 12 000 triangles) : coque à couples avec
     bulbe, tonture et gaillard d'avant, antifouling, ligne noire, liston, coulures de rouille,
     marques de tirant d'eau, ancres ; pavois, garde-corps (ouvert à la passerelle), bittes,
     guindeaux, mât de misaine et feux, ponts de saisissage jaunes entre les baies, panneaux de
     cale, grue de bord ; château à quatre étages (hublots allumés la nuit sur les quatre faces,
     coursives et escaliers extérieurs, canots orange dans leurs bossoirs, bouées), passerelle
     vitrée à ailerons et feux de route, mât radar, cheminée ovale au logo doré.
     Collisions : la coque, plus le gaillard d'avant qui remonte, la grue ; conteneurs posés sur
     les panneaux de cale.
   - *La Dolce Mafia* (`models/ships/dolce_mafia.glb`, 3 800 triangles) : coque bleu nuit à
     étrave élancée, liston et bande de flottaison dorés, hublots de cabines allumés, feux
     sous-marins bleus, porte du garage à annexe ; trois ponts aux fronts inclinés, bandeaux de
     vitres fumées, casquettes débordantes soulignées de lumière dorée ; plage avant (bains de
     soleil, annexe sur ses berceaux), jacuzzi, transats et bar sur le pont supérieur, fly
     (poste de pilotage, arceau radar doré, radômes), pavillon italien. Collisions : les trois
     ponts (on ne traverse plus la superstructure).
   - Tests : `test_models.gd` (cotes, baies et passerelle libres, hélistation et échelle de
     poupe libres).
   - Commit `9741379`.
2. ✅ **Voitures**
   - Huit modèles (`models/vehicles/<nom du .tres>.glb`, 1 500 à 2 400 triangles), tous tirés
     d'un même générateur (`models/sources/cars.py`) qui lit les cotes du `.tres` (caisse,
     habitacle, empattement, voies, roues, suspensions) : caisse à couples avec passages de
     roue arrondis (noirs dedans), capot et coffre qui plongent, ailes bombées quand le pneu
     dépasse du capot ; habitacle vitré à montants inclinés, toit bombé, essuie-glaces ;
     intérieur (sièges, banquette, tableau de bord, volant) ; pare-chocs à bande caoutchouc,
     calandre, phares carrés ou ronds, clignotants orange, feux arrière en bandeau, feux de
     recul, plaques, pot d'échappement ; joints des portières, poignées, baguettes chromées
     (noires pour les voitures pauvres), rétroviseurs, trappe d'essence, antenne.
   - Par modèle : *Sedanita* (berline), taxi (damier, enseigne lumineuse), *Grosso Familia*
     (faux bois, galerie chromée, valise), *Vendetta Turbo* (cale avant, phares escamotables,
     aileron, persiennes, prises d'air, double échappement), *Patrulla* (capot et coffre
     noirs, bande bleue, « POLICÍA » sur les portières, pare-buffle, projecteurs), *Mulo 4x4*
     (élargisseurs d'ailes, galerie et rampe de phares, roue de secours, tuba, treuil,
     bavettes), *Furgón Bravo* (cabine vitrée, porte coulissante, bandes, galerie),
     *Grúa Paco* (coffres, potence, treuil, rampe orange). Le bras de levage, la rampe de
     gyrophares et le lettrage restent faits par le jeu.
   - Roues refaites : flancs arrondis, jante selon la richesse (tôle à trous, enjoliveur à
     fentes, jante chromée à cinq branches, noire en tout-terrain).
   - `VehicleModel.model_path(data)` : le modèle Blender s'il existe (sinon l'ancien modèle en
     boîtes, encore utilisé par les deux-roues, le quad, le buggy et la voiturette). Matériau
     « peinture » : la couleur de la voiture (`BlenderModel.add(..., paint)`). Une carrosserie
     d'une nouvelle couleur se construit en 0,45 ms (tableaux préparés une fois par modèle et
     recopiés d'un bloc ; 3 ms sans ça).
   - Mesure au centre-ville (`--bench=10`) : 523 appels de dessin (524 avant), 584 000
     triangles (538 000), même temps de jeu. Commit `a1046b4`.
3. ✅ **Deux-roues, engins et bateaux**
   - `models/sources/bikes.py` (cotes écrites dans le repère de Godot, passées par `G()` ;
     selle, guidon, volant et mât du gyrophare aux mêmes endroits qu'avant, le pilote y est
     posé par le jeu) : *Rayo 250* (moteur à ailettes, cadre double berceau, réservoir en
     goutte, selle à plis, amortisseurs à ressort, chaîne, fourche à soufflets, compteurs,
     clignotants), *Cabra 125* (ouïes à numéro, fourche dorée à fourreaux, pot relevé),
     *Mosquito 50* (tablier galbé, tapis strié, coque bombée, top-case, petit pare-brise),
     *Toro 350* et *Toro Policía* (triangles et amortisseurs, ailes en arc, porte-bagages,
     coffre et antenne de la police), *Pulga Playera* (baignoire lissée, baquets cousus,
     projecteurs sur l'arceau, moteur à plat à ailettes, pare-chocs tubulaires), *Birdie
     Royal* (caisse à passages de roue arrondis, banquette capitonnée, panier de balles, sac
     et couvre-bois). 960 à 1 930 triangles.
   - `models/sources/boats.py` → `models/boats/` : coque à couples lissés, section en V à
     bouchain, liston peint, lisse inox, pont en lattes de teck (objet « Pont » à part,
     surface ouverte gardée vers le haut). *Delfín 900* (capot bombé, selle à deux étages,
     rétroviseurs, tuyère, plateforme), *Cigarro Veloz* (cockpit creusé, baquets, pare-brise
     enveloppant, volant et cadrans, capot moteur à ouïes, embases et hélices), vedette de la
     police (arceau, projecteur, antenne, défenses), *Pescadora* (pavois à sabords, pneus de
     défense, timonerie à porte, bouée couronne, gréement, portique et poulie, enrouleur,
     caisses à poisson), *Bling Bling 32* (hublots, bain de soleil, balcon inox, fly-bridge et
     radar, escalier, banquette en U, plateforme de bain et échelle, éclairage sous-marin).
     810 à 1 750 triangles.
   - `VehicleModel.model_path` cherche dans `models/vehicles`, `models/boats` ou
     `models/aircraft` ; le modèle Blender passe avant tout le reste dans `_build_body_mesh`
     (bateaux compris : `BoatModel` reste en secours).
   - Tests (`test_models.gd`) : une selle ou un siège sous chaque pilote, rien sur sa tête,
     coque sous la flottaison, cotes.
   - Mesures (`--bench=10`) : 330 appels de dessin aux pontons, 359 à la plage. Commit `8f381f2`.
4. ✅ **Hélicoptères et avions**
   - `models/sources/aircraft.py` → `models/aircraft/` (cotes de `HeliModel` et `PlaneModel` :
     moyeu, rotor de queue, hélice, roues, aile et siège inchangés ; rotors et hélice restent
     dans le jeu). Matériau « bande » = `accent_color` du `.tres`.
   - Hélicoptère « œuf » : cabine à couples arrondis, bulle vitrée et son montant, fenêtres de
     portière, ventre à la couleur de la bande, intérieur (deux sièges, tableau à cadrans,
     manche) ; carénage du moteur galbé à prises d'air et grilles, échappement, mât et
     biellettes ; poutre de queue ronde effilée, dérive, stabilisateur à plaques, patin de
     queue ; patins en tubes, marchepieds ; feux de position et anticollision. Livrées :
     *Colibrí* (flammes), *Ángel de Urgencias* (étoile de vie bleue, treuil, gyrophare
     orange), *Halcón* (projecteur sous le nez, haut-parleur, antennes), *Il Padrino* (filets
     dorés, cuir crème, rideaux rouges).
   - Avionnette : fuselage à couples (capot, cabine vitrée, queue effilée), bande peinte,
     montants, porte, marchepieds ; intérieur (sièges, manches, tableau) ; prises d'air et
     échappements ; aile à profil (bord d'attaque arrondi), saumons à la couleur de la bande,
     ailerons et volets, mâts en V et jambes de force, bouchons de réservoir, Pitot ; dérive,
     gouverne, stabilisateur ; roues carénées, jambes à ressort ; immatriculation peinte ;
     phare, feux, stroboscope, antenne. 1 460 à 1 940 triangles.
   - Tests : verrière, feux, posé au sol, siège sous la pilote, rien au-dessus du moyeu, place
     pour le rotor de queue, envergure, rien devant l'hélice. Commit `5bdd645`.
5. ✅ **Façades, vitrines, bâtiments publics et boutiques** (commits `d67f05a` puis suivant)
   - Façades en relief (`BuildingDetails._add_relief`, toujours en instances du cube unitaire,
     calées sur la grille du shader) : soubassement sombre, bandeaux clairs entre les étages
     (un sur deux, tous dans les quartiers riches), chaînes d'angle ; appuis sous chaque
     fenêtre de la façade sur rue, linteaux et encadrements chez les riches. Les fenêtres vont
     dans un lot à part (`Batch.relief`, « Details_fenetres_* ») dessiné jusqu'à
     `DETAIL_RELIEF_VISIBILITY` (110 m) : sans ça, plus d'un million de triangles au
     centre-ville.
   - Vitrines (`IslandBuilder._add_storefront_details`, tirage `spot_seed(139, position)`) :
     porte vitrée à chambranle, poignée et marche ; allège carrelée ; marchandises colorées
     sur deux étagères (silhouettes devant le fond allumé la nuit) ; coffre du rideau de fer ;
     joues et bras de l'auvent ; cadre de l'enseigne et deux spots allumés la nuit.
   - Mesures (`--bench=10`) : centre-ville 538 appels de dessin (523), 653 000 triangles
     (584 000) ; planque 283 appels, 540 000 triangles ; temps de jeu inchangé.
   - Test : `test_window_relief_follows_the_windows` (un appui par fenêtre, collé au mur,
     sous la colonne et au bas de la fenêtre du shader).
   - Commissariat et hôpital (`ServiceModel`) : appuis, linteaux et meneaux des fenêtres ;
     toit équipé (`_roof_gear` : local technique et climatiseurs solides, gaines ; à l'hôpital
     seulement hors du disque de l'hélistation, côté +X) ; descentes d'eau (`_downpipes`),
     caméras (`_camera`). Commissariat : mât radio à feu rouge, bornes, écusson à étoile.
     Hôpital : gaines sur le côté, bancs, panneau d'ambulances, croix verte de pharmacie.
     Test `test_hospital_roof_gear_leaves_the_pad_clear`.
   - Boutiques (`ShopModel`) : supérette (`_superette_outside` : affiches en vitrine, coffre à
     glace « HIELO » solide, distributeur de journaux, poubelle, appliques, climatiseurs sur
     le toit, compteur, descente d'eau) ; station (`_forecourt_details` : pistolets et
     tuyaux, poubelles et seaux à raclette, borne de gonflage solide, pneus, huiles, butées,
     spots de l'auvent) ; stand (`_stand_details` : ardoise sur chevalet, glacière, gobelets
     et pailles, guirlande d'ampoules allumée la nuit, poubelle).
   - Capture : `--near=service[,distance]` (dans la rue devant un bâtiment public).
   - Commit `c8325b1`.
6. ✅ **Mobilier, palmiers et fin du jalon**
   - `PropMeshes` : lampadaire (socle à collerette et trappe, fût effilé à bague, crosse en
     trois coudes, tête « cobra » ; la lampe est à −1,8 m au lieu de −1,75), banc (pieds en
     fonte, dossier à trois lattes, accoudoirs), cabine (soubassement, vitres à petits bois,
     clavier, combiné et fil, annuaire, affiche, plafonnier), abribus (bandeau jaune, banc à
     lattes, panneau publicitaire allumé la nuit, plan des lignes, horaires), poubelle
     (bandes, couvercle à fente, étiquette), bouche d'incendie (chapeau à écrou, bouchons et
     chaîne), serviette (franges, tong, livre), parasol (lambrequin, baleines, pointe),
     épave (montants, sièges calcinés, volant, pare-chocs pendant, jantes). Collisions et
     cotes utilisées ailleurs (`SIGNAL_ARM`, `POLE_WIRES`) inchangées.
   - Palmiers (`IslandBuilder.palm_mesh`) : tronc courbé en huit tronçons annelés, pied
     évasé, collerette de palmes sèches, noix de coco, neuf palmes en trois segments pliées
     en V qui retombent, trois jeunes palmes dressées.
   - Triangles des objets : 64 → 240 (poubelle), 76 → 300 (bouche d'incendie), 108 → 264
     (banc), 156 → 432 (cabine) ; palmier environ 75 → 400.
   - Mesures (`--bench=10`, fin du jalon) : planque 283 appels de dessin, 724 000 triangles ;
     centre-ville 521 et 872 000 ; plage 369 et 463 000 ; Les Hauts 365 et 480 000 ; port 299
     et 407 000. Appels de dessin inchangés depuis le J7, temps de jeu 2,3 à 3,0 ms.

## J7 : avancement

Découpage validé par le joueur le 9 décembre (« OK pour tout »). Un push et un APK par étape,
enchaînés. Ses choix :

- ordre : la **mer d'abord** (nage, bateaux), puis l'air (hélicoptère, avion) ;
- commandes de l'hélicoptère et de l'avion : **un joystick** (il penche et avance là où on
  pousse, il tourne tout seul dans cette direction) et des boutons **Monter / Descendre** par
  défaut ; deux joysticks (gauche : monter, descendre, tourner ; droite : pencher) au choix
  dans le menu Debug ;
- l'**acte 2** (missions de Morue) en **jalon à part**, juste après le J7 ;
- mer **calme près des côtes, houle plus forte au large** (gros sauts en hors-bord).

Constat de départ : mer plate (vaguelettes dessinées dans le shader `water.gdshader`),
Marisol ne sait pas nager (`IslandWorld._check_water` la ramène sur la terre ferme : « Plouf !
»), les bateaux de la marina et les avions de l'aérodrome sont du décor, l'Îlot des
Contrebandiers est inaccessible, la police n'a ni hélicoptère ni garde-côtes.

1. ✅ **La mer et la nage** (`89905d8`)
   - Houle : `Sea` (`scripts/world/sea.gd`), somme de quatre sinusoïdes verticales (houles de
     64, 41 et 26 m, clapot de 11 m), calculée par `Sea.height_at` pour la physique et par
     `water.gdshader` pour l'image avec les mêmes paramètres (test qui refait le calcul du
     shader). Calme au bord (12 % de la houle, la moitié du clapot), pleine houle à 350 m du
     rivage : crêtes jusqu'à 1,5 m au-dessus du niveau moyen au large, moins de 30 cm près de
     la plage, bassins du port et de la marina calmes. Maillage qui suit la caméra : 131 × 131 sommets, mailles de
     1,6 m sous elle qui grossissent jusqu'à 500 m, anneau plat jusqu'à 3 km ; chaque vague
     s'efface avant que les mailles soient trop grandes pour elle. Écume sur les crêtes du
     large.
   - Nage : au-delà de 1,35 m d'eau, Marisol nage le crawl à fleur d'eau (2,6 m/s, 4 en
     sprint), plonge 2,2 s au bouton Saut (« Plonger » à l'écran), se hisse sur un bord bas
     (ponton, bateau : « Hisser ») et remonte par les échelles (« Monter ») : quatre au port
     (pas le long du cargo, collé au quai), deux sur le quai de la marina, une à la poupe de
     *La Dolce Mafia*. Elle a pied sous 1,15 m. Plus de « Plouf ! » : elle ne se fait plus mal
     en tombant dans l'eau, même de haut. Gerbe d'eau et « plouf » synthétisé.
   - Courant : à 150 m au-delà de la grille de l'île, il monte jusqu'à 5 m/s vers l'île (plus
     fort qu'elle à la nage) ; un message le dit une fois.
   - Voitures à l'eau : elles flottent à moitié immergées, piquent du nez (le moteur), prennent
     l'eau en 10 s et coulent ; moteur noyé en 1,5 s (épave : une mission échoue) ; quand
     l'habitacle passe sous l'eau, Marisol sort par la fenêtre et remonte à la nage.
   - Police et gangs : pas d'arrestation à la nage ni sur l'échelle ; policiers et gangsters
     attendent au bord (ils n'entrent pas dans plus de 80 cm d'eau). Passants qui nagent sur
     la houle. Caméra jamais sous l'eau.
   - Fond au pied des quais : la grille de 8 m du terrain y fait une pente (50 cm d'eau au pied
     du quai de la marina) ; la nage lit le vrai fond des bassins (`map.basins`).
   - Test instable des billets ramassés : trouvé (voir « Bugs connus »).
   - Mesures (`--bench=10`, machine de dev, avant → après sur la même machine) : appels de
     dessin 299 → 311 à la Grande Plage, 243 → 245 aux Pontons, 304 → 298 au port, 513 → 508
     au centre-ville ; environ 35 000 triangles de plus (la grille de la mer) ; physique
     inchangée (7,0 → 6,9 ms à la plage, 5,3 → 5,3 au port, 6,8 → 6,5 au centre-ville).
   - Captures : `--near=echelle[,distance]` (dans l'eau, au pied de l'échelle la plus proche).
2. ✅ **Bateaux** (`71f9400`)
   - Physique (`Boat`, hérite de `Vehicle`) : six points de coque en ressorts amortis sur la
     houle, hélice qui ne pousse que si elle trempe (rien à terre), barre arcade, gîte dans
     les virages, nez qui se lève en vitesse, quille qui « carve » ; sur les crêtes du large,
     un bateau rapide décolle. Retourné : le pilote tombe à l'eau, le bateau se redresse.
     Épave : il coule en 14 s, elle sort à la nage. Sans pilote et arrêté, il mouille sur
     place (posé sur la houle, sans physique).
   - Quatre bateaux (`data/boats`) : jet-ski Delfín 900 (95 km/h, figures en l'air :
     tonneaux et saltos, 50 $ × figures² à l'arrivée), hors-bord Cigarro Veloz (130 km/h),
     chalutier Pescadora (28 km/h), vedette Bling Bling 32 (75 km/h, poste de pilotage sur le
     toit).
   - Marina : les hors-bords et les vedettes amarrés sont de vrais bateaux à moins de 35 m
     d'elle (`Moorings` ; plus loin, des copies en MultiMesh qui suivent la houle) : on monte,
     on part, la place reste vide tant qu'elle est dans le coin.
   - Location de jet-skis à la Grande Plage : stand « LOCATION JET-SKI · 40 $ », un loueur,
     trois jet-skis dans l'eau. « Louer » (40 $) ou, sans l'argent, « Voler » (délit
     « vol_bateau » : le loueur appelle la police).
   - Au large (`SeaTraffic`) : trois chalutiers, deux vedettes et un hors-bord font le tour de
     l'île sur une boucle à plus de 90 m des côtes (une voie à droite dans chaque sens), sur
     rails, posés sur la houle. Ils s'arrêtent devant elle ; « Braquer » : le patron saute à
     l'eau (délit « braquage_bateau »), un autre bateau reprend sa place 90 s plus tard, loin
     d'elle. D'un bateau à l'autre, presque arrêtée : « Aborder ».
   - Îlot des Contrebandiers (`Islet`, sel 137) : colline de 20 m coiffée d'un phare rayé
     rouge et blanc (lanterne et faisceau tournant la nuit), crique à l'ouest avec un ponton
     bas en bois (on s'y hisse depuis l'eau), hors-bord noir des contrebandiers amarré à côté,
     cabane « FERMÉ (surtout pour la police) », caisses de « PLÁTANOS », panneau « PLÁTANOS
     S.A. », trois contrebandiers armés (comme les vigiles du port), 2 500 $ dans la cabane.
     Lieu « Îlot des Contrebandiers » (menu Debug ; le GPS mène au bout de route le plus
     proche, puis à vol d'oiseau).
   - Mesures (`--bench=10`, machine de dev, avant → après, deux passes) : appels de dessin
     308/315 → 316/315 à la Grande Plage, 243/242 → 254/253 aux Pontons, 309/314 → 301/318 au
     port, 512/503 → 507/527 au centre-ville, 105 sur l'îlot ; physique 4,2/3,8 → 4,6/4,2 ms à
     la plage, 3,3/3,4 → 3,7/3,2 aux Pontons, 4,7/3,2 → 3,5/3,0 au port, 4,3/4,3 → 5,2/5,1 au
     centre-ville (sans rendu : 4,4/4,6 → 5,2/5,2 ; sans les bateaux au large 5,8/5,2, donc
     pas eux ; les contrebandiers ne tournent pas de loin : bruit à surveiller), 2,0 sur
     l'îlot.
   - Captures : `--boat=<fichier>` (à bord, dans l'eau la plus proche), `--large` (en jet-ski
     à côté du bateau au large le plus proche), `--near=location|bateau`.
3. ✅ **Hélicoptère** (`9fc2f19`)
   - Pilotage (`Helicopter`, hérite de `Vehicle`) : le rotor se lance en 3 s avant de porter
     (« le rotor se lance... « Monter » pour décoller ») ; en l'air, il tient son altitude
     tout seul, va là où on pousse le joystick en penchant le nez et s'y tourne tout seul,
     s'arrête et se remet à plat quand on lâche. Boutons « Monter », « Descendre », « Sortir »
     (PC : Espace ou Page haut, C ou Page bas). Menu Debug « Vol : Deux joysticks » : gauche
     pour monter, descendre et tourner, droite pour pencher (glisser de côté sans tourner).
     Compteur « km/h · ALT m ». Phare d'atterrissage la nuit. Son synthétisé : claquement
     des pales et sifflement de la turbine.
   - Se poser n'importe où : il ralentit en approchant du sol (arrondi) et, posé, ne glisse
     plus ; toits, routes, plage. Pales : contre un mur, elles tapent, l'abîment et le
     repoussent ; un passant dans le disque est fauché (meurtre si elle pilote), on passe
     dessous sans danger. Épave : il tombe, Marisol est éjectée et blessée (« Crash !
     L'hélico est en miettes. Toi, presque. »). « Sortir » en vol : elle saute à côté de la
     porte.
   - Trois hélicoptères (`data/aircraft`) : Colibrí 500 (orange, 200 km/h) sur l'aire de
     l'aérodrome, Ángel de Urgencias (blanc et rouge, 190 km/h) sur le toit de l'hôpital,
     Il Padrino (noir et or, 230 km/h) à la poupe de *La Dolce Mafia*. Aires peintes (H
     jaune, balises vertes) ; le toit de l'hôpital s'atteint par une échelle de façade
     depuis la cour (« Grimper sur le toit », « Descendre l'échelle »). Un hélicoptère
     déplacé ou abîmé revient sur son aire quand elle est à plus de 350 m des deux.
   - Quartiers simplifiés vus de loin (`FarDistricts`) : par carré de 512 m, au-delà de
     1 km, un sol à mailles de 16 m avec les routes en rubans et les mêmes immeubles (même
     matériau : fenêtres allumées la nuit), les bâtiments publics en boîtes ; plus près, le
     détail. En hélicoptère, la caméra voit à 6 km : toute l'île et la mer jusqu'à l'horizon
     (avant, l'île s'arrêtait à 1,5 km sur une bande grise).
   - Mesures (`--bench=10`, machine de dev, avant → après) : appels de dessin 507/527 → 504
     au centre-ville, 301/318 → 305 au port, 316 → 323 à la Grande Plage, 254 → 255 aux
     Pontons, 299 à la planque, 307 dans Les Hauts (382 à la fin du J6 : les carrés lointains
     remplacent le détail) ; en hélicoptère au-dessus du centre, avant → après (toute l'île
     visible) : 440 → 454 à 40 m, 352 → 334 à 120 m, 317 → 308 à 250 m ; 172 au-dessus du
     port à 150 m. Physique : 6,6 ms au centre-ville, 2,5 ms en l'air à 250 m.
   - Captures : `--heli=<fichier>[,altitude]`, `--near=helistation|echelle_toit`.
4. ✅ **Avion léger** (`b230d6d`)
   - Pilotage (`Airplane`, base commune `Aircraft` avec l'hélicoptère) : un joystick, on
     pousse pour rouler (plus on pousse, plus de gaz) et il tourne vers où on pousse ;
     « Monter » passé sa vitesse de décollage (message en montant à bord : « pousse pour
     rouler, « Monter » passé 80 km/h pour décoller ») ; en l'air, il garde son altitude
     tout seul (lâcher = croisière), vire en s'inclinant là où on pousse, « Monter » et
     « Descendre » pour l'altitude. Menu Debug « Vol : Deux joysticks » : gauche = gaz (haut)
     et palonnier (côtés), droit = manche (côtés : il s'incline, tiré : il monte, poussé :
     il descend).
   - Décrochage : trop lent, l'aile ne le porte plus : « DÉCROCHAGE » au compteur, « Pique du
     nez pour reprendre de la vitesse », le nez tombe et il repart en piquant. Monter coûte
     de la vitesse, descendre en donne.
   - Atterrissage simplifié : en descendant près du sol, il arrondit tout seul et, au
     joystick, les gaz se coupent sous 25 m ; au sol, joystick lâché = freins. Posé trop
     fort : abîmé ; beaucoup trop fort, ou sur le nez : épave, Marisol éjectée et blessée.
     « Sortir » en vol : elle saute.
   - Les trois avionnettes de l'aérodrome (avant, des décors) : Gaviota 152 (blanche, bande
     rouge, 230 km/h, décolle à 80), Tucán Turbo (jaune, bande verte, 260 km/h, à 88),
     Pelícano Lento (bleu ciel, 190 km/h, à 70). Cabine vitrée (on voit Marisol aux
     commandes), hélice qui tourne, phare d'atterrissage, feux de position. Remises à leur
     place quand elle est loin (comme les hélicoptères). Le bimoteur reste un décor.
   - Turbulences au bord de la carte (hélicoptère et avion) : à 60 m au-delà de l'île,
     pleines 300 m plus loin, l'appareil est secoué ; l'hélicoptère est repoussé vers l'île,
     l'avion y vire tout seul (« Turbulences ! Rien que de l'eau et des trous d'air par là :
     demi-tour. »).
   - Caméra plus loin derrière l'avion (16 m), regard moins plongeant, vue à 6 km.
   - Mesures (`--bench=10`, machine de dev) : 268 → 280 appels de dessin à l'aérodrome (les
     trois avions ne sont plus fusionnés dans le décor), physique 2,9 → 2,8 ms (garés, ils
     dorment) ; en avion à 120 m au-dessus du centre : 295 appels, 4,1 ms de physique.
   - Captures : `--avion=<fichier>[,altitude]` (au bout de la piste, ou en vol),
     `--near=avion`.
   - À surveiller : pendant les tests, Jolt écrit parfois « job system exceeded the maximum
     number of jobs » (il attend, rien n'échoue ; pas à chaque fois, jamais vu en jeu).
5. ✅ **Police en mer et dans les airs** (`62eeb86`)
   - Garde-côtes (`CoastGuard`) : recherchée en mer (en bateau, ou à la nage là où elle n'a
     plus pied), la police met à l'eau des vedettes « Vedette de la Policía » (blanches,
     bande bleue, gyrophare sur l'arceau, 115 km/h) : une à une et deux étoiles, deux à
     trois et quatre, trois à cinq, une de plus toutes les 8 s au besoin. Elles arrivent du
     large, hors de vue, à 150-230 m, la rejoignent et la serrent à 12 m ; à partir de trois
     étoiles, elles l'éperonnent. Un tireur debout à l'arrière fait feu à partir de deux
     étoiles (70 m). Elles sondent le fond devant elles (jusqu'à 65 m) et contournent les
     hauts-fonds ; bloquées, marche arrière. Elle à terre : la vedette attend au plus près du
     rivage ; recherche finie, elle repart au large. On ne peut pas la voler. Coulée (balles,
     chocs) : un policier tué de plus.
   - Hélicoptère de police (`PoliceHeli`, « Halcón de la Policía », blanc à bande bleue) : à
     quatre étoiles, il arrive de loin et tourne au-dessus d'elle (32 m plus haut, cercle de
     28 m ; 10 m au-dessus d'elle si elle vole), monte devant ce qui dépasse. Il la voit de
     haut et de loin (170 m ; pas sous un toit) : tant qu'il la voit, la zone de recherche
     la suit. La nuit, un projecteur (vraie lumière et pinceau) la suit. Son tireur, à la
     porte, lâche des rafales de cinq coups (110 m). À pied, elle peut l'abattre (une
     vingtaine de balles de pistolet ; la visée vise vers le haut et plus loin, les tirs
     passent la carlingue) : il tombe en épave, policier tué, et il n'en revient un que 45 s
     plus tard. Sous quatre étoiles, ou recherche finie, il s'en va.
   - Cinq étoiles : le port et l'aérodrome bouclés. Trois barrages de police (entrée de
     l'impasse du Cargo, chemin de l'Aérodrome, piste d'envol : deux, deux et trois
     voitures, un policier par voiture), posés hors de sa vue et jamais à moins de 80 m
     d'elle ; ils restent tant qu'elle a cinq étoiles, puis partent quand elle est loin ou ne
     les voit pas. Ils ne comptent pas dans les barrages ordinaires.
   - Plonger pour semer : sous l'eau (bouton « Plonger »), personne ne la voit ni ne la
     touche ; les balles qui la ratent s'arrêtent à la surface.
   - Témoins en mer et dans les airs : les garde-côtes voient ses délits à 70 m, l'hélicoptère
     à 110 m.
   - Sirène, alarmes et bruit du rotor préparés au chargement : la première vedette causait
     un à-coup de 28 ms (sirène synthétisée à la première utilisation) ; pire image de
     physique 36 → 11-14 ms. Avertissement de Godot sur les bateaux amarrés en MultiMesh
     (interpolation physique) corrigé.
   - Mesures (`--bench=10`, machine de dev, en bateau de nuit à la Grande Plage) : mer
     calme, physique 2,3-2,4 ms, 80 appels de dessin ; à quatre étoiles (deux vedettes et
     l'hélicoptère) : physique 4,2-5,6 ms (pire 11-14), 108-116 appels de dessin ; une vedette
     coûte environ 1 ms à son apparition, l'hélicoptère 3 ms.
   - Captures : `--etoiles=N` (recherchée, N étoiles, 2 s après le chargement),
     `--overview=x,z,hauteur,cap,inclinaison,délai` (la caméra fixe ne prend la main qu'après
     ce délai : les barrages se posent hors de sa vue).
6. ✅ **Activités et fin du jalon** (`07c07a6`)
   - **Tour de l'île** (`BoatRace`) : départ à la sortie de la marina (bouées à damier,
     panneau « TOUR DE L'ÎLE · DÉPART », drapeau à damier sur la carte) ; au volant d'un
     bateau, le bouton du HUD lance la course : 32 portes de deux bouées (28 m de large) puis
     l'arrivée, à une centaine de mètres de la côte, dans le sens inverse des aiguilles d'une
     montre : 8,7 km, en pleine houle sur la côte nord. Les quatre portes suivantes sont
     affichées, les bouées suivent la houle. Chrono de 10 min 40 s (54 km/h de moyenne).
     Parcours vérifié par un test : toujours plus de 2,5 m d'eau, à plus de 30 m des côtes et
     du yacht du parrain, bouées en eau profonde.
   - **Circuit des Anneaux** (`AirRace`) : départ au bout de la piste de l'aérodrome ; aux
     commandes d'un avion ou d'un hélicoptère, 16 anneaux dorés de 24 m (anneau visé plus
     clair et un peu plus grand ; allumés la nuit) : le long de la côte nord, le port, le
     centre-ville entre les tours, la marina, la plage, le volcan, retour au nord de la piste.
     Chaque anneau est posé 15 à 30 m au-dessus de ce qu'il y a dessous (relief, immeubles,
     bâtiments publics) ; il faut passer dedans (à 13 m du centre au plus, en 3D). Chrono de
     5 min 30 s ; 8 km.
   - Les deux courses et le rallye ont maintenant une base commune (`Race`) : 300 $ la
     première fois, 100 $ ensuite, 100 $ de plus par record battu ; « Abandonner la course ».
     En mer et dans les airs, la flèche du GPS va droit à la porte ou à l'anneau suivant (pas
     par les routes) ; pas de repère au sol pour un anneau.
   - **Tremplins flottants** (`SeaJumps`) : six rampes de 12 m (rayures jaunes et noires,
     bidons bleus, drapeaux rouges) au large de la Grande Plage (trois), de la côte nord, de
     la côte est et près de l'îlot. En jet-ski à fond : 1,5 s en l'air, 31 m, 4,6 m de haut.
     Comptent à partir de 40 km/h, 0,8 s en l'air et 15 m : ralenti, « SAUT EN MER ! n/6 ·
     distance », 200 $ la première fois. En bateau aussi.
   - Bateaux : gaz, frein ou direction tenus au moment du décollage ne font plus de salto
     involontaire (ignorés en l'air jusqu'à ce qu'on les relâche ; on peut toujours faire des
     figures en appuyant de nouveau).
   - Corrigé : près du but d'une mission, « Vous êtes arrivée » s'affichait à chaque image
     (le GPS recalculait l'itinéraire) ; un bateau dans le creux d'une vague comptait comme
     coulé (« au fond de l'eau ») ; trouvé par le test d'endurance : une mission arrêtée
     pendant que « MISSION RATÉE » était affiché laissait le jeu en pause pour toujours
     (le panneau se ferme maintenant à la fin de la mission, quelle qu'elle soit ;
     `696ee79`).
   - Mesures (`--bench=10`, machine de dev, avant → après) : Grande Plage 323 → 319 appels
     de dessin, aérodrome 280 → 281, en avion à 120 m au-dessus du centre 295 → 296 ; au
     départ du tour de l'île en course 130, au départ des anneaux en course 314, à côté d'un
     tremplin 278. Physique de 1,9 à 3,8 ms partout.
   - **Test d'endurance de 30 minutes** (`--endurance=30`, sans rendu, temps × 10) : il
     passe maintenant aussi en mer et dans les airs (une étape sur six : une course gaz à
     fond, le tour de l'île puis les anneaux ; une sur six : hélicoptère ou avion à 150 m ;
     recherchée à quatre étoiles deux fois sur trois : vedettes, hélicoptère de police), et
     écrit une ligne pour chacune de ces étapes. 45 lieux, 13 jours de jeu, toutes les
     météos, quinze étapes en mer ou dans les airs (une vedette à chaque tour de l'île à
     quatre étoiles, l'hélicoptère de police dix fois) : aucune erreur, aucun nœud orphelin,
     ressources stables (288 → 289), objets 34 300 → 34 400 (35 400 au plus). Mémoire 303 →
     322 Mo, de moins en moins vite (+12 Mo les 10 premières minutes, +2 puis +5) : la même
     courbe qu'au J6 (réserve de passants), 20 Mo plus haut (mer, bateaux, aéronefs). Pas
     de fuite trouvée. Il a trouvé un vrai blocage (corrigé : voir plus haut).
   - Captures : `--course=tour[,bateau]|anneaux[,aéronef]` (au départ, dans l'axe, course
     lancée), `--tremplin=N[,vitesse]` (en jet-ski lancé vers le tremplin N).
   - Tests : `test_races_sea_air` (parcours en eau profonde, anneaux franchissables et
     décollage possible, passage dans l'anneau seulement, déroulé des deux courses, tremplins
     en eau profonde, saut d'un vrai jet-ski, récompenses).

## À tester sur le téléphone (Modèles)

Menu Debug : « Téléporter » et « Véhicule » pour aller vite. À chaque point : est-ce plus
beau, est-ce que ça tient toujours **60 FPS** (le jeu dessine 1,3 fois plus de triangles au
centre-ville) ?

1. Au port : le cargo *Santa Chatarra* (coque, château, grue, canots) et, à la marina, le
   yacht *La Dolce Mafia* ; monter sur le cargo par la passerelle, se poser en hélicoptère
   sur la poupe du yacht.
2. Les huit voitures (Grosso, Sedanita, Vendetta, Mulo, Furgón, Grúa, Rayo, taxi) et la
   voiture de police (« POLICÍA » sur les portières) : formes, roues selon la richesse
   (tôle, enjoliveurs, jantes à cinq branches), phares et feux allumés la nuit, repeinte au
   garage qui change bien la couleur.
3. Moto, cross, scooter, quad (et celui de la police de la plage), buggy, voiturette du
   golf : Marisol est bien assise, mains au guidon ou au volant.
4. Les bateaux : jet-ski, cigarette (et la vedette de police), chalutier, cruiser ; la coque
   suit la houle sans que le pont ou Marisol passent sous l'eau.
5. Les hélicoptères (Colibrí, Ángel de Urgencias sur le toit de l'hôpital, Il Padrino sur le
   yacht, l'hélicoptère de police) et les trois avionnettes : cabine, livrée, rotors et
   hélice bien placés, Marisol assise aux commandes, feux la nuit.
6. Les immeubles : bandeaux, soubassement, appuis sous les fenêtres (et encadrements dans
   Les Hauts) ; rien qui flotte ni ne clignote quand on s'approche ou s'éloigne (au-delà de
   110 m, les appuis disparaissent : ça se voit ?).
7. Les vitrines : porte vitrée, marchandises sur les étagères, spots de l'enseigne allumés la
   nuit.
8. Le commissariat et l'hôpital (vus de la rue et du toit de l'hôpital, où l'hélicoptère se
   pose toujours sans rien toucher), la supérette, la station-service et les stands.
9. Le mobilier : lampadaires, bancs, cabines, abribus (panneau publicitaire allumé la nuit),
   poubelles, bouches d'incendie, parasols et serviettes de la plage, épaves du ghetto. Les
   casser marche toujours.
10. Les palmiers (boulevard de la plage, Les Hauts, golf) : de près, et vus d'hélicoptère.
11. Une partie de 20 minutes partout sur l'île (ville, plage, vol au-dessus du centre) : le
    téléphone chauffe-t-il plus qu'avant ? Des saccades ?
12. (Correctif) Les embranchements : quitter l'asphalte pour une piste de terre (Brousse au
    nord du port, Jungle, Cap, Aérodrome, Volcan) et l'inverse, en voiture, à moto et en
    quad, en roulant au milieu comme sur le bord de la voie : plus de rebord ? Et les
    croisements en ville, en pente (Les Hauts) ?
13. (Correctif) L'avion : de sa place à l'aérodrome, rouler vers l'est ou l'ouest le long de
    la piste, joystick poussé à fond sans toucher « Monter » : il décolle tout seul et grimpe ?
    Plus rien à heurter sur l'aire ?

## À tester sur le téléphone (J7)

Menu Debug : « Téléporter » emmène aux lieux (Marina, Pontons, Grande Plage, Aérodrome, Îlot
des Contrebandiers...), « Véhicule » fait apparaître chaque engin devant soi (bateaux et
aéronefs compris), « Vol » passe à deux joysticks, « Stats » affiche les FPS.

Mer et nage :

1. Depuis la Grande Plage, entrer dans la mer : elle nage quand elle n'a plus pied, « Plonger »
   la fait passer sous l'eau. Ressortir par un ponton (« Hisser ») ou une échelle du port
   (« Monter »). Agréable ? Trop lent ?
2. La mer : calme au bord, houle au large. Jolie ? FPS au bord de l'eau et en pleine mer ?
3. Rouler dans l'eau depuis un quai : la voiture flotte, coule, Marisol en sort.

Bateaux :

4. « Pontons » : voler un hors-bord (Cigarro Veloz) ou un yacht. Conduite au joystick, vitesse,
   sauts sur la houle au large : trop glissant, trop raide ? Un bateau qui chavire ?
5. Stand de location des jet-skis à la Grande Plage : louer (ou voler) un Delfín 900, faire des
   figures en l'air (payées à l'arrivée).
6. Au large, un bateau s'arrête devant elle : le braquer (le patron saute à l'eau) ;
   « Aborder » pour passer d'un bateau à l'autre.
7. Îlot des Contrebandiers : y aller en bateau, phare la nuit, gardes, magot de la cabane.

Hélicoptère et avion :

8. Colibrí 500 à l'aérodrome : décoller, voler au joystick avec « Monter » / « Descendre »,
   se poser sur le toit de l'hôpital. Facile ? Essayer aussi deux joysticks (menu Debug) :
   lequel est le plus agréable ?
9. Avionnette (Gaviota 152, Tucán Turbo, Pelícano Lento) : décoller de la piste, virer,
   atterrir. Trop dur ? Le décrochage (« DÉCROCHAGE ») se comprend-il ?
10. Vol au-dessus du centre-ville, bas puis très haut (toute l'île visible) : FPS ? Quartiers
    lointains assez beaux ?

Police :

11. Recherchée en mer : vedettes des garde-côtes (tirs à partir de deux étoiles, éperonnage à
    trois) ; plonger pour semer. Trop facile, trop dur ?
12. Quatre étoiles : l'hélicoptère de police (la nuit, son projecteur) ; l'abattre au
    pistolet. Cinq étoiles : port et aérodrome bouclés.

Courses et sauts :

13. **Tour de l'île** (drapeau à damier à la sortie de la marina, au volant d'un bateau) :
    bouées faciles à suivre ? Chrono trop serré, trop large ? Trop long (8,7 km) ?
14. **Circuit des Anneaux** (drapeau au bout de la piste, en avion ou en hélicoptère) :
    anneaux faciles à voir et à traverser ? La flèche du GPS aide-t-elle ? Et de nuit ?
15. **Tremplins flottants** (six, au large de la Grande Plage et des côtes) en jet-ski lancé :
    ralenti, distance ; retombe-t-on bien ? Faciles à trouver ?

Endurance :

16. Une partie de 30 minutes en mer et dans les airs : FPS au début et à la fin, téléphone
    qui chauffe, saccades, plantage ?

## Retours du joueur sur le J6

- 9 décembre : « Marisol n'est pas orientée correctement par rapport au sens de sa marche,
  elle est toujours de travers. » **Corrigé** : posée à un endroit tourné (devant la planque,
  sortie de l'hôpital, reprise d'une mission...), son corps gardait la rotation de l'endroit,
  et le modèle recevait des angles du monde comme s'ils étaient les siens : elle marchait avec
  le décalage de l'endroit (90° devant la planque). Le corps reste maintenant sans rotation
  (`Player.place`), seul le modèle tourne. Test `test_heroine_faces_where_she_walks`,
  capture `--walk=x,y` (elle marche toute seule).

## J6 : avancement

Découpage validé par le joueur le 8 décembre (« OK pour tout »). Un push et un APK par étape,
enchaînés. Ses choix :

- ordre : les engins d'abord (jouables partout), puis le tout-terrain ;
- moto **arcade** : elle tient debout toute seule, penche dans les virages, ne tombe qu'aux
  gros chocs (Marisol passe par-dessus le guidon) ;
- des **activités** au J6 (liste d'export, sauts uniques, rallye) ; les donneurs annexes de
  l'histoire (Mamie Paulette, le Caddie...) viendront plus tard ;
- **pluie** : une averse de 3 à 5 minutes environ un jour sur trois, à forcer ou couper dans le
  menu Debug ;
- tout en procédural, sauf le **cargo** et le **yacht du parrain** (Blender), qui resserviront
  dans l'histoire (actes 2 et 4).

Constat de départ (captures du 8 décembre) : hors du ghetto et du centre-ville, les quartiers
n'ont rien qui les distingue. Port sans quais ni grues, marina sans bateaux, aérodrome sans
avions ni passants ni voitures, golf sans trous, volcan sans jungle (piste de terre sur des
pentes couleur sable), Les Hauts sans piscines ni gardes. La moto existe mais en décor
(`drivable = false`) ; `Vehicle.wetness` et `Surfaces.WET_PENALTY` existent mais rien ne fait
pleuvoir.

1. ✅ **Nouveaux engins** (`30f27cd`)
   - Rayo 250 pilotable ; Cabra 125 (moto-cross), Mosquito 50 (scooter), Toro 350 (quad,
     4 roues motrices), Pulga Playera (buggy), Birdie Royal (voiturette, 30 km/h). Styles
     `cross`, `scooter`, `quad`, `buggy`, `golfcart` ; `VehicleData.two_wheels()`,
     `straddled()` (pose RIDE), `is_open()` (pas de vitres).
   - Deux-roues arcade (`Vehicle`) : la physique reste droite (`_keep_upright`, forces des
     pneus appliquées à hauteur du centre de gravité, `_force_lift`) ; seul le nœud
     `Inclinaison` (`seat_parent()` : modèle, roues, pilote) penche, `lean_for()` =
     atan(v·ω/g), 42° au plus, aussi sur rails. Braquage borné par l'adhérence
     (`VehicleMath.grip_steer_limit`) : guidon à fond sans glisser.
   - Gros choc (`THROW_IMPACT` 7,5 m/s, ou couché 0,35 s) : `throw_rider()` appelle
     `thrown_off()` du pilote (`Player` : vol plané, blessure `thrown_damage()`, mortelle vers
     110 km/h ; `TrafficCar` : passant projeté), la moto se couche (`knock_over()`). Monter sur
     une moto couchée la relève.
   - Modèles : `VehicleModel._build_cross_mesh`, `_scooter`, `_quad`, `_buggy`, `_cart` ;
     selles `straddle_seat()`, sièges `open_seat()` ; `uses_body_parts()` (voiturette : caisse
     découpée comme les voitures).
   - Tables des quartiers : scooters (ghetto, centre, plage, marina, Palmiers), buggies
     (plage, marina), quads et motos-cross (brousse, volcan), voiturettes (golf, Les Hauts,
     aérodrome). Circulation : croisière bornée par la vitesse de l'engin
     (`Traffic.cruise_speed`).
   - Force motrice des deux-roues ramenée à l'adhérence (sinon fumée de patinage jusqu'à
     55 km/h). Circuit d'essai : `--demo-moto`.
2. ✅ **Tout-terrain** (volcan, jungle, brousse) (`ae07981`)
   - Génération : `Wilds` (`scripts/world/island/wilds.gd`, `L.SEED + 83`, dernière passe
     d'`IslandGenerator`). Lieux (`IslandMap.wild_spots`) : cratère (cuvette dans
     `volcano_height`), carrière (`quarry_height`, boue et gravier), cascade (falaise adossée
     à la pente, bassin), cabane de l'ermite (magot dans la caisse) ; lieux nommés
     « Carrière », « Cascade », « Rallye du Volcan ». Sols du volcan par altitude
     (jungle sous 75 m, broussailles, roche au-dessus de 112 m), plaques sèches dans la
     brousse (`IslandMap.tint`).
   - Végétation : `IslandMap.plants` (arbre, buisson, fougère, arbuste, herbes, acacia :
     environ 4 400) et `rocks` ; tirages toujours faits, réservés sur la grille d'occupation.
   - Construction : `WildsBuilder` (MultiMesh par type et par morceau, troncs et rochers
     solides, panache de fumée en particules préparées au chargement,
     `shaders/smoke.gdshader` et `shaders/waterfall.gdshader` assombris la nuit, lave dans le
     groupe `STREET_LIGHTS`). 28 ms au chargement.
   - **Sauts uniques** : 10 tremplins (`IslandMap.jumps`) à 7 m du bord des routes, piste
     d'atterrissage dégagée. `StuntJumps` : armé sur le tremplin au-dessus de 10 m/s, réussi
     avec 0,8 s en l'air, 15 m et sur ses roues ; 150 $ la première fois, ralenti, compteur
     (`flags["saut_<n>"]`).
   - **Rallye du Volcan** : 15 portes le long des pistes (`L.RALLY_ROUTE`), `Rally` (bouton du
     HUD au départ, n'importe quel véhicule), `StepGoTo.shared_clock` (un chrono pour toute la
     course), record dans `flags["record_rallye"]` ; 300 $ la première fois, puis 100 $
     (+100 $ par record battu).
   - Magot de la cabane : `Pickups.place_stash` (750 $, `flags["cabane_trouvee"]`).
   - Captures : `--near=saut`, `--near=cabane`, `--rallye[=véhicule]`.
3. ✅ **Port et aérodrome** (`89422c7`)
   - Génération : `Docks` (`L.SEED + 89`). Le terre-plein du quai (x −1050 → −996,
     z −198 → −8) et l'aire des avions sont réservés avant les immeubles ; terre-plein aplani à
     2,6 m (`port_flatten`, impasse comprise), côte droite le long du quai (`straight_coast` :
     pas de bruit), 8 m d'eau au pied du mur. Nouvelle rue « Impasse du Cargo », lieu
     « Quai du cargo ».
   - Port (`DocksBuilder`) : dalle et mur du quai, deux grues portiques (pieds solides), parc
     de conteneurs empilés de 1 à 3 (collision par pile), un escalier de caisses jusqu'en haut
     d'une pile de trois, cargo **Santa Chatarra** à quai (procédural : pont praticable,
     passerelle, château et hublots allumés la nuit, conteneurs sur le pont), chariot
     élévateur, bittes, mâts d'éclairage, guérite.
   - Aérodrome : trois avionnettes et un bimoteur « Air Ghetto », tour de contrôle (vigie
     allumée la nuit), manche à air, balises le long de la piste.
   - Dockers et mécanos : points de scénario `docker` et `mecano` (bleu de travail,
     `Pedestrians.POINT_STYLES`, les passants ne s'y arrêtent pas).
   - **Vigiles** : `SiteGuards` (4 au port, 2 à l'aérodrome), une `GangCrew` postée. Ils
     sortent le pistolet si elle approche à 12 m arme à la main, tire ou commet un délit à
     35 m ; ils se calment quand elle est à 120 m ou invisible 25 s ; les morts sont remplacés
     quand elle est loin.
   - **Liste d'export** de Don Chatarra (`ExportList`) : trois modèles par jour (tirés du
     jour, jamais la police), panneau sur le quai, livraison en s'arrêtant sur l'emplacement
     « EXPORT » : la moitié de la valeur selon l'état, 500 $ de prime pour les trois. Refus :
     modèle pas sur la liste, déjà livré, voiture de mission, épave, police aux trousses.
     Message en montant dans un modèle de la liste.
   - **Tirages locaux** : le décor (immeubles, arrière-cours, toits, vitrines, mobilier,
     parkings, palmiers, poteaux, grillages, tremplins) repart d'une graine propre à chaque
     tronçon de route, immeuble ou bout de grille (`IslandGenerator.local_seed`,
     `spot_seed`, `Road.key()`). Avant, la moindre case prise au port décalait les immeubles
     de toute l'île (et la planque avait changé de trottoir). L'île a été redistribuée une
     dernière fois : lieux, routes, boutiques, bâtiments publics et planque n'ont pas bougé ;
     désormais le port ne change que 13 immeubles autour de lui. L'impasse du Cargo est
     « nue » (`bare` : ni immeubles, ni mobilier, ni boutique).
   - Lignes électriques : plus aucun câble à moins de 4,8 m du sol (`MIN_WIRE_CLEARANCE`) ;
     un décalage des poteaux avait fait descendre deux câbles du volcan à 4,4 m.
   - Mesures (`--bench=10`, PC de développement) : port 145 appels de dessin, physique
     2,6 ms ; aérodrome 231 et 2,7 ms ; planque 302 et 3,2 ms (287 avant) ; centre-ville
     environ 505 et 5,3 ms (445 avant : plus de voitures garées et de vitrines dans le champ
     après la redistribution). Génération de l'île inchangée (2,3 à 2,6 s).
   - Le cargo est procédural en attendant le modèle Blender (le PC du joueur n'était pas
     branché) : à remplacer avant l'acte 2.
   - Captures : `--at="Quai du cargo"`, `--near=export`, `--near=conteneurs`.
4. ✅ **Plage et marina** (`2850187`)
   - Génération : `Seaside` (`reserve()` après celle des `Docks`, `place()` après le port ;
     tirages locaux au sel 103). Promenade en planches de 1,45 km le long de la Grande Plage
     (l'axe du boulevard du front de mer décalé de 57 m côté mer, au-dessus du sable),
     lampadaires côté mer, bancs, poubelles et palmiers côté ville.
   - Plage : 6 postes de maîtres-nageurs (cabine, vigie, rampe, drapeau, bouée) face à la
     mer, chacun avec son sauveteur (tenue rouge) ; 4 paillotes (Chez Pepito, El Mojito Loco,
     Le Naufragé, Coco Bandido) : toit de paille, comptoir, bouteilles, tabourets et tables
     basses, un barman et 7 clients assis.
   - **Policier à quad** : `BeachPatrol` sur un Toro Policía (`toro_policia.tres`, gyrophare
     sur un mât, coffre, bandes bleues). Un seul, le jour, quand elle est à moins de 230 m de
     la plage ; il apparaît hors de vue et fait des allers-retours au bord de l'eau
     (`beach["patrol"]` : à 3,5 m de l'eau à l'aller, 6 m au retour). Il poursuit comme une
     voiture de police et retourne sur sa boucle ensuite. Les serviettes restent à 2,5 m de
     son tracé (sinon il attendrait derrière une baigneuse). `VehicleData.is_police()` : ni
     export, ni garage.
   - **Marina** : rue « Quai des Yachts » (nue) qui descend jusqu'à l'esplanade (béton, à
     3 m), lieu « Pontons ». Quai droit (le mur ouest du bassin passe maintenant sous la
     dalle, à x 884 : un sommet de la grille tombait à l'eau et creusait l'esplanade), bittes,
     défenses, lampadaires ; trois pontons de 96 m avec catways, passerelles et bornes
     lumineuses ; 37 bateaux amarrés (13 voiliers, 13 vedettes, 4 hors-bords, 7 yachts aux
     noms parodiques : Narco Polo, Évasion Fiscale...) ; capitainerie (vigie vitrée, drapeau) ;
     8 places de parking ; 3 marins et 2 plaisanciers. Décor jusqu'au J7 (pas encore de
     navigation).
   - ***La Dolce Mafia*** au large (540 m à l'est des pontons) : 48 m, trois ponts allumés la
     nuit, héliport, nom en lettres d'or. Procédural en attendant le modèle Blender (comme le
     cargo).
   - Correction générale : sous deux routes voisines, l'aplanissement du terrain faisait des
     marches (la dernière route traitée l'emportait) ; à poids plein, la plus proche gagne
     maintenant (`_flatten_segment`). Points de route recouverts par le terrain : 328 (pire
     1,86 m) → 3 (pire 0,96 m).
   - Mesures (`--bench=10`, PC de développement, très bruitées ce jour-là : ±1 ms sur la
     physique pour une même version) : plage 294 appels de dessin, physique 4,5 ms ; pontons
     235 et 3,7 ms ; planque 290 à 300 appels, physique sans rendu identique à l'étape 3
     (3,5 à 4,7 ms pour les deux versions).
   - Captures : `--at="Grande Plage"`, `--at=Pontons`, `--demo-profiles=14` (le quad).
5. ✅ **Les Hauts, golf, Palmiers** (`233f63a`)
   - **Golf du Flamant Rose** (`GolfCourse`, sel 109 ; `GolfBuilder`) : six trous au sud de
     l'Avenue du Flamant Rose (de 110 à 135 m : cinq par 3, un par 4), départs et greens aplanis,
     fairways plus clairs que le rough (couleur du terrain), 1 à 3 bunkers par trou, drapeau
     rose, panneau du trou, banc et sac de golf au départ ; palmiers le long des fairways ;
     4 golfeurs par trou (tenue `golfeur` : polo pastel, casquette, chaussures blanches).
     Club-house rose à deux étages (porche, enseigne au néon, terrasse côté parcours, flamant
     géant devant), quatre voiturettes Birdie Royal garées à côté (`ParkingSpot.model`).
   - **Villas des Hauts** (`Villas`, sel 113 ; `VillasBuilder`) : les jardins clos du quartier
     riche (49) ont un portail en fer forgé à pointes dorées entre deux piliers à lanterne ;
     38 ont une piscine (margelle, eau turquoise éclairée la nuit, échelle, parfois une bouée
     flamant rose) et 2 à 4 transats où bronzent des gens en maillot (points `transat`,
     seulement au soleil) ; parfois quelqu'un au bord de l'eau (point `piscine`).
   - **Sécurité privée** : un vigile devant le portail d'une villa sur trois environ
     (19, `SiteGuards` en tenue `securite` : chemise sable, lunettes noires), plaque
     « PROPIEDAD PRIVADA · RESPUESTA ARMADA ». Arme à la main près de lui, délit ou coup de feu
     à côté : il tire (comme les vigiles du port).
   - **Alarmes des sportives** : monter dans une Vendetta Turbo garée déclenche l'alarme
     (`CarAlarm` : sirène synthétisée 14 s, feux qui clignotent) ; c'est un délit
     (`vol_voiture`, une étoile) que les passants **entendent** sans le voir, et que la
     sécurité privée voisine n'aime pas du tout.
   - **Palmiers** : les pavillons ont une boîte aux lettres devant le muret (drapeau rouge
     levé) et souvent des flamants roses en plastique sur la pelouse (134 pavillons, 150
     flamants). Centre commercial **Plaza Las Palmeras** (`LandmarkModel.CENTRE`, lieu du
     GPS) : galerie crème à bandeaux rose et turquoise, fronton vitré, six boutiques (Videoclub
     Betamax, Modas Lola, Arcade 2000...) avec néons, auvent, pylône d'enseigne, abri à
     chariots, parking de 17 places avec lampadaires, des clients devant les vitrines.
   - Outils : `PartsBuilder` (base commune de `GolfBuilder` et `VillasBuilder`),
     `IslandMap.gardens` (jardins clos notés par `StreetInfra`), captures `--near=villa`,
     `--near=pavillon`, `--at=Golf`, `--at="Plaza Las Palmeras"`.
   - Mesures (`--bench=10`, PC de développement, avant → après l'étape) : golf 271 → 321
     appels de dessin (parcours, club-house, golfeurs), physique 3,0 → 3,3 ms ; Les Hauts 338 →
     353 et 3,0 → 3,7 ms (pire image isolée) ; Palmiers 386 → 392, physique 4,1 → 3,6 ms
     (bruit). Génération de l'île : +25 ms (villas).
6. ✅ **Météo et cohérence** (`6f6bbfc`)
   - **Météo** (`Weather`, nœud « Meteo » de l'île, sel 131) : prévision tirée du jour
     (`forecast(day)`, toujours dans le même ordre, jour 1 toujours beau). Une averse un jour
     sur trois (107 jours sur 300), de 3 à 5 h de jeu (3 à 5 minutes), qui commence entre 7 h et
     21 h, montée et descente en 20 minutes de jeu ; une averse du soir déborde sur le lendemain.
     Brouillard du matin trois fois sur dix : de 3 h 30, épais de 5 h à 7 h, levé entre 8 h 30
     et 10 h. Les routes mouillent en 36 minutes de jeu et sèchent en 2 h 30. Menu Debug
     « Météo » : auto, pluie forcée, brouillard forcé, beau temps forcé (avec la prévision du
     jour) ; capture `--weather=pluie|brouillard|beau`. Un message annonce l'averse et le
     brouillard (pas au chargement).
   - Rendu : 2 000 gouttes (`GPUParticles3D`, `shaders/rain.gdshader` : traits verticaux
     tournés vers la caméra, plus sombres la nuit, effacés de près et de loin) dans une boîte
     de 44 × 44 m qui suit la caméra (en avance sur la voiture), préparées sous l'écran de
     chargement ; bruit de pluie synthétisé (bruit filtré en boucle de 2 s, fondu). Globale
     de shader `wetness` : routes plus sombres, luisantes (reflet du ciel), flaques plus
     lisses, pistes de terre moins brillantes ; dessus des toits, trottoirs et voitures plus
     sombres et brillants ; reflet des lampadaires sur la route mouillée la nuit. Ciel
     couvert, brouillard en profondeur (25 à 420 m sous la pluie, 4 à 140 m dans le
     brouillard épais), soleil voilé.
   - Jeu : adhérence des pneus sur route mouillée (Sedanita, de 90 à 0 km/h : 26 m au sec,
     36 m mouillé), phares allumés par temps gris même le jour, circulation 20 % plus lente
     (`caution()`) et moins dense, passants moins nombreux (35 %) et plus pressés ; plages,
     transats, bancs, golf, piscines, stands et paillotes se vident (`RAIN_SHY_POINTS`,
     `_shelter` : ceux qui sont hors de vue s'en vont). Témoins et police voient moins loin
     (× 0,8 sous la pluie, × 0,55 dans le brouillard), mais entendent pareil.
   - **Une boutique par quartier** (sauf la brousse et l'îlot) : Beignets de Morue (port),
     Caviar & Co (supérette des Hauts), Le 19e Trou (golf), Snack de la Piste (aérodrome),
     station Gasolina El Volcán. Clé `zone` dans `L.SHOPS` (le quartier exigé) ; ajoutées
     en fin de liste, les autres boutiques n'ont pas bougé.
   - **Mélange aux frontières** : `IslandMap.mixed_zone_at` tire le quartier d'un passant ou
     d'une voiture de la circulation dans un disque de 90 m (un point à la frontière du
     ghetto et du centre-ville : 20 à 60 % du voisin ; en plein centre : jamais).
   - Outil : `--endurance=<minutes>` (temps × 10, tour de l'île toutes les 40 s, météo et
     véhicules qui changent, une ligne de mesures par minute, bilan).
   - Mesures de toute l'île (`--bench=10`, PC de développement, avant → après l'étape) :
     appels de dessin planque 298 → 293, centre-ville 517 → 535, port 307 → 300, Grande Plage
     371 → 389, pontons 311 → 327, Les Hauts 353 → 382 (Caviar & Co), golf 311 → 336 (Le
     19e Trou), Palmiers 402 → 399, aérodrome 246 → 247, sommet du volcan 196 → 196. Physique
     et temps de jeu identiques, à la précision près (sans rendu, onze mesures au
     centre-ville : physique de 5 à 12 ms d'une mesure à l'autre pour une même version, jeu
     2,1 à 2,5 ms). La pluie ne coûte rien de visible : centre-ville 509 appels sous la pluie,
     514 au sec (moins de passants et de voitures pour 2 000 gouttes).
   - **Test d'endurance de 30 minutes** (`--endurance=30`, sans rendu, temps × 10, soit
     13 jours de jeu, 45 lieux, toutes les météos, véhicules pris et laissés) : aucune erreur,
     aucun nœud orphelin, ressources stables (251). Objets 33 600 → 34 600 et mémoire 281 →
     299 Mo, de moins en moins vite (+10 Mo les 10 premières minutes, +4 Mo les 10
     dernières) : c'est la réserve de passants qui se remplit (gardés pour resservir, 44 au
     plus) ; pas de fuite trouvée. À confirmer sur le téléphone (point 19 plus bas).
   - Météo : les gouttes ne sont plus renvoyées au serveur de rendu à chaque image par beau
     temps (seulement quand elles apparaissent ou disparaissent).

Plus tard, comme prévu : voler et naviguer (J7), acte 2 (J7), bijouterie et banque (J8).

## À tester sur le téléphone (J6)

Après la liste du J5 (ou en même temps). Menu Debug : « Téléporter » emmène aux lieux,
« Véhicule » fait apparaître chaque engin devant soi, « Météo » force la pluie ou le
brouillard, « Stats » affiche les FPS.

Engins :

1. Moto **Rayo 250** (garée en ville, ou « Véhicule » dans le menu Debug) : elle tient debout,
   penche dans les virages. Agréable au joystick ? À l'inclinaison ? Un gros choc (un mur à
   60 km/h) envoie Marisol par-dessus le guidon ; monter sur la moto couchée la relève.
2. Scooter, moto-cross, quad, buggy, voiturette de golf : chacun a-t-il son caractère ? Le quad
   et la moto-cross dans la boue de la carrière ?

Tout-terrain :

3. « Téléporter : Rallye du Volcan », bouton du rallye : 15 portes, chrono. Trop long ? Trop
   dur ? Portes faciles à voir ?
4. Un saut unique (dix tremplins de terre au bord des routes de l'île) : ralenti, 150 $.
5. Volcan : jungle, cratère qui fume, carrière, cascade (« Téléporter : Cascade ») ; FPS dans
   la jungle dense ? Trouver la cabane de l'ermite et son magot.

Port, aérodrome :

6. « Quai du cargo » : monter sur les conteneurs par l'escalier de caisses, sur le cargo par la
   passerelle. Sortir une arme près des vigiles : ils tirent ?
7. Liste d'export (panneau sur le quai) : livrer un des modèles du jour sur l'emplacement
   « EXPORT ».
8. Aérodrome : avions, tour de contrôle, mécanos, Snack de la Piste.

Plage, marina :

9. « Grande Plage » le jour : promenade, maîtres-nageurs, paillotes, policier à quad. Un délit
   sous ses yeux : il poursuit sur le sable ?
10. « Pontons » : bateaux, capitainerie, *La Dolce Mafia* au large ; FPS ?

Les Hauts, golf, Palmiers :

11. Les Hauts : villas, piscines, vigiles devant certains portails ; voler une Vendetta Turbo
    garée : alarme, une étoile.
12. Golf : trous, golfeurs, club-house, voiturettes ; Palmiers : flamants roses, Plaza Las
    Palmeras et ses clients.

Météo et cohérence :

13. « Météo : pluie forcée » : gouttes, bruit de pluie, ciel gris, routes luisantes et flaques ;
    la nuit, reflets des lampadaires. Joli ? Les FPS tiennent-ils (surtout au centre-ville) ?
14. Sous la pluie : la voiture glisse-t-elle et freine-t-elle plus long sans être pénible ?
    Les rues et la plage se vident-elles ?
15. « Météo : brouillard forcé » : trop épais, pas assez ?
16. Retour en « auto » : la pluie s'arrête, les routes sèchent peu à peu. En jouant, une
    averse environ un jour sur trois (message à l'écran) : trop souvent, pas assez ?
17. Nouvelles boutiques : Beignets de Morue (port), Caviar & Co (Les Hauts), Le 19e Trou
    (golf), Snack de la Piste (aérodrome), Gasolina El Volcán (route du volcan) : acheter,
    braquer. « Boutique » dans le menu Debug y emmène.
18. Aux frontières (ghetto et centre-ville, par exemple), passants et voitures des deux
    quartiers mélangés : naturel ?

Endurance :

19. Une partie de 30 minutes en traversant toute l'île : FPS au début et à la fin, téléphone
    qui chauffe, saccades, plantage ? Noter les endroits où les FPS passent sous 50.

## J5 : avancement

Découpage validé par le joueur (un push et un APK par étape, enchaînés). Ses choix : échec =
« Réessayer au point de reprise » ; sauvegarde = automatique après chaque mission + la planque,
un seul emplacement.

1. ✅ **Planque et sauvegarde** (`abc6b44`)
   - `SaveGame` (`user://partie.json`, version 1, écriture via un fichier temporaire) :
     jour, heure, argent, vie, armes, `GameState.flags`. Relue une fois au lancement
     (`--new-game` l'ignore), « Nouvelle partie » dans le menu Debug.
   - `Hideout` devant la laverie Burbujas (`LandmarkModel.PLANQUE`) : dormir = fondu, matin,
     soin, sauvegarde. `DayNight` compte les jours ; horloge dans le HUD.
   - Piège : paramètre d'instance `lights_on` perdu au chargement (`DayNight.refresh_lights`).
2. ✅ **Moteur de missions** (`ff538da`)
   - `MissionData` (`data/missions/*.tres`) + étapes `MissionStep` ; `Missions` (donneurs,
     dialogues, GPS, repère, réussite, échec, reprise) ; `MissionHud` (consigne, dialogues,
     proposition, échec).
3. ✅ **Garage de Tío Fredo** (`0ed68e1`)
   - `Vehicle.health` (chocs, balles), fumée, `engine_factor`, épave. `Workshop` +
     `WorkshopMenu` : réparer, repeindre (efface les étoiles si la police ne la voit pas),
     revendre (3 par jour).
4. ✅ **Acte 1, première partie** (`bc0cefd`)
   - Missions `fredo_1`, `chucho_1`, `chatarra_1`, `fredo_2`. Étapes `StepGive`, `StepRob`
     (`ShopSite.times_robbed`), `StepRepaint`, chrono `StepGoTo.time_limit`,
     `StepLoseWanted.wait`, `StepSteal.wanted_stars`. Nouveau donneur : Don Chatarra.
5. ✅ **Acte 1, les Requins du Bitume** (`77c7ddc`)
   - `GangCrew` + `Gangster` (`scripts/gangs/`, sur le modèle de `Cop`), `StepEliminate`,
     `StepSteal.guards`. Lieu « QG des Requins » (-720, 280). Missions `chucho_2`,
     `chatarra_2`, `morue_1`, `chucho_3` (finale). Donneur : Capitaine Morue (port).
   - Équilibrage : `GangCrew.MAX_SHOOTERS` = 3 tireurs à la fois, 7 points par balle ;
     Kévin 3,2 fois plus solide.
6. ✅ **Jobs** (`2ca4b68`)
   - `taxi.tres` (`body_style` `taxi`, enseigne lumineuse), `Jobs` (niveaux construits à la
     volée), `StepPickup`, `StepGoTo.point`/`stop`, `MissionRun.adopt` (le taxi reste à elle).

Mesures (PC de développement) : la bande de la finale coûte moins de 2 ms par image (une
image à 6,5 ms au déclenchement). Taxi au centre-ville : 458 appels de dessin.

Mesures du J6 (`--bench=10`, PC de développement) : cascade (jungle dense) 234 appels de
dessin, 264k triangles, physique 2,9 ms ; départ du rallye 144 appels ; carrière 164 ; ghetto
289.

## À tester sur le téléphone (J5)

Sauvegarde et planque :

1. Lancer le jeu : départ devant la planque (laverie Burbujas, de nuit les machines sont
   éclairées). Horloge « Jour 1 · ... » en haut à droite.
2. « Dormir (et sauvegarder) » devant la porte : fondu, réveil, vie pleine, « Partie
   sauvegardée ». Refusé avec des étoiles.
3. Fermer complètement le jeu et le relancer : « Partie reprise », même argent, mêmes armes,
   même jour.

Missions (dans l'ordre) :

4. Tío Fredo devant le garage (icône « ! », aussi sur le radar et la carte), « Parler »,
   « Commande spéciale » : voler la Vendetta rouge, la ramener sans étoiles et pas trop
   abîmée.
5. Rater exprès (se faire arrêter, ou détruire la voiture) puis « Réessayer » : on repart
   au point de reprise, au volant.
6. « Fin de mois » (Chucho) : il prête son pistolet, braquer la supérette, semer la police,
   revenir. Les explications du braquage sont-elles claires ?
7. « Tombées du camion » (Don Chatarra, casse près du port) : le chrono de 2 min 30 est-il
   trop serré, ou trop large ?
8. « Peinture fraîche » (Fredo) : la 4x4 au QG des Requins, deux étoiles, la faire repeindre
   à l'atelier (offert).
9. « Racket à la laverie » (Chucho) : trois Requins au bout de la rue.
10. « Ferraille et plomb » (Don Chatarra) : la dépanneuse gardée par quatre Requins.
11. « Poisson pas frais » (Capitaine Morue, au port) : livraison en 3 min.
12. Finale « Le Grand Kévin » (Chucho) : la mitraillette, sept ennemis dont Kévin. Trop dur ?
    Trop facile ? FPS pendant la fusillade ?
13. Combien de temps pour tout l'acte 1 (objectif : environ une heure) ?

Garage et jobs :

14. Jauge d'état au-dessus du compteur ; foncer dans des murs : fumée, moteur qui faiblit,
    épave.
15. Atelier (emplacement bleu devant le garage, s'arrêter, bouton « Atelier de Tío Fredo ») :
    réparer, repeindre avec des étoiles quand la police ne te voit pas, revendre une voiture
    volée (3 par jour).
16. Trouver un taxi jaune (centre-ville surtout), « Faire le taxi » : prendre le client, le
    déposer à temps, enchaîner quelques courses, « Fin du service ».
17. Au volant d'un fourgon : « Livraisons express ».

## Ville dense : avancement

Demandé par le joueur après le J4 : « revoir un peu les graphismes », plus de détails
(mairie, déchetterie, hangar, garage, bâtiments municipaux, infrastructures urbaines), plus
de densité, des véhicules variés (dépanneuse, camionnette, moto) et la casse des petits
objets. Ses choix : modèles procéduraux, plus Blender pour les deux grands monuments ; moto
en décor pour l'instant ; la dépanneuse remorque vraiment ; casse : cabines (choc fort),
lampadaires et feux pliés, bouches d'incendie, vitres qui éclatent (pas de mobilier qui
vole). Une étape = un push et un APK.

1. ✅ **Bâtiments et densité** (`e25a210`)
   - Rangées d'immeubles derrière ceux de la rue (`_place_back_rows`, `L.SEED + 67`) et cœurs
     de pâtés (`_fill_blocks`, `+73`) : environ 2 650 bâtiments. `Building.row`.
   - Toits et détails (`_dress_buildings`, `+71`) construits par `BuildingDetails` : un cube et
     un cylindre unitaires en MultiMesh par morceau d'île, une couleur par instance.
   - Collisions des immeubles par carrés de 64 m (`COLLISION_CELL`). Option `--bench=<s>`.
2. ✅ **Bâtiments publics et industriels** (`2f865ef`)
   - `LandmarkModel` (`scripts/world/services/`) : mairie et église chargées depuis
     `models/buildings/*.glb` (sources Blender dans `models/sources/`, ignorées par Godot),
     couleurs des matériaux converties en linéaire (`srgb_to_linear`) ; le reste en boîtes.
     Placés avec les services du J4 (`_place_services`, `+61`).
   - Stations-service Gas Flamingo : boutiques de type `station` (`ShopModel`, auvent).
3. ✅ **Infrastructures urbaines** (`7051c92`)
   - `StreetInfra` (génération, `+79`) et `StreetInfraBuilder` (construction) : feux,
     passages piétons, lignes électriques, panneaux, parkings, clôtures
     (`shaders/chain_link.gdshader`).
   - `TrafficSignals` : cycle commun, lampes animées par `shaders/traffic_light.gdshader`
     (données par instance : décalage, groupe ; groupe 2 = orange clignotant). La
     circulation s'arrête au rouge (`Traffic.red_light`). Feux du ghetto en panne
     (`ZoneData.broken_signals`).
   - Collisions du mobilier : un corps statique par morceau d'île (`chunk_body`).
4. ✅ **Véhicules** (`70f2450`)
   - `furgon.tres` (camionnette), `grua_paco.tres` (dépanneuse, `livery`), `rayo_250.tres`
     (moto, `drivable = false`, pose `RIDE`). `VehicleCatalog.is_car()`.
   - `TowHitch` : attelage par `Generic6DOFJoint3D` (avant soulevé ou arrière), ou sur rails
     pour la circulation (remorque qui suit). Bouton tactile « Remorquer », touche T.
   - Moto couchée au choc (`Vehicle.is_knocked_down`).
5. ✅ **Destructibilité** (`7274c3e`)
   - `Breakables` (`scripts/world/breakables.gd`, nœud de l'île) : les objets sont des
     instances des MultiMesh du mobilier (`IslandBuilder.prop_slots`, `pool_slots`). Casser =
     instance à l'échelle zéro, forme de collision coupée (`body_set_shape_disabled`), épave
     posée à côté. Le choc est vu une image avant le contact (position, vitesse vers l'objet).
   - Seuils : `BREAK_SPEED` (lampadaire et feu 6 m/s, cabine 9, bouche d'incendie 1,5),
     vitrine 7 m/s. Réparation à plus de 200 m et hors du champ de la caméra.
   - Feu plié : `Traffic.set_signals_working(j, false)`, les autres feux du carrefour en
     groupe 2. Cabine : `Breakables.point_broken(idx)` (police et passants l'évitent).
   - Vitres : `EventBus.bullet_hit` (émis par `Combat`), `Vehicle.shatter_glass`,
     `ShopSite.shatter` ; `shaders/glass.gdshader` a un uniform d'instance `shatter`
     (centre, rayon) : éclats de Voronoï troués et fendillés. Vitrines du décor : un maillage
     de verre brisé par-dessus.
   - Tout ce qui sert au choc est préparé au chargement (sons, maillages) : un nouveau
     `StandardMaterial3D` posé au moment du choc coûtait 30 ms de compilation.
   - `--casse[=rayon]` : tout casser autour de l'héroïne (captures).

Mesures (`--bench=10`, PC de développement) : ghetto 344 appels de dessin, physique 2,3 ms ;
centre-ville 443 appels, physique 4,3 ms ; port 224 appels, 2,2 ms.

## Retours du joueur sur « Ville dense »

« Tout va bien dans le jeu » : la liste de tests de « Ville dense » est validée.

## Retours du joueur sur le J3 (Poco F5)

- Soleil noir : corrigé. Performances : « ça tourne bien », chargement correct.
- Passants : « pas mal pour l'instant ». Circulation : OK. Boutiques et menu : « nickel ».
  Blessures et mort : OK. Billets : OK.
- **Priorité donnée par le joueur : le gameplay d'abord.** L'habillage et les graphismes
  seront retravaillés à la fin, une fois le gameplay bon. Ne pas passer de temps sur le visuel
  pendant le J4, sauf pour la lisibilité (étoiles, cibles, sang).

## Bugs connus

- ~~**CI : tests bloqués**~~ **corrigé** (deux fois pendant le J6, la seconde au push de
  l'étape 5) : le chien de garde de `tools/test.sh` a donné la pile : le jeu attendait le verrou
  audio en créant un son. Cause (lue dans les sources de Godot, reproduite en local) : la lecture
  d'un `AudioStreamGenerator` garde un simple pointeur vers lui et le relit pendant son fondu
  d'arrêt ; libéré avec la voiture de l'héroïne, il donnait un débit délirant et le fil audio
  mixait sans fin en gardant le verrou. `VehicleAudio` partage maintenant un seul générateur,
  jamais libéré (test `test_engine_generator_outlives_the_cars`). Sur le téléphone, ça pouvait
  couper le son, voire figer le jeu, après être descendue d'une voiture qui disparaît ensuite.
- **Test des billets ramassés** (`test_run_over_passer_by_drops_cash`) : raté une fois sur six
  suites complètes pendant le J6 (3/6) (billets pas ramassés), jamais seul. **Trouvé au J7
  (1/6)** : les billets tombent au hasard jusqu'à 0,8 m du passant (en x et en z), le test
  posait l'héroïne à un point fixe à côté ; dans le pire coin, elle était à 1,49 m, hors de
  portée (1,3 m). Le jeu n'avait rien : le test la pose maintenant sur les billets.

Les deux bugs remontés après le J3 (braquer une voiture de la circulation, roues cachées par
la carrosserie) sont corrigés et validés par le joueur.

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

Liste envoyée au joueur à la fin du J4. Réponse : « nickel sur portable », rien à corriger.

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
