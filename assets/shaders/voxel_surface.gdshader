shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Voxel test look (see VoxelWorld): every cube face carries its colour in the vertex
// colour (material colour with a small per-voxel shade jitter), lit in the same three
// hard steps as stylized_surface, so the voxel set keeps the game's lighting language.

uniform vec3 top_tint : source_color = vec3(1.07, 1.05, 0.99);
uniform vec3 under_tint : source_color = vec3(0.88, 0.85, 0.80);

varying vec3 v_wn;

void vertex() {
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 tint = v_wn.y > 0.55 ? top_tint : (v_wn.y < -0.4 ? under_tint : vec3(1.0));
	ALBEDO = COLOR.rgb * tint;
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float stepped = ndl > 0.45 ? 1.0 : (ndl > 0.08 ? 0.62 : 0.0);
	DIFFUSE_LIGHT += stepped * ATTENUATION * LIGHT_COLOR / PI;
}
