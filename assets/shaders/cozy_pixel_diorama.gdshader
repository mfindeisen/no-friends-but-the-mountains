shader_type canvas_item;

// Cozy Pixel post-process over whatever is on screen (main menu background).
// In the chapters CozyStyleOverlay uses cozy_pixel_diorama_scene.gdshader instead.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

#include "res://assets/shaders/cozy_pixel_diorama.gdshaderinc"
