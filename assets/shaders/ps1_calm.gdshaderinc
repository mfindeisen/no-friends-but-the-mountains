// Shared body of ps1_calm.gdshader (samples the screen) and ps1_calm_scene.gdshader
// (samples the world SubViewport rendered at 2x the art grid). The including shader
// declares `screen_texture`.
// PS1 Calm (1988) post-process shader.
// Matches the chunky 270p palette, ordered Bayer dithering, and cold-shadow /
// warm-highlight grading of PS1 / 1988 Dusk while eliminating pixel boiling and
// sub-pixel shimmer:
//   1. Aspect-locked square pixel grid (480x270 on 16:9, square pixels on 16:10).
//   2. 3x3 tent-weighted bilinear area downsampling inside each target pixel cell
//      (averages the entire cell instead of picking 1 nearest sub-pixel).
//   3. Zero time-animated grain (static objects stay completely still).
//   4. Soft-step color quantization (keeps discrete PS1 color bands & Bayer dither
//      without binary popping at step boundaries when lights or fog shift subtly).

uniform float target_height = 270.0;
uniform float dither_strength = 0.032;
uniform float color_steps = 22.0;
uniform float step_softness = 0.14;
uniform float warm_tint = 0.06;
uniform float vignette_strength = 0.34;
uniform float saturation = 0.86;
uniform float contrast = 1.08;
uniform float shadow_cool = 1.55;

float bayer4(vec2 pos) {
	int x = int(mod(pos.x, 4.0));
	int y = int(mod(pos.y, 4.0));
	int idx = y * 4 + x;
	const float m[16] = float[16](
		 0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
		12.0/16.0,  4.0/16.0, 14.0/16.0,  6.0/16.0,
		 3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
		15.0/16.0,  7.0/16.0, 13.0/16.0,  5.0/16.0
	);
	return m[idx] - 0.5;
}

// Area-filtered downsampling of one target pixel cell: 3x3 bilinear taps confined
// strictly inside [cell, cell + 1] so pixel boundaries stay razor-sharp while fine
// geometry, pebbles and outlines no longer pop in and out on sub-pixel motion.
vec3 sample_cell_area(vec2 cell, vec2 grid) {
#ifdef SCENE_AT_2X
	// World rendered at twice the grid: the cell is 2x2 texels and one bilinear tap at
	// its centre is their exact box average.
	return texture(screen_texture, (cell + 0.5) / grid).rgb;
#else
	const float offs[3] = float[3](0.18, 0.50, 0.82);
	const float wts[3] = float[3](0.25, 0.50, 0.25);
	vec3 acc = vec3(0.0);
	for (int iy = 0; iy < 3; iy++) {
		for (int ix = 0; ix < 3; ix++) {
			vec2 uv = (cell + vec2(offs[ix], offs[iy])) / grid;
			acc += texture(screen_texture, uv).rgb * (wts[ix] * wts[iy]);
		}
	}
	return acc;
#endif
}

// Discrete PS1 color bands with a narrow smooth transition right at each threshold
// to stop entire pixel blocks from flickering between two adjacent bands.
vec3 smooth_quantize(vec3 c, float steps, float softness) {
	vec3 scaled = c * steps;
	vec3 base = floor(scaled);
	vec3 f = scaled - base;
	float lo = 0.5 - softness;
	float hi = 0.5 + softness;
	vec3 blended = base + smoothstep(vec3(lo), vec3(hi), f);
	return blended / steps;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 view_size = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = view_size.x / max(view_size.y, 1.0);
	vec2 grid = vec2(max(round(target_height * aspect), 1.0), target_height);
	vec2 cell = floor(uv * grid);

	vec3 col = sample_cell_area(cell, grid);

	// 1988 Dusk split-toning & contrast: cool slate-blue shadows, warm amber highlights.
	col = (col - 0.5) * contrast + 0.5;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);
	float shadow_w = clamp(1.0 - luma * 1.45, 0.0, 1.0);
	float high_w = smoothstep(0.32, 0.92, luma);
	col += vec3(-0.014, -0.002, 0.026) * shadow_w * shadow_cool;
	col += vec3(warm_tint * 0.65, warm_tint * 0.30, -warm_tint * 0.22) * high_w;

	// Static ordered 4x4 Bayer dithering + soft-step quantization (no animated grain).
	float d = bayer4(cell) * dither_strength;
	col = smooth_quantize(clamp(col + d, 0.0, 1.0), color_steps, step_softness);

	// Soft vignette evaluated per cell so every pixel block stays crisp and uniform.
	vec2 cell_uv = (cell + 0.5) / grid;
	vec2 centered = (cell_uv - 0.5) * vec2(1.15, 1.0);
	float vig = 1.0 - dot(centered, centered) * vignette_strength * 1.4;
	col *= clamp(vig, 0.58, 1.0);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
