shader_type spatial;
// Haze in a searchlight beam: no hard polygon rim. The cone fades toward its silhouette
// (fresnel), where it meets the ground and rocks (depth fade), and along its length.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 beam_color : source_color = vec3(0.75, 0.84, 0.94);
uniform float intensity = 0.10;
// Higher: narrower bright core, softer rim.
uniform float edge_softness = 2.2;
// Metres over which the haze fades out in front of geometry.
uniform float depth_fade = 2.5;
// Height of the CylinderMesh; its narrow top (y = +height/2) sits at the lamp.
uniform float cone_height = 28.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

varying float v_along;

void vertex() {
	// 0 at the lamp, 1 at the wide end.
	v_along = clamp(0.5 - VERTEX.y / cone_height, 0.0, 1.0);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(facing, edge_softness);

	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
#else
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	float scene_z = scene.z / scene.w;
	float fade = clamp((VERTEX.z - scene_z) / depth_fade, 0.0, 1.0);

	// Bright near the lamp, thinning out; and no visible disc at the wide end.
	float along = mix(1.0, 0.35, v_along) * smoothstep(1.0, 0.82, v_along);

	ALBEDO = beam_color;
	ALPHA = clamp(intensity * rim * fade * along, 0.0, 1.0);
}
