"""Generates authentic 1988 Iraqi Kurdistan (Zagros Mountains) village architecture in Blender.

Architectural vernacular implemented:
  - Stone-and-mud hybrid construction: pale Zagros limestone rubble foundations, plinths,
    corner quoins, steps, and retaining walls; thick hand-applied earthen mud-straw plaster
    (kahgel) upper walls with natural worn patches revealing irregular limestone underneath.
  - Thick, compacted flat earthen roofs with uneven hand-packed edges, protruding round
    oak/poplar roof beams (dar), stone/mud drainage spouts (mizrab), and roof rollers (banger).
  - Small deeply recessed rectangular windows with weathered wooden frames/shutters, low
    sturdy timber plank doors on rough stone thresholds, simple timber-post verandas (eywan),
    rustic leaning roof ladders, stacked firewood, clay water jugs, wooden benches, and
    sparse 1980s grounding (weathered corrugated-iron awning, rough cement plinth repair).
  - Strictly muted, matte, sun-baked earthy palette (no glossy surfaces, no pitched roofs,
    no European half-timbering, no smooth desert cubes, no fantasy street lanterns).

Models produced in assets/models/ (front facade faces +Y in Blender -> -Z in Godot):
  - kurdish_house.glb             : Stepped 2-story family house with timber eywan veranda
  - kurdish_house_low_hut.glb     : Single-story stone-and-mud hillside house (kox) + banger + wood awning
  - kurdish_house_stone_tower.glb : Two-level hillside stone-base & kahgel-upper dwelling
  - kurdish_house_terrace.glb     : Stepped double-terrace house (lower roof = upper courtyard)
  - tanur_oven.glb                : Outdoor clay bread oven (tanûr) in limestone rubble collar
  - kurdish_wooden_ladder.glb     : Rustic hand-hewn poplar/oak roof access ladder

Also saves the full editable Blender scene to:
  assets/models/blend_src/kurdish_village_houses_1988.blend

Run with:
  blender.exe --background --python tools/gen_kurdish_village.py
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MODELS_DIR = os.path.join(ROOT, "assets", "models")
BLEND_SRC_DIR = os.path.join(MODELS_DIR, "blend_src")


# ---------------------------------------------------------------------------
# Color & Material Helpers (named for WorldStyle.gd pixel-art surface styling)
# ---------------------------------------------------------------------------

def srgb_to_linear(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear(hex_str: str) -> tuple:
    h = hex_str.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, 1.0)


# Muted, sun-baked Zagros palette. Material names match WorldStyle.KIND_KEYS:
#   STONE : limestone, stone, rock, soot, crevice
#   EARTH : plaster, earthen, roof, clay, mud
#   WOOD  : wood, bark, timber, oak, firewood, plank
#   CLOTH : wool, blanket
#   NONE  : iron, window (excluded / raw matte)
MAT_SPECS = {
    # Pale Zagros limestone rubble (matches gen_zagros_geology.py)
    "Mat_LimestoneChalk":    ("#D8CFC0", 0.96, 0.06, 0.0),
    "Mat_LimestoneWarm":     ("#C6BCB0", 0.96, 0.06, 0.0),
    "Mat_LimestoneBuff":     ("#C2B094", 0.96, 0.06, 0.0),
    "Mat_LimestoneDark":     ("#9A8E7D", 0.97, 0.05, 0.0),
    "Mat_StoneCementPatch":  ("#A39F96", 0.95, 0.06, 0.0),  # Sparse 1980s rough cement repair

    # Hand-applied earthen mud-straw plaster (kahgel) & flat compacted roofs
    "Mat_MudPlasterBuff":    ("#C8B496", 0.97, 0.04, 0.0),
    "Mat_MudPlasterTan":     ("#BDA482", 0.97, 0.04, 0.0),
    "Mat_MudPlasterOchre":   ("#B2946E", 0.97, 0.04, 0.0),
    "Mat_EarthenRoof":       ("#A8957A", 0.98, 0.03, 0.0),
    "Mat_EarthenRoofEdge":   ("#9C886C", 0.98, 0.03, 0.0),
    "Mat_TanurClay":         ("#9B7E62", 0.96, 0.04, 0.0),
    "Mat_KuzeClay":          ("#A76B4B", 0.90, 0.08, 0.0),
    "Mat_Soot":              ("#2E2A26", 0.98, 0.02, 0.0),
    "Mat_ScorchedEarth":     ("#3B322C", 0.98, 0.02, 0.0),

    # Sun-aged oak & poplar timber (dar beams, doors, frames, ladders, benches)
    "Mat_DarOakTimber":      ("#48382A", 0.94, 0.06, 0.0),
    "Mat_CharredTimber":     ("#1E1916", 0.98, 0.02, 0.0),
    "Mat_TimberPlank":       ("#5B4736", 0.93, 0.06, 0.0),
    "Mat_WeatheredWood":     ("#6A5847", 0.94, 0.05, 0.0),
    "Mat_FirewoodOak":       ("#564332", 0.95, 0.05, 0.0),
    "Mat_ShutterTurquoise":  ("#557478", 0.93, 0.06, 0.0),  # Heavily faded dusty Zagros shutter

    # Window interior & sparse metal accents
    "Mat_WindowDark":        ("#181513", 0.98, 0.02, 0.0),
    "Mat_ForgedIron":        ("#34312F", 0.82, 0.12, 0.45),
    "Mat_CorrugatedIron":    ("#74716B", 0.86, 0.10, 0.35),  # Sparse 1980s weathered tin sheet

    # Subtle woven wool kelîm accents (for draped courtyard/eywan rug)
    "Mat_KelimWoolCrimson":  ("#7B3332", 0.96, 0.04, 0.0),
    "Mat_KelimWoolIndigo":   ("#344558", 0.96, 0.04, 0.0),
    "Mat_KelimWoolOchre":    ("#B4884B", 0.96, 0.04, 0.0),
    "Mat_KelimWoolIvory":    ("#CFC3AE", 0.96, 0.04, 0.0),
}


def get_mat(name: str) -> bpy.types.Material:
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    hex_col, rough, spec, metal = MAT_SPECS[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = hex_to_linear(hex_col)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = spec
    return mat


def ensure_mat_slot(obj: bpy.types.Object, mat_name: str) -> int:
    mat = get_mat(mat_name)
    for idx, slot in enumerate(obj.material_slots):
        if slot.material == mat:
            return idx
    obj.data.materials.append(mat)
    return len(obj.material_slots) - 1


# ---------------------------------------------------------------------------
# Deterministic Noise & BMesh Architectural Primitives
# ---------------------------------------------------------------------------

def _hash3(x: float, y: float, z: float, seed: int) -> float:
    v = math.sin(x * 12.9898 + y * 78.233 + z * 37.719 + seed * 19.31) * 43758.5453
    return v - math.floor(v)


def _noise3(x: float, y: float, z: float, seed: int) -> float:
    return (_hash3(math.floor(x), math.floor(y), math.floor(z), seed) - 0.5) * 2.0


def _smooth_wobble(x: float, y: float, z: float, seed: int) -> float:
    return (
        math.sin(x * 1.9 + seed * 1.1) * math.cos(z * 2.1 + seed * 0.7) * 0.55
        + math.sin(y * 2.3 - z * 1.7 + seed * 2.3) * 0.45
    )


class HouseBuilder:
    """Builds a single multi-material architectural mesh using bmesh."""

    def __init__(self, name: str, seed: int = 1988):
        self.name = name
        self.rng = random.Random(seed)
        self.seed = seed
        self.bm = bmesh.new()
        self.mat_map: dict[str, int] = {}
        self.mat_list: list[str] = []

    def mat_idx(self, mat_name: str) -> int:
        if mat_name not in self.mat_map:
            self.mat_map[mat_name] = len(self.mat_list)
            self.mat_list.append(mat_name)
        return self.mat_map[mat_name]

    def pick_stone(self) -> str:
        return self.rng.choice([
            "Mat_LimestoneWarm",
            "Mat_LimestoneChalk",
            "Mat_LimestoneBuff",
            "Mat_LimestoneWarm",
            "Mat_LimestoneDark",
        ])

    def add_box(
        self,
        center: Vector,
        size: Vector,
        mat_name: str,
        rot_euler: tuple = (0.0, 0.0, 0.0),
        subdiv: int = 0,
        jitter: float = 0.0,
        taper_top: float = 0.0,
    ) -> list:
        """Adds an oriented box, optionally subdivided & hand-weathered."""
        m_idx = self.mat_idx(mat_name)
        mat_rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        mat_scale = Matrix.Diagonal((size.x, size.y, size.z, 1.0))
        ret = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat_scale)
        verts = ret["verts"]
        edges = list({e for v in verts for e in v.link_edges})

        if subdiv > 0:
            sub = bmesh.ops.subdivide_edges(
                self.bm, edges=edges, cuts=subdiv, use_grid_fill=True
            )
            seed_vert = next((v for v in verts if v.is_valid), None)
            if seed_vert is None:
                seed_vert = next((g for g in sub["geom"] if isinstance(g, bmesh.types.BMVert) and g.is_valid), None)
            visited = set()
            stack = [seed_vert] if seed_vert is not None else []
            while stack:
                cur = stack.pop()
                if cur in visited:
                    continue
                visited.add(cur)
                for e in cur.link_edges:
                    ov = e.other_vert(cur)
                    if ov not in visited:
                        stack.append(ov)
            verts = list(visited)

        half_z = max(0.001, size.z * 0.5)
        for v in verts:
            # Subtle traditional batter (wider base, slightly narrower top)
            if taper_top != 0.0:
                t = (v.co.z + half_z) / (2.0 * half_z)
                s = 1.0 - taper_top * t
                v.co.x *= s
                v.co.y *= s
            if jitter > 0.0:
                w = _smooth_wobble(v.co.x + center.x, v.co.y + center.y, v.co.z + center.z, self.seed)
                v.co.x += w * jitter + self.rng.uniform(-jitter * 0.35, jitter * 0.35)
                v.co.y += w * jitter + self.rng.uniform(-jitter * 0.35, jitter * 0.35)
                v.co.z += self.rng.uniform(-jitter * 0.25, jitter * 0.25)
            v.co = (mat_rot @ v.co) + center

        faces = list({f for v in verts for f in v.link_faces})
        for f in faces:
            f.material_index = m_idx
        return faces

    def add_cylinder(
        self,
        p0: Vector,
        p1: Vector,
        r0: float,
        r1: float,
        mat_name: str,
        segments: int = 8,
        jitter: float = 0.0,
    ) -> list:
        """Adds an organic rough-hewn cylinder/log between p0 and p1."""
        m_idx = self.mat_idx(mat_name)
        axis = p1 - p0
        length = axis.length
        if length < 1e-4:
            return []
        mid = (p0 + p1) * 0.5
        rot = Vector((0.0, 0.0, 1.0)).rotation_difference(axis.normalized()).to_matrix().to_4x4()

        ret = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=r0,
            radius2=r1,
            depth=length,
        )
        verts = ret["verts"]
        for v in verts:
            if jitter > 0.0:
                v.co.x += self.rng.uniform(-jitter, jitter)
                v.co.y += self.rng.uniform(-jitter, jitter)
            v.co = (rot @ v.co) + mid
        faces = list({f for v in verts for f in v.link_faces})
        for f in faces:
            f.material_index = m_idx
        return faces

    def add_rubble_block(
        self,
        center: Vector,
        size: Vector,
        mat_name: str | None = None,
        rot_z: float = 0.0,
    ) -> None:
        """Adds a single irregular fractured pale limestone rubble block."""
        m_idx = self.mat_idx(mat_name or self.pick_stone())
        rx = self.rng.uniform(-0.07, 0.07)
        ry = self.rng.uniform(-0.07, 0.07)
        rz = rot_z + self.rng.uniform(-0.10, 0.10)
        rot = Euler((rx, ry, rz), "XYZ").to_matrix().to_4x4()
        ret = bmesh.ops.create_cube(
            self.bm,
            size=1.0,
            matrix=Matrix.Diagonal((size.x, size.y, size.z, 1.0)),
        )
        verts = ret["verts"]
        for v in verts:
            # Irregular fractured facets
            v.co.x *= self.rng.uniform(0.86, 1.12)
            v.co.y *= self.rng.uniform(0.86, 1.12)
            v.co.z *= self.rng.uniform(0.88, 1.10)
            v.co = (rot @ v.co) + center
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = m_idx

    def add_stone_plinth(
        self,
        cx: float,
        cy: float,
        z_bot: float,
        w: float,
        d: float,
        h: float,
        courses: int = 3,
        include_cement_patch: bool = False,
        front_openings: list[tuple[float, float, float, float]] | None = None,
    ) -> None:
        """Builds a solid mud-mortared limestone rubble foundation plinth.

        front_openings: optional list of (x_min, x_max, z_min, z_max) on the +Y face
        where protruding rubble blocks are skipped so doors/windows stay crisp.
        """
        # Core backing so there are never light leaks between stones
        self.add_box(
            Vector((cx, cy, z_bot + h * 0.5)),
            Vector((w - 0.08, d - 0.08, h)),
            "Mat_LimestoneDark",
            subdiv=1,
            jitter=0.015,
            taper_top=0.02,
        )
        # Dry-stacked irregular limestone rubble courses around all 4 sides
        course_h = h / max(1, courses)
        for c in range(courses):
            zc = z_bot + (c + 0.5) * course_h
            # Front (+Y) and Back (-Y)
            for side_y in (-1.0, 1.0):
                y_face = cy + side_y * (d * 0.5 - 0.04)
                x = cx - w * 0.5
                while x < cx + w * 0.5 - 0.12:
                    bw = min(self.rng.uniform(0.32, 0.62), (cx + w * 0.5) - x)
                    bh = course_h * self.rng.uniform(0.88, 1.06)
                    bd = self.rng.uniform(0.16, 0.24)
                    bx = x + bw * 0.5
                    skip = False
                    if side_y > 0.0 and front_openings:
                        for ox0, ox1, oz0, oz1 in front_openings:
                            if (bx + bw * 0.45 > ox0 and bx - bw * 0.45 < ox1
                                    and zc + bh * 0.45 > oz0 and zc - bh * 0.45 < oz1):
                                skip = True
                                break
                    if not skip:
                        self.add_rubble_block(
                            Vector((bx, y_face + side_y * self.rng.uniform(0.0, 0.03), zc)),
                            Vector((bw * 0.96, bd, bh)),
                        )
                    x += bw
            # Left (-X) and Right (+X)
            for side_x in (-1.0, 1.0):
                x_face = cx + side_x * (w * 0.5 - 0.04)
                y = cy - d * 0.5 + 0.14
                while y < cy + d * 0.5 - 0.24:
                    bd = min(self.rng.uniform(0.32, 0.60), (cy + d * 0.5 - 0.14) - y)
                    bh = course_h * self.rng.uniform(0.88, 1.06)
                    bw = self.rng.uniform(0.16, 0.24)
                    self.add_rubble_block(
                        Vector((x_face + side_x * self.rng.uniform(0.0, 0.03), y + bd * 0.5, zc)),
                        Vector((bw, bd * 0.96, bh)),
                    )
                    y += bd

        # Optional sparse 1980s rough grey cement repair patch on a lower corner
        if include_cement_patch:
            px = cx + w * 0.24
            py = cy + d * 0.5 + 0.02
            self.add_box(
                Vector((px, py, z_bot + h * 0.42)),
                Vector((0.85, 0.10, h * 0.68)),
                "Mat_StoneCementPatch",
                subdiv=1,
                jitter=0.02,
            )

    def add_kahgel_body(
        self,
        cx: float,
        cy: float,
        z_bot: float,
        w: float,
        d: float,
        h: float,
        plaster_mat: str = "Mat_MudPlasterBuff",
        add_quoins: bool = True,
        worn_patches: int = 4,
    ) -> None:
        """Builds hand-applied mud-straw plastered stone walls with exposed limestone weathering."""
        # Slightly battered hand-troweled earthen plaster volume
        self.add_box(
            Vector((cx, cy, z_bot + h * 0.5)),
            Vector((w, d, h)),
            plaster_mat,
            subdiv=3,
            jitter=0.032,
            taper_top=0.03,
        )

        # Exposed pale limestone corner quoins peeking through worn plaster at edges
        if add_quoins:
            for sx in (-1.0, 1.0):
                for sy in (-1.0, 1.0):
                    z = z_bot + 0.16
                    while z < z_bot + h - 0.30:
                        if self.rng.random() < 0.68:
                            qh = self.rng.uniform(0.18, 0.30)
                            qw = self.rng.uniform(0.26, 0.44)
                            qd = self.rng.uniform(0.24, 0.40)
                            qx = cx + sx * (w * 0.5 - qw * 0.42)
                            qy = cy + sy * (d * 0.5 - qd * 0.42)
                            self.add_rubble_block(
                                Vector((qx, qy, z)),
                                Vector((qw, qd, qh)),
                            )
                        z += self.rng.uniform(0.28, 0.46)

        # Natural weathering: worn plaster patches revealing irregular limestone stones underneath
        for _ in range(worn_patches):
            face = self.rng.choice(["front", "left", "right", "back"])
            pz = z_bot + self.rng.uniform(0.14, min(h - 0.55, h * 0.42))
            count = self.rng.randint(3, 5)
            if face in ("front", "back"):
                sy = 1.0 if face == "front" else -1.0
                # Keep front patches near lower corners/edges so they never overlap windows
                px0 = cx + self.rng.choice([-1.0, 1.0]) * self.rng.uniform(w * 0.28, w * 0.42)
                py0 = cy + sy * (d * 0.5 - 0.03)
                for _k in range(count):
                    self.add_rubble_block(
                        Vector((
                            px0 + self.rng.uniform(-0.28, 0.28),
                            py0 + sy * self.rng.uniform(-0.01, 0.035),
                            pz + self.rng.uniform(-0.16, 0.16),
                        )),
                        Vector((self.rng.uniform(0.18, 0.34), 0.11, self.rng.uniform(0.12, 0.20))),
                    )
            else:
                sx = 1.0 if face == "right" else -1.0
                px0 = cx + sx * (w * 0.5 - 0.03)
                py0 = cy + self.rng.uniform(-d * 0.32, d * 0.32)
                for _k in range(count):
                    self.add_rubble_block(
                        Vector((
                            px0 + sx * self.rng.uniform(-0.01, 0.04),
                            py0 + self.rng.uniform(-0.35, 0.35),
                            pz + self.rng.uniform(-0.22, 0.22),
                        )),
                        Vector((0.12, self.rng.uniform(0.20, 0.38), self.rng.uniform(0.12, 0.22))),
                    )

    def add_flat_earthen_roof(
        self,
        cx: float,
        cy: float,
        z_top: float,
        w: float,
        d: float,
        beam_dir: str = "Y",
        parapet_h: float = 0.22,
        spouts: int = 2,
        add_banger: bool = False,
    ) -> None:
        """Builds compacted flat earthen roof, protruding round dar beams, and drainage spouts."""
        roof_thick = 0.26
        # Thick compacted earthen/clay roof slab with hand-packed uneven edges
        self.add_box(
            Vector((cx, cy, z_top + roof_thick * 0.5)),
            Vector((w + 0.16, d + 0.16, roof_thick)),
            "Mat_EarthenRoof",
            subdiv=3,
            jitter=0.028,
        )

        # Low uneven hand-packed mud-and-stone roof rim / parapet
        if parapet_h > 0.05:
            rim_t = 0.22
            self.add_box(
                Vector((cx, cy + d * 0.5 - rim_t * 0.35, z_top + roof_thick + parapet_h * 0.5)),
                Vector((w + 0.08, rim_t, parapet_h)),
                "Mat_EarthenRoofEdge",
                subdiv=2,
                jitter=0.025,
            )
            self.add_box(
                Vector((cx, cy - d * 0.5 + rim_t * 0.35, z_top + roof_thick + parapet_h * 0.5)),
                Vector((w + 0.08, rim_t, parapet_h)),
                "Mat_EarthenRoofEdge",
                subdiv=2,
                jitter=0.025,
            )
            self.add_box(
                Vector((cx - w * 0.5 + rim_t * 0.35, cy, z_top + roof_thick + parapet_h * 0.5)),
                Vector((rim_t, d - 0.16, parapet_h)),
                "Mat_EarthenRoofEdge",
                subdiv=2,
                jitter=0.025,
            )
            self.add_box(
                Vector((cx + w * 0.5 - rim_t * 0.35, cy, z_top + roof_thick + parapet_h * 0.5)),
                Vector((rim_t, d - 0.16, parapet_h)),
                "Mat_EarthenRoofEdge",
                subdiv=2,
                jitter=0.025,
            )

        # Rough-hewn round dark oak/poplar dar beams protruding slightly beneath roofline
        beam_z = z_top - 0.06
        if beam_dir == "Y":
            span = w - 0.45
            n_beams = max(4, int(span / 0.62) + 1)
            for i in range(n_beams):
                t = i / max(1, n_beams - 1)
                bx = (cx - span * 0.5) + t * span + self.rng.uniform(-0.05, 0.05)
                r0 = self.rng.uniform(0.062, 0.082)
                r1 = r0 * self.rng.uniform(0.90, 1.05)
                protrude_f = self.rng.uniform(0.24, 0.38)
                protrude_b = self.rng.uniform(0.18, 0.30)
                self.add_cylinder(
                    Vector((bx, cy - d * 0.5 - protrude_b, beam_z + self.rng.uniform(-0.015, 0.015))),
                    Vector((bx, cy + d * 0.5 + protrude_f, beam_z + self.rng.uniform(-0.015, 0.015))),
                    r0, r1, "Mat_DarOakTimber", segments=7, jitter=0.008,
                )
        else:
            span = d - 0.45
            n_beams = max(4, int(span / 0.62) + 1)
            for i in range(n_beams):
                t = i / max(1, n_beams - 1)
                by = (cy - span * 0.5) + t * span + self.rng.uniform(-0.05, 0.05)
                r0 = self.rng.uniform(0.062, 0.082)
                r1 = r0 * self.rng.uniform(0.90, 1.05)
                protrude = self.rng.uniform(0.22, 0.36)
                self.add_cylinder(
                    Vector((cx - w * 0.5 - protrude, by, beam_z + self.rng.uniform(-0.015, 0.015))),
                    Vector((cx + w * 0.5 + protrude, by, beam_z + self.rng.uniform(-0.015, 0.015))),
                    r0, r1, "Mat_DarOakTimber", segments=7, jitter=0.008,
                )

        # Stone / hollowed timber rain drainage spouts (mizrab) projecting from roof edge
        for i in range(spouts):
            sx = cx + (-w * 0.28 if i == 0 else w * 0.26) + self.rng.uniform(-0.18, 0.18)
            sy = cy + d * 0.5 + 0.22
            sz = z_top + roof_thick * 0.72
            # Trough bottom + side lips
            self.add_box(Vector((sx, sy, sz)), Vector((0.14, 0.52, 0.05)), "Mat_LimestoneWarm", rot_euler=(-0.10, 0.0, 0.0))
            self.add_box(Vector((sx - 0.06, sy, sz + 0.04)), Vector((0.035, 0.50, 0.06)), "Mat_LimestoneWarm", rot_euler=(-0.10, 0.0, 0.0))
            self.add_box(Vector((sx + 0.06, sy, sz + 0.04)), Vector((0.035, 0.50, 0.06)), "Mat_LimestoneWarm", rot_euler=(-0.10, 0.0, 0.0))

        # Traditional cylindrical limestone roof roller (banger) used to pack earthen roofs
        if add_banger:
            bx = cx + w * 0.18
            by = cy - d * 0.10
            bz = z_top + roof_thick + 0.16
            self.add_cylinder(
                Vector((bx - 0.34, by, bz)),
                Vector((bx + 0.34, by + 0.08, bz)),
                0.155, 0.15, "Mat_LimestoneChalk", segments=12, jitter=0.006,
            )

    def add_soot_stain(
        self,
        pos: Vector,
        normal_dir: str = "+Y",
        w: float = 0.78,
        h: float = 0.72,
    ) -> None:
        """Adds irregular rising soot streaks above a burning window or roof breach."""
        rot_z = {"+Y": 0.0, "-Y": math.pi, "+X": -math.pi * 0.5, "-X": math.pi * 0.5}[normal_dir]
        rot = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
        for i in range(4):
            t = i / 3.0
            sw = w * (1.05 - t * 0.32) * self.rng.uniform(0.88, 1.12)
            sh = (h * 0.42) * self.rng.uniform(0.85, 1.15)
            local_c = Vector((
                self.rng.uniform(-0.08, 0.08),
                0.045 + i * 0.004,
                t * h * 0.78,
            ))
            mat_name = "Mat_Soot" if i < 2 else "Mat_ScorchedEarth"
            self.add_box(
                pos + (rot @ local_c),
                Vector((sw, 0.04, sh)),
                mat_name,
                rot_euler=(0.0, 0.0, rot_z),
                jitter=0.015,
            )

    def add_collapsed_earthen_roof(
        self,
        cx: float,
        cy: float,
        z_top: float,
        w: float,
        d: float,
        breach_cx: float,
        breach_cy: float,
        breach_w: float,
        breach_d: float,
        beam_dir: str = "Y",
        parapet_h: float = 0.22,
        spouts: int = 1,
        add_banger: bool = False,
    ) -> None:
        """Builds a half-collapsed flat earthen roof with a genuine caved-in fire cavity,
        broken parapet segments, charred slanted dar beams, and scorched rubble chunks."""
        roof_thick = 0.26
        x0, x1 = cx - (w + 0.16) * 0.5, cx + (w + 0.16) * 0.5
        y0, y1 = cy - (d + 0.16) * 0.5, cy + (d + 0.16) * 0.5
        bx0 = max(x0 + 0.35, breach_cx - breach_w * 0.5)
        bx1 = min(x1 - 0.35, breach_cx + breach_w * 0.5)
        by0 = max(y0 + 0.35, breach_cy - breach_d * 0.5)
        by1 = min(y1 - 0.18, breach_cy + breach_d * 0.5)

        # Remaining roof slab strips framing the collapsed opening (4 perimeter strips)
        strips = [
            # Back strip (y0 -> by0)
            ((x0 + x1) * 0.5, (y0 + by0) * 0.5, x1 - x0, by0 - y0),
            # Front strip (by1 -> y1), may be very thin/broken at the front edge
            ((x0 + x1) * 0.5, (by1 + y1) * 0.5, x1 - x0, y1 - by1),
            # Left strip (x0 -> bx0, between by0..by1)
            ((x0 + bx0) * 0.5, (by0 + by1) * 0.5, bx0 - x0, by1 - by0),
            # Right strip (bx1 -> x1, between by0..by1)
            ((bx1 + x1) * 0.5, (by0 + by1) * 0.5, x1 - bx1, by1 - by0),
        ]
        for sx, sy, sw, sd in strips:
            if sw > 0.14 and sd > 0.14:
                self.add_box(
                    Vector((sx, sy, z_top + roof_thick * 0.5)),
                    Vector((sw, sd, roof_thick)),
                    "Mat_EarthenRoof",
                    subdiv=2,
                    jitter=0.032,
                )

        # Dark sunken charred cavity floor + inner scorched rim so the hole has real depth
        cavity_depth = 0.62
        self.add_box(
            Vector(((bx0 + bx1) * 0.5, (by0 + by1) * 0.5, z_top - cavity_depth)),
            Vector((bx1 - bx0 + 0.25, by1 - by0 + 0.25, 0.16)),
            "Mat_Soot",
            subdiv=1,
            jitter=0.025,
        )
        # Scorched inner collar walls lining the breach down into the burned room
        collar_z = z_top - cavity_depth * 0.5 + 0.08
        collar_h = cavity_depth + 0.18
        self.add_box(Vector(((bx0 + bx1) * 0.5, by0, collar_z)), Vector((bx1 - bx0 + 0.12, 0.16, collar_h)), "Mat_ScorchedEarth", jitter=0.025)
        self.add_box(Vector(((bx0 + bx1) * 0.5, by1, collar_z)), Vector((bx1 - bx0 + 0.12, 0.16, collar_h)), "Mat_ScorchedEarth", jitter=0.025)
        self.add_box(Vector((bx0, (by0 + by1) * 0.5, collar_z)), Vector((0.16, by1 - by0 + 0.12, collar_h)), "Mat_ScorchedEarth", jitter=0.025)
        self.add_box(Vector((bx1, (by0 + by1) * 0.5, collar_z)), Vector((0.16, by1 - by0 + 0.12, collar_h)), "Mat_ScorchedEarth", jitter=0.025)

        # Jagged scorched earthen chunks around the broken breach rim
        for _ in range(10):
            side = self.rng.choice(["L", "R", "B", "F"])
            if side == "L":
                px, py = bx0 + self.rng.uniform(-0.18, 0.10), self.rng.uniform(by0, by1)
            elif side == "R":
                px, py = bx1 + self.rng.uniform(-0.10, 0.18), self.rng.uniform(by0, by1)
            elif side == "B":
                px, py = self.rng.uniform(bx0, bx1), by0 + self.rng.uniform(-0.18, 0.10)
            else:
                px, py = self.rng.uniform(bx0, bx1), by1 + self.rng.uniform(-0.10, 0.12)
            self.add_box(
                Vector((px, py, z_top + roof_thick * 0.6 + self.rng.uniform(-0.12, 0.05))),
                Vector((self.rng.uniform(0.24, 0.55), self.rng.uniform(0.22, 0.48), self.rng.uniform(0.14, 0.24))),
                self.rng.choice(["Mat_ScorchedEarth", "Mat_Soot", "Mat_EarthenRoofEdge"]),
                rot_euler=(self.rng.uniform(-0.35, 0.35), self.rng.uniform(-0.35, 0.35), self.rng.uniform(-0.4, 0.4)),
                jitter=0.02,
            )

        # Broken parapet: intact on back/sides, broken away across the front breach
        if parapet_h > 0.05:
            rim_t = 0.22
            pz = z_top + roof_thick + parapet_h * 0.5
            # Back parapet intact
            self.add_box(Vector((cx, cy - d * 0.5 + rim_t * 0.35, pz)), Vector((w + 0.08, rim_t, parapet_h)), "Mat_EarthenRoofEdge", subdiv=2, jitter=0.025)
            # Left & right parapets
            self.add_box(Vector((cx - w * 0.5 + rim_t * 0.35, cy, pz)), Vector((rim_t, d - 0.16, parapet_h)), "Mat_EarthenRoofEdge", subdiv=2, jitter=0.025)
            self.add_box(Vector((cx + w * 0.5 - rim_t * 0.35, cy, pz)), Vector((rim_t, d - 0.16, parapet_h)), "Mat_EarthenRoofEdge", subdiv=2, jitter=0.025)
            # Front parapet only on the unbroken flanks outside the breach
            if bx0 - x0 > 0.45:
                fw = bx0 - x0 - 0.12
                self.add_box(Vector((x0 + fw * 0.5 + 0.06, cy + d * 0.5 - rim_t * 0.35, pz)), Vector((fw, rim_t, parapet_h)), "Mat_ScorchedEarth", subdiv=1, jitter=0.028)
            if x1 - bx1 > 0.45:
                fw = x1 - bx1 - 0.12
                self.add_box(Vector((x1 - fw * 0.5 - 0.06, cy + d * 0.5 - rim_t * 0.35, pz)), Vector((fw, rim_t, parapet_h)), "Mat_ScorchedEarth", subdiv=1, jitter=0.028)

        # Dar roof beams: intact outside the breach; snapped & angling into the cavity across it!
        beam_z = z_top - 0.06
        span = w - 0.45
        n_beams = max(5, int(span / 0.58) + 1)
        for i in range(n_beams):
            t = i / max(1, n_beams - 1)
            bx = (cx - span * 0.5) + t * span + self.rng.uniform(-0.04, 0.04)
            r0 = self.rng.uniform(0.062, 0.082)
            r1 = r0 * self.rng.uniform(0.88, 1.02)
            protrude_f = self.rng.uniform(0.24, 0.38)
            protrude_b = self.rng.uniform(0.18, 0.30)
            if bx0 + 0.08 < bx < bx1 - 0.08:
                # Snapped charred beam: back half angling down into the fire pit
                split_y = self.rng.uniform(by0 + 0.35, by1 - 0.25)
                dip_z = beam_z - self.rng.uniform(0.32, 0.56)
                self.add_cylinder(
                    Vector((bx, cy - d * 0.5 - protrude_b, beam_z)),
                    Vector((bx + self.rng.uniform(-0.08, 0.08), split_y, dip_z)),
                    r0, r1 * 0.78, "Mat_CharredTimber", segments=7, jitter=0.012,
                )
                # Front broken stub or slanted beam leaning out of the front breach
                if self.rng.random() < 0.75:
                    self.add_cylinder(
                        Vector((bx + self.rng.uniform(-0.10, 0.10), split_y + 0.15, dip_z - 0.06)),
                        Vector((bx, cy + d * 0.5 + protrude_f * 0.85, beam_z + self.rng.uniform(-0.08, 0.12))),
                        r1 * 0.72, r0 * 0.95, "Mat_CharredTimber", segments=7, jitter=0.012,
                    )
            else:
                self.add_cylinder(
                    Vector((bx, cy - d * 0.5 - protrude_b, beam_z + self.rng.uniform(-0.015, 0.015))),
                    Vector((bx, cy + d * 0.5 + protrude_f, beam_z + self.rng.uniform(-0.015, 0.015))),
                    r0, r1, "Mat_DarOakTimber", segments=7, jitter=0.008,
                )

        # Drainage spout on the surviving roof edge
        for i in range(spouts):
            sx = cx - w * 0.34 if i == 0 else cx + w * 0.34
            sy = cy + d * 0.5 + 0.22
            sz = z_top + roof_thick * 0.72
            self.add_box(Vector((sx, sy, sz)), Vector((0.14, 0.52, 0.05)), "Mat_LimestoneWarm", rot_euler=(-0.10, 0.0, 0.0))

        if add_banger:
            bx = cx - w * 0.26
            by = cy - d * 0.22
            bz = z_top + roof_thick + 0.16
            self.add_cylinder(
                Vector((bx - 0.34, by, bz)),
                Vector((bx + 0.34, by + 0.08, bz)),
                0.155, 0.15, "Mat_LimestoneChalk", segments=12, jitter=0.006,
            )

    def add_recessed_window(
        self,
        pos: Vector,
        normal_dir: str = "+Y",
        w: float = 0.68,
        h: float = 0.82,
        shutter_mat: str = "Mat_WeatheredWood",
        open_shutters: bool = True,
    ) -> None:
        """Adds a small, deeply recessed rectangular window with timber lintel & weathered shutters."""
        rot_z = {"+Y": 0.0, "-Y": math.pi, "+X": -math.pi * 0.5, "-X": math.pi * 0.5}[normal_dir]
        rot = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()

        def place_local(local_c: Vector, size: Vector, mat: str, local_rot=(0.0, 0.0, 0.0), jitter=0.008):
            world_c = pos + (rot @ local_c)
            e = (local_rot[0], local_rot[1], local_rot[2] + rot_z)
            self.add_box(world_c, size, mat, rot_euler=e, jitter=jitter)

        # Deep recessed reveal frame (creates strong shadow pocket)
        frame_d = 0.18
        place_local(Vector((0.0, 0.01, 0.0)), Vector((w - 0.08, 0.05, h - 0.08)), "Mat_WindowDark", jitter=0.0)
        # Thick mud/stone reveal sides protruding slightly from wall to frame the recess
        place_local(Vector((-w * 0.5, 0.05, 0.0)), Vector((0.09, frame_d, h + 0.04)), "Mat_TimberPlank")
        place_local(Vector((w * 0.5, 0.05, 0.0)), Vector((0.09, frame_d, h + 0.04)), "Mat_TimberPlank")
        # Heavy rough-hewn oak lintel beam above window
        place_local(Vector((0.0, 0.06, h * 0.5 + 0.06)), Vector((w + 0.34, 0.20, 0.12)), "Mat_DarOakTimber")
        # Limestone sill slab below window
        place_local(Vector((0.0, 0.07, -h * 0.5 - 0.04)), Vector((w + 0.20, 0.22, 0.08)), "Mat_LimestoneChalk")
        # Simple central mullion
        place_local(Vector((0.0, 0.04, 0.0)), Vector((0.045, 0.06, h - 0.08)), "Mat_TimberPlank")
        place_local(Vector((0.0, 0.04, 0.04)), Vector((w - 0.08, 0.05, 0.045)), "Mat_TimberPlank")

        # Weathered wooden shutters (ajar or folded back against wall)
        if open_shutters:
            sw = w * 0.46
            for sx in (-1.0, 1.0):
                angle = sx * self.rng.uniform(0.18, 0.38)
                place_local(
                    Vector((sx * (w * 0.5 + sw * 0.48), 0.10, 0.0)),
                    Vector((sw, 0.04, h - 0.04)),
                    shutter_mat,
                    local_rot=(0.0, 0.0, angle),
                )

    def add_timber_door(
        self,
        pos: Vector,
        normal_dir: str = "+Y",
        w: float = 0.96,
        h: float = 1.72,
        add_steps: bool = True,
    ) -> None:
        """Adds a low, sturdy timber plank door set into a rough limestone threshold."""
        rot_z = {"+Y": 0.0, "-Y": math.pi, "+X": -math.pi * 0.5, "-X": math.pi * 0.5}[normal_dir]
        rot = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()

        def place_local(local_c: Vector, size: Vector, mat: str, jitter=0.008):
            self.add_box(pos + (rot @ local_c), size, mat, rot_euler=(0.0, 0.0, rot_z), jitter=jitter)

        # Recessed dark frame surround
        place_local(Vector((0.0, 0.01, h * 0.5)), Vector((w, 0.06, h)), "Mat_WindowDark", jitter=0.0)
        # Sturdy vertical planks
        n_planks = 5
        pw = (w - 0.08) / n_planks
        for i in range(n_planks):
            px = -((w - 0.08) * 0.5) + (i + 0.5) * pw
            place_local(Vector((px, 0.04, h * 0.5)), Vector((pw * 0.92, 0.06, h - 0.04)), "Mat_TimberPlank", jitter=0.005)
        # Horizontal battens & forged iron hinge straps
        for bz in (h * 0.24, h * 0.76):
            place_local(Vector((0.0, 0.08, bz)), Vector((w - 0.12, 0.04, 0.09)), "Mat_DarOakTimber", jitter=0.004)
            place_local(Vector((-w * 0.26, 0.105, bz)), Vector((w * 0.36, 0.02, 0.04)), "Mat_ForgedIron", jitter=0.0)
        # Iron ring handle
        place_local(Vector((w * 0.32, 0.10, h * 0.48)), Vector((0.08, 0.05, 0.08)), "Mat_ForgedIron", jitter=0.0)

        # Timber jambs & heavy rough-hewn oak lintel
        place_local(Vector((-w * 0.52, 0.07, h * 0.5)), Vector((0.12, 0.22, h + 0.06)), "Mat_DarOakTimber")
        place_local(Vector((w * 0.52, 0.07, h * 0.5)), Vector((0.12, 0.22, h + 0.06)), "Mat_DarOakTimber")
        place_local(Vector((0.0, 0.08, h + 0.08)), Vector((w + 0.44, 0.26, 0.15)), "Mat_DarOakTimber")

        # Rough pale limestone threshold & doorstep slabs
        if add_steps:
            place_local(Vector((0.0, 0.24, 0.07)), Vector((w + 0.42, 0.44, 0.14)), "Mat_LimestoneChalk", jitter=0.015)
            place_local(Vector((0.0, 0.56, -0.04)), Vector((w + 0.58, 0.38, 0.14)), "Mat_LimestoneWarm", jitter=0.018)

    def add_stone_steps(
        self,
        start: Vector,
        step_dir: Vector,
        n_steps: int,
        width: float,
        rise: float,
        run: float,
    ) -> None:
        """Adds rough dry-stacked pale limestone steps."""
        d_norm = step_dir.normalized()
        rot_z = math.atan2(-d_norm.x, d_norm.y)
        for i in range(n_steps):
            c = start + d_norm * (i * run) + Vector((0.0, 0.0, (i + 0.5) * rise))
            h_full = (i + 1) * rise
            self.add_box(
                Vector((c.x, c.y, start.z + h_full * 0.5)),
                Vector((width, run * 1.06, h_full)),
                self.pick_stone(),
                rot_euler=(0.0, 0.0, rot_z),
                subdiv=1,
                jitter=0.016,
            )

    def add_draped_kelim(self, center: Vector, w: float, h: float, normal_dir: str = "+Y") -> None:
        """Adds a hand-woven Kurdish kelîm draped over a veranda railing or low parapet."""
        rot_z = {"+Y": 0.0, "-Y": math.pi, "+X": -math.pi * 0.5, "-X": math.pi * 0.5}[normal_dir]
        rot = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
        bands = [
            ("Mat_KelimWoolCrimson", 0.24),
            ("Mat_KelimWoolOchre",   0.14),
            ("Mat_KelimWoolIndigo",  0.22),
            ("Mat_KelimWoolIvory",   0.12),
            ("Mat_KelimWoolCrimson", 0.28),
        ]
        z_cur = h * 0.5
        for mat, frac in bands:
            bh = h * frac
            local_c = Vector((0.0, 0.03, z_cur - bh * 0.5))
            self.add_box(center + (rot @ local_c), Vector((w, 0.035, bh * 0.99)), mat, rot_euler=(0.0, 0.0, rot_z), jitter=0.005)
            z_cur -= bh
        # Top fold over railing
        self.add_box(center + (rot @ Vector((0.0, -0.02, h * 0.5))), Vector((w, 0.11, 0.045)), "Mat_KelimWoolCrimson", rot_euler=(0.0, 0.0, rot_z), jitter=0.004)

    def add_wood_bench(self, center: Vector, length: float = 1.25, rot_z: float = 0.0) -> None:
        """Adds a simple rustic Kurdish courtyard wooden bench."""
        rot = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
        self.add_box(center + (rot @ Vector((0.0, 0.0, 0.44))), Vector((length, 0.34, 0.06)), "Mat_WeatheredWood", rot_euler=(0.0, 0.0, rot_z), jitter=0.006)
        for sx in (-1.0, 1.0):
            self.add_box(center + (rot @ Vector((sx * (length * 0.38), 0.0, 0.21))), Vector((0.08, 0.30, 0.42)), "Mat_DarOakTimber", rot_euler=(0.0, 0.0, rot_z), jitter=0.005)

    def add_firewood_stack(self, center: Vector, w: float = 1.1, h: float = 0.65, rot_z: float = 0.0) -> None:
        """Adds stacked split oak firewood against an exterior wall."""
        rot = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
        rows = max(3, int(h / 0.12))
        for r in range(rows):
            n_logs = max(3, int(w / 0.14) - (r // 2))
            for i in range(n_logs):
                lx = -w * 0.45 + (i / max(1, n_logs - 1)) * (w * 0.9) + self.rng.uniform(-0.02, 0.02)
                lz = 0.065 + r * 0.115
                p0 = center + (rot @ Vector((lx, -0.24, lz)))
                p1 = center + (rot @ Vector((lx + self.rng.uniform(-0.02, 0.02), 0.24, lz)))
                rad = self.rng.uniform(0.048, 0.068)
                self.add_cylinder(p0, p1, rad, rad * 0.92, "Mat_FirewoodOak", segments=6, jitter=0.005)

    def add_clay_jug(self, base: Vector, scale: float = 1.0) -> None:
        """Adds a traditional terracotta water jug (kûze)."""
        self.add_cylinder(base, base + Vector((0.0, 0.0, 0.14 * scale)), 0.08 * scale, 0.15 * scale, "Mat_KuzeClay", segments=9)
        self.add_cylinder(base + Vector((0.0, 0.0, 0.14 * scale)), base + Vector((0.0, 0.0, 0.34 * scale)), 0.15 * scale, 0.09 * scale, "Mat_KuzeClay", segments=9)
        self.add_cylinder(base + Vector((0.0, 0.0, 0.34 * scale)), base + Vector((0.0, 0.0, 0.44 * scale)), 0.06 * scale, 0.075 * scale, "Mat_KuzeClay", segments=9)

    def add_leaning_ladder(self, foot_pos: Vector, height: float = 2.65, width: float = 0.56, normal_dir: str = "+Y") -> None:
        """Adds a rustic hand-hewn oak/poplar ladder leaning against an exterior wall."""
        rot_z = {"+Y": 0.0, "-Y": math.pi, "+X": -math.pi * 0.5, "-X": math.pi * 0.5}[normal_dir]
        rot = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
        lean = 0.62
        for sx in (-1.0, 1.0):
            p0 = foot_pos + (rot @ Vector((sx * width * 0.5, lean, 0.0)))
            p1 = foot_pos + (rot @ Vector((sx * width * 0.46, 0.04, height)))
            self.add_cylinder(p0, p1, 0.036, 0.030, "Mat_DarOakTimber", segments=7, jitter=0.005)
        n_rungs = max(5, int(height / 0.36))
        for i in range(1, n_rungs):
            t = i / float(n_rungs)
            ry = lean * (1.0 - t) + 0.04 * t
            rz = height * t
            p0 = foot_pos + (rot @ Vector((-width * 0.52, ry, rz)))
            p1 = foot_pos + (rot @ Vector((width * 0.52, ry, rz)))
            self.add_cylinder(p0, p1, 0.022, 0.021, "Mat_WeatheredWood", segments=6, jitter=0.003)

    def add_corrugated_awning(self, center: Vector, w: float, d: float, z_back: float, drop: float = 0.28, rot_z: float = 0.0) -> None:
        """Sparse 1980s grounding: weathered corrugated tin sheet on two rough timber posts."""
        rot = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
        pitch = math.atan2(drop, d)
        # Corrugated sheet ribs
        n_ribs = max(6, int(w / 0.16))
        rw = w / n_ribs
        for i in range(n_ribs):
            rx = -w * 0.5 + (i + 0.5) * rw
            z_off = 0.014 if (i % 2 == 0) else 0.0
            c = center + (rot @ Vector((rx, d * 0.5, z_back - drop * 0.5 + z_off)))
            self.add_box(c, Vector((rw * 1.05, d, 0.025)), "Mat_CorrugatedIron", rot_euler=(-pitch, 0.0, rot_z), jitter=0.003)
        # Two rough timber front support posts
        for sx in (-1.0, 1.0):
            p0 = center + (rot @ Vector((sx * (w * 0.44), d - 0.10, 0.0)))
            p1 = center + (rot @ Vector((sx * (w * 0.44), d - 0.10, z_back - drop)))
            self.add_cylinder(p0, p1, 0.045, 0.042, "Mat_DarOakTimber", segments=6, jitter=0.004)

    def build_object(self) -> bpy.types.Object:
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name + "_Mesh")
        self.bm.to_mesh(mesh)
        self.bm.free()

        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        for m_name in self.mat_list:
            mesh.materials.append(get_mat(m_name))

        # Keep sharp architectural stone/wood edges crisp (flat shaded for stylized 3D look)
        for poly in mesh.polygons:
            poly.use_smooth = False
        return obj


# ---------------------------------------------------------------------------
# 1. Family House with Shaded Eywan Porch (kurdish_house.glb)
#    Target footprint: X ~ [-3.1, 3.2], Y ~ [-2.4, 2.7], Z ~ [0, 4.7]
# ---------------------------------------------------------------------------

def build_kurdish_house_eywan() -> bpy.types.Object:
    hb = HouseBuilder("KurdishHouse_Eywan", seed=19881)

    # Lower pale Zagros limestone rubble plinth / foundation (0.0 -> 1.15m)
    hb.add_stone_plinth(
        cx=0.0, cy=-0.10, z_bot=0.0, w=5.8, d=4.4, h=1.15, courses=4,
        front_openings=[(-1.72, -0.58, 0.0, 1.95)],
    )

    # Ground-floor kahgel mud-plastered stone body (1.15 -> 2.65m)
    hb.add_kahgel_body(cx=0.0, cy=-0.10, z_bot=1.15, w=5.65, d=4.25, h=1.50, plaster_mat="Mat_MudPlasterBuff", worn_patches=5)

    # Ground-floor timber plank door (left-center) & small recessed window (right)
    hb.add_timber_door(Vector((-1.15, 2.02, 0.14)), normal_dir="+Y", w=0.98, h=1.74, add_steps=True)
    hb.add_recessed_window(Vector((1.35, 2.02, 1.80)), normal_dir="+Y", w=0.68, h=0.78, shutter_mat="Mat_ShutterTurquoise")
    hb.add_recessed_window(Vector((-2.82, 0.25, 1.85)), normal_dir="-X", w=0.62, h=0.74, shutter_mat="Mat_WeatheredWood")

    # Intermediate dar beams & lower porch deck extending forward at Y = +2.0..+2.85
    hb.add_flat_earthen_roof(cx=0.0, cy=0.15, z_top=2.65, w=5.75, d=4.75, beam_dir="Y", parapet_h=0.0, spouts=1)

    # Upper stepped story (recessed back slightly to form an open shaded timber eywan veranda in front!)
    hb.add_kahgel_body(cx=-0.35, cy=-0.55, z_bot=2.88, w=4.95, d=3.30, h=1.62, plaster_mat="Mat_MudPlasterTan", worn_patches=4)

    # Upper flat earthen roof covering both upper room AND timber-post eywan porch
    hb.add_flat_earthen_roof(cx=-0.35, cy=0.12, z_top=4.50, w=5.10, d=4.68, beam_dir="Y", parapet_h=0.22, spouts=2)

    # Timber-post eywan veranda (rough-hewn oak columns + horizontal lintel beam + low railing)
    eywan_y = 2.28
    post_xs = [-2.60, -1.05, 0.50, 1.95]
    for px in post_xs:
        # Stone column base pad
        hb.add_rubble_block(Vector((px, eywan_y, 2.94)), Vector((0.26, 0.26, 0.12)), "Mat_LimestoneChalk")
        # Rough-hewn oak post
        hb.add_cylinder(Vector((px, eywan_y, 2.98)), Vector((px, eywan_y, 4.46)), 0.085, 0.075, "Mat_DarOakTimber", segments=7, jitter=0.006)
        # Traditional carved timber capital corbel
        hb.add_box(Vector((px, eywan_y, 4.38)), Vector((0.46, 0.16, 0.11)), "Mat_DarOakTimber", jitter=0.006)
    # Main front timber fascia beam
    hb.add_box(Vector((-0.32, eywan_y, 4.46)), Vector((4.80, 0.18, 0.16)), "Mat_DarOakTimber", jitter=0.008)
    # Simple rustic wooden veranda railing
    hb.add_box(Vector((-0.32, eywan_y, 3.68)), Vector((4.55, 0.07, 0.07)), "Mat_TimberPlank", jitter=0.005)
    hb.add_box(Vector((-0.32, eywan_y, 3.30)), Vector((4.55, 0.06, 0.05)), "Mat_TimberPlank", jitter=0.005)
    for i in range(13):
        bx = -2.42 + i * 0.35
        hb.add_box(Vector((bx, eywan_y, 3.32)), Vector((0.045, 0.045, 0.72)), "Mat_WeatheredWood", jitter=0.003)

    # Upper story small recessed windows & doorway opening onto the eywan
    hb.add_recessed_window(Vector((-1.55, 1.12, 3.66)), normal_dir="+Y", w=0.66, h=0.78, shutter_mat="Mat_ShutterTurquoise")
    hb.add_recessed_window(Vector((0.75, 1.12, 3.66)), normal_dir="+Y", w=0.66, h=0.78, shutter_mat="Mat_WeatheredWood")

    # Hand-woven Kurdish kelîm draped over the right section of the eywan railing
    hb.add_draped_kelim(Vector((1.22, eywan_y + 0.03, 3.22)), w=1.18, h=0.96, normal_dir="+Y")

    # Courtyard details: simple wooden bench & clay water jugs by right wall
    hb.add_wood_bench(Vector((1.55, 2.48, 0.0)), length=1.22, rot_z=0.03)
    hb.add_clay_jug(Vector((2.42, 2.38, 0.0)), scale=1.05)
    hb.add_clay_jug(Vector((2.68, 2.20, 0.0)), scale=0.82)

    return hb.build_object()


# ---------------------------------------------------------------------------
# 2. Low Single-Story Stone-and-Mud House / Kox (kurdish_house_low_hut.glb)
#    Target footprint: X ~ [-2.3, 2.7], Y ~ [-1.9, 1.9], Z ~ [0, 3.1]
# ---------------------------------------------------------------------------

def build_kurdish_house_low_hut() -> bpy.types.Object:
    hb = HouseBuilder("KurdishHouse_LowHut", seed=19882)

    # Heavy pale Zagros limestone rubble base (0.0 -> 1.10m)
    hb.add_stone_plinth(
        cx=-0.10, cy=0.0, z_bot=0.0, w=4.55, d=3.65, h=1.10, courses=4,
        front_openings=[(-1.48, -0.42, 0.0, 1.85)],
    )

    # Thick hand-plastered kahgel upper walls (1.10 -> 2.70m) with worn limestone patches
    hb.add_kahgel_body(cx=-0.10, cy=0.0, z_bot=1.10, w=4.42, d=3.52, h=1.60, plaster_mat="Mat_MudPlasterOchre", worn_patches=6)

    # Thick flat compacted earthen roof + protruding round dar beams + stone banger roller
    hb.add_flat_earthen_roof(cx=-0.10, cy=0.0, z_top=2.70, w=4.55, d=3.68, beam_dir="Y", parapet_h=0.20, spouts=2, add_banger=True)

    # Low sturdy timber door & small deeply recessed window
    hb.add_timber_door(Vector((-0.95, 1.76, 0.10)), normal_dir="+Y", w=0.92, h=1.66, add_steps=True)
    hb.add_recessed_window(Vector((0.92, 1.76, 1.68)), normal_dir="+Y", w=0.64, h=0.72, shutter_mat="Mat_ShutterTurquoise")
    hb.add_recessed_window(Vector((-2.31, -0.15, 1.72)), normal_dir="-X", w=0.58, h=0.66, shutter_mat="Mat_WeatheredWood")

    # Side dry-stone firewood pen + stacked oak logs + sparse 1980s weathered corrugated tin awning
    hb.add_firewood_stack(Vector((2.46, 0.15, 0.0)), w=1.25, h=0.72, rot_z=math.pi * 0.5)
    hb.add_corrugated_awning(Vector((2.15, 0.15, 0.0)), w=1.55, d=0.92, z_back=1.92, drop=0.26, rot_z=-math.pi * 0.5)

    # Clay jug beside doorstep
    hb.add_clay_jug(Vector((-1.78, 2.02, 0.0)), scale=0.95)

    return hb.build_object()


def build_kurdish_house_low_hut_burned() -> bpy.types.Object:
    """Burned & half-collapsed variant of the single-story hillside hut (kox)."""
    hb = HouseBuilder("KurdishHouse_LowHut_Burned", seed=198821)

    hb.add_stone_plinth(
        cx=-0.10, cy=0.0, z_bot=0.0, w=4.55, d=3.65, h=1.10, courses=4,
        front_openings=[(-1.48, -0.42, 0.0, 1.85)],
    )
    hb.add_kahgel_body(cx=-0.10, cy=0.0, z_bot=1.10, w=4.42, d=3.52, h=1.60, plaster_mat="Mat_MudPlasterOchre", worn_patches=6)

    # Half-collapsed flat earthen roof with charred snapped dar beams
    hb.add_collapsed_earthen_roof(
        cx=-0.10, cy=0.0, z_top=2.70, w=4.55, d=3.68,
        breach_cx=0.22, breach_cy=0.18, breach_w=2.35, breach_d=2.05,
        beam_dir="Y", parapet_h=0.20, spouts=1, add_banger=True,
    )

    hb.add_timber_door(Vector((-0.95, 1.76, 0.10)), normal_dir="+Y", w=0.92, h=1.66, add_steps=True)
    # Burned-out recessed windows with charred shutters & rising soot stains
    hb.add_recessed_window(Vector((0.92, 1.76, 1.68)), normal_dir="+Y", w=0.64, h=0.72, shutter_mat="Mat_CharredTimber", open_shutters=True)
    hb.add_soot_stain(Vector((0.92, 1.77, 2.12)), normal_dir="+Y", w=0.82, h=0.68)
    hb.add_recessed_window(Vector((-2.31, -0.15, 1.72)), normal_dir="-X", w=0.58, h=0.66, shutter_mat="Mat_CharredTimber", open_shutters=False)
    hb.add_soot_stain(Vector((-2.32, -0.15, 2.12)), normal_dir="-X", w=0.74, h=0.64)

    hb.add_firewood_stack(Vector((2.46, 0.15, 0.0)), w=1.25, h=0.72, rot_z=math.pi * 0.5)
    hb.add_corrugated_awning(Vector((2.15, 0.15, 0.0)), w=1.55, d=0.92, z_back=1.92, drop=0.26, rot_z=-math.pi * 0.5)
    hb.add_clay_jug(Vector((-1.78, 2.02, 0.0)), scale=0.95)

    return hb.build_object()


# ---------------------------------------------------------------------------
# 3. Two-Level Hillside Stone-and-Mud Dwelling (kurdish_house_stone_tower.glb)
#    Target footprint: X ~ [-2.15, 2.15], Y ~ [-2.2, 2.6], Z ~ [0, 5.4]
#    (Authentic Zagros 2-story hillside house: stone ground floor for storage/livestock,
#     mud-plastered upper living floor with recessed porch & protruding dar beams.)
# ---------------------------------------------------------------------------

def build_kurdish_house_stone_tower() -> bpy.types.Object:
    hb = HouseBuilder("KurdishHouse_StoneDwelling", seed=19883)

    # Tall pale Zagros limestone rubble ground floor (0.0 -> 2.45m) + subtle 1980s cement repair
    hb.add_stone_plinth(
        cx=0.0, cy=-0.10, z_bot=0.0, w=4.25, d=4.15, h=2.45, courses=8, include_cement_patch=True,
        front_openings=[(-1.30, -0.20, 0.0, 1.82), (0.72, 1.38, 1.22, 1.92)],
    )

    # Lower timber door into ground-floor storeroom + small ventilation slit window
    hb.add_timber_door(Vector((-0.75, 1.98, 0.08)), normal_dir="+Y", w=0.90, h=1.62, add_steps=True)
    hb.add_recessed_window(Vector((1.05, 1.98, 1.55)), normal_dir="+Y", w=0.50, h=0.54, shutter_mat="Mat_WeatheredWood", open_shutters=False)

    # Mid-floor dar beams protruding between stories
    hb.add_flat_earthen_roof(cx=0.0, cy=-0.10, z_top=2.48, w=4.20, d=4.12, beam_dir="Y", parapet_h=0.0, spouts=0)

    # Upper living story: slightly narrower kahgel mud-plastered stone (2.68 -> 4.95m)
    hb.add_kahgel_body(cx=0.0, cy=-0.22, z_bot=2.68, w=4.05, d=3.82, h=2.25, plaster_mat="Mat_MudPlasterBuff", worn_patches=5)

    # Flat compacted earthen roof + protruding round dar beams + drainage spouts
    hb.add_flat_earthen_roof(cx=0.0, cy=-0.22, z_top=4.93, w=4.15, d=3.92, beam_dir="Y", parapet_h=0.24, spouts=2)

    # Upper deeply recessed windows (authentic small Zagros openings)
    hb.add_recessed_window(Vector((-0.85, 1.70, 3.82)), normal_dir="+Y", w=0.64, h=0.78, shutter_mat="Mat_WeatheredWood")
    hb.add_recessed_window(Vector((0.88, 1.70, 3.82)), normal_dir="+Y", w=0.64, h=0.78, shutter_mat="Mat_ShutterTurquoise")
    hb.add_recessed_window(Vector((2.02, -0.20, 3.82)), normal_dir="+X", w=0.58, h=0.72, shutter_mat="Mat_WeatheredWood")

    # Small projecting timber balcony/landing ledge on the upper front
    hb.add_box(Vector((0.0, 2.02, 2.72)), Vector((2.65, 0.72, 0.14)), "Mat_DarOakTimber", jitter=0.008)
    for sx in (-1.05, 0.0, 1.05):
        hb.add_cylinder(
            Vector((sx, 1.88, 2.15)),
            Vector((sx, 2.30, 2.70)),
            0.055, 0.050, "Mat_DarOakTimber", segments=6,
        )
    # Low timber railing on upper landing
    hb.add_box(Vector((0.0, 2.34, 3.42)), Vector((2.62, 0.07, 0.07)), "Mat_TimberPlank", jitter=0.005)
    for sx in (-1.26, -0.42, 0.42, 1.26):
        hb.add_box(Vector((sx, 2.34, 3.08)), Vector((0.06, 0.06, 0.72)), "Mat_DarOakTimber", jitter=0.004)

    # Clay water jug by lower threshold
    hb.add_clay_jug(Vector((1.35, 2.28, 0.0)), scale=1.0)

    return hb.build_object()


def build_kurdish_house_stone_tower_burned() -> bpy.types.Object:
    """Burned & half-collapsed variant of the 2-story hillside stone dwelling.
    Its upper earthen roof has a genuine caved-in fire cavity with charred dar beams,
    and upper windows are blackened with soot."""
    hb = HouseBuilder("KurdishHouse_StoneDwelling_Burned", seed=198831)

    hb.add_stone_plinth(
        cx=0.0, cy=-0.10, z_bot=0.0, w=4.25, d=4.15, h=2.45, courses=8, include_cement_patch=True,
        front_openings=[(-1.30, -0.20, 0.0, 1.82), (0.72, 1.38, 1.22, 1.92)],
    )
    hb.add_timber_door(Vector((-0.75, 1.98, 0.08)), normal_dir="+Y", w=0.90, h=1.62, add_steps=True)
    hb.add_recessed_window(Vector((1.05, 1.98, 1.55)), normal_dir="+Y", w=0.50, h=0.54, shutter_mat="Mat_CharredTimber", open_shutters=False)
    hb.add_soot_stain(Vector((1.05, 1.99, 1.90)), normal_dir="+Y", w=0.64, h=0.52)

    hb.add_flat_earthen_roof(cx=0.0, cy=-0.10, z_top=2.48, w=4.20, d=4.12, beam_dir="Y", parapet_h=0.0, spouts=0)
    hb.add_kahgel_body(cx=0.0, cy=-0.22, z_bot=2.68, w=4.05, d=3.82, h=2.25, plaster_mat="Mat_MudPlasterBuff", worn_patches=5)

    # Half-collapsed upper earthen roof with open fire cavity & broken charred beams
    hb.add_collapsed_earthen_roof(
        cx=0.0, cy=-0.22, z_top=4.93, w=4.15, d=3.92,
        breach_cx=0.05, breach_cy=0.12, breach_w=2.55, breach_d=2.25,
        beam_dir="Y", parapet_h=0.24, spouts=1,
    )

    # Upper windows with charred frames/shutters and soot plumes rising to the broken roofline
    hb.add_recessed_window(Vector((-0.85, 1.70, 3.82)), normal_dir="+Y", w=0.64, h=0.78, shutter_mat="Mat_CharredTimber", open_shutters=True)
    hb.add_soot_stain(Vector((-0.85, 1.71, 4.28)), normal_dir="+Y", w=0.84, h=0.72)
    hb.add_recessed_window(Vector((0.88, 1.70, 3.82)), normal_dir="+Y", w=0.64, h=0.78, shutter_mat="Mat_CharredTimber", open_shutters=False)
    hb.add_soot_stain(Vector((0.88, 1.71, 4.28)), normal_dir="+Y", w=0.86, h=0.76)
    hb.add_recessed_window(Vector((2.02, -0.20, 3.82)), normal_dir="+X", w=0.58, h=0.72, shutter_mat="Mat_CharredTimber", open_shutters=True)
    hb.add_soot_stain(Vector((2.03, -0.20, 4.24)), normal_dir="+X", w=0.72, h=0.66)

    # Scorched projecting timber balcony ledge
    hb.add_box(Vector((0.0, 2.02, 2.72)), Vector((2.65, 0.72, 0.14)), "Mat_CharredTimber", jitter=0.010)
    for sx in (-1.05, 0.0, 1.05):
        hb.add_cylinder(
            Vector((sx, 1.88, 2.15)),
            Vector((sx, 2.30, 2.70)),
            0.055, 0.050, "Mat_CharredTimber", segments=6,
        )
    # Partially burned/broken upper landing railing
    hb.add_box(Vector((-0.55, 2.34, 3.40)), Vector((1.45, 0.07, 0.07)), "Mat_CharredTimber", rot_euler=(0.0, 0.08, 0.0), jitter=0.006)
    for sx in (-1.26, -0.42, 0.42):
        hb.add_box(Vector((sx, 2.34, 3.08)), Vector((0.06, 0.06, 0.72)), "Mat_CharredTimber", jitter=0.005)

    hb.add_clay_jug(Vector((1.35, 2.28, 0.0)), scale=1.0)

    return hb.build_object()


# ---------------------------------------------------------------------------
# 4. Stepped Double-Terrace Hillside House (kurdish_house_terrace.glb)
#    Target footprint: X ~ [-3.2, 3.2], Y ~ [-2.2, 2.5], Z ~ [0, 4.9]
#    (Lower flat earthen roof forms the courtyard/terrace of the upper unit!)
# ---------------------------------------------------------------------------

def build_kurdish_house_terrace() -> bpy.types.Object:
    hb = HouseBuilder("KurdishHouse_Terrace", seed=19884)

    # Lower terraced stone plinth spanning full width (0.0 -> 1.05m)
    hb.add_stone_plinth(
        cx=0.0, cy=0.10, z_bot=0.0, w=6.20, d=4.25, h=1.05, courses=4,
        front_openings=[(-2.10, -1.00, 0.0, 1.85)],
    )

    # Lower story kahgel body (1.05 -> 2.55m)
    hb.add_kahgel_body(cx=0.0, cy=0.10, z_bot=1.05, w=6.05, d=4.10, h=1.50, plaster_mat="Mat_MudPlasterTan", worn_patches=6)

    # Lower flat earthen roof = UPPER COURTYARD TERRACE (Z = 2.55 -> 2.81m)
    hb.add_flat_earthen_roof(cx=0.0, cy=0.10, z_top=2.55, w=6.18, d=4.22, beam_dir="Y", parapet_h=0.22, spouts=2)

    # Lower doors & small shuttered windows
    hb.add_timber_door(Vector((-1.55, 2.15, 0.10)), normal_dir="+Y", w=0.94, h=1.68, add_steps=True)
    hb.add_recessed_window(Vector((0.35, 2.15, 1.72)), normal_dir="+Y", w=0.64, h=0.74, shutter_mat="Mat_ShutterTurquoise")
    hb.add_recessed_window(Vector((1.95, 2.15, 1.72)), normal_dir="+Y", w=0.62, h=0.72, shutter_mat="Mat_WeatheredWood")

    # Upper stepped house module sitting back-left on the lower roof (leaving right/front as open terrace!)
    hb.add_stone_plinth(cx=-1.05, cy=-0.65, z_bot=2.76, w=3.85, d=2.70, h=0.45, courses=2)
    hb.add_kahgel_body(cx=-1.05, cy=-0.65, z_bot=3.21, w=3.75, d=2.60, h=1.42, plaster_mat="Mat_MudPlasterBuff", worn_patches=3)
    hb.add_flat_earthen_roof(cx=-1.05, cy=-0.65, z_top=4.63, w=3.88, d=2.75, beam_dir="Y", parapet_h=0.20, spouts=1)

    # Upper door & window opening onto the lower roof terrace
    hb.add_timber_door(Vector((-1.70, 0.65, 2.78)), normal_dir="+Y", w=0.86, h=1.54, add_steps=False)
    hb.add_recessed_window(Vector((-0.15, 0.65, 3.84)), normal_dir="+Y", w=0.62, h=0.72, shutter_mat="Mat_ShutterTurquoise")

    # Simple timber-post shade arbor extending over part of the upper roof terrace
    arbor_x0, arbor_x1 = 0.85, 2.65
    for px in (arbor_x0 + 0.1, arbor_x1 - 0.1):
        for py in (-1.45, 0.45):
            hb.add_cylinder(Vector((px, py, 2.78)), Vector((px, py, 4.42)), 0.065, 0.058, "Mat_DarOakTimber", segments=6, jitter=0.005)
    # Cross poles & sparse reed/timber shade slats
    for py in (-1.45, 0.45):
        hb.add_cylinder(Vector((arbor_x0, py, 4.42)), Vector((arbor_x1, py, 4.42)), 0.055, 0.055, "Mat_DarOakTimber", segments=6)
    for i in range(6):
        px = arbor_x0 + 0.12 + i * 0.31
        hb.add_cylinder(Vector((px, -1.55, 4.50)), Vector((px, 0.55, 4.50)), 0.036, 0.034, "Mat_WeatheredWood", segments=6, jitter=0.004)

    # Rough limestone steps ascending the right side toward the upper terrace + leaning roof ladder
    hb.add_leaning_ladder(Vector((2.45, 2.22, 0.0)), height=2.95, width=0.56, normal_dir="+Y")

    # Draped kelîm on the front roof parapet & firewood stack on the upper terrace
    hb.add_draped_kelim(Vector((-0.95, 2.31, 2.52)), w=1.15, h=0.88, normal_dir="+Y")
    hb.add_firewood_stack(Vector((1.75, -1.15, 2.78)), w=0.95, h=0.52, rot_z=0.0)

    return hb.build_object()


# ---------------------------------------------------------------------------
# 5. Outdoor Clay Bread Oven (tanur_oven.glb)
# ---------------------------------------------------------------------------

def build_tanur_oven() -> bpy.types.Object:
    hb = HouseBuilder("Kurdish_TanurOven", seed=19885)

    # Dry-stacked pale Zagros limestone base collar (ring of irregular stones)
    n_stones = 11
    for i in range(n_stones):
        ang = (i / n_stones) * math.tau
        r = 0.54
        hb.add_rubble_block(
            Vector((math.cos(ang) * r, math.sin(ang) * r, 0.22)),
            Vector((0.36, 0.24, 0.42)),
            rot_z=ang + math.pi * 0.5,
        )
        hb.add_rubble_block(
            Vector((math.cos(ang + 0.28) * (r - 0.05), math.sin(ang + 0.28) * (r - 0.05), 0.54)),
            Vector((0.32, 0.22, 0.30)),
            rot_z=ang + 0.28 + math.pi * 0.5,
        )

    # Hand-smoothed clay dome & upper rim (tanûr)
    hb.add_cylinder(Vector((0.0, 0.0, 0.0)), Vector((0.0, 0.0, 0.84)), 0.52, 0.38, "Mat_TanurClay", segments=14, jitter=0.014)
    hb.add_cylinder(Vector((0.0, 0.0, 0.82)), Vector((0.0, 0.0, 0.98)), 0.40, 0.34, "Mat_MudPlasterTan", segments=14, jitter=0.010)
    # Dark soot-lined interior pit
    hb.add_cylinder(Vector((0.0, 0.0, 0.55)), Vector((0.0, 0.0, 1.00)), 0.25, 0.26, "Mat_Soot", segments=12, jitter=0.004)
    # Small draft hole at base
    hb.add_box(Vector((0.0, 0.54, 0.14)), Vector((0.18, 0.16, 0.18)), "Mat_Soot", jitter=0.005)

    return hb.build_object()


# ---------------------------------------------------------------------------
# 6. Rustic Wooden Roof Ladder (kurdish_wooden_ladder.glb)
# ---------------------------------------------------------------------------

def build_wooden_ladder() -> bpy.types.Object:
    hb = HouseBuilder("Kurdish_WoodenLadder", seed=19886)
    hb.add_leaning_ladder(Vector((0.0, 0.0, 0.0)), height=2.85, width=0.58, normal_dir="+Y")
    return hb.build_object()


# ---------------------------------------------------------------------------
# Export Pipeline
# ---------------------------------------------------------------------------

def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export_glb(filepath: str) -> None:
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    print(f"Exported {os.path.relpath(filepath, ROOT)}")


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    os.makedirs(BLEND_SRC_DIR, exist_ok=True)

    builders = [
        ("kurdish_house.glb", build_kurdish_house_eywan),
        ("kurdish_house_low_hut.glb", build_kurdish_house_low_hut),
        ("kurdish_house_low_hut_burned.glb", build_kurdish_house_low_hut_burned),
        ("kurdish_house_stone_tower.glb", build_kurdish_house_stone_tower),
        ("kurdish_house_stone_tower_burned.glb", build_kurdish_house_stone_tower_burned),
        ("kurdish_house_terrace.glb", build_kurdish_house_terrace),
        ("tanur_oven.glb", build_tanur_oven),
        ("kurdish_wooden_ladder.glb", build_wooden_ladder),
    ]

    for filename, fn in builders:
        reset_scene()
        fn()
        export_glb(os.path.join(MODELS_DIR, filename))

    # Build a combined editable showcase .blend file with all assets arranged neatly
    reset_scene()
    offsets = [
        (-10.0, 0.0, build_kurdish_house_eywan),
        (-2.8,  0.0, build_kurdish_house_low_hut),
        (3.8,   0.0, build_kurdish_house_stone_tower),
        (11.2,  0.0, build_kurdish_house_terrace),
        (-2.8,  4.2, build_tanur_oven),
        (-0.5,  4.2, build_wooden_ladder),
    ]
    for ox, oy, fn in offsets:
        obj = fn()
        obj.location = (ox, oy, 0.0)

    blend_path = os.path.join(BLEND_SRC_DIR, "kurdish_village_houses_1988.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved {os.path.relpath(blend_path, ROOT)}")


if __name__ == "__main__":
    main()
