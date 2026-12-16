extends Node3D
class_name GuleFamily

## Dapîr Gulê and her grandchildren Azad and Hêvî after the Prologue: the people Avîn
## walked out of the burning alley, met again on the ridge (Chapter I) and in the şikeft
## (Chapter II). Their mother Nesrîn, who went ahead with the baby, never arrived.
##
## They are built from the same VillagerLook seeds as in the Prologue
## (GrandmotherEscort), so the player recognises them. Each member is either posed
## still (a StrandedVillager: sitting, or a child asleep) or standing ("stand"), a rig
## driven by a HumanoidAnimator so it breathes and shifts its weight.

const K := VillagerLook.Kind

## One entry per member: {"who": "gule"|"azad"|"hevi", "pose": StrandedVillager.Pose
## or "stand", "at": ground position (Vector3), "face": degrees about Y (0 faces -Z),
## "lean": optional head roll}. Set before the node enters the tree.
var members: Array[Dictionary] = []
var cold_breath: bool = false


func _ready() -> void:
	for spec in members:
		var who: String = spec["who"]
		var kind: VillagerLook.Kind = _kind_of(who)
		var look_seed: int = _seed_of(who)
		if spec["pose"] is String and spec["pose"] == "stand":
			_add_standing(who, kind, look_seed, spec["at"], float(spec["face"]))
		else:
			var sv := StrandedVillager.new()
			sv.name = who.capitalize()
			sv.kind = kind
			sv.pose = spec["pose"]
			sv.facing_deg = float(spec["face"])
			sv.head_lean = float(spec.get("lean", 0.0))
			sv.with_stick = who == "gule"
			sv.look_seed = look_seed
			sv.position = spec["at"]
			add_child(sv)
			if cold_breath:
				var by: float = 0.86 if who == "gule" else 0.58
				var bdir := Vector3(-sin(deg_to_rad(sv.facing_deg)), 0.0, -cos(deg_to_rad(sv.facing_deg)))
				sv.add_child(OrganicFX.make_cold_breath(Vector3(0.0, by, 0.0) + bdir * 0.18, bdir))


func _add_standing(who: String, kind: VillagerLook.Kind, look_seed: int, at: Vector3, face_deg: float) -> void:
	var root := Node3D.new()
	root.name = who.capitalize()
	root.position = at
	add_child(root)
	var visual := Node3D.new()
	visual.rotation.y = deg_to_rad(face_deg)
	root.add_child(visual)
	var rng := RandomNumberGenerator.new()
	rng.seed = look_seed
	var model: Node3D = VillagerLook.build(kind, rng)
	visual.add_child(model)
	if cold_breath:
		visual.add_child(OrganicFX.make_cold_breath(Vector3(0.0, 0.98, -0.16)))
	var anim := HumanoidAnimator.new()
	var legs: float = VillagerLook.leg_ratio(model)
	anim.walk_ref_speed = 2.6 * legs
	anim.run_ref_speed = 4.6 * legs
	root.add_child(anim)
	anim.bind_to_model(model)

	# Keeps Avîn from walking through the child (same obstacle layer as prop blockers).
	var sb := StaticBody3D.new()
	sb.add_to_group(NavGrid.DYNAMIC_GROUP)
	sb.collision_layer = CollisionLayers.OBSTACLE
	sb.collision_mask = CollisionLayers.NONE
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 1.0
	cs.shape = cap
	cs.position.y = 0.5
	sb.add_child(cs)
	root.add_child(sb)


static func _kind_of(who: String) -> VillagerLook.Kind:
	match who:
		"azad":
			return K.BOY
		"hevi":
			return K.GIRL
		_:
			return K.OLD_WOMAN


static func _seed_of(who: String) -> int:
	match who:
		"azad":
			return GrandmotherEscort.BOY_SEED
		"hevi":
			return GrandmotherEscort.GIRL_SEED
		_:
			return GrandmotherEscort.GRAN_SEED
