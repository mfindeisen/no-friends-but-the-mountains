// Shared code for pixel-art particle sprites (flames, smoke, steam, mist).
//
// - Camera-facing billboard that keeps the particle's scale but never rotates
//   the sprite, so its pixels stay axis-aligned with the screen.
// - Sprite sheet with sheet_columns x sheet_rows frames, nearest filtered.
//   anim_fps > 0 cycles frames over time; anim_fps == 0 gives each particle
//   one random, fixed frame (used for puff variety).
// - No alpha blending. The sheet's alpha channel is an erosion map (how deep a
//   pixel sits inside the shape, or which flame band it belongs to). As a particle
//   fades, its outer rings are cut away first, so puffs thin from the rim inward
//   and flames burn down to their core. A light Bayer jitter on the same art-pixel
//   grid as the CozyStyleOverlay post-process breaks up the cut line. Sprites stay
//   crisp, sort correctly and never read as soft translucent bubbles.

uniform sampler2D sprite_sheet : source_color, filter_nearest, repeat_disable;
uniform int sheet_columns = 2;
uniform int sheet_rows = 2;
uniform float anim_fps = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
// Vertical art resolution the dither grid snaps to (CozyStyleOverlay: 360 / 270).
uniform float art_rows = 360.0;
// How ragged the erosion edge is (0 = clean cut, 0.3 = noticeably dithered).
uniform float edge_dither = 0.14;

varying float v_frame;

// Particle colours (ParticleProcessMaterial.color / color_ramp) arrive as sRGB
// values; the albedo is linear.
vec3 pixel_sprite_particle_rgb(vec4 color) {
	vec3 c = clamp(color.rgb, 0.0, 1.0);
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float pixel_sprite_hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float pixel_sprite_bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

// Billboards the particle and returns the sprite-sheet frame to store in v_frame.
float pixel_sprite_vertex(inout mat4 modelview, inout mat3 modelview_normal, mat4 model, mat4 view, mat4 inv_view, int instance_id, float time) {
	mat4 world = mat4(
		vec4(normalize(inv_view[0].xyz), 0.0),
		vec4(normalize(inv_view[1].xyz), 0.0),
		vec4(normalize(inv_view[2].xyz), 0.0),
		model[3]);
	world = world * mat4(
		vec4(length(model[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(model[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(model[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	modelview = view * world;
	modelview_normal = mat3(modelview);

	float total = float(sheet_columns * sheet_rows);
	float seed = pixel_sprite_hash(float(instance_id) + 0.37);
	if (anim_fps > 0.0) {
		return mod(floor(time * anim_fps + seed * total), total);
	}
	return min(floor(seed * total), total - 1.0);
}

vec2 pixel_sprite_uv(vec2 uv) {
	float cols = float(sheet_columns);
	float rows = float(sheet_rows);
	vec2 cell = vec2(mod(v_frame, cols), floor(v_frame / cols));
	return (uv + cell) / vec2(cols, rows);
}

// Returns false when the fragment should be discarded.
// shape: the sheet's alpha (erosion depth); fade: particle/tint alpha (1 = whole).
bool pixel_sprite_keep(float shape, float fade, vec2 frag_coord, vec2 viewport_size) {
	if (shape < 0.02 || fade < 0.01) {
		return false;
	}
	float px = max(viewport_size.y / art_rows, 1.0);
	float jitter = (pixel_sprite_bayer4(floor(frag_coord / px)) - 0.5) * edge_dither;
	return shape + jitter > 1.0 - fade;
}
