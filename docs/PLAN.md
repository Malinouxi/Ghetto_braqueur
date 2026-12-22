# Ghetto Braqueur — Plan de développement

> Jeu d'action en monde ouvert (type GTA-like) sur une petite île, pour Android.
> Appareil de référence : **Poco F5**.
> Version du plan : **0.2** (décembre 2026) : intègre les [décisions](#13-décisions-et-questions) prises avec toi.
> L'histoire principale est détaillée dans [`HISTOIRE.md`](HISTOIRE.md).

## Sommaire

1. [Vision et piliers du fun](#1-vision-et-piliers-du-fun)
2. [Choix technique : Godot 4](#2-choix-technique--godot-4)
3. [Cible matérielle et budget de performance](#3-cible-matérielle-et-budget-de-performance)
4. [L'île : géographie et zones](#4-lîle--géographie-et-zones)
5. [Systèmes de jeu](#5-systèmes-de-jeu)
6. [Contrôles tactiles](#6-contrôles-tactiles)
7. [Direction artistique et assets](#7-direction-artistique-et-assets)
8. [Architecture logicielle](#8-architecture-logicielle)
9. [Pipeline de production](#9-pipeline-de-production)
10. [Feuille de route (jalons)](#10-feuille-de-route-jalons)
11. [Évolutions à long terme](#11-évolutions-à-long-terme)
12. [Risques et parades](#12-risques-et-parades)
13. [Décisions et questions](#13-décisions-et-questions)

---

## 1. Vision et piliers du fun

**Pitch** : 1980. Marisol « La Chispa » Vega, jeune mécanicienne cubaine, débarque sur l'île
de **Puerto Ghetto** avec une dette envers des contrebandiers. Du ghetto aux villas, elle
gravit un à un les échelons de la mafia jusqu'à devenir **la Marraine**, avant que tout ne
s'effondre en 1986. Parodie et humour noir, sang compris. Voir [`HISTOIRE.md`](HISTOIRE.md).

À côté de l'histoire, des **missions annexes** rapportent de l'argent ou des **armes
inédites** (fusil-harpon, club de golf, lance-flammes artisanal…).

| Pilier | Concrètement |
|---|---|
| **Conduire est un plaisir** | Physique arcade réglée pour le fun : drift contrôlable, sauts, surfaces qui changent vraiment la conduite. |
| **Le monde réagit** | Les PNJ voient, fuient, filment et appellent la police. La police enquête, poursuit et encercle : le chaos naît des systèmes, pas de scripts. |
| **Sessions courtes et intenses** | Sur mobile, une activité complète tient en 3 à 10 min : braquage express, course, livraison, mission. |
| **Liberté de fuite** | Terre, mer, air : chaque braquage peut se terminer de plusieurs façons. |
| **Ascension visible** | Du ghetto aux villas : argent, planques, véhicules, réputation. |

**Règle d'or : le fun d'abord, le réalisme ensuite.** Chaque jalon se termine par une session
de jeu sur le Poco F5 avec une seule question : « est-ce qu'on a envie de rejouer ? ».

### Les années 80, partout dans le jeu

L'époque n'est pas qu'un décor : elle change aussi les mécaniques.

| Domaine | Ce que ça donne |
|---|---|
| **Pas de téléphone portable** | Les témoins doivent **courir jusqu'à une cabine téléphonique** (ou un téléphone fixe) pour appeler la police : on peut les rattraper, couper la ligne ou casser la cabine. |
| **Missions** | Des **cabines qui sonnent** quand on passe à côté, et un **bipeur** qui affiche un numéro à rappeler. |
| **Véhicules** | Berlines carrées, breaks à panneaux bois, muscle cars, supercars en coin, Jeeps, hors-bords de course « cigarette », hélicos et hydravions d'époque. Noms parodiques inventés. |
| **Ambiance** | Néons la nuit, couleurs pastel, palmiers, couchers de soleil dégradés ; mode à épaulettes, chemises hawaïennes, coupes mulet, survêtements. |
| **Radio** | Autoradio à cassette, stations parodiques : synthpop, salsa, disco tardive, hip-hop naissant, talk-show. Musiques libres de droits dans le style. |
| **Lieux** | Salle d'arcade (mini-jeux), vidéo-club, boîte disco, magasin de hi-fi, laverie. |
| **Objectifs** | L'appareil photo est un Polaroid ; pas de GPS dans la fiction (le radar reste une convention de jeu). |
| **Interface** | Polices d'époque sous licence libre (style néon, terminal, arcade), compteur de vitesse digital. |

---

## 2. Choix technique : Godot 4

**Moteur : Godot 4** (dernière version stable au démarrage, puis figée pendant le développement).
**Langage : GDScript typé statiquement.** Du C++ (GDExtension) seulement pour les points chauds
que le profileur aura identifiés (simulation de trafic, foule).

### Pourquoi Godot

- **Rendu « Mobile » Vulkan**, bien adapté à l'Adreno 725 du Poco F5, avec le rendu
  « Compatibility » (OpenGL ES 3) en secours.
- **Physique Jolt intégrée** (depuis Godot 4.4) : rapide et stable avec beaucoup de corps et de véhicules.
- **Scènes et ressources au format texte** (`.tscn`, `.tres`) : tout le projet est versionnable,
  lisible et comparable dans git. Je peux écrire et modifier directement le code, les données
  et les scènes, ce qui accélère beaucoup un développement assisté par IA.
- **Export Android en ligne de commande** : la CI GitHub produit un APK à chaque push, que tu installes
  sur le téléphone sans rien installer sur un PC.
- **Gratuit et open source (MIT)** : pas de royalties, pas de licence à activer pour compiler.
- **Outils intégrés** : NavigationServer (navmesh et évitement), `VisibilityRange` (LOD et HLOD),
  occlusion culling, AnimationTree, reciblage d'animations, profileur, débogage à distance sur l'appareil.

### Ce qu'on écrit nous-mêmes (de toute façon souhaitable pour le fun)

- **Physique de véhicule arcade** : le `VehicleBody3D` intégré est trop limité. On fait un contrôleur
  à rayons (raycast) maison, avec modèle de pneus et surfaces (voir [§ 5.1](#51-véhicules-terrestres-et-adhérence)).
- **Terrain** : heightmap découpée en tuiles, générée par un outil maison. Pas de dépendance native
  à maintenir pour Android.
- **Systèmes de monde ouvert** (population, trafic, police) : maison, pensés pour le mobile dès le départ.

### Alternatives écartées

| Moteur | Pourquoi pas |
|---|---|
| Unity | Très mature sur mobile, mais scènes et prefabs difficiles à éditer hors de l'éditeur, licence à activer pour compiler en CI, éditeur lourd. |
| Unreal | Trop lourd pour un monde ouvert mobile en petite équipe, itérations lentes. |

---

## 3. Cible matérielle et budget de performance

**Poco F5** : Snapdragon 7+ Gen 2, GPU Adreno 725, 8 ou 12 Go de RAM, écran 2400×1080 à 120 Hz.

| Poste | Budget cible |
|---|---|
| Framerate | 60 FPS, avec une option 30 FPS « économie batterie ». Pas de 90/120 FPS au départ (chauffe). |
| Résolution 3D interne | ~75 % (≈ 1800×810) + upscaling FSR 1, réglable |
| CPU par frame | Physique ≤ 4 ms · IA et simulation ≤ 3 ms · gameplay ≤ 3 ms |
| GPU par frame | ≤ 12 ms |
| Draw calls visibles | ≤ ~500 |
| Triangles visibles | ≤ ~500 k |
| PNJ « complets » (physique + animation) | ≤ 25 simultanés |
| Véhicules avec physique active | ≤ 15 (+ véhicules « fantômes » sans physique au loin) |
| Ombres | 1 lumière directionnelle, 2 cascades, ≤ 80 m |
| RAM | ≤ 2,5 Go |
| Taille APK | ≤ 300 Mo |
| Endurance | 30 min de jeu sans descendre sous 50 FPS (test thermique à chaque jalon) |

**Leviers** :

- texture palette partagée : très peu de matériaux, donc beaucoup de regroupement des draw calls ;
- LOD automatique à l'import et `VisibilityRange` ;
- HLOD par quartier, pour la vue depuis un hélicoptère ou un avion ;
- occlusion culling en ville ;
- pooling d'objets, sans instanciation pendant le jeu ;
- simulation par niveaux de détail pour les PNJ et le trafic ;
- presets graphiques Bas, Moyen et Haut.

On gère aussi la zone sûre de l'écran (poinçon de la caméra) et la limite de lumières par objet
du rendu Mobile : les phares de nuit n'ont pas d'ombres et leur nombre est plafonné.

---

## 4. L'île : géographie et zones

**Taille cible** : environ 2,5 × 2 km de terres, soit ~75 s pour traverser à 120 km/h, entourées d'une
zone maritime jouable d'environ 5 × 5 km. L'échelle sera validée tôt avec un blockout ([jalon 2](#10-feuille-de-route-jalons)).

```
                              N ↑
          ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~
      ~ ~   AÉRODROME ═════╗          (phare nord)          ~ ~
    ~ ~                    ║     ▲  VOLCAN & JUNGLE            ~ ~
   ~ ~  PORT & INDUSTRIE   ║    ▲▲▲  zone tout-terrain :        ~ ~
  ~ ~   docks, containers  ║   pistes, carrière, cascade         ~ ~
  ~ ~                                                             ~ ~
  ~ ~   GHETTO          QUARTIER MOYEN         QUARTIER RICHE      ~ ~
  ~ ~   cités, garages  pavillons, mall        villas sur falaise  ~ ~
  ~ ~                                          golf                ~ ~
   ~ ~           CENTRE-VILLE                  MARINA (yachts)    ~ ~
    ~ ~          tours, banque, commissariat                     ~ ~
      ~ ~   ░░░░░░ GRANDE PLAGE · promenade · bars ░░░░░░      ~ ~
          ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~ ~        ◊ ÎLOT
                                                                (crique des contrebandiers)
```

La géographie suit la logique sociale : le ghetto est collé au port et à ses nuisances, les
riches sont perchés sur les falaises avec vue, à côté de leur marina. **Toute l'île est ouverte
dès le début** (la liberté fait partie du fun). La difficulté vient des zones elles-mêmes :
plus un quartier est riche, plus la sécurité et la police y sont rapides.

| Zone | Richesse | PNJ typiques | Véhicules | Lieux clés | Police / sécurité |
|---|---|---|---|---|---|
| **Ghetto** | 0,15 | habitants, gangs, vendeurs à la sauvette | épaves, vieilles berlines, pickups rouillés, scooters | planque de départ, prêteur sur gages, garage clandestin, épicerie de nuit | réponse lente, gangs hostiles |
| **Port & industrie** | 0,25 | dockers, vigiles, routiers | camions, chariots élévateurs, utilitaires | docks, cargo, entrepôts (contrebande) | moyenne |
| **Quartier moyen** | 0,5 | familles, ados, joggeurs | compactes, SUV familiaux, monospaces, motos | centre commercial, station-service, fast-food, carrosserie | normale |
| **Centre-ville** | 0,65 | employés, touristes, sans-abri | berlines, taxis, bus, livraisons | banque, bijouterie, commissariat central, hôpital (héliport), hôtel | rapide, caméras |
| **Plage & front de mer** | 0,55 | touristes, surfeurs, maîtres-nageurs, vendeurs | buggies, quads, cabriolets | stands de nourriture, location de jet-skis, bars de plage | patrouilles à pied et en quad |
| **Quartier riche** | 0,95 | résidents fortunés, gardes privés, jardiniers | sportives, supercars, SUV de luxe, limousines | villas, concessionnaire, golf, club privé | très rapide + sécurité privée |
| **Marina** | 0,9 | plaisanciers, serveurs | yachts, hors-bord, jet-skis | location de bateaux, yacht du « parrain » | garde-côtes |
| **Zone tout-terrain** | spéciale | randonneurs, campeurs, ermites | 4x4, quads, buggies, motocross | parc de sauts, carrière boueuse, cabane cachée | faible (accès difficile) |
| **Aérodrome** | spéciale | pilotes, mécaniciens | avions légers, hélicoptères | école de pilotage (tutoriel de vol), hangar de contrebande | sécurisé |
| **Îlot** | spéciale | contrebandiers | bateaux | crique cachée, phare, planque secrète | aucune |

### La richesse pilote ce qu'on voit

Chaque zone est une ressource `ZoneData` :

```gdscript
# data/zones/ghetto.tres (ZoneData), version simplifiée
id = "ghetto"
wealth = 0.15
ped_table = { "habitant_pauvre": 60, "gang": 15, "vendeur": 10, "sdf": 15 }
vehicle_table = { "epave": 30, "berline_vieille": 35, "pickup_rouille": 20, "scooter": 15 }
density_by_hour = Curve        # pic de 18 h à 2 h
police_response_s = 90         # contre 15 s dans le quartier riche
vehicle_dirt = 0.8             # saleté et rouille des véhicules générés
```

- Une **carte des zones** (image basse résolution, 1 pixel = 4 m, couleur = identifiant de zone)
  donne la zone en un seul accès mémoire, n'importe où. Aux frontières, les tables de spawn se
  mélangent pour éviter les transitions brutales.
- Les **véhicules garés** utilisent les mêmes tables que la circulation.
- L'**état des véhicules** suit la richesse : rouille et saleté dans le ghetto, carrosserie brillante
  chez les riches. C'est un paramètre de shader par instance, sans matériau supplémentaire.

---

## 5. Systèmes de jeu

### 5.1 Véhicules terrestres et adhérence

**Modèle** : un `RigidBody3D` et un rayon par roue.

1. **Suspension** : ressort et amortisseur donnent la force normale `N` de chaque roue.
2. **Pneu** : les glissements longitudinal et latéral produisent des forces, bornées par le
   **cercle de friction** `μ × N`.
3. **Adhérence** : `μ = surface.adhérence × pneu.affinité[surface] × météo(surface) × état_du_pneu`.
4. **Résistance au roulement** par surface : le sable freine, la boue enlise.
5. **Assistances arcade réglables par véhicule** : stabilité, contre-braquage automatique, contrôle
   en l'air pour rattraper un saut, anti-retournement, aide au drift. **Les valeurs physiques
   servent le fun, pas la simulation.**

**Détection de la surface** : chaque collision statique porte un `SurfaceData` (route, trottoir,
ponton…). Sur le terrain, la surface est lue dans la carte des textures au point de contact de la roue.

| Surface | Adhérence | Roulement | Retours visuels et sonores |
|---|---|---|---|
| Asphalte sec | 1,00 | très faible | traces de pneus, crissements |
| Asphalte mouillé | 0,70 | faible | gerbes d'eau, aquaplaning à haute vitesse |
| Pavés / béton | 0,90 | faible | vibrations |
| Terre battue | 0,65 | moyen | nuage de poussière |
| Gravier | 0,55 | moyen | projections, bruit de cailloux |
| Herbe | 0,50 | moyen | touffes arrachées |
| Sable (plage) | 0,40 | fort | ensablement, gerbes de sable |
| Boue | 0,35 | très fort | éclaboussures, enlisement |
| Bois (pontons) | 0,80 | faible | claquements |

**Affinité pneu × surface** (multiplicateur) :

| Pneus | Asphalte | Terre / gravier | Sable | Boue |
|---|---|---|---|---|
| Route | 1,0 | 0,8 | 0,7 | 0,6 |
| Sport | 1,15 | 0,65 | 0,5 | 0,4 |
| Tout-terrain | 0,9 | 1,1 | 1,2 | 1,3 |

Résultat : une supercar est reine sur la route côtière mais ridicule sur la plage, et le vieux
4x4 du ghetto devient le meilleur choix pour fuir par la jungle. **Choisir son véhicule de fuite
devient un vrai choix tactique.**

**Autres éléments** :

- transmission (traction, propulsion, 4x4), transfert de masse, boîte automatique ;
- dégâts visuels (pièces qui se détachent, carrosserie cabossée, fumée, feu) et mécaniques
  (perte de puissance, direction qui tire) ;
- pneus crevés par une herse : l'adhérence chute ;
- deux-roues (motos, scooters, motocross) avec un modèle arcade dédié : inclinaison simulée,
  pas de physique pure.

### 5.2 Véhicules maritimes

- **Flottabilité** : des points d'échantillonnage sur la coque, comparés à une fonction de vagues
  (formule de Gerstner) calculée à l'identique sur le CPU et dans le shader de l'eau, pour que
  la physique corresponde à ce qu'on voit.
- Traînée, poussée de l'hélice à l'arrière, gouvernail : les bateaux sautent sur les vagues et le
  jet-ski peut faire des figures.
- Véhicules : jet-ski, hors-bord, bateau de pêche, yacht, vedette des garde-côtes.
- Le joueur peut nager ; la plongée viendra plus tard.

### 5.3 Véhicules aériens

- **Hélicoptère en premier** : c'est le plus fun sur une petite île. Modèle arcade auto-stabilisé :
  altitude, lacet, et on incline pour avancer.
- **Avion léger** ensuite : portance proportionnelle à la vitesse au carré, décrochage, trim
  automatique, décollage et atterrissage simplifiés.
- Plus tard : hydravion (il combine la flottabilité et le vol), ULM, parachute.
- Limite de la carte : une zone de turbulences repousse doucement le joueur vers l'île.

### 5.4 Personnage et combat

- `CharacterBody3D` et caméra à la troisième personne (`SpringArm3D`) : sprint, saut, franchissement
  de petits murets, nage.
- **Voler un véhicule** : on sort le conducteur de force, on démarre en trombe.
- **Armes** au départ : mêlée, pistolet, pistolet-mitrailleur, fusil à pompe. Fusil d'assaut et
  grenades plus tard.
- **Visée mobile** : verrouillage automatique de la menace la plus proche, tap pour changer de
  cible, visée libre en option.
- Santé et gilet pare-balles.
- **Sang** : impacts, éclaboussures et traces au sol (décalcomanies en pool, peu coûteuses),
  activé par défaut et désactivable dans les réglages.
- **Armes inédites** : certaines armes ne s'obtiennent qu'en terminant des chaînes de missions
  annexes (voir [`HISTOIRE.md`](HISTOIRE.md)).
- Mort : retour à l'hôpital, avec une partie de l'argent perdue. Arrestation : sortie du
  commissariat, sans les armes et avec une partie de l'argent en moins.

### 5.5 PNJ qui vivent leur vie

**Simulation en trois niveaux de détail** :

| Niveau | Distance | Ce qui tourne |
|---|---|---|
| Complet | < 40 m | `CharacterBody3D`, AnimationTree, perception, navigation et évitement |
| Simplifié | 40 à 120 m | déplacement sur le graphe des trottoirs sans physique, animation à fréquence réduite |
| Virtuel | hors de vue | uniquement des données dans le gestionnaire de population |

- **Gestionnaire de population** : il fait apparaître et disparaître les PNJ dans un anneau autour
  du joueur, hors du champ de la caméra. La densité dépend de la zone, de l'heure et de la météo.
  Tous les objets viennent de pools.
- **« Points de scénario »** placés dans le monde, que les PNJ viennent utiliser selon leur archétype
  et l'heure : banc (s'asseoir, téléphoner), stand de nourriture (faire la queue, manger), rayons
  de magasin (flâner), serviette de plage (bronzer), mer (nager), arrêt de bus (attendre),
  distributeur de billets, terrasse de bar, parcours de jogging, chien à promener, voiture en panne
  (réparer)… Le monde paraît occupé pour un coût très faible.
- **PNJ persistants** (donneurs de missions, commerçants) : ils ont un vrai emploi du temps
  (maison, travail, bar).
- **Perception et réactions** : les événements (coup de feu, explosion, accident, vol, arme brandie)
  sont des « stimuli » avec un rayon. Les témoins, par la vue (cône) ou l'ouïe, réagissent selon
  leur archétype : fuir, se cacher, s'interposer, riposter (gangs, gardes), ou
  **appeler la police**. Années 80 obligent, le témoin doit d'abord **courir jusqu'à la cabine
  téléphonique** ou au téléphone fixe le plus proche, puis appeler pendant 5 à 10 s. Si tu le
  rattrapes avant, ou si la cabine est hors service, il n'y a pas de signalement. C'est une
  vraie mécanique de jeu.
- **Variété** : personnages modulaires et couleurs passées au shader par instance. On obtient des
  centaines de combinaisons avec très peu de matériaux.

### 5.6 Trafic

- **Graphe de voies** généré avec les routes : sens de circulation, carrefours, feux, limitations
  de vitesse, places de parking.
- **Conducteurs IA** : suivi de voie, respect des feux, freinage devant les obstacles, klaxon,
  dépassements. Réactions : panique, fuite, conducteur agressif (plus fréquent dans le ghetto) ou
  prudent (quartier riche).
- **Niveaux de détail** : près du joueur, un véhicule physique complet. Au loin, un véhicule
  « fantôme » qui glisse sur sa voie sans physique, et redevient physique quand on s'approche.
- **Services** : bus sur leur ligne, taxis, livraisons, et ambulances qui répondent aux
  événements (blessés).

### 5.7 Police

**Chaleur et étoiles** : chaque délit ajoute de la chaleur, mais seulement s'il est **vu**
(par un policier ou par un témoin qui a réussi son appel).

| Délit (s'il est vu) | Niveau typique |
|---|---|
| Bousculer un piéton, conduite dangereuse devant un policier | ★ (avertissement) |
| Vol de véhicule, agression | ★ |
| Coups de feu, braquage express | ★★ |
| Tuer un policier | +1 ★ |
| Braquage de bijouterie ou de fourgon | ★★★ |
| Braquage de banque | ★★★★ |

| Étoiles | Réponse |
|---|---|
| ★ | 1 ou 2 patrouilles ; arrestation si le joueur est à pied |
| ★★ | plus de voitures, tirs si le joueur est armé |
| ★★★ | barrages, herses, motards |
| ★★★★ | hélicoptère (projecteur la nuit), unité d'intervention, garde-côtes |
| ★★★★★ | tout le monde ; le port et l'aérodrome sont bouclés |

- **Zone de recherche** : quand la police perd le contact visuel, un cercle de recherche apparaît
  sur le radar autour de la dernière position connue. Il faut en sortir et rester caché quelques
  secondes pour semer les policiers.
- **Moyens de s'en sortir** : ruelles et cachettes (garages, sous les ponts), changer de véhicule,
  repeindre à la carrosserie hors de vue, changer de tenue, plonger, fuir par la mer ou les airs.
- **IA de poursuite** : poursuite sur le graphe routier puis direction directe de près, tentatives
  de tamponnage par l'arrière, barrages placés sur la route prédite du joueur.
- **La police réagit aussi au monde** : bagarres entre PNJ, accidents, vols commis par des PNJ.
  On la voit vivre même quand le joueur est sage.
- **Le temps de réponse dépend de la zone** : c'est ce qui rend un braquage dans le quartier riche
  bien plus tendu qu'au ghetto.

### 5.8 Missions et donneurs de missions

**Indicateurs des donneurs** :

- **Dans le monde** : une icône flottante au-dessus de la tête, de taille constante à l'écran, qui
  rebondit légèrement, avec un halo au sol. Elle est visible jusqu'à ~80 m. La couleur et la forme
  dépendent du type : histoire, secondaire, braquage, job.
- **Sur le radar** : le point apparaît quand le joueur est à moins de ~250 m (réglable par donneur),
  avec un fondu. S'il est dans le rayon mais hors du cadre du radar, une flèche reste collée au bord.
  L'icône distingue les nouvelles missions de celles déjà vues.
- **Sur la carte plein écran** : les donneurs déjà découverts restent toujours affichés.
- **À moins de 5 m** : un bouton contextuel « Parler », une courte présentation, puis accepter ou refuser.
- **Disponibilité** selon l'heure (certains donneurs ne sortent que la nuit), la réputation et la progression.
- **Années 80** : certaines missions arrivent par une **cabine téléphonique qui sonne** quand on
  passe à proximité (icône sur le radar), ou par le **bipeur** qui affiche un numéro à rappeler
  depuis n'importe quelle cabine.

**Système de missions piloté par les données** : une mission est une suite d'objectifs
réutilisables, avec des conditions et des récompenses.

```gdscript
# data/missions/ghetto/m01_premier_coup.tres (MissionData), version simplifiée
id = "ghetto_01"
giver = "pedro"
requires = { reputation_ghetto = 0 }
objectives = [
    GoTo("garage_ghetto"),
    StealVehicle(tier = "riche", zone = "quartier_riche"),
    Deliver(vehicle = "objective_1", to = "garage_ghetto", max_damage = 0.3),
    LoseWanted(),
]
rewards = { cash = 1500, reputation_ghetto = 10 }
```

- **Objectifs réutilisables** : aller à, voler un véhicule, livrer, éliminer, escorter, photographier,
  course à checkpoints, semer la police, survivre X secondes, rester discret…
- **Types** : histoire (5 actes, un rang de la mafia par acte), missions annexes qui
  rapportent de l'argent ou des armes inédites, braquages, jobs (taxi, livraison, ambulance),
  courses, défis.
- **Pensé pour le mobile** : checkpoints en cours de mission et relance immédiate en cas d'échec,
  sans long trajet de retour.

### 5.9 Boutiques et services

| Type | Zones | Fonction | Braquable ? |
|---|---|---|---|
| Stand de nourriture / food truck | plage, centre, ghetto | soins + bonus temporaire (endurance) | vol à l'arraché |
| Supérette / épicerie de nuit | partout | soins, objets | **oui** (braquage express) |
| Station-service | quartier moyen, routes | snacks, objets | **oui** |
| Armurerie | moyen, centre | armes, munitions, gilets | risqué (gérant armé) |
| Vêtements | toutes, gamme selon la zone | tenues, déguisements (moins reconnaissable) | **oui** |
| Carrosserie / garage | ghetto, moyen | réparer, repeindre (fait perdre la police hors de vue), tuning | non |
| Concessionnaire | quartier riche | acheter des voitures | mission « essai routier » |
| Location de bateaux / jet-skis | plage, marina | location | non |
| Prêteur sur gages / receleur | ghetto | revendre le butin et les véhicules volés | non |
| Bijouterie | centre, riche | | **braquage moyen** |
| Banque | centre-ville | | **grand braquage** |
| Bars / club | plage, centre | ambiance, donneurs de missions | non |

**Intérieurs** : les petits commerces sont intégrés au monde, sans chargement, et visibles à travers
les vitrines. Les grands intérieurs (banque) sont chargés avec leur portion de carte.

### 5.10 Braquages

1. **Braquage express** (supérette, station-service, stand), 1 à 3 min : on braque le caissier,
   et une jauge d'**intimidation** (viser, crier, tirer en l'air) remplit le sac plus vite.
   Si on relâche la pression, il appuie sur l'alarme. Une à deux étoiles.
2. **Braquage moyen** (bijouterie, fourgon blindé, villa) : un objectif de préparation (masque,
   véhicule de fuite), puis alarme, caméras et gardes. Deux à trois étoiles.
3. **Grand braquage** (banque, yacht du parrain, hangar de l'aérodrome) :
   - **Préparation** : repérage (photographier gardes et caméras), matériel (perceuse,
     explosifs), véhicule de fuite déposé à l'avance, bateau caché dans la crique.
   - **Approche** : discrète ou bourrine.
   - **Exécution** : chambre forte, sacs lourds qui ralentissent le porteur.
   - **Fuite** : quatre ou cinq étoiles, barrages, hélicoptère ; sortie par la terre, la mer ou les airs.

Les braquages réutilisent tous les systèmes : police, réactions des PNJ, véhicules, adhérence.
Le butin marqué (bijoux, billets numérotés) doit passer par le receleur, ce qui ajoute un risque.

### 5.11 Économie et progression

- **Gains** : missions, braquages, jobs, revente de véhicules volés, receleur.
- **Dépenses** : armes, tenues, réparations et tuning, véhicules, planques, amendes et frais
  d'hôpital, pots-de-vin.
- **Réputation par zone** : le respect au ghetto débloque des missions et des réductions ; la
  notoriété dans le quartier riche rend la sécurité plus méfiante.
- **Planques** : sauvegarde, garage, armurerie personnelle. La première est dans le ghetto, la
  dernière est une villa sur la falaise.

### 5.12 Temps et météo

- **Cycle jour/nuit** : une journée dure ~24 min de jeu (réglable). L'heure change la population
  (la plage le jour, les bars la nuit), les horaires des boutiques, les patrouilles et l'éclairage
  (phares, lampadaires).
- **Météo** : soleil, nuages, brouillard matinal, et **pluie, qui baisse l'adhérence** (asphalte
  mouillé) et vide les rues. Orages tropicaux plus tard.

---

## 6. Contrôles tactiles

**Principes** : peu de boutons, boutons contextuels, disposition personnalisable (position, taille,
opacité), respect de la zone sûre, retours haptiques (vibrations sur les chocs et les tirs).

| Contexte | Contrôles |
|---|---|
| À pied | joystick flottant à gauche ; glisser sur la moitié droite pour la caméra ; boutons sprint/saut, action contextuelle (entrer, voler, parler, acheter), attaque, viser (verrouillage auto), roue d'armes |
| Voiture | trois schémas au choix : joystick, boutons gauche/droite + pédales, ou gyroscope ; frein à main ; caméra qui se recale derrière le véhicule ; regarder en arrière |
| Bateau | comme la voiture, en plus simple |
| Hélicoptère / avion | deux joysticks, avec assistance de stabilité |
| Partout | tap sur le radar pour ouvrir la carte et poser un point GPS (itinéraire calculé sur le graphe routier et tracé sur le radar) |

**Le tactile est la cible principale** : tout est conçu et testé pour jouer au doigt. La
manette fonctionne aussi (c'est presque gratuit avec Godot), mais elle n'est pas prioritaire.

---

## 7. Direction artistique et assets

**Choix validé : low-poly stylisé et coloré**, avec du flat shading et une texture palette.
Ton parodique et humour noir, sang compris (marques parodiques inventées, aucune marque ni nom
de GTA). **Budget : zéro**, donc uniquement des assets gratuits. C'est performant,
cohérent, rapide à produire, ça vieillit bien, et il existe beaucoup d'assets gratuits de qualité.

**Sources CC0** (libres, même pour un usage commercial) :

- **Kenney** : kits ville (routes, commerces, banlieue, industrie), voitures, bateaux, nature, nourriture.
- **Quaternius** : personnages animés, bibliothèque d'animations universelle, nature, véhicules.
- **Poly Haven** : ciels HDRI et textures.

Les animations sont reciblées sur un squelette humanoïde commun grâce au reciblage de Godot à
l'import : toutes les animations servent à tous les personnages.

**Audio** : packs CC0 et musiques libres de droits. Les moteurs sont des boucles dont la hauteur
suit le régime moteur.

Chaque asset est tracé dans `assets/LICENSES.md`. Les assets low-poly sont légers, donc **pas de
Git LFS au début** : les quotas LFS de GitHub seraient vite consommés par la CI.

---

## 8. Architecture logicielle

**Principes** :

1. **Piloté par les données** : véhicules, surfaces, zones, archétypes, armes, boutiques et missions
   sont des ressources `.tres`. On ajoute du contenu sans toucher au code.
2. **Composition** : des composants réutilisables (`Health`, `Interactable`, `Perception`,
   `DamageReceiver`…).
3. **Bus d'événements** : les systèmes ne se connaissent pas directement. Un crime est un événement ;
   la police, les PNJ et les missions l'écoutent chacun de leur côté.
4. **Niveaux de détail de la simulation partout** : PNJ, trafic, physique.
5. **Pooling** : aucune instanciation coûteuse pendant le jeu.
6. **Sauvegarde versionnée avec migrations** : les mises à jour futures ne cassent pas les parties.

```mermaid
flowchart LR
  Joueur -->|crimes, tirs, vols| Bus((EventBus))
  Bus --> PNJ[Population PNJ]
  Bus --> Police[Police et chaleur]
  Bus --> Missions
  PNJ -->|témoins, appels| Police
  Police -->|dispatch| Trafic[Trafic et véhicules]
  Zones[Zones : richesse, densité] --> PNJ
  Zones --> Trafic
  Zones --> Police
  Temps[Heure et météo] --> Zones
  Temps -->|pluie = moins d'adhérence| Physique[Physique des véhicules]
  Missions --> Eco[Économie et sauvegarde]
  Boutiques --> Eco
```

**Autoloads (services globaux)** : `GameState`, `EventBus`, `SaveSystem`, `TimeWeather`,
`ZoneService`, `PopulationManager`, `TrafficManager`, `PoliceManager`, `MissionManager`,
`AudioManager`, `Settings`, `InputRouter` (tactile et manette).

**Monde** : l'île est petite, donc **tout le décor statique reste chargé**, avec `VisibilityRange`,
HLOD par quartier et occlusion culling. Le contenu dynamique (PNJ, véhicules, objets interactifs)
est géré par les gestionnaires de population. Le monde est quand même organisé en **cellules de
250 m** dès le départ, pour pouvoir activer un chargement progressif si la mémoire ou le CPU l'exigent.

**Outils de debug** (essentiels pour tester sur le téléphone) :

- menu de debug en jeu : faire apparaître un véhicule, se téléporter, changer l'heure, la météo,
  le niveau d'étoiles, l'argent ;
- overlay de performance : FPS, ms CPU/GPU, draw calls, PNJ et véhicules actifs ;
- caméra libre.

### Arborescence prévue

```
Ghetto_braqueur/
├─ project.godot
├─ addons/                # plugins, dont l'outil de génération de l'île
├─ assets/                # modèles, textures, sons + LICENSES.md
├─ data/                  # ressources .tres : véhicules, surfaces, zones, PNJ, armes, boutiques, missions
├─ scenes/
│  ├─ world/              # île, cellules, eau, ciel
│  ├─ actors/             # joueur, PNJ, police
│  ├─ vehicles/           # terrestres, maritimes, aériens
│  └─ ui/                 # HUD, radar, carte, menus, contrôles tactiles
├─ scripts/
│  ├─ core/               # autoloads
│  ├─ systems/            # population, trafic, police, missions, économie
│  ├─ vehicles/           # physique voiture, deux-roues, bateau, vol
│  └─ ai/                 # perception, comportements, conduite
├─ tools/                 # génération de l'île, scripts de build
├─ tests/                 # tests unitaires
├─ docs/                  # ce plan, notes de design
└─ .github/workflows/     # CI : tests + export APK
```

---

## 9. Pipeline de production

### Générateur d'île

Un outil d'éditeur (`addons/worldgen`) part d'une description de l'île (contour, relief, graphe
routier, polygones de zones, lots constructibles) et **génère** :

- le terrain en tuiles avec ses LOD ;
- les routes, trottoirs et carrefours ;
- le placement des bâtiments modulaires selon la zone, et les objets du décor ;
- le graphe des voies (trafic) et le graphe des trottoirs (piétons) ;
- les points de scénario et les places de parking ;
- la carte des zones, la carte des surfaces et l'image du radar.

Le résultat est un ensemble de scènes `.tscn` ordinaires, **retouchables à la main** dans l'éditeur
Godot. On peut régénérer à volonté, donc itérer vite sur la carte.

### Intégration continue (GitHub Actions)

- **À chaque push** : import du projet, tests, **export d'un APK de debug téléchargeable**.
- **Sur un tag de version** : APK/AAB signé (clé stockée dans les secrets GitHub).

### Tests

Tests unitaires (GUT ou gdUnit4) sur la logique pure : modèle de pneus, chaleur et étoiles, machine
à états des missions, économie, sauvegarde et migrations, itinéraires sur le graphe routier.

### Boucle de travail

1. Une branche par fonctionnalité.
2. La CI produit l'APK.
3. Tu testes sur le Poco F5 et tu fais tes retours.
4. On ajuste.

Si un PC est disponible, débogage et profilage directement sur le téléphone en USB (adb).

---

## 10. Feuille de route (jalons)

Chaque jalon se termine par **un APK jouable sur le Poco F5**, téléchargeable depuis la
pré-version « dev » du dépôt GitHub. Le contenu d'un jalon peut être
réduit, mais l'ordre est pensé pour valider le fun le plus tôt possible : d'abord la conduite
(l'activité la plus fréquente), puis le monde, puis la boucle crime/police (l'identité du jeu),
puis le contenu.

| # | Jalon | Contenu | Critère de fin |
|---|---|---|---|
| **J0** ✅ | Fondations | projet Godot, CI qui produit l'APK, arborescence, autoloads, overlay de perf, menu de debug, contrôles tactiles de base, scène de test | APK installé sur le Poco F5, 60 FPS sur la scène de test |
| **J1** ✅ | « 30 secondes de fun » : la conduite | personnage + caméra, entrer et voler un véhicule, physique à rayons + surfaces, 4 véhicules (épave, berline, sportive, 4x4), circuit d'essai (asphalte, terre, sable, herbe, boue, tremplins), traces, poussière, sons, 3 schémas de contrôle | on s'amuse 10 min dans un terrain vague |
| **J2** ✅ (voitures garées selon la richesse avancées du J3) | Blockout de l'île | générateur v1 : relief, routes, zones en blocs gris, eau, cycle jour/nuit, radar, carte, GPS | on traverse l'île et l'échelle est bonne |
| **J3** ✅ (personnages animés par shader, sans squelette ; habillage à retravailler à la fin) | Tranche verticale « Ghetto + Centre-ville » | habillage avec les assets, PNJ v1 (marche + points de scénario), trafic v1, véhicules garés selon la richesse, 2 boutiques (stand, supérette), optimisation sur le téléphone | ça ressemble au jeu final sur 2 quartiers, à 60 FPS |
| **J4** ✅ | Crime et police | armes + visée auto, réactions des PNJ, témoins, chaleur et étoiles 1 à 5, poursuites, barrages, zone de recherche, arrestation et hôpital, **braquage express** | une poursuite de 5 min est fun et lisible |
| **Ville dense** ✅ (demandé après le J4) | Graphismes et densité | rangées d'immeubles, ruelles, toits et façades détaillés ; bâtiments publics et industriels (mairie et église modélisées dans Blender, pompiers, poste, école, garage, casse, déchetterie, entrepôts, hangars, stations-service braquables) ; feux tricolores, passages piétons, lignes électriques, panneaux publicitaires, parkings, clôtures ; camionnette, dépanneuse qui remorque, motos (décor) ; casse du mobilier (lampadaires, feux, cabines, bouches d'incendie) et des vitres | la ville paraît pleine et vivante, toujours à 60 FPS |
| **J5** ✅ (acte 1 : 8 missions ; carrosserie = état des voitures et atelier) | Missions et économie | système de missions, donneurs (icônes + radar), chaîne de 6 à 8 missions dans le ghetto, jobs (taxi, livraison), argent, boutiques, carrosserie, planque + sauvegarde | 1 h de contenu jouable depuis le début |
| **J6** ✅ (6 étapes, voir [`SUIVI.md`](SUIVI.md) ; cargo et yacht procéduraux en attendant Blender) | Toute l'île | quartiers moyen et riche, port, plage, tout-terrain, aérodrome, marina ; tables de spawn par richesse ; motos, quads, buggies, voiturettes, scooters ; pluie ; activités (liste d'export, sauts uniques, rallye) | toute l'île est vivante et cohérente |
| **J7** ✅ (6 étapes, voir [`SUIVI.md`](SUIVI.md) ; acte 2 en jalon à part, juste après) | Mer et air | eau + flottabilité, nage, jet-ski, hors-bord, bateau de pêche, yacht ; hélicoptère, avion léger ; garde-côtes, hélicoptère de police ; HLOD pour la vue aérienne ; tour de l'île en bateau, circuit des anneaux, tremplins flottants | fuir en hélico ou en bateau est grisant et tient les 60 FPS |
| **Modèles** ✅ (6 étapes, demandé après le J7, voir [`SUIVI.md`](SUIVI.md) ; personnages plus tard) | Refonte en low-poly détaillé | cargo et yacht dans Blender ; voitures, deux-roues, engins, bateaux, hélicoptères et avions générés dans Blender depuis les cotes des `.tres` ; façades en relief, vitrines, bâtiments publics et boutiques ; mobilier et palmiers | le jeu est nettement plus beau et tient toujours 60 FPS sur le Poco F5 |
| **Acte 2** ✅ (6 étapes, voir [`SUIVI.md`](SUIVI.md) ; 10 missions) | Le Port | missions du Capitaine Morue et du Commissaire Lebœuf (contrebande à terre et en mer, caisses à ramasser), rangs, pot-de-vin aux cabines, bande rivale des Barracudas en hors-bord (fuite, chasse, abordage), trahison à quatre étoiles, finale sur le cargo ; revenu quotidien du port et hors-bord de course | une heure de contenu de plus, la mer sert à quelque chose |
| **J8** ✅ (6 étapes, voir [`SUIVI.md`](SUIVI.md) ; acte 3 allégé, 5 missions) | Braquages | cadre préparation / exécution / fuite ; bijouterie, fourgon blindé, villa, **banque** (grand final de la v1) ; banque et bijouterie avec intérieurs, butin marqué chez le receleur, complices écrits | le braquage de la banque est mémorable |
| **J9** ✅ (6 étapes, voir [`SUIVI.md`](SUIVI.md) ; version 1.0.0 ; personnages refaits après) | Finitions → v1.0 | audio complet, effets visuels, dégâts des véhicules, réglages et presets graphiques, tutoriel, équilibrage, test thermique de 30 min | prêt à être diffusé |
| **v1.1** ✅ (3 étapes, demandé après la v1.0) | Armes lourdes | grenades, lance-flammes, lance-roquettes, minigun chez Paco, débloqués par les missions ; explosions qui cassent le mobilier, traces noires au sol, gens en feu | la destruction est spectaculaire et tient les 60 FPS |
| **Rétro** ✅ (5 étapes, version 1.2.0, demandé après la v1.1, voir [`SUIVI.md`](SUIVI.md)) | Refonte esthétique « console des années 90 + Miami 1986 » | 3D en basse résolution en pixels nets, tramage 15 bits, sommets qui tremblent ; ciel couchant rose et soleil rayé ; HUD néon ; quartiers pastel et néons contre ghetto brut, décors (déchets, linge, terrasses, étals, quais) ; ombres en disques, phares et traînées ; musique synthwave | le jeu a l'air d'un jeu de 1999 dans le Miami des années 80, et tient les 60 FPS |
| **Vie** ✅ (6 étapes, version 1.3.0, après Rétro, voir [`SUIVI.md`](SUIVI.md)) | Puerto Ghetto vivant | Marisol plus organique (attentes, inclinaison, salut), groupes de passants, dominos, boombox, camion poubelle, pompiers, ambulance, contrôles de police, petites histoires au hasard, petits boulots ambulancière et pompière, musique derrière les fenêtres, néons qui bourdonnent, sirènes au loin | l'île vit toute seule et surprend encore après des heures |
| **Monde** ✅ (6 étapes, version 1.4.0 sur une branche parallèle, fusionnée en 1.6.0 ; plan « Évolution du monde » phases 1 et 2, voir [`SUIVI.md`](SUIVI.md)) | Une ville plus crédible | tours en gradins et couronnements, kit de toits et d'usines, ruelles encombrées, mobilier qui se renverse ; ronds-points, voie rapide sur viaduc ; chantiers, changements de voie, voitures qui se rangent devant les sirènes ; rien de ce qui existait ne bouge | la ville a l'air construite, pas générée, et tient les 60 FPS |
| **Intérieurs** ✅ (7 étapes, version 1.5.0 sur la même branche ; phases 3 et 4 du même plan, voir [`SUIVI.md`](SUIVI.md)) | Entrer dans les bâtiments | mairie, musée, école, base militaire et son bunker, dans des intérieurs sous l'île (Y = −500) ; vigiles, soldats, police qui entre à pied ; un coup par bâtiment ; compteurs du menu Debug | on a envie d'ouvrir chaque porte |
| **Bitume** ✅ (6 étapes, version 1.4.0, voir [`PLAN_FUN.md`](PLAN_FUN.md) et [`SUIVI.md`](SUIVI.md)) | Cascades, sensations, tuning | score de cascades en combo payé en dollars, ralenti et arrêts sur image, tuning chez Fredo (moteur, pneus, freins, suspension, blindage, hydrauliques), nitro, garage de la planque, courses de rue la nuit avec mises | 10 min de balade sans mission rapportent et donnent envie de battre son record |
| **Les Affaires** ✅ (6 étapes, version 1.5.0, voir [`PLAN_FUN.md`](PLAN_FUN.md) et [`SUIVI.md`](SUIVI.md)) | Business, territoires, équipe | Fredo, arcade, vidéo-club, food truck, disco à acheter (caisse à vider sur place, raids des Requins annoncés au bipeur), 12 secteurs à prendre aux gangs (guetteurs, guerre, contre-attaques, revenu versé en dormant), deux équipiers qui la suivent, élection du Maire Probité (fin de l'acte 3) | la carte montre son ascension, défendre un quartier est un moment fort |
| **Rues** ✅ (version 1.7.0, demandé après la 1.6.0, voir [`SUIVI.md`](SUIVI.md)) | Densité du réseau routier | onze rues qui coupent les pâtés de 200 m du ghetto et des Palmiers en pâtés d'une centaine de mètres (30 → 36 km de routes), sans rien déplacer : boutiques, services, business et donneurs restent à leur place | on se faufile dans le ghetto, la ville a des rues et pas des autoroutes entre des champs |
| **Retours** ✅ (5 étapes, version 1.8.0, demandé après la 1.7.0, voir [`SUIVI.md`](SUIVI.md)) | Ce que le joueur a demandé | légende de la carte, enseignes à la taille des façades, garage de la planque lisible, borne d'arcade à 1 $ pour tous, huit voitures populaires des années 80, circulation pendulaire (flux du matin et du soir, bouchons, nuits calmes, stationnement qui change de quartier) | le joueur comprend tout sans demander, la ville a un rythme |
| **Cabines** ✅ (6 étapes, version 1.6.0 avec la fusion de Monde et Intérieurs, voir [`PLAN_FUN.md`](PLAN_FUN.md) et [`SUIVI.md`](SUIVI.md)) | Défis, collection, annexes | cabines qui sonnent (huit défis chronométrés), 30 cassettes et 40 flamants, carnet et pourcentage, codes de triche au cadran, six donneurs annexes (Paulette, Prophète, Pêcheur, Caddie, Notaire, Doña Pilar) et leurs armes, bornes d'arcade | il y a toujours quelque chose de court à faire là où on est |
| **Relief** ✅ (dans la version 1.9.0, demandé pendant l'acte 4, voir [`SUIVI.md`](SUIVI.md)) | Une île accidentée | côte nord et nord-est découpée (falaises, criques, grotte, arche), collines dans quatre quartiers, pont, miradors, tremplins de falaise |
| **Rues vivantes** ✅ (dans la version 1.9.0, demandé pendant l'acte 4, voir [`SUIVI.md`](SUIVI.md)) | Palmiers, mobilier, casse | quatre espèces de palmiers qui tombent pour de bon, 24 objets de rue nouveaux, matières, tout le mobilier destructible en voiture et aux armes, plus d'accès aux véhicules explosés |
| **Acte 4** (proposé) | Les Hauts | casino *Le Flamant Rose*, Enzo, vols de contrebande (largages), golf et hélicoptère tueur, équipe de braquage, déguisement, fête sur *La Dolce Mafia*, villa sur la falaise, rang Marraine | l'acte se joue d'une traite et a deux moments inoubliables |
| **Acte 5 → v2.0** (proposé) | À crédit | paranoïa, l'Agence (police fédérale), trahisons, choix sur Chucho, assaut de la villa, hydravion, trois fins, générique | le jeu a une fin, le monde libre continue |

Les missions de l'histoire arrivent avec les quartiers : l'acte 1 au J5 (ghetto), l'acte 2
(port et mer) en jalon à part juste après le J7 (choix du joueur : piloter d'abord), l'acte 3
au J8 (banque), les actes 4 et 5 après la v1 si besoin.

**Ordre de grandeur**, avec tes ~7-8 h par semaine (tests sur le téléphone, retours, travail
sur PC) et des sessions de développement régulières de mon côté :

| Étape | Estimation |
|---|---|
| J1 (conduite fun) | 2 à 3 semaines |
| J3 (tranche verticale Ghetto + Centre-ville) | 2 à 3 mois |
| J5 (acte 1 jouable) | 4 à 6 mois |
| v1.0 | 12 à 18 mois |

Ce sont des estimations grossières. Le vrai rythme dépendra surtout de la fréquence des
sessions et des allers-retours de test.

---

## 11. Évolutions à long terme

L'architecture (données `.tres`, objectifs de mission réutilisables, bus d'événements, zones,
sauvegarde versionnée) est pensée pour ajouter du contenu par « saisons » sans tout réécrire.

| Ajout | S'appuie sur |
|---|---|
| **Gangs et territoires** : guerres de gangs, prise de contrôle de quartiers, revenus passifs | `ZoneData`, population, combat |
| **Propriétés et business** : planques, garages, food truck, boîte de nuit, blanchiment | économie, missions |
| **Équipe de braquage** : recruter un chauffeur, un hacker, un tireur ; partage du butin | braquages, PNJ persistants |
| **Tuning** : moteur, pneus tout-terrain ou slicks (ce qui change l'adhérence), suspension, nitro, peinture | `VehicleData`, matrice d'adhérence |
| **Personnalisation du personnage** : tenues, coiffures, tatouages ; les déguisements trompent la police | archétypes, reconnaissance par la police |
| **Activités** : courses de rue, rallye tout-terrain, sauts uniques, courses de bateaux, parachute, pêche, plongée au trésor, golf | objectifs réutilisables |
| **Événements aléatoires** : agression d'un PNJ, accident, auto-stoppeur, course sauvage, livraison qui tourne mal | bus d'événements, points de scénario |
| **Bipeur et cabines** : contacts, missions par appel, Polaroid / mode photo avec filtre VHS | UI, missions |
| **Radios** (autoradio à cassette) avec musique libre de droits style années 80 et animateurs parodiques | audio |
| **Salle d'arcade** : bornes jouables (mini-jeux) | économie, activités |
| **Météo extrême** : orage tropical, ouragan en événement | météo, adhérence |
| **Compétences** : conduite, tir, endurance, pilotage, nage, discrétion | statistiques, véhicules |
| **Discrétion avancée** : caméras piratables, rondes de gardes, système de couverture | perception des PNJ |
| **Nouveaux engins** : hydravion, ULM, sous-marin de contrebande | physique de l'eau et du vol |
| **Deuxième île / extension** | générateur d'île |
| **Codes de triche** (fun !) | menu de debug |
| **Succès Google Play Games, sauvegarde cloud** | sauvegarde versionnée |

---

## 12. Risques et parades

| Risque | Parade |
|---|---|
| **Ambition trop grande** (un GTA-like est un projet énorme) | jalons stricts, tranche verticale avant d'étendre, priorité au fun, contenu réduit plutôt qu'ordre changé |
| **Performance du GDScript** avec beaucoup de PNJ et de véhicules | niveaux de détail de la simulation, pooling, GDScript typé, profilage régulier, C++ seulement là où c'est nécessaire |
| **Chauffe du téléphone** sur les longues sessions | test de 30 min à chaque jalon, FPS plafonné, presets graphiques |
| **Contrôles tactiles frustrants** | conduite prototypée dès J1, plusieurs schémas, aide à la visée, manette |
| **Production des assets 3D** | kits modulaires CC0, génération procédurale, style low-poly |
| **Physique instable à haute vitesse** (passage à travers les murs) | Jolt, détection de collision continue, roues à rayons, 60 ticks physiques par seconde |
| **Montées de version de Godot** | version figée, montée planifiée entre deux jalons seulement |
| **Sauvegardes cassées par les mises à jour** | format versionné et migrations testées |

---

## 13. Décisions et questions

| Sujet | Décision |
|---|---|
| Répartition du travail | Je code ce qui me convient (code, données, monde généré). Les sessions se font en ligne, avec un PC possible plus tard (Godot, Blender MCP, Android Studio). |
| Style visuel | Low-poly stylisé et coloré, assets gratuits uniquement (budget zéro). |
| Ton | Parodique, humour noir, avec du sang (désactivable dans les réglages). |
| Époque | **Années 80** (l'histoire couvre 1980 à 1986). |
| Île | **Puerto Ghetto**. |
| Héroïne | Une **jeune femme cubaine** (nom proposé : Marisol « La Chispa » Vega). |
| Histoire | Vraie histoire principale : ascension dans la mafia de l'île, en 5 actes, jusqu'au rang de Marraine. Missions annexes pour l'argent et des armes inédites. |
| Multijoueur | Non : jeu **solo**. |
| Contrôles | Tactile en priorité. |
| Langue | Français. |
| Diffusion | **Usage personnel** : APK installé à la main, pas de Play Store. |
| Temps disponible | ~7-8 h par semaine. |

**Encore ouvert** : les noms des personnages de [`HISTOIRE.md`](HISTOIRE.md), à valider ou
à changer quand tu veux.
