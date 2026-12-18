shader_type canvas_item;

// Cozy Pixel post-process over the world SubViewport (CozyStyleOverlay), which is
// rendered at twice the art grid: see cozy_pixel_diorama.gdshaderinc.
uniform sampler2D screen_texture : repeat_disable, filter_linear;
#define SCENE_AT_2X

#include "res://assets/shaders/cozy_pixel_diorama.gdshaderinc"
