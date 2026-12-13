shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// See-through cutaway for large single-mesh occluders (the şikeft cave shell).
// Fragments lying inside a soft cylinder between the camera and the player are
// dither-discarded, so the near wall opens a window onto Avîn without going
// transparent (no sorting issues, still writes depth). Shadows are kept by a
// separate shadow-only copy of the mesh, so this material never casts them.

uniform vec4 albedo : source_color = vec4(0.4, 0.42, 0.44, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.94;

uniform vec3 cut_camera_pos = vec3(0.0);
uniform vec3 cut_target_pos = vec3(0.0);
uniform float cut_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cut_radius = 2.3;
uniform float cut_softness = 1.1;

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
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
	METALLIC = 0.0;

	if (cut_strength > 0.001) {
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
			if (cut > bayer4(FRAGCOORD.xy)) {
				discard;
			}
		}
	}
}
