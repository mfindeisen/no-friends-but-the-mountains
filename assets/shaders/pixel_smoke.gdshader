shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Pixel-art smoke / steam / mist puffs: random frame per particle, eroded fade.
// Unshaded: the particle colour ramp is the final colour, so puffs keep their
// warm-grey palette instead of picking up flat moonlight. No depth write, so the
// ink outline pass leaves them soft-edged.

#include "res://assets/shaders/pixel_sprite.gdshaderinc"

void vertex() {
	v_frame = pixel_sprite_vertex(MODELVIEW_MATRIX, MODELVIEW_NORMAL_MATRIX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, INSTANCE_ID, TIME);
}

void fragment() {
	vec4 tex = texture(sprite_sheet, pixel_sprite_uv(UV));
	if (!pixel_sprite_keep(tex.a, COLOR.a * tint.a, FRAGCOORD.xy, VIEWPORT_SIZE)) {
		discard;
	}
	ALBEDO = tex.rgb * pixel_sprite_particle_rgb(COLOR) * tint.rgb;
}
