shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert, specular_disabled;

// See-through cutaway for large single-mesh occluders (the şikeft cave shell).
// Fragments lying inside a soft cylinder between the camera and the player are
// dither-discarded, so the near wall opens a window onto Avîn without going
// transparent (no sorting issues, still writes depth). Shadows are kept by a
// separate shadow-only copy of the mesh, so this material never casts them.
//
// Surfaces look like the rest of the set (stylized_surface): the material colour
// times a world-space pixel detail texture, lit in three hard steps. Floors are
// never cut: the dither on a thin, nearly edge-on floor lip read as stripes.

uniform vec4 albedo : source_color = vec4(0.4, 0.42, 0.44, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.94;
uniform sampler2D detail_tex : source_color, hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform float texel_m = 0.09;
uniform vec3 top_tint : source_color = vec3(1.07, 1.05, 0.99);
uniform vec3 under_tint : source_color = vec3(0.88, 0.85, 0.80);

// Rows of the pixel-art grid (CozyStyleOverlay sets it per look).
global uniform float art_rows;

uniform vec3 cut_camera_pos = vec3(0.0);
uniform vec3 cut_target_pos = vec3(0.0);
uniform float cut_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cut_radius = 2.3;
uniform float cut_softness = 1.1;
uniform bool cut_roofs = false;

varying vec3 world_pos;

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// World normal of the side being seen (back faces come flipped).
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);

	bool allow_cut = wn.y < 0.6 || (cut_roofs && world_pos.y > cut_target_pos.y + 0.45);
	if (cut_strength > 0.001 && allow_cut) {
		vec3 seg = cut_target_pos - cut_camera_pos;
		float seg_len2 = max(dot(seg, seg), 0.0001);
		float t = dot(world_pos - cut_camera_pos, seg) / seg_len2;
		// Only geometry in front of the player (between her and the camera) is cut.
		if (t > 0.0 && t < 0.97) {
			vec3 closest = cut_camera_pos + seg * t;
			float d = length(world_pos - closest);
			// Window narrows slightly toward the player so the walls framing her stay solid.
			float r = cut_radius * mix(1.15, 0.85, t);
			float inside = 1.0 - smoothstep(r - cut_softness, r, d);
			float fade_near_player = 1.0 - smoothstep(0.88, 0.97, t);
			float cut = inside * fade_near_player * cut_strength;
			// Dither per art pixel, not per rendered pixel: the world renders at twice the
			// art grid, and a finer pattern read as a lattice of ink lines (and with MSAA
			// it cost far more).
			vec2 art = vec2(max(round(art_rows * VIEWPORT_SIZE.x / max(VIEWPORT_SIZE.y, 1.0)), 1.0), art_rows);
			if (cut > bayer4(floor(SCREEN_UV * art))) {
				discard;
			}
		}
	}

	vec3 aw = abs(wn);
	vec2 uv = world_pos.zy;
	if (aw.y > aw.x && aw.y > aw.z) uv = world_pos.xz;
	else if (aw.z > aw.x) uv = world_pos.xy;
	vec3 detail = texture(detail_tex, uv / (64.0 * texel_m)).rgb;
	vec3 tint = wn.y > 0.55 ? top_tint : (wn.y < -0.4 ? under_tint : vec3(1.0));
	ALBEDO = albedo.rgb * detail * tint;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float stepped = ndl > 0.45 ? 1.0 : (ndl > 0.08 ? 0.62 : 0.0);
	DIFFUSE_LIGHT += stepped * ATTENUATION * LIGHT_COLOR / PI;
}
