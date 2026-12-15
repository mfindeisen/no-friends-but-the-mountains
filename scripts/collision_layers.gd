extends RefCounted
class_name CollisionLayers

## Central 3D physics collision layer bitmasks (matching [layer_names] in project.godot).
## Use these constants instead of raw integers (1, 2, 4, 8) when building terrain,
## blockers, triggers, and interactable zones.

const NONE: int = 0
const GROUND: int = 1 << 0        # Layer 1 (bitmask 1): walkable terrain & bridges
const PLAYER: int = 1 << 1        # Layer 2 (bitmask 2): Avîn CharacterBody3D
const OBSTACLE: int = 1 << 2      # Layer 3 (bitmask 4): buildings, walls, boulders, boundaries
const INTERACTABLE: int = 1 << 3  # Layer 4 (bitmask 8): InteractableZone areas
