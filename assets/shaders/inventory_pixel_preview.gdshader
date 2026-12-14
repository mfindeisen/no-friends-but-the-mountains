shader_type canvas_item;

// Pixel-art filter for the inventory's 3D item preview (InventoryOverlay).
// The preview SubViewport renders at reduced resolution (SubViewportContainer
// stretch_shrink) with a transparent background, and this shader then:
// - samples it nearest-filtered so every texel becomes one crisp art pixel,
// - draws a one-art-pixel ink outline just inside the item's silhouette,
// - quantizes colour into a few steps with a 4x4 Bayer dither,
// - applies the game's cool-shadow / warm-highlight split toning.
// Fully transparent pixels let the inset panel show through behind the item.

uniform vec4 line_color : source_color = vec4(0.07, 0.05, 0.09, 1.0);
uniform float outline_strength : hint_range(0.0, 1.0) = 0.85;
uniform float color_steps = 14.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.55;
uniform float warm_tint = 0.06;

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0 - 0.5;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV / px);
	vec4 src = texture(TEXTURE, (texel + 0.5) * px);

	if (src.a < 0.5) {
		COLOR = vec4(0.0);
	} else {
		vec3 col = src.rgb / max(src.a, 0.001);

		// Split toning: slate-blue shadows, amber highlights (matches CozyStyleOverlay).
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float shadow_w = clamp(1.0 - luma * 1.45, 0.0, 1.0);
		float high_w = smoothstep(0.32, 0.92, luma);
		col += vec3(-0.015, 0.005, 0.035) * shadow_w;
		col += vec3(0.05, 0.02, -0.03) * high_w * (1.0 + warm_tint * 4.0);

		// Posterize with ordered dither on the art-pixel grid.
		float d = bayer4(texel) * dither_strength;
		col = floor(clamp(col, 0.0, 1.0) * color_steps + 0.5 + d) / color_steps;

		// Ink outline: an opaque pixel next to a transparent one is a silhouette edge.
		float edge = 0.0;
		edge = max(edge, 1.0 - texture(TEXTURE, (texel + vec2(1.0, 0.0) + 0.5) * px).a);
		edge = max(edge, 1.0 - texture(TEXTURE, (texel + vec2(-1.0, 0.0) + 0.5) * px).a);
		edge = max(edge, 1.0 - texture(TEXTURE, (texel + vec2(0.0, 1.0) + 0.5) * px).a);
		edge = max(edge, 1.0 - texture(TEXTURE, (texel + vec2(0.0, -1.0) + 0.5) * px).a);
		edge = step(0.5, edge);
		col = mix(col, line_color.rgb, edge * outline_strength);

		COLOR = vec4(col, 1.0);
	}
}
