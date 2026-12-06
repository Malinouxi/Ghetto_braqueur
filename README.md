# Ghetto Braqueur

Jeu d'action en monde ouvert (type GTA-like) sur une petite île, pour Android.
Appareil de référence : **Poco F5**.

Parti de rien dans le ghetto, tu enchaînes les petits coups jusqu'au casse du siècle dans les
quartiers riches, puis tu t'échappes par la route, la mer ou les airs.

- **Moteur** : Godot 4, rendu Mobile (Vulkan), physique Jolt
- **Langage** : GDScript typé (+ C++ GDExtension pour les points chauds si nécessaire)
- **Build** : APK Android produit automatiquement par GitHub Actions

## État

Phase de conception. Le plan complet est dans [`docs/PLAN.md`](docs/PLAN.md) : vision, choix
technique, budget de performance, carte de l'île, systèmes de jeu, architecture, feuille de route
et évolutions à long terme.

## Points clés

- Île avec centre-ville, quartiers pauvre, moyen et riche, port, plages, zone tout-terrain,
  aérodrome et marina.
- Les PNJ et les véhicules visibles dépendent de la richesse du quartier.
- Adhérence des véhicules selon la surface, les pneus et la météo.
- PNJ qui vivent leur vie, témoins qui appellent la police, donneurs de missions signalés dans le
  monde et sur le radar.
- Boutiques, stands de nourriture, braquages en trois niveaux, police avec niveaux de recherche.
- Véhicules terrestres, maritimes et aériens.
