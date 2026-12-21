extends Node
class_name ParticleTwins

## Browser build only (Compatibility renderer): every small GPUParticles3D system is drawn
## by a CPUParticles3D twin instead. In WebGL each GPU system costs its own transform
## feedback passes every frame, which in Chapter 1 (about 14 systems: valley smoke, mist,
## each figure's cold breath) and the Prologue (the village fires) came to 2 to 3.5 ms of
## a frame; the same few dozen particles simulated on the CPU and drawn as one multimesh
## cost a fraction of that.
## Nothing authored changes: the GPU node stays in the tree with all its properties (the
## code keeps using it), only its render instance is hidden, and the twin is its child,
## so it follows the node's transform and visibility. Each frame the twin copies the
## node's emitting and speed_scale; a one-shot that starts again (emitting
## false -> true) restarts the twin. Systems the CPU cannot reproduce (turbulence,
## collisions, sub-emitters, several draw passes, a particle shader) stay on the GPU.

## Off: build() does nothing (A/B comparisons; set before the chapter builds).
static var enabled: bool = true
## Also on the desktop renderers (tests and comparisons).
static var force: bool = false
## Larger systems keep simulating on the GPU.
const MAX_AMOUNT: int = 500

## Each twin: [GPUParticles3D, CPUParticles3D, last emitting, last speed_scale].
var _twins: Array = []
var _twinned: bool = true


## Twins for every system below [param root]; returns the node that keeps them in step
## (a child of root), or null when off or not the Compatibility renderer.
static func build(root: Node) -> ParticleTwins:
	if not enabled or root == null:
		return null
	if not force and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return null
	var t := ParticleTwins.new()
	t.name = "ParticleTwins"
	root.add_child(t)
	for n in root.find_children("*", "GPUParticles3D", true, false):
		t.adopt(n as GPUParticles3D)
	return t


## Number of systems drawn by a twin.
func count() -> int:
	var n: int = 0
	for rec in _twins:
		if is_instance_valid(rec[0]) and is_instance_valid(rec[1]):
			n += 1
	return n


## Gives [param gpu] a twin if it can have one (systems made after the build: call it once
## the node is configured, e.g. deferred from node_added).
func adopt(gpu: GPUParticles3D) -> void:
	if gpu == null or not is_instance_valid(gpu) or not gpu.is_inside_tree() or gpu.has_meta(&"_particle_twin") \
			or gpu.has_meta(&"no_particle_twin") or not _supported(gpu):
		return
	var cpu := CPUParticles3D.new()
	cpu.name = "CPUTwin"
	cpu.convert_from_particles(gpu)
	cpu.material_override = gpu.material_override
	cpu.cast_shadow = gpu.cast_shadow
	cpu.layers = gpu.layers
	cpu.transparency = gpu.transparency
	cpu.sorting_offset = gpu.sorting_offset
	cpu.sorting_use_aabb_center = gpu.sorting_use_aabb_center
	cpu.gi_mode = gpu.gi_mode
	cpu.visibility_range_begin = gpu.visibility_range_begin
	cpu.visibility_range_end = gpu.visibility_range_end
	cpu.extra_cull_margin = gpu.extra_cull_margin
	cpu.emitting = gpu.emitting
	cpu.speed_scale = gpu.speed_scale
	gpu.add_child(cpu, false, Node.INTERNAL_MODE_BACK)
	gpu.set_meta(&"_particle_twin", cpu)
	var rehide: Callable = _rehide.bind(gpu)
	gpu.visibility_changed.connect(rehide)
	gpu.tree_entered.connect(rehide)
	_twins.append([gpu, cpu, gpu.emitting, gpu.speed_scale])
	if _twinned:
		RenderingServer.instance_set_visible(gpu.get_instance(), false)
	else:
		cpu.visible = false


static func _supported(gpu: GPUParticles3D) -> bool:
	var pm := gpu.process_material as ParticleProcessMaterial
	if pm == null or gpu.amount > MAX_AMOUNT or gpu.amount_ratio != 1.0 or gpu.draw_passes != 1 or gpu.draw_pass_1 == null \
			or gpu.sub_emitter != NodePath() or gpu.trail_enabled:
		return false
	if pm.turbulence_enabled or pm.collision_mode != ParticleProcessMaterial.COLLISION_DISABLED \
			or pm.sub_emitter_mode != ParticleProcessMaterial.SUB_EMITTER_DISABLED:
		return false
	return true


## GPUParticles3D.restart() that also restarts the system's twin (a restart while the
## system still emits is not visible to the per-frame copy).
static func restart(gpu: GPUParticles3D) -> void:
	if gpu == null:
		return
	gpu.restart()
	if gpu.has_meta(&"_particle_twin"):
		var twin = gpu.get_meta(&"_particle_twin")
		if is_instance_valid(twin):
			(twin as CPUParticles3D).restart()


## A/B: twins draw (on) or the GPU systems as authored (off).
func set_twinned(on: bool) -> void:
	_twinned = on
	for rec in _twins:
		if not is_instance_valid(rec[0]) or not is_instance_valid(rec[1]):
			continue
		var gpu := rec[0] as GPUParticles3D
		(rec[1] as CPUParticles3D).visible = on
		RenderingServer.instance_set_visible(gpu.get_instance(), gpu.is_visible_in_tree() and not on)
		if not on:
			gpu.restart()


func _rehide(gpu: GPUParticles3D) -> void:
	if _twinned and is_instance_valid(gpu) and gpu.is_inside_tree():
		RenderingServer.instance_set_visible(gpu.get_instance(), false)


func _process(_delta: float) -> void:
	if not _twinned:
		return
	for rec in _twins:
		var gpu = rec[0]
		var cpu = rec[1]
		if not is_instance_valid(gpu) or not is_instance_valid(cpu):
			continue
		var g := gpu as GPUParticles3D
		var c := cpu as CPUParticles3D
		var em: bool = g.emitting
		if em != rec[2]:
			rec[2] = em
			if em and g.one_shot:
				c.restart()
			else:
				c.emitting = em
		if g.speed_scale != rec[3]:
			rec[3] = g.speed_scale
			c.speed_scale = g.speed_scale
