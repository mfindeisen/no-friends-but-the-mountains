shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Pixel-art flame tongues: animated sprite sheet, dithered fade, emissive boost so
// the ACES tonemapper keeps the core hot. Flames write no depth, so the ink
// outline pass (pixel_outline.gdshader) leaves them unoutlined.

#include "res://assets/shaders/pixel_sprite.gdshaderinc"

uniform float energy = 1.6;

void vertex() {
	v_frame = pixel_sprite_vertex(MODELVIEW_MATRIX, MODELVIEW_NORMAL_MATRIX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, INSTANCE_ID, TIME);
}

void fragment() {
	vec4 tex = texture(sprite_sheet, pixel_sprite_uv(UV));
	if (!pixel_sprite_keep(tex.a, COLOR.a * tint.a, FRAGCOORD.xy, VIEWPORT_SIZE)) {
		discard;
	}
	ALBEDO = tex.rgb * pixel_sprite_particle_rgb(COLOR) * tint.rgb * energy;
}
