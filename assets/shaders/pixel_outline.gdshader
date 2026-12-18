shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

// Screen-space ink outline for the 3D world, drawn on a full-screen quad parented
// to the camera (see CameraRig). Edges are measured one art pixel apart on the
// same grid the CozyStyleOverlay pixelates to, so after pixelation every line is
// exactly one art pixel wide, like a hand-drawn sprite outline.
//
// - Silhouettes: a pixel whose neighbour is much farther away is an object's own
//   edge pixel and gets the full outline (drawn inside the object, pixel-art style).
// - Creases: a sharp change in surface normal gets a lighter line (roof edges,
//   wall corners, stair risers).
// Lines fade out with distance so the backdrop peaks stay clean.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;

uniform vec4 line_color : source_color = vec4(0.07, 0.05, 0.09, 1.0);
uniform float art_rows = 360.0;
uniform float silhouette_strength : hint_range(0.0, 1.0) = 0.62;
uniform float crease_strength : hint_range(0.0, 1.0) = 0.28;
uniform float depth_threshold = 0.06;     // relative depth jump that counts as a silhouette
uniform float crease_threshold = 0.55;    // normal dot below this counts as a crease
uniform float fade_start = 26.0;
uniform float fade_end = 55.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -view.z / view.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
}

void fragment() {
	// Snap to the centre of the art pixel this fragment belongs to.
	vec2 art = vec2(max(round(art_rows * VIEWPORT_SIZE.x / max(VIEWPORT_SIZE.y, 1.0)), 1.0), art_rows);
	vec2 uv = (floor(SCREEN_UV * art) + 0.5) / art;
	vec2 px_step = 1.0 / art;

	float z = linear_depth(uv, INV_PROJECTION_MATRIX);
	// Beyond fade_end the line is invisible anyway: skip the neighbour reads.
	if (z >= fade_end) {
		discard;
	}
	vec3 n = view_normal(uv);

	vec2 offs[4] = vec2[4](vec2(px_step.x, 0.0), vec2(-px_step.x, 0.0), vec2(0.0, px_step.y), vec2(0.0, -px_step.y));
	float silhouette = 0.0;
	float crease = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 nuv = uv + offs[i];
		float nz = linear_depth(nuv, INV_PROJECTION_MATRIX);
		// Neighbour clearly behind this pixel -> this pixel is on the near object's rim.
		silhouette = max(silhouette, step(depth_threshold, (nz - z) / max(z, 0.001)));
		crease = max(crease, step(dot(n, view_normal(nuv)), crease_threshold) * step(abs(nz - z) / max(z, 0.001), depth_threshold));
	}

	float fade = 1.0 - smoothstep(fade_start, fade_end, z);
	float ink = max(silhouette * silhouette_strength, crease * crease_strength) * fade;
	ALBEDO = line_color.rgb;
	ALPHA = ink * line_color.a;
}
