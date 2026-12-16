extends Node3D
class_name SearchlightSweep

## A helicopter searchlight sweeping the ridge through the haze.
##
## With a `target` set, the beam notices whoever stands in it while
## `is_target_exposed` says they can be seen (Avîn with her çira uncovered): it stops
## sweeping, circles over her (`target_spotted`), and only moves on once she is no
## longer exposed and it has held for at least HOLD_MIN seconds (`target_lost`). No game
## over; the chapter decides what happens in between.

signal target_spotted
signal target_lost

const BEAM_SHADER: Shader = preload("res://assets/shaders/searchlight_beam.gdshader")
const CONE_HEIGHT: float = 28.0
## Distance on the ground from the centre of the lit patch that counts as "in the beam".
const SPOT_RADIUS: float = 2.4
const HOLD_MIN: float = 3.2
const COOLDOWN: float = 7.0

@export var sweep_speed: float = 0.42
@export var sweep_center: Vector3 = Vector3(0.0, 8.2, -45.0)
@export var sweep_span_x: float = 9.5
@export var sweep_span_z: float = 5.5
## How far the helicopter itself drifts with its beam (share of the aim's offset).
@export var drift: float = 0.3

var target: Node3D = null
## Returns true while the target can be seen in the light.
var is_target_exposed: Callable = Callable()

var _spot: SpotLight3D
var _beam_mesh: MeshInstance3D
var _t: float = 0.0
var _holding: bool = false
var _hold_time: float = 0.0
var _cooldown: float = 0.0
var _aim := Vector3.ZERO
var _home := Vector3.ZERO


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
	# The browser build (Compatibility renderer) has no volumetric fog, and its spot
	# shadow map breaks the lit patch into diagonal acne stripes whatever the bias:
	# there the light goes without shadows and the haze cone carries the beam.
	var compat: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if compat:
		_spot.shadow_enabled = false
		_spot.spot_angle_attenuation = 1.1
	add_child(_spot)

	# Soft haze cone so the beam reads from the 3/4 camera without a hard polygon edge.
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = "HazeCone"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.25
	cone.bottom_radius = 4.6
	cone.height = CONE_HEIGHT
	cone.radial_segments = 24
	cone.rings = 6
	_beam_mesh.mesh = cone
	var mat := ShaderMaterial.new()
	mat.shader = BEAM_SHADER
	mat.set_shader_parameter("cone_height", CONE_HEIGHT)
	if compat:
		# The cone carries the whole beam here, so it has to be much denser.
		mat.set_shader_parameter("intensity", 0.26)
		mat.set_shader_parameter("edge_softness", 1.6)
	_beam_mesh.material_override = mat
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_mesh.rotation_degrees.x = 90.0
	_beam_mesh.position = Vector3(0.0, 0.0, -CONE_HEIGHT * 0.5)
	_spot.add_child(_beam_mesh)
	_aim = sweep_center
	_home = position
	# The rotors, heard from where the helicopter hangs.
	add_child(AudioManager.make_spatial_loop("rotor", 4.0, 90.0))


func is_holding() -> bool:
	return _holding


func _exposed() -> bool:
	return target != null and is_instance_valid(target) and (not is_target_exposed.is_valid() or bool(is_target_exposed.call()))


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var want: Vector3
	if _holding:
		_hold_time += delta
		# Circling slowly over where she stands.
		var tp: Vector3 = target.global_position if target != null and is_instance_valid(target) else _aim
		want = Vector3(tp.x + sin(_hold_time * 2.3) * 0.7, tp.y, tp.z + cos(_hold_time * 2.3) * 0.7)
		if _hold_time >= HOLD_MIN and not _exposed():
			_holding = false
			_cooldown = COOLDOWN
			target_lost.emit()
	else:
		_t += delta * sweep_speed
		want = Vector3(
			sweep_center.x + sin(_t) * sweep_span_x,
			sweep_center.y,
			sweep_center.z + cos(_t * 0.7) * sweep_span_z
		)
		if _cooldown <= 0.0 and _exposed():
			var tp: Vector3 = target.global_position
			if Vector2(tp.x - _aim.x, tp.z - _aim.z).length() < SPOT_RADIUS:
				_holding = true
				_hold_time = 0.0
				target_spotted.emit()
	# Ease toward the aim point, so stopping on her and letting go are not jumps.
	_aim = _aim.lerp(want, clampf(delta * (2.2 if _holding else 6.0), 0.0, 1.0))
	position = _home + Vector3(_aim.x - sweep_center.x, 0.0, _aim.z - sweep_center.z) * drift
	_spot.look_at(_aim, Vector3.UP)
