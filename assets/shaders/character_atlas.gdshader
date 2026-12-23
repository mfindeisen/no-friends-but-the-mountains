shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Single-draw character shader backed by the shared 512x512 cast_detail_atlas.png.
// - UV  samples the garment's tile (weave, brocade, cemedanî, kelîm, hair, skin).
// - COLOR holds the material's default linear base colour (baked from the GLB).
// - UV2.x selects the slot index in the optional 32x1 palette_tex for VillagerLook
//   recolouring (alpha > 0.5 replaces COLOR.rgb; alpha == 0 keeps COLOR.rgb).
// - UV2.y carries per-part metallic (gold coins/trim vs matte cloth/skin).

uniform sampler2D detail_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D palette_tex : source_color, filter_nearest, repeat_disable;
uniform bool use_palette = false;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.88;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.55;
uniform float rim_tint_val : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec3 base_col = COLOR.rgb;
	if (use_palette) {
		vec4 ov = texture(palette_tex, vec2(UV2.x, 0.5));
		if (ov.a > 0.5) {
			base_col = ov.rgb;
		}
	}
	vec3 detail = texture(detail_atlas, UV).rgb;
	float metal = clamp(UV2.y, 0.0, 1.0);
	ALBEDO = base_col * detail;
	METALLIC = metal;
	ROUGHNESS = mix(roughness_base, 0.44, metal);
	SPECULAR = mix(0.28, 0.55, metal);
	RIM = rim_strength;
	RIM_TINT = rim_tint_val;
}
