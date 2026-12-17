shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Voxel test look for the terrain columns (see VoxelWorld). The same ground language as
// pixel_terrain.gdshader, but every input is read once per voxel column (at its centre),
// so patches, grass and the clay/pebble detail break up along the cube grid:
// - COLOR.rgb: the chapter palette with slope rock already mixed in on the CPU.
// - UV.x: wildness (0 trodden path, 1 open ground); UV.y: how flat the column is.

uniform sampler2D detail_tex : source_color, filter_nearest, repeat_enable;
uniform float texel_m = 0.125;
uniform sampler2D macro_noise : filter_linear, repeat_enable;
uniform float macro_size = 16.0;
uniform vec3 dark_mul = vec3(0.80, 0.79, 0.84);
uniform vec3 light_mul = vec3(1.12, 1.08, 0.98);
uniform vec4 grass_color : source_color = vec4(0.36, 0.42, 0.27, 1.0);
uniform float grass_amount : hint_range(0.0, 1.0) = 0.0;
uniform float patch_amount : hint_range(0.0, 1.0) = 1.0;
uniform float cell_size = 0.2;
uniform vec2 cell_origin = vec2(0.0);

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
	// Step half a cell into the column this face belongs to, then snap to its centre.
	vec3 inside = v_wp - v_wn * 0.5 * cell_size;
	vec2 cell = floor((inside.xz - cell_origin) / cell_size);
	vec2 centre = cell_origin + (cell + 0.5) * cell_size;
	float dither = bayer4(cell);

	float n1 = texture(macro_noise, centre / macro_size).r;
	float n2 = texture(macro_noise, centre / (macro_size * 0.43) + vec2(0.37, 0.11)).r;
	float wild = UV.x;
	float flat_ground = UV.y;

	vec3 col = COLOR.rgb;
	float dark_m = step(0.63, 1.0 - n1 + dither * 0.09) * patch_amount;
	float light_m = step(0.66, n1 + dither * 0.09) * patch_amount * (0.4 + 0.6 * wild);
	col *= mix(vec3(1.0), dark_mul, dark_m);
	col *= mix(vec3(1.0), light_mul, light_m);

	float grass_m = step(0.56, n2 + dither * 0.12 + (wild - 1.0) * 0.6) * flat_ground * grass_amount;
	vec3 grass = grass_color.rgb * (n2 > 0.7 ? 1.12 : 1.0);
	col = mix(col, grass, grass_m * 0.85);

	vec3 detail = texture(detail_tex, centre / (64.0 * texel_m)).rgb;
	ALBEDO = col * detail;
	ROUGHNESS = 0.96;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float stepped = ndl > 0.52 ? 1.0 : (ndl > 0.22 ? 0.74 : (ndl > 0.02 ? 0.42 : 0.0));
	float lit = mix(max(ndl, 0.0), stepped, 0.65);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
