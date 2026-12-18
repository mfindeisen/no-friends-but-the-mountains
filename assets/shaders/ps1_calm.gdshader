shader_type canvas_item;

// PS1 Calm post-process over whatever is on screen (main menu background).
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

#include "res://assets/shaders/ps1_calm.gdshaderinc"
