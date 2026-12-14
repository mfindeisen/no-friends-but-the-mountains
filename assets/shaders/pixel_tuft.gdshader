shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_draw_opaque;

// Pixel-art ground tufts (grass, dry grass, flowers, thorn cushions) scattered by
// GroundKit through a MultiMesh. Each instance:
// - turns about its Y axis to face the camera (stays upright like a sprite),
// - shows one 16x16 frame of assets/textures/style/ground_tufts.png
//   (INSTANCE_CUSTOM.r = frame / frames),
// - is tinted by its instance colour; saturated pixels (flowers) keep their own,
// - is lit as if it were the ground below it, so tufts sit in the same light,
// - sways with the wind at its tip.

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform float frames = 4.0;
uniform float wind_strength = 0.05;
uniform float wind_speed = 1.7;

varying float v_frame;

void vertex() {
	v_frame = floor(INSTANCE_CUSTOM.r * frames + 0.5);
	vec3 origin = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 fwd = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * sx, 0.0), vec4(0.0, sy, 0.0, 0.0), vec4(fwd * sx, 0.0), vec4(origin, 1.0));
	// Wind: only the upper half of the quad moves (UV.y = 0 is the top edge).
	float tip = 1.0 - UV.y;
	VERTEX.x += sin(TIME * wind_speed + origin.x * 0.6 + origin.z * 0.45) * wind_strength * tip;
	// Light the tuft like the ground it stands on.
	NORMAL = vec3(0.0, 1.0, 0.0);
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
}

void fragment() {
	vec2 uv = vec2((UV.x + v_frame) / frames, UV.y);
	vec4 t = texture(sheet, uv);
	float sat = max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b));
	ALBEDO = mix(t.rgb * COLOR.rgb, t.rgb, step(0.07, sat));
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}
