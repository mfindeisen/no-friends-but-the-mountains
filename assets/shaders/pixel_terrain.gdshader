shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Terrain for all chapters (see GroundKit.terrain_material).
// - Vertex colour (rgb) is each chapter's hand-placed palette: path, verge, moss...
// - Vertex alpha is "wildness": 0 on trodden paths and floors, 1 on open ground.
// - Large patches (worn darker earth, sun-bleached dust, grass/moss on flat wild
//   ground) come from a low-frequency noise, cut into hard steps with an ordered
//   Bayer dither on the world texel grid: they melt into each other in pixel-art
//   dither bands instead of soft gradients, and stay put when the camera moves.
// - The near-white clay/ash/pebble detail texture sits on top (as before).

uniform sampler2D detail_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float texel_m = 0.125;
uniform sampler2D macro_noise : filter_linear, repeat_enable;
uniform float macro_size = 16.0;        // metres per noise tile
uniform vec3 dark_mul = vec3(0.80, 0.79, 0.84);
uniform vec3 light_mul = vec3(1.12, 1.08, 0.98);
uniform vec4 grass_color : source_color = vec4(0.36, 0.42, 0.27, 1.0);
uniform float grass_amount : hint_range(0.0, 1.0) = 0.0;
uniform float patch_amount : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_wp;
varying vec3 v_wn;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	const float m[16] = float[16](
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0);
	return m[y * 4 + x] / 16.0 - 0.5;
}

void fragment() {
	// Everything is evaluated per terrain texel, so patch edges are pixel steps.
	vec2 cell = floor(v_wp.xz / texel_m);
	vec2 snapped = (cell + 0.5) * texel_m;
	float dither = bayer4(cell);

	float n1 = texture(macro_noise, snapped / macro_size).r;
	float n2 = texture(macro_noise, snapped / (macro_size * 0.43) + vec2(0.37, 0.11)).r;
	float wild = COLOR.a;

	vec3 col = COLOR.rgb;
	float dark_m = step(0.63, 1.0 - n1 + dither * 0.09) * patch_amount;
	float light_m = step(0.66, n1 + dither * 0.09) * patch_amount * (0.4 + 0.6 * wild);
	col *= mix(vec3(1.0), dark_mul, dark_m);
	col *= mix(vec3(1.0), light_mul, light_m);

	// Grass/moss only grows on fairly flat, untrodden ground.
	float flat_ground = smoothstep(0.72, 0.9, v_wn.y);
	float grass_m = step(0.56, n2 + dither * 0.12 + (wild - 1.0) * 0.6) * flat_ground * grass_amount;
	// Two-tone grass: lighter tops where n2 is high.
	vec3 grass = grass_color.rgb * (n2 > 0.7 ? 1.12 : 1.0);
	col = mix(col, grass, grass_m * 0.85);

	// Detail texture: top projection on flat ground, side projections on slopes.
	vec3 aw = abs(v_wn);
	vec2 duv = v_wp.xz;
	if (aw.x > aw.y && aw.x > aw.z) duv = v_wp.zy;
	else if (aw.z > aw.y) duv = v_wp.xy;
	vec3 detail = texture(detail_tex, duv / (64.0 * texel_m)).rgb;

	ALBEDO = col * detail;
	ROUGHNESS = 0.95;
}
