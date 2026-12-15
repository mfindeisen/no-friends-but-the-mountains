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
uniform sampler2D rock_detail_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float texel_m = 0.125;
uniform sampler2D macro_noise : filter_linear, repeat_enable;
uniform float macro_size = 16.0;        // metres per noise tile
uniform vec3 dark_mul = vec3(0.80, 0.79, 0.84);
uniform vec3 light_mul = vec3(1.12, 1.08, 0.98);
uniform vec4 grass_color : source_color = vec4(0.36, 0.42, 0.27, 1.0);
uniform float grass_amount : hint_range(0.0, 1.0) = 0.0;
uniform float patch_amount : hint_range(0.0, 1.0) = 1.0;
uniform vec4 rock_slope_color : source_color = vec4(0.68, 0.64, 0.57, 1.0);
uniform float rock_slope_amount : hint_range(0.0, 1.0) = 0.72;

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

	// Steep slopes expose stratified Zagros limestone rock with horizontal bedding bands.
	float steep = 1.0 - smoothstep(0.60, 0.82, v_wn.y);
	float rock_mask = step(0.35, steep + dither * 0.16) * rock_slope_amount;
	float strata_band = sin(v_wp.y * 4.8 + n1 * 2.6) * 0.5 + 0.5;
	float strata_step = step(0.52, strata_band + dither * 0.12);
	vec3 rock_col = mix(rock_slope_color.rgb * 0.86, rock_slope_color.rgb * 1.08, strata_step);
	col = mix(col, rock_col, rock_mask * 0.78);

	// Detail texture: top projection on flat ground, side projections on slopes.
	vec3 aw = abs(v_wn);
	vec2 duv = v_wp.xz;
	if (aw.x > aw.y && aw.x > aw.z) duv = v_wp.zy;
	else if (aw.z > aw.y) duv = v_wp.xy;
	vec3 earth_det = texture(detail_tex, duv / (64.0 * texel_m)).rgb;
	vec3 rock_det = texture(rock_detail_tex, duv / (64.0 * 0.09)).rgb;
	vec3 detail = mix(earth_det, rock_det, rock_mask);

	ALBEDO = col * detail;
	ROUGHNESS = 0.96;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Softly stepped pixel-art lighting matching stylized_surface.gdshader without harsh banding on gentle hills.
	float stepped = ndl > 0.52 ? 1.0 : (ndl > 0.22 ? 0.74 : (ndl > 0.02 ? 0.42 : 0.0));
	float lit = mix(max(ndl, 0.0), stepped, 0.65);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
