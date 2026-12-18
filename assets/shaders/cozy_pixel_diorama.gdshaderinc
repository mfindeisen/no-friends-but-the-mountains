// Shared body of cozy_pixel_diorama.gdshader (samples the screen) and
// cozy_pixel_diorama_scene.gdshader (samples the world SubViewport rendered at 2x the art grid).
// The including shader declares `screen_texture`.
// Cozy Pixel-Miniatur post-process shader (A Short Hike x Tunic/Ghibli diorama)
// Renders the 3D world through crisp toggleable pixel resolution, subtle 4x4 Bayer
// color dithering, gentle miniature tilt-shift edge softness, and warm cozy color grading.

uniform vec2 target_resolution = vec2(640.0, 360.0);
uniform float pixel_enabled = 1.0;
uniform float dither_strength = 0.018;
uniform float color_steps = 42.0;
uniform float tilt_shift_strength = 0.45;
uniform float warm_tint = 0.06;
uniform float vignette_strength = 0.22;
uniform float saturation = 1.04;
uniform float contrast = 1.0;
uniform float shadow_cool = 1.0;
uniform float edge_strength = 0.0;
uniform float grain_strength = 0.0;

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

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z) - 0.5;
}

vec3 sample_scene(vec2 uv) {
	if (pixel_enabled > 0.5) {
		vec2 cell = floor(uv * target_resolution);
		vec2 puv = (cell + 0.5) / target_resolution;
#ifdef SCENE_AT_2X
		// The world is rendered at twice the art grid, so an art pixel is 2x2 texels and
		// one bilinear tap at its centre (the shared corner of the 4 texels) is their box average.
		return texture(screen_texture, puv).rgb;
#else
		// Box-average the 4 sub-quadrants inside each art pixel so silhouettes and
		// textures downscale cleanly onto the pixel grid without sub-pixel shimmering.
		vec2 q = 0.25 / target_resolution;
		vec3 c = texture(screen_texture, puv + vec2(-q.x, -q.y)).rgb;
		c += texture(screen_texture, puv + vec2( q.x, -q.y)).rgb;
		c += texture(screen_texture, puv + vec2(-q.x,  q.y)).rgb;
		c += texture(screen_texture, puv + vec2( q.x,  q.y)).rgb;
		return c * 0.25;
#endif
	}
	return texture(screen_texture, uv).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px_step = pixel_enabled > 0.5 ? (1.0 / target_resolution) : SCREEN_PIXEL_SIZE;

	// Subtle miniature tilt-shift softness at top & bottom bands (keeps Avin's center sharp!)
	float band = smoothstep(0.24, 0.50, abs(uv.y - 0.52));
	float blur_px = band * tilt_shift_strength;
	vec3 col = sample_scene(uv);

	if (blur_px > 0.02) {
		vec2 step_uv = px_step * (1.2 + blur_px * 2.0);
		vec3 acc = col * 0.40;
		acc += sample_scene(uv + vec2( step_uv.x,  0.0)) * 0.15;
		acc += sample_scene(uv + vec2(-step_uv.x,  0.0)) * 0.15;
		acc += sample_scene(uv + vec2( 0.0,  step_uv.y)) * 0.15;
		acc += sample_scene(uv + vec2( 0.0, -step_uv.y)) * 0.15;
		col = mix(col, acc, clamp(blur_px, 0.0, 0.85));
	}

	// Optional fine luminance ink outlines (graphic-novel / woodcut look)
	if (edge_strength > 0.01) {
		vec3 c_l = sample_scene(uv - vec2(px_step.x, 0.0));
		vec3 c_r = sample_scene(uv + vec2(px_step.x, 0.0));
		vec3 c_u = sample_scene(uv - vec2(0.0, px_step.y));
		vec3 c_d = sample_scene(uv + vec2(0.0, px_step.y));
		float gx = dot(c_r - c_l, vec3(0.299, 0.587, 0.114));
		float gy = dot(c_d - c_u, vec3(0.299, 0.587, 0.114));
		float edge = smoothstep(0.075, 0.22, sqrt(gx * gx + gy * gy));
		col = mix(col, col * 0.22, edge * edge_strength);
	}

	// Split-toning & contrast: cool slate-blue shadows, warm amber-gold highlights for fire & textiles.
	col = (col - 0.5) * contrast + 0.5;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);
	float shadow_w = clamp(1.0 - luma * 1.45, 0.0, 1.0);
	float high_w = smoothstep(0.32, 0.92, luma);
	col += vec3(-0.014, -0.002, 0.026) * shadow_w * shadow_cool;
	col += vec3(warm_tint * 0.65, warm_tint * 0.30, -warm_tint * 0.22) * high_w;

	// Subtle ordered Bayer dithering & color quantization when pixel mode is active
	if (pixel_enabled > 0.5) {
		vec2 pcoord = floor(uv * target_resolution);
		float d = bayer4(pcoord) * dither_strength;
		col = floor((col + d) * color_steps + 0.5) / color_steps;
	}

	// Optional static subtle film texture (anchored to pixel grid so static surfaces never flicker)
	if (grain_strength > 0.001) {
		vec2 gcoord = pixel_enabled > 0.5 ? floor(uv * target_resolution) : floor(FRAGCOORD.xy);
		float g = hash12(gcoord + vec2(17.3, 31.7));
		col += vec3(g * grain_strength);
	}

	// Soft vignette
	vec2 centered = (uv - 0.5) * vec2(1.15, 1.0);
	float vig = 1.0 - dot(centered, centered) * vignette_strength * 1.4;
	col *= clamp(vig, 0.58, 1.0);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
