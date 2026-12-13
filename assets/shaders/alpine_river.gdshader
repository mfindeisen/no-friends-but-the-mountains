shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.15, 0.30, 0.37);
uniform vec3 shallow_color : source_color = vec3(0.30, 0.52, 0.60);
uniform vec3 foam_color : source_color = vec3(0.86, 0.91, 0.94);
uniform float flow_speed = 0.55;
uniform float foam_amount = 0.42;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	float wave = sin(VERTEX.z * 1.4 - TIME * 4.2 + VERTEX.x * 0.9) * 0.055;
	float ripple = cos(VERTEX.x * 2.6 + VERTEX.z * 2.0 - TIME * 5.6) * 0.028;
	VERTEX.y += wave + ripple;
}

void fragment() {
	vec2 uv_flow1 = vec2(UV.x * 3.8, UV.y * 14.0 - TIME * flow_speed * 2.2);
	vec2 uv_flow2 = vec2(UV.x * 6.2 + 1.7, UV.y * 22.0 - TIME * flow_speed * 3.4);

	float n1 = noise(uv_flow1);
	float n2 = noise(uv_flow2);
	float combined = n1 * 0.6 + n2 * 0.4;

	// Edge bank foam + rapids streaks + stepped cascade bands
	float edge_foam = smoothstep(0.32, 0.48, abs(UV.x - 0.5));
	float cascade_band = pow(0.5 + 0.5 * sin(UV.y * 25.0), 4.0) * 0.45;
	float rapids = smoothstep(1.0 - foam_amount, 0.92, combined + cascade_band);
	float foam = clamp(max(rapids, edge_foam * (0.55 + 0.45 * n2)), 0.0, 1.0);

	vec3 water_col = mix(deep_color, shallow_color, clamp(combined + edge_foam * 0.35, 0.0, 1.0));
	ALBEDO = mix(water_col, foam_color, foam * 0.85);
	ROUGHNESS = mix(0.14, 0.55, foam);
	METALLIC = 0.04;
	ALPHA = mix(0.86, 0.97, foam);
}
