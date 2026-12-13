shader_type canvas_item;

// Cozy Pixel-Miniatur post-process shader (A Short Hike x Tunic/Ghibli diorama)
// Renders the 3D world through crisp toggleable pixel resolution, subtle 4x4 Bayer
// color dithering, gentle miniature tilt-shift edge softness, and warm cozy color grading.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 target_resolution = vec2(640.0, 360.0);
uniform float pixel_enabled = 1.0;
uniform float dither_strength = 0.018;
uniform float color_steps = 42.0;
uniform float tilt_shift_strength = 0.45;
uniform float warm_tint = 0.06;
uniform float vignette_strength = 0.22;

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

vec3 sample_scene(vec2 uv) {
	if (pixel_enabled > 0.5) {
		vec2 puv = (floor(uv * target_resolution) + 0.5) / target_resolution;
		return texture(screen_texture, puv).rgb;
	}
	return texture(screen_texture, uv).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;

	// Subtle miniature tilt-shift softness at top & bottom bands (keeps Avin's center sharp!)
	float band = smoothstep(0.24, 0.50, abs(uv.y - 0.52));
	float blur_px = band * tilt_shift_strength;
	vec3 col = sample_scene(uv);

	if (blur_px > 0.02) {
		vec2 step_uv = (pixel_enabled > 0.5 ? (1.0 / target_resolution) : SCREEN_PIXEL_SIZE) * (1.2 + blur_px * 2.0);
		vec3 acc = col * 0.40;
		acc += sample_scene(uv + vec2( step_uv.x,  0.0)) * 0.15;
		acc += sample_scene(uv + vec2(-step_uv.x,  0.0)) * 0.15;
		acc += sample_scene(uv + vec2( 0.0,  step_uv.y)) * 0.15;
		acc += sample_scene(uv + vec2( 0.0, -step_uv.y)) * 0.15;
		col = mix(col, acc, clamp(blur_px, 0.0, 0.85));
	}

	// "Zerbrechliche Wärme" (Bittersweet Hearth) split-toning:
	// Cool misty slate-blue shadows for Zagros cold & tragedy, warm amber-gold highlights for fire, cira & textiles.
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, 1.04);
	float shadow_w = clamp(1.0 - luma * 1.45, 0.0, 1.0);
	float high_w = smoothstep(0.32, 0.92, luma);
	col += vec3(-0.014, -0.002, 0.026) * shadow_w;
	col += vec3(warm_tint * 0.65, warm_tint * 0.30, -warm_tint * 0.22) * high_w;

	// Subtle ordered Bayer dithering & cozy color quantization when pixel mode is active
	if (pixel_enabled > 0.5) {
		vec2 pcoord = floor(uv * target_resolution);
		float d = bayer4(pcoord) * dither_strength;
		col = floor((col + d) * color_steps + 0.5) / color_steps;
	}

	// Soft cozy miniature vignette
	vec2 centered = (uv - 0.5) * vec2(1.15, 1.0);
	float vig = 1.0 - dot(centered, centered) * vignette_strength * 1.4;
	col *= clamp(vig, 0.68, 1.0);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
