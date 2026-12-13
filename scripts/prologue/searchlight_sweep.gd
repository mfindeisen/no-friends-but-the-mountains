extends Node3D
class_name SearchlightSweep

## Sweeping helicopter searchlight cutting across the upper Zagros ridge in the haze.

@export var sweep_speed: float = 0.42
@export var sweep_center: Vector3 = Vector3(0.0, 8.2, -45.0)
@export var sweep_span_x: float = 9.5
@export var sweep_span_z: float = 5.5

var _spot: SpotLight3D
var _beam_mesh: MeshInstance3D
var _t: float = 0.0


func _ready() -> void:
	_spot = SpotLight3D.new()
	_spot.name = "HelicopterSpot"
	_spot.light_color = Color("#DCE7F2")
	_spot.light_energy = 28.0
	_spot.spot_range = 52.0
	_spot.spot_angle = 14.5
	_spot.spot_angle_attenuation = 1.6
	_spot.shadow_enabled = true
	_spot.light_volumetric_fog_energy = 4.5
	add_child(_spot)

	# Translucent hazy beam cone so the searchlight reads clearly from the 3/4 camera
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = "HazeCone"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.25
	cone.bottom_radius = 4.6
	cone.height = 28.0
	cone.radial_segments = 16
	_beam_mesh.mesh = cone
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.75, 0.84, 0.94, 0.085)
	mat.no_depth_test = false
	_beam_mesh.material_override = mat
	_beam_mesh.rotation_degrees.x = 90.0
	_beam_mesh.position = Vector3(0.0, 0.0, -14.0)
	_spot.add_child(_beam_mesh)


func _process(delta: float) -> void:
	_t += delta * sweep_speed
	var target := Vector3(
		sweep_center.x + sin(_t) * sweep_span_x,
		sweep_center.y,
		sweep_center.z + cos(_t * 0.7) * sweep_span_z
	)
	_spot.look_at(target, Vector3.UP)
