shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// stylized_surface with the colour per vertex (albedo times vertex colour), so the
// surfaces of one mesh that differ only in colour share a material: SurfaceMerger.
#define VERTEX_ALBEDO
#include "res://assets/shaders/stylized_surface.gdshaderinc"
