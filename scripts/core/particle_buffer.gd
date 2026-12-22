class_name ParticleBuffer
extends RefCounted
## Contournement Godot : la mémoire graphique d'un CPUParticles3D n'est pas
## remise à zéro quand on fixe son nombre de particules, et elle est dessinée
## telle quelle tant qu'il n'a rien émis. Selon ce qui traînait dedans, un
## triangle noir couvrait le ciel. À appeler après chaque réglage de `amount`.

## Nombres par particule : transformation (12), couleur (4), données (4).
const STRIDE := 20


static func blank(p: CPUParticles3D) -> void:
	var zeros := PackedFloat32Array()
	zeros.resize(p.amount * STRIDE)
	RenderingServer.multimesh_set_buffer(p.get_base(), zeros)
