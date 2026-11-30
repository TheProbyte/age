// Game animals: the world shader (fog, lighting, style) plus the animal rig
// that walks, trots, gallops and grazes them (see beast_rig.gdshaderinc).
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

#define BEAST_RIG
#include "res://view/beast_rig.gdshaderinc"
#include "res://view/world_body.gdshaderinc"
