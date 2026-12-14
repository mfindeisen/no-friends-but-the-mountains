shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Glowing ember bed under a fire (see FireEmitter): charcoal with pulsing orange
// cracks, evaluated on a pixel grid so it matches the pixel flames above it.
// The quad lies flat; its rim dissolves in a dithered, ragged edge.

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float pixels = 28.0;            // art pixels across the quad
uniform vec3 char_color : source_color = vec3(0.09, 0.06, 0.06);
uniform vec3 glow_low : source_color = vec3(0.70, 0.16, 0.05);
uniform vec3 glow_high : source_color = vec3(1.0, 0.62, 0.20);
uniform float energy = 2.2;
uniform float seed = 0.0;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[y * 4 + x] / 16.0 - 0.5;
}

void fragment() {
	vec2 cell = floor(UV * pixels);
	vec2 uv = (cell + 0.5) / pixels;
	float d = bayer4(cell);

	// Ragged round outline.
	float r = length(uv - 0.5) * 2.0;
	float edge = texture(noise_tex, uv * 0.7 + seed).r;
	if (r + (edge - 0.5) * 0.45 + d * 0.12 > 0.92) {
		discard;
	}

	// Cracks: thin bands of the noise; they breathe slowly.
	float n = texture(noise_tex, uv * 1.6 + seed * 1.7).r;
	float pulse = 0.5 + 0.5 * sin(TIME * 2.3 + n * 9.0 + seed * 5.0);
	float crack = 1.0 - smoothstep(0.0, 0.45, n);      // cell borders = cracks
	float heat = crack * (0.6 + 0.4 * pulse) * (1.0 - r * 0.45) + (1.0 - r) * 0.25;
	vec3 col = char_color;
	float hot = step(0.5, heat + d * 0.12);
	float very_hot = step(0.78, heat + d * 0.12);
	col = mix(col, glow_low * energy, hot);
	col = mix(col, glow_high * energy, very_hot);
	ALBEDO = col;
}
