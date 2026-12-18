shader_type canvas_item;

// PS1 Calm post-process over the world SubViewport (CozyStyleOverlay), rendered at
// twice the art grid: see ps1_calm.gdshaderinc.
uniform sampler2D screen_texture : repeat_disable, filter_linear;
#define SCENE_AT_2X

#include "res://assets/shaders/ps1_calm.gdshaderinc"
