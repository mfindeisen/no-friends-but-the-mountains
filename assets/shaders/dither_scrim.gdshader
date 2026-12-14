shader_type canvas_item;

// Left-side darkening scrim for the title screen, quantised to a 4x4 Bayer
// pattern at the UI's art-pixel size so it reads as hand-dithered pixel art
// rather than a smooth airbrushed gradient.

uniform vec4 tint : source_color = vec4(0.07, 0.05, 0.09, 1.0);
uniform float max_alpha : hint_range(0.0, 1.0) = 0.82;
uniform float reach : hint_range(0.05, 1.0) = 0.52;   // fraction of width covered
uniform float pixel_size = 3.0;                       // screen px per art pixel
uniform float steps = 5.0;

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

void fragment() {
	float x = UV.x / reach;
	float a = clamp(1.0 - x, 0.0, 1.0);
	a = a * a * (3.0 - 2.0 * a);
	// Quantise into a few hard bands, then dither between neighbouring bands.
	float banded = a * steps;
	float lo = floor(banded);
	float frac_part = banded - lo;
	vec2 cell = floor(FRAGCOORD.xy / pixel_size);
	float level = (frac_part > bayer4(cell) ? lo + 1.0 : lo) / steps;
	// In the faint tail, dots would start abruptly at a fixed strength and draw a
	// visible vertical seam. Blend the tail into a smooth ramp that reaches zero, so
	// the dither dissolves instead of stopping.
	float tail = smoothstep(0.0, 0.45, a);
	float alpha = mix(a, level, tail) * max_alpha * smoothstep(0.0, 0.12, a);
	COLOR = vec4(tint.rgb, alpha);
}
