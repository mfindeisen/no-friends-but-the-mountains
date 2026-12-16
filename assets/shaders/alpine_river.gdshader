shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_disabled, depth_draw_never;

// Pixel-art mountain river (Chapter 1), in the same language as pixel_terrain:
// - Everything is evaluated per world texel (texel_m), so foam edges, streaks and
//   colour bands are hard pixel steps that stay put when the camera moves.
// - Water depth comes from the depth buffer: the colour steps from shallow
//   turquoise at the banks to deep slate blue in the channel, and a broken
//   foam rim hugs every bank, boulder and bridge post the water touches.
// - Flow streaks are noise stretched along the river and scrolled downstream
//   (+z, from the northern peaks to the south), with more white water where the
//   river drops over its stepped bed.
// - Lit in the same three hard steps as stylized_surface; no glossy highlight.

uniform vec3 deep_color : source_color = vec3(0.19, 0.31, 0.37);
uniform vec3 mid_color : source_color = vec3(0.27, 0.44, 0.49);
uniform vec3 shallow_color : source_color = vec3(0.42, 0.59, 0.58);
uniform vec3 streak_color : source_color = vec3(0.62, 0.77, 0.76);
uniform vec3 foam_color : source_color = vec3(0.87, 0.91, 0.88);
uniform float texel_m = 0.125;
uniform float flow_speed = 0.55;
uniform float foam_amount : hint_range(0.0, 1.0) = 0.42;
uniform float deep_depth = 0.45;     // metres of water for the deepest colour
uniform float shore_foam_depth = 0.035;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying vec3 v_wp;
varying vec3 v_wn;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y);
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

void vertex() {
	// A very small swell; anything bigger makes the shore foam line swim.
	VERTEX.y += sin(VERTEX.z * 1.3 - TIME * 2.4 + VERTEX.x * 0.7) * 0.012;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 cell = floor(v_wp.xz / texel_m);
	vec2 p = (cell + 0.5) * texel_m;
	float dither = bayer4(cell);
	// Time advances in small steps, like animation frames, so the pixels hop
	// downstream instead of sliding smoothly.
	float t = floor(TIME * 10.0) / 10.0;

	// --- Water depth below this pixel (vertical metres to whatever is underneath)
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 vpos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
#else
	vec4 vpos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
	vpos.xyz /= vpos.w;
	vec3 under = (INV_VIEW_MATRIX * vec4(vpos.xyz, 1.0)).xyz;
	float depth = max(v_wp.y - under.y, 0.0);

	// --- Flow: long streaks along the river, two speeds
	float s1 = noise(vec2(p.x * 1.7, (p.y - t * flow_speed * 1.6) * 0.32));
	float s2 = noise(vec2(p.x * 3.1 + 7.3, (p.y - t * flow_speed * 2.5) * 0.6));
	float streak = s1 * 0.62 + s2 * 0.38;

	// Where the bed steps down, the surface tilts: white water.
	float rapids = smoothstep(0.02, 0.10, 1.0 - v_wn.y);

	// --- Colour bands by depth (dithered steps)
	float level = depth / deep_depth + (streak - 0.5) * 0.35 + dither * 0.22;
	vec3 col = level < 0.30 ? shallow_color : (level < 0.68 ? mid_color : deep_color);

	// Light streaks and white caps riding the current
	float caps = streak + rapids * 0.35 + foam_amount * 0.12 + dither * 0.08;
	if (caps > 0.70) col = streak_color;
	if (caps > 0.80) col = foam_color;

	// --- Shore foam: a solid rim at the contact line plus a broken second ring
	float edge_n = noise(vec2(p.x * 2.3, p.y * 2.3 - t * flow_speed * 1.2));
	float rim = step(depth, shore_foam_depth * (0.6 + edge_n) + dither * 0.03);
	float ring_d = shore_foam_depth * 2.4 + sin(TIME * 1.6 + edge_n * 6.0) * 0.025;
	float ring = step(abs(depth - ring_d), 0.012 + dither * 0.008) * step(0.45, edge_n);
	float foam = max(rim, ring * 0.9);
	col = mix(col, foam_color, foam);

	// --- Rare sun glints: single pixels that blink in and out
	float glint = step(0.996, hash(cell + floor(TIME * 2.5) * 17.0)) * step(0.5, depth / deep_depth);
	col = mix(col, vec3(1.0), glint * (1.0 - foam));

	ALBEDO = col;
	ROUGHNESS = 1.0;
	// Clear at the very edge so the bank shows through, opaque in the channel.
	float a = depth / deep_depth + dither * 0.15;
	ALPHA = max(a < 0.12 ? 0.55 : (a < 0.4 ? 0.8 : 0.93), foam);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float stepped = ndl > 0.45 ? 1.0 : (ndl > 0.08 ? 0.62 : 0.0);
	DIFFUSE_LIGHT += stepped * ATTENUATION * LIGHT_COLOR / PI;
}
