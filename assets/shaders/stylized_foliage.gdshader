shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

// Pixel-art foliage for the tree canopies, shrubs and grass tufts (see WorldStyle).
// - Leaf clumps: tileable pixel texture (assets/textures/style/foliage_leaves.png),
//   mapped triplanar in world space so every tree shares the same leaf size.
// - Lighting in three hard steps (lit / half / shade) instead of a smooth gradient,
//   so the round canopy meshes read as hand-shaded sprites.
// - Shade side drifts towards a cool hue, the lit side towards warm: the game's
//   split toning, baked into the leaves.
// - Gentle wind sway that grows with height above the model's origin.

uniform vec4 albedo : source_color = vec4(0.36, 0.45, 0.30, 1.0);
uniform sampler2D leaf_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float texel_m = 0.07;        // metres per texture pixel
uniform vec3 shade_tint : source_color = vec3(0.78, 0.86, 1.08);
uniform vec3 light_tint : source_color = vec3(1.08, 1.04, 0.90);
uniform float wind_strength = 0.035;
uniform float wind_speed = 1.3;
uniform float sway_start = 0.6;      // model-space height where swaying begins

varying vec3 v_world_pos;
varying vec3 v_world_n;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y - sway_start, 0.0);
	float phase = wp.x * 0.35 + wp.z * 0.27;
	vec3 sway = vec3(sin(TIME * wind_speed + phase), 0.0, cos(TIME * wind_speed * 0.83 + phase * 1.3) * 0.6);
	// Model-space offset, so scaled props sway in proportion.
	VERTEX += sway * wind_strength * h;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(6.0));
	w /= (w.x + w.y + w.z);
	float s = 1.0 / (64.0 * texel_m);
	// Pick the dominant plane per pixel instead of blending: blending would smear
	// the pixel clumps into soft mush.
	vec2 uv = p.zy;
	if (w.y > w.x && w.y > w.z) uv = p.xz;
	else if (w.z > w.x) uv = p.xy;
	return texture(leaf_tex, uv * s).rgb;
}

void fragment() {
	vec3 leaf = triplanar(v_world_pos, v_world_n);
	// Upward faces catch the sky; undersides fall into cool shade.
	float up = clamp(v_world_n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 tint = mix(shade_tint, light_tint, smoothstep(0.25, 0.85, up));
	ALBEDO = albedo.rgb * leaf * tint;
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5; // wrapped, leaves let light through
	// Three hard steps on the surface angle; ATTENUATION (distance falloff of
	// fire/lamp lights, cast shadows) stays smooth so firelight still pools.
	float stepped = ndl > 0.66 ? 1.0 : (ndl > 0.42 ? 0.6 : 0.22);
	DIFFUSE_LIGHT += stepped * ATTENUATION * LIGHT_COLOR / PI;
}
