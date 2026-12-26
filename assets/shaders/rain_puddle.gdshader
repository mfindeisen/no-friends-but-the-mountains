shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 water_color : source_color = vec4(0.30, 0.35, 0.40, 0.76);
uniform vec4 rim_color : source_color = vec4(0.22, 0.23, 0.24, 0.58);
uniform vec3 ripple_color : source_color = vec3(0.74, 0.80, 0.86);
uniform float seed_offset = 0.0;
// 1 while it rains; 0 leaves still water that only holds the sky.
uniform float rain = 1.0;

float ripple_ring(vec2 uv, vec2 center, float t_offset) {
	float cycle = fract(TIME * 0.65 + t_offset);
	float d = length(uv - center);
	float radius = cycle * 0.34;
	float ring = smoothstep(0.028, 0.0, abs(d - radius));
	return ring * (1.0 - cycle) * smoothstep(0.0, 0.08, cycle);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float ang = atan(p.y, p.x);
	float wobble = sin(ang * 3.0 + seed_offset) * 0.14 + cos(ang * 5.0 - seed_offset * 1.7) * 0.08;
	float r = length(p) + wobble;

	if (r > 0.96) {
		discard;
	}

	float water_mask = 1.0 - smoothstep(0.70, 0.82, r);
	float rim_mask = (1.0 - smoothstep(0.84, 0.96, r)) * (1.0 - water_mask);

	float rip = 0.0;
	rip += ripple_ring(UV, vec2(0.38, 0.44), seed_offset * 0.31);
	rip += ripple_ring(UV, vec2(0.64, 0.56), seed_offset * 0.31 + 0.37);
	rip += ripple_ring(UV, vec2(0.48, 0.62), seed_offset * 0.31 + 0.71);
	rip = clamp(rip, 0.0, 1.0) * water_mask * rain;

	vec3 base_col = mix(rim_color.rgb, water_color.rgb, water_mask);
	ALBEDO = mix(base_col, ripple_color, rip * 0.42);
	ALPHA = clamp(water_mask * water_color.a + rim_mask * rim_color.a + rip * 0.18, 0.0, 0.92);
	ROUGHNESS = mix(0.62, 0.08, water_mask);
	METALLIC = mix(0.0, 0.22, water_mask);
	SPECULAR = mix(0.25, 0.88, water_mask);
}
