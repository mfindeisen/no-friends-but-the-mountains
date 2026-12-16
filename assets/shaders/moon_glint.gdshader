shader_type spatial;
// Moonlight glinting on still water: a soft streak stretched towards the viewer (UV.y),
// broken into slowly drifting ripple bands and quantized into a few brightness steps
// so it sits with the pixel-art look. Additive, unlit, never writes depth; no fog, which
// would otherwise be added over the whole quad and show its outline.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 glint_color : source_color = vec4(0.78, 0.86, 0.95, 1.0);
uniform float intensity = 1.7;
uniform float ripple_speed = 1.4;

void fragment() {
	vec2 p = UV * 2.0 - 1.0; // x across the streak, y along it
	vec2 q = p * vec2(2.0, 1.05);
	float core = exp(-dot(q, q));
	float wobble = sin(p.x * 6.0 + TIME * 0.9) * 1.3;
	float bands = sin(p.y * 21.0 + TIME * ripple_speed + wobble) * 0.5 + 0.5;
	float lines = smoothstep(0.2, 0.8, bands);
	float flicker = 0.86 + 0.14 * sin(TIME * 2.1 + p.y * 4.0);
	float a = core * mix(0.3, 1.0, lines) * flicker;
	a = floor(a * 5.0 + 0.25) / 5.0;
	ALBEDO = glint_color.rgb * a * intensity;
}
