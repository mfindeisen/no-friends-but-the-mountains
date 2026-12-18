// Shared body of stylized_surface.gdshader (colour from `albedo`) and
// stylized_surface_vc.gdshader (colour from the vertex colour, see SurfaceMerger).
// Pixel-art surface for stone, wood, earth and cloth set pieces (see WorldStyle).
// Same lighting language as stylized_foliage: the material colour times a
// near-white pixel detail texture (world-space, dominant-axis projection so the
// pixels never smear), lit in three hard steps; up-facing surfaces catch a little
// more sky, down-facing ones drift cool.

uniform vec4 albedo : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform sampler2D detail_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float texel_m = 0.09;
uniform vec3 top_tint : source_color = vec3(1.07, 1.05, 0.99);
uniform vec3 under_tint : source_color = vec3(0.88, 0.85, 0.80);
uniform vec3 emission_color : source_color = vec3(0.0);

varying vec3 v_wp;
varying vec3 v_wn;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 aw = abs(v_wn);
	vec2 uv = v_wp.zy;
	if (aw.y > aw.x && aw.y > aw.z) uv = v_wp.xz;
	else if (aw.z > aw.x) uv = v_wp.xy;
	vec3 detail = texture(detail_tex, uv / (64.0 * texel_m)).rgb;
	vec3 tint = v_wn.y > 0.55 ? top_tint : (v_wn.y < -0.4 ? under_tint : vec3(1.0));
#ifdef VERTEX_ALBEDO
	// SurfaceMerger baked each merged surface's albedo (sRGB) into the vertex colour.
	// Forward+/Mobile get it raw and linearise it; Compatibility matches the uniform as is.
	vec3 vc = COLOR.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vc = mix(pow((vc + 0.055) / 1.055, vec3(2.4)), vc / 12.92, lessThan(vc, vec3(0.04045)));
#endif
	ALBEDO = albedo.rgb * vc * detail * tint;
#else
	ALBEDO = albedo.rgb * detail * tint;
#endif
	EMISSION = emission_color;
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float stepped = ndl > 0.45 ? 1.0 : (ndl > 0.08 ? 0.62 : 0.0);
	DIFFUSE_LIGHT += stepped * ATTENUATION * LIGHT_COLOR / PI;
}
