// Rendu rétro (refonte « Rétro ») : les sommets tremblent comme sur une console
// des années 90, qui n'avait pas de virgule flottante pour les projeter.
//
// RETRO_VERTEX, à la toute fin de vertex() : calcule la position à l'écran
// (comme le ferait Godot) et l'arrondit sur une grille de `retro_snap` cases
// par demi-écran (RetroRenderer ; 0 = pas de tremblement). Les ombres (vue
// orthographique du soleil) ne sont pas arrondies : elles grouilleraient.
// POSITION doit être écrite dans tous les cas (sinon Godot la laisse vide).
// Pas sur ce qui est posé à plat sur le sol (terrain, routes, sang, mer) :
// arrondis différemment, le terrain perçait les routes au loin.
global uniform vec2 retro_snap;

#define RETRO_VERTEX POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)); if (retro_snap.x > 0.0 && PROJECTION_MATRIX[3][3] == 0.0 && POSITION.w > 0.0) { POSITION.xy = round(POSITION.xy / POSITION.w * retro_snap) / retro_snap * POSITION.w; }
