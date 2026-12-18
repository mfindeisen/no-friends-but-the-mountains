shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

// Mobile / Compatibility version of pixel_outline.gdshader.
// Godot's Mobile renderer does not provide hint_normal_roughness_texture, so this
// variant relies solely on hint_depth_texture for both silhouettes and subtle convex creases.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

uniform vec4 line_color : source_color = vec4(0.07, 0.05, 0.09, 1.0);
uniform float art_rows = 360.0;
uniform float silhouette_strength : hint_range(0.0, 1.0) = 0.62;
uniform float crease_strength : hint_range(0.0, 1.0) = 0.24;
uniform float depth_threshold = 0.06;
uniform float crease_threshold = 0.018;
uniform float fade_start = 26.0;
uniform float fade_end = 55.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
#else
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return -view.z / view.w;
}

void fragment() {
	vec2 art = vec2(max(round(art_rows * VIEWPORT_SIZE.x / max(VIEWPORT_SIZE.y, 1.0)), 1.0), art_rows);
	vec2 uv = (floor(SCREEN_UV * art) + 0.5) / art;
	vec2 px_step = 1.0 / art;

	float z = linear_depth(uv, INV_PROJECTION_MATRIX);
	// Beyond fade_end the line is invisible anyway: skip the four neighbour reads.
	if (z >= fade_end) {
		discard;
	}
	float denom = max(z, 0.001);

	float zr = linear_depth(uv + vec2(px_step.x, 0.0), INV_PROJECTION_MATRIX);
	float zl = linear_depth(uv - vec2(px_step.x, 0.0), INV_PROJECTION_MATRIX);
	float zu = linear_depth(uv + vec2(0.0, px_step.y), INV_PROJECTION_MATRIX);
	float zd = linear_depth(uv - vec2(0.0, px_step.y), INV_PROJECTION_MATRIX);

	float silhouette = 0.0;
	silhouette = max(silhouette, step(depth_threshold, (zr - z) / denom));
	silhouette = max(silhouette, step(depth_threshold, (zl - z) / denom));
	silhouette = max(silhouette, step(depth_threshold, (zu - z) / denom));
	silhouette = max(silhouette, step(depth_threshold, (zd - z) / denom));

	// Convex ridge/corner creases from second derivative of depth (only where not already a silhouette).
	float lap_x = (zr + zl - 2.0 * z) / denom;
	float lap_y = (zu + zd - 2.0 * z) / denom;
	float crease = max(step(crease_threshold, lap_x), step(crease_threshold, lap_y)) * (1.0 - silhouette);

	float fade = 1.0 - smoothstep(fade_start, fade_end, z);
	float ink = max(silhouette * silhouette_strength, crease * crease_strength) * fade;
	ALBEDO = line_color.rgb;
	ALPHA = ink * line_color.a;
}
