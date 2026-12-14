"""Generates and updates Iraqi Kurdistan Zagros vegetation & flora 3D assets in Blender.

Late Summer / Early Autumn 1988 — semi-arid Zagros mountain forest-steppe.
All materials use matte, dry, desaturated sun-baked tones and WorldStyle naming
conventions (Foliage/Leaf/Sage/Thyme/Grass -> stylized_foliage, Bark/Wood/Oak -> wood,
Limestone -> stone, Bloom/Fruit -> excluded matte accents).

Models produced / updated in assets/models/:
  - beru_oak.glb                : Stunted Zagros dwarf oak (Quercus brantii / beru)
  - zagros_oak_gnarled.glb      : Wind-shaped ridge-edge dwarf oak with deadwood snag
  - zagros_pistachio_scrub.glb  : Wild pistachio / hawthorn multi-stem steppe scrub
  - zagros_juniper_ledge.glb    : Prostrate hardy juniper clinging to rocky ledges
  - zagros_deadwood_branches.glb: Fallen dry gnarled oak deadwood for overhangs/bases
  - zagros_shrub_thyme.glb      : Wild mountain thyme (cehter) cushion in pale limestone
  - cozy_foliage_tuft.glb       : Parched tawny/straw-gold dry grass & thorn tuft
  - mountain_flowers.glb        : Dry Zagros thistle & muted dusty-lavender herb clump
  - cehter_thyme_bundle.glb     : Harvestable wild cehter thyme bundle
  - firewood_bundle.glb         : Tied dry fallen oak firewood branches
  - zagros_pomegranate_tree.glb : Village courtyard/orchard pomegranate tree
  - zagros_poplar_spindar.glb   : Tall slender spindar poplar for village water/channels
  - zagros_orchard_walnut.glb   : Village terraced orchard (baxce) walnut/fig tree

Also saves the combined source scene to:
  assets/models/blend_src/zagros_vegetation_1988.blend

Run with:
  blender.exe --background --python tools/gen_zagros_vegetation.py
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


# Sun-baked late-summer / early-autumn Iraqi Kurdistan Zagros flora palette
PALETTE = {
    # Woody bark & deadwood
    "Mat_OakBarkDark": hex_to_linear("#3E342B"),        # Dark furrowed Zagros oak bark
    "Mat_OakBarkWeathered": hex_to_linear("#564B3F"),   # Sun-weathered grey-brown oak bark
    "Mat_WoodBarkGrey": hex_to_linear("#6A6156"),       # Dry grey pistachio/walnut bark
    "Mat_WoodPoplarBark": hex_to_linear("#9B9385"),     # Pale silvery-grey spindar poplar bark
    "Mat_WoodJuniperBark": hex_to_linear("#634F41"),    # Shredded reddish-grey juniper bark
    "Mat_DryOakWood": hex_to_linear("#7C6C58"),         # Dry fallen oak deadwood
    "Mat_WoodBleached": hex_to_linear("#9A8E7A"),       # Sun-bleached deadwood snag
    "Mat_WoodStem": hex_to_linear("#574A3B"),           # Woody thyme/scrub stems
    # Matte late-summer / early-autumn foliage (WorldStyle -> stylized_foliage)
    "Mat_FoliageOakOlive": hex_to_linear("#5F6748"),    # Dusty olive oak canopy
    "Mat_FoliageOakGrey": hex_to_linear("#6D745C"),     # Weathered grey-green oak foliage
    "Mat_FoliageOakRusset": hex_to_linear("#876643"),   # Subtle early-autumn russet oak leaves
    "Mat_FoliageOakAmber": hex_to_linear("#9B794B"),    # Muted amber dry oak tips
    "Mat_FoliageOlive": hex_to_linear("#666F4D"),       # Dusty orchard olive/pomegranate leaf
    "Mat_FoliageSage": hex_to_linear("#7D866B"),        # Muted sage scrub & pistachio
    "Mat_FoliagePistachio": hex_to_linear("#6F7756"),   # Dry wild pistachio green-ochre
    "Mat_FoliageJuniperGrey": hex_to_linear("#596452"), # Hardy weathered grey-green juniper
    "Mat_FoliagePoplarOlive": hex_to_linear("#747D55"), # Sun-lit valley spindar olive
    "Mat_FoliagePoplarOchre": hex_to_linear("#A68D54"), # Early-autumn yellowing poplar tips
    "Mat_FoliageThymeSage": hex_to_linear("#7F8A73"),   # Silvery-green wild cehter cushion
    "Mat_FoliageThymeSilver": hex_to_linear("#939C88"), # Sun-dusted silvery thyme tips
    "Mat_FoliageThistleGrey": hex_to_linear("#787D6C"), # Dry spiny thistle basal foliage
    # Parched late-summer grasses
    "Mat_GrassStraw": hex_to_linear("#B7A378"),         # Parched straw-tan grass
    "Mat_GrassBleached": hex_to_linear("#C4B38A"),      # Bleached-gold dry grass
    "Mat_GrassOchre": hex_to_linear("#9E885C"),         # Warm ochre dry steppe grass
    # Limestone anchor stones (WorldStyle -> stone)
    "Mat_LimestoneWarmGrey": hex_to_linear("#C9C0B0"),  # Pale Zagros limestone
    "Mat_LimestoneBuff": hex_to_linear("#C1AF93"),      # Sun-baked buff limestone
    # Matte non-foliage botanical accents (bloom/fruit/rope)
    "Mat_ThymeBloom": hex_to_linear("#8F7C92"),         # Muted dusty-lavender cehter blossom
    "Mat_ThistleBloom": hex_to_linear("#8E7B8C"),       # Muted dried thistle lavender-grey
    "Mat_PomegranateFruit": hex_to_linear("#8B3B30"),   # Muted matte autumn pomegranate
    "Mat_BurlapRope": hex_to_linear("#9E8965"),         # Coarse natural hemp twine/rope
}


def make_mat(name: str, roughness: float = 0.96) -> bpy.types.Material:
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = PALETTE[name]
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.04
    return mat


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


def ensure_mat_slot(obj: bpy.types.Object, mat_name: str) -> int:
    mat = make_mat(mat_name)
    for idx, m in enumerate(obj.data.materials):
        if m == mat:
            return idx
    obj.data.materials.append(mat)
    return len(obj.data.materials) - 1


def create_mesh_obj(name: str) -> tuple:
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    return obj, bm


def finish_mesh_obj(obj: bpy.types.Object, bm: bmesh.types.BMesh) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return obj


def add_branch_tube(
    bm: bmesh.types.BMesh,
    points: list,
    radii: list,
    mat_idx: int,
    sides: int = 6,
    twist: float = 0.0,
    cap_end: bool = True,
) -> None:
    """Adds a gnarled tapered polygonal branch tube along 3D polyline `points`."""
    rings = []
    n_pts = len(points)
    for i, (pt, rad) in enumerate(zip(points, radii)):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n_pts - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()
        if tangent.length < 1e-5:
            tangent = Vector((0.0, 0.0, 1.0))

        ref = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.85 else Vector((0.0, 1.0, 0.0))
        u = tangent.cross(ref).normalized()
        v = tangent.cross(u).normalized()

        ring = []
        ang_off = twist * (i / max(1, n_pts - 1))
        for s in range(sides):
            a = (s / sides) * math.tau + ang_off
            # Subtle bark irregularity
            r_mod = rad * (1.0 + 0.09 * math.sin(s * 2.7 + i * 1.9))
            pos = pt + (u * math.cos(a) + v * math.sin(a)) * r_mod
            ring.append(bm.verts.new(pos))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = mat_idx
            except ValueError:
                pass

    if cap_end and len(rings) >= 2:
        try:
            f = bm.faces.new(rings[-1])
            f.material_index = mat_idx
        except ValueError:
            pass


def add_foliage_pad(
    bm: bmesh.types.BMesh,
    center: Vector,
    scale: Vector,
    mat_idx: int,
    rng: random.Random,
    subdiv: int = 2,
    flatten: float = 0.62,
    rot_euler: Euler = None,
) -> None:
    """Adds an irregular, wind-sculpted matte leaf-cluster pad (never a smooth sphere)."""
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    verts = ret["verts"]
    rot_m = rot_euler.to_matrix() if rot_euler is not None else Matrix.Identity(3)
    phase_x = rng.uniform(0.0, math.tau)
    phase_y = rng.uniform(0.0, math.tau)
    for v in verts:
        p = v.co.copy()
        # Slightly flatter underside, lumpy irregular crown
        if p.z < 0.0:
            p.z *= 0.68
        lump = (
            1.0
            + 0.22 * math.sin(p.x * 3.1 + phase_x) * math.cos(p.y * 2.8 + phase_y)
            + 0.14 * math.sin((p.x + p.y - p.z) * 4.3 + phase_x)
            + rng.uniform(-0.07, 0.07)
        )
        p.x *= scale.x * lump
        p.y *= scale.y * lump
        p.z *= scale.z * flatten * lump
        v.co = center + (rot_m @ p)

    vert_set = set(verts)
    for f in bm.faces:
        if all(v in vert_set for v in f.verts):
            f.material_index = mat_idx


def add_rock_chunk(
    bm: bmesh.types.BMesh,
    center: Vector,
    scale: Vector,
    mat_idx: int,
    rng: random.Random,
) -> None:
    """Adds a blocky, angular pale Zagros limestone anchor stone."""
    ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    verts = ret["verts"]
    rot = Euler((rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(0.0, math.tau))).to_matrix()
    for v in verts:
        p = v.co.copy()
        # Flat stratified top/bottom
        p.z = max(-0.55, min(0.55, p.z))
        p.x *= scale.x * rng.uniform(0.84, 1.16)
        p.y *= scale.y * rng.uniform(0.84, 1.16)
        p.z *= scale.z * rng.uniform(0.82, 1.12)
        v.co = center + (rot @ p)
    vert_set = set(verts)
    for f in bm.faces:
        if all(v in vert_set for v in f.verts):
            f.material_index = mat_idx


def add_grass_blade(
    bm: bmesh.types.BMesh,
    base: Vector,
    yaw: float,
    height: float,
    width: float,
    arch: float,
    mat_idx: int,
    segs: int = 4,
) -> None:
    """Adds a curved, tapering 3D grass/straw blade."""
    dir_xy = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    side_xy = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
    rows = []
    for i in range(segs + 1):
        t = i / segs
        w = width * (1.0 - t * 0.88)
        z = height * (t - 0.18 * t * t)
        r = arch * (t * t)
        mid = base + dir_xy * r + Vector((0.0, 0.0, z))
        if i == segs:
            rows.append([bm.verts.new(mid)])
        else:
            rows.append([bm.verts.new(mid - side_xy * w * 0.5), bm.verts.new(mid + side_xy * w * 0.5)])
    for i in range(segs):
        r0 = rows[i]
        r1 = rows[i + 1]
        try:
            if len(r1) == 1:
                f = bm.faces.new((r0[0], r0[1], r1[0]))
            else:
                f = bm.faces.new((r0[0], r0[1], r1[1], r1[0]))
            f.material_index = mat_idx
        except ValueError:
            pass


# ---------------------------------------------------------------------------
# 1. Stunted Zagros Dwarf Oak (beru_oak.glb) — Quercus brantii
# ---------------------------------------------------------------------------
def build_beru_oak(seed: int = 101) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("beru_oak")
    m_bark = ensure_mat_slot(obj, "Mat_OakBarkDark")
    m_bark2 = ensure_mat_slot(obj, "Mat_OakBarkWeathered")
    m_olive = ensure_mat_slot(obj, "Mat_FoliageOakOlive")
    m_grey = ensure_mat_slot(obj, "Mat_FoliageOakGrey")
    m_russet = ensure_mat_slot(obj, "Mat_FoliageOakRusset")

    # Twisted, low-forking trunk (~1.3m before splitting into gnarled limbs)
    trunk_pts = [
        Vector((0.0, 0.0, -0.08)),
        Vector((0.06, -0.04, 0.35)),
        Vector((-0.05, 0.06, 0.80)),
        Vector((0.04, 0.09, 1.28)),
        Vector((0.08, 0.02, 1.68)),
    ]
    trunk_r = [0.27, 0.21, 0.18, 0.16, 0.12]
    add_branch_tube(bm, trunk_pts, trunk_r, m_bark, sides=7, twist=0.9)

    # 3 exposed gnarled surface roots
    for r_i in range(4):
        ang = r_i * (math.tau / 4.0) + rng.uniform(-0.35, 0.35)
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        r_pts = [
            Vector((0.0, 0.0, 0.26)) + d * 0.10,
            d * 0.34 + Vector((0.0, 0.0, 0.08)),
            d * 0.62 + Vector((0.0, 0.0, -0.05)),
        ]
        add_branch_tube(bm, r_pts, [0.10, 0.065, 0.03], m_bark, sides=5)

    # 5 main gnarled limbs radiating irregularly
    limb_specs = [
        (trunk_pts[3], Vector((0.85, 0.45, 0.72)), 1.35, 0.11),
        (trunk_pts[3], Vector((-0.90, 0.30, 0.68)), 1.40, 0.11),
        (trunk_pts[4], Vector((-0.25, -0.88, 0.85)), 1.30, 0.10),
        (trunk_pts[4], Vector((0.40, -0.70, 0.95)), 1.25, 0.095),
        (trunk_pts[4], Vector((0.12, 0.62, 1.05)), 1.35, 0.09),
    ]
    canopy_anchors = []
    for base, dvec, length, r0 in limb_specs:
        d = dvec.normalized()
        p1 = base + d * (length * 0.38) + Vector((rng.uniform(-0.14, 0.14), rng.uniform(-0.14, 0.14), 0.10))
        p2 = p1 + (d + Vector((rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), -0.06))).normalized() * (length * 0.36)
        p3 = p2 + (d + Vector((rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), 0.14))).normalized() * (length * 0.34)
        add_branch_tube(bm, [base, p1, p2, p3], [r0, r0 * 0.76, r0 * 0.52, r0 * 0.28], m_bark, sides=6, twist=0.7)
        canopy_anchors.append((p2, 0.72))
        canopy_anchors.append((p3, 0.88))

        # Secondary crooked twig off each limb
        side = d.cross(Vector((0.0, 0.0, 1.0))).normalized() * rng.choice((-1.0, 1.0))
        tw1 = p1 + (d * 0.5 + side * 0.6 + Vector((0.0, 0.0, 0.35))).normalized() * 0.58
        tw2 = tw1 + (side * 0.4 + Vector((0.0, 0.0, 0.45))).normalized() * 0.42
        add_branch_tube(bm, [p1, tw1, tw2], [r0 * 0.55, r0 * 0.34, r0 * 0.16], m_bark2, sides=5)
        canopy_anchors.append((tw2, 0.66))

    # One bare deadwood branch poking through the sparse canopy
    snag_base = trunk_pts[2]
    add_branch_tube(
        bm,
        [snag_base, snag_base + Vector((0.42, -0.30, 0.22)), snag_base + Vector((0.76, -0.45, 0.38))],
        [0.065, 0.04, 0.015],
        m_bark2,
        sides=5,
    )

    # Sparse, separated irregular foliage pads (open gaps showing dark twisted limbs)
    foliage_mats = [m_olive, m_olive, m_grey, m_grey, m_russet]
    for anchor, rad in canopy_anchors:
        # Main pad + 1-2 smaller satellite tufts
        for j in range(rng.randint(2, 3)):
            off = Vector((rng.uniform(-0.42, 0.42), rng.uniform(-0.42, 0.42), rng.uniform(-0.14, 0.26)))
            sc = Vector((
                rad * rng.uniform(0.62, 0.96),
                rad * rng.uniform(0.58, 0.92),
                rad * rng.uniform(0.42, 0.68),
            ))
            mat_i = rng.choice(foliage_mats)
            rot = Euler((rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), rng.uniform(0.0, math.tau)))
            add_foliage_pad(bm, anchor + off, sc, mat_i, rng, subdiv=2, flatten=0.62, rot_euler=rot)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 2. Wind-Shaped Ridge Dwarf Oak (zagros_oak_gnarled.glb) — Quercus infectoria
# ---------------------------------------------------------------------------
def build_zagros_oak_gnarled(seed: int = 202) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("ZagrosOakGnarled_Mesh")
    m_bark = ensure_mat_slot(obj, "Mat_OakBarkDark")
    m_weath = ensure_mat_slot(obj, "Mat_OakBarkWeathered")
    m_dead = ensure_mat_slot(obj, "Mat_WoodBleached")
    m_olive = ensure_mat_slot(obj, "Mat_FoliageOakOlive")
    m_sage = ensure_mat_slot(obj, "Mat_FoliageSage")
    m_russet = ensure_mat_slot(obj, "Mat_FoliageOakRusset")
    m_amber = ensure_mat_slot(obj, "Mat_FoliageOakAmber")

    # Wind direction leans canopy toward +X / +Y
    wind = Vector((0.82, 0.28, 0.0)).normalized()
    trunk_pts = [
        Vector((-0.25, -0.05, -0.10)),
        Vector((-0.12, 0.02, 0.36)),
        Vector((0.12, 0.10, 0.85)),
        Vector((0.36, 0.16, 1.32)),
        Vector((0.55, 0.18, 1.72)),
    ]
    add_branch_tube(bm, trunk_pts, [0.29, 0.22, 0.18, 0.14, 0.10], m_bark, sides=7, twist=1.35)

    # Exposed clutching roots on the windward (-X) side
    for ang_deg in (140, 185, 225, 310):
        a = math.radians(ang_deg)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        add_branch_tube(
            bm,
            [Vector((-0.20, -0.04, 0.28)) + d * 0.12, Vector((-0.20, -0.04, 0.08)) + d * 0.45, Vector((-0.20, -0.04, -0.10)) + d * 0.78],
            [0.10, 0.06, 0.025],
            m_bark,
            sides=5,
        )

    # Bleached deadwood snag pointing against the wind
    snag0 = trunk_pts[2]
    add_branch_tube(
        bm,
        [snag0, snag0 + Vector((-0.48, -0.22, 0.36)), snag0 + Vector((-0.88, -0.34, 0.62))],
        [0.08, 0.048, 0.014],
        m_dead,
        sides=5,
    )

    # Wind-bent gnarled branches
    limbs = [
        (trunk_pts[2], Vector((0.95, 0.35, 0.42)), 1.45, 0.10),
        (trunk_pts[3], Vector((0.88, -0.45, 0.55)), 1.35, 0.095),
        (trunk_pts[3], Vector((-0.35, 0.85, 0.68)), 1.25, 0.09),
        (trunk_pts[4], Vector((0.75, 0.25, 0.72)), 1.30, 0.085),
        (trunk_pts[4], Vector((-0.15, -0.78, 0.78)), 1.20, 0.08),
    ]
    anchors = []
    for base, dvec, length, r0 in limbs:
        d = (dvec.normalized() + wind * 0.32).normalized()
        p1 = base + d * (length * 0.42) + Vector((0.0, 0.0, 0.12))
        p2 = p1 + (d + wind * 0.25 + Vector((0.0, rng.uniform(-0.2, 0.2), -0.05))).normalized() * (length * 0.35)
        p3 = p2 + (d + wind * 0.20 + Vector((0.0, rng.uniform(-0.18, 0.18), 0.12))).normalized() * (length * 0.32)
        add_branch_tube(bm, [base, p1, p2, p3], [r0, r0 * 0.72, r0 * 0.48, r0 * 0.22], m_weath, sides=6, twist=0.8)
        anchors.append((p2, 0.64))
        anchors.append((p3, 0.82))

    foliage_mats = [m_olive, m_olive, m_sage, m_russet, m_amber]
    for anchor, rad in anchors:
        for _ in range(rng.randint(2, 3)):
            off = Vector((rng.uniform(-0.38, 0.48), rng.uniform(-0.36, 0.36), rng.uniform(-0.10, 0.22)))
            sc = Vector((
                rad * rng.uniform(0.68, 1.05),
                rad * rng.uniform(0.55, 0.86),
                rad * rng.uniform(0.36, 0.56),
            ))
            rot = Euler((rng.uniform(-0.16, 0.16), rng.uniform(-0.12, 0.24), rng.uniform(0.0, math.tau)))
            add_foliage_pad(bm, anchor + off, sc, rng.choice(foliage_mats), rng, subdiv=2, flatten=0.55, rot_euler=rot)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 3. Secondary Steppe Flora: Wild Pistachio / Hawthorn Scrub
# ---------------------------------------------------------------------------
def build_pistachio_scrub(seed: int = 303) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("ZagrosPistachioScrub_Mesh")
    m_bark = ensure_mat_slot(obj, "Mat_WoodBarkGrey")
    m_pist = ensure_mat_slot(obj, "Mat_FoliagePistachio")
    m_sage = ensure_mat_slot(obj, "Mat_FoliageSage")
    m_russet = ensure_mat_slot(obj, "Mat_FoliageOakRusset")

    # 5 low multi-stems emerging from rocky soil
    n_stems = 5
    anchors = []
    for i in range(n_stems):
        a = (i / n_stems) * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        h = rng.uniform(1.05, 1.55)
        spread = rng.uniform(0.55, 0.95)
        p0 = d * rng.uniform(0.04, 0.12) + Vector((0.0, 0.0, -0.05))
        p1 = d * (spread * 0.45) + Vector((0.0, 0.0, h * 0.42))
        p2 = d * (spread * 0.85) + Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), h * 0.80))
        p3 = d * spread + Vector((rng.uniform(-0.14, 0.14), rng.uniform(-0.14, 0.14), h))
        add_branch_tube(bm, [p0, p1, p2, p3], [0.065, 0.048, 0.032, 0.016], m_bark, sides=5, twist=0.5)
        anchors.append((p2, 0.42))
        anchors.append((p3, 0.48))

    mats = [m_pist, m_pist, m_sage, m_sage, m_russet]
    for anchor, rad in anchors:
        for _ in range(2):
            off = Vector((rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), rng.uniform(-0.08, 0.14)))
            sc = Vector((rad * rng.uniform(0.75, 1.1), rad * rng.uniform(0.7, 1.0), rad * rng.uniform(0.48, 0.7)))
            add_foliage_pad(bm, anchor + off, sc, rng.choice(mats), rng, subdiv=2, flatten=0.60)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 4. Hardy Ledge Juniper (zagros_juniper_ledge.glb)
# ---------------------------------------------------------------------------
def build_juniper_ledge(seed: int = 404) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("ZagrosJuniperLedge_Mesh")
    m_bark = ensure_mat_slot(obj, "Mat_WoodJuniperBark")
    m_jun = ensure_mat_slot(obj, "Mat_FoliageJuniperGrey")
    m_olive = ensure_mat_slot(obj, "Mat_FoliageOakOlive")
    m_rock = ensure_mat_slot(obj, "Mat_LimestoneWarmGrey")

    # Small limestone anchor stone it clings to
    add_rock_chunk(bm, Vector((-0.18, 0.0, 0.10)), Vector((0.36, 0.28, 0.20)), m_rock, rng)

    # Low prostrate gnarled trunk sweeping horizontally over rock
    pts = [
        Vector((-0.24, 0.0, -0.04)),
        Vector((-0.05, 0.08, 0.22)),
        Vector((0.22, 0.04, 0.36)),
        Vector((0.52, -0.06, 0.46)),
    ]
    add_branch_tube(bm, pts, [0.10, 0.075, 0.055, 0.028], m_bark, sides=6, twist=1.1)

    sub_branches = [
        (pts[1], Vector((0.12, 0.48, 0.48)), Vector((0.28, 0.72, 0.56))),
        (pts[2], Vector((0.24, -0.42, 0.52)), Vector((0.46, -0.62, 0.60))),
        (pts[2], Vector((0.02, 0.14, 0.68)), Vector((0.14, 0.20, 0.80))),
    ]
    pads = [(pts[3], 0.42)]
    for b0, b1, b2 in sub_branches:
        add_branch_tube(bm, [b0, b1, b2], [0.052, 0.036, 0.018], m_bark, sides=5)
        pads.append((b1, 0.34))
        pads.append((b2, 0.40))

    for pos, rad in pads:
        for _ in range(2):
            off = Vector((rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), rng.uniform(-0.04, 0.10)))
            sc = Vector((rad * rng.uniform(0.85, 1.2), rad * rng.uniform(0.7, 1.0), rad * rng.uniform(0.36, 0.52)))
            add_foliage_pad(bm, pos + off, sc, rng.choice([m_jun, m_jun, m_olive]), rng, subdiv=2, flatten=0.50)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 5. Fallen Dry Oak Deadwood Branches (zagros_deadwood_branches.glb)
# ---------------------------------------------------------------------------
def build_deadwood_branches(seed: int = 505) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("ZagrosDeadwoodBranches_Mesh")
    m_dry = ensure_mat_slot(obj, "Mat_DryOakWood")
    m_bleach = ensure_mat_slot(obj, "Mat_WoodBleached")
    m_straw = ensure_mat_slot(obj, "Mat_GrassStraw")

    # 4 criss-crossed fallen gnarled oak limbs on the ground
    branches = [
        ([Vector((-0.62, -0.18, 0.05)), Vector((-0.18, -0.05, 0.09)), Vector((0.25, 0.10, 0.07)), Vector((0.64, 0.20, 0.04))], [0.055, 0.045, 0.032, 0.016], m_dry),
        ([Vector((-0.45, 0.28, 0.04)), Vector((-0.08, 0.12, 0.11)), Vector((0.36, -0.12, 0.08)), Vector((0.58, -0.25, 0.03))], [0.048, 0.040, 0.028, 0.014], m_bleach),
        ([Vector((-0.22, -0.32, 0.03)), Vector((0.05, -0.10, 0.14)), Vector((0.32, 0.22, 0.18))], [0.036, 0.026, 0.012], m_dry),
        ([Vector((-0.34, 0.04, 0.08)), Vector((0.04, 0.28, 0.16)), Vector((0.24, 0.42, 0.24))], [0.030, 0.020, 0.010], m_bleach),
    ]
    for pts, rads, mat_i in branches:
        add_branch_tube(bm, pts, rads, mat_i, sides=5, twist=0.6)
        # Small broken offshoot twig
        mid = pts[1]
        twig_end = mid + Vector((rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), rng.uniform(0.06, 0.18)))
        add_branch_tube(bm, [mid, twig_end], [rads[1] * 0.6, 0.008], mat_i, sides=4)

    # A few dry straw blades caught around the deadwood
    for _ in range(9):
        bx = rng.uniform(-0.45, 0.45)
        by = rng.uniform(-0.25, 0.25)
        add_grass_blade(bm, Vector((bx, by, 0.0)), rng.uniform(0.0, math.tau), rng.uniform(0.16, 0.30), 0.025, rng.uniform(0.06, 0.14), m_straw, segs=3)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 6. Wild Mountain Thyme Cushion (zagros_shrub_thyme.glb) — cehter
# ---------------------------------------------------------------------------
def build_shrub_thyme(seed: int = 606) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("ZagrosShrubThyme_Mesh")
    m_rock = ensure_mat_slot(obj, "Mat_LimestoneWarmGrey")
    m_rock2 = ensure_mat_slot(obj, "Mat_LimestoneBuff")
    m_stem = ensure_mat_slot(obj, "Mat_WoodStem")
    m_sage = ensure_mat_slot(obj, "Mat_FoliageThymeSage")
    m_silver = ensure_mat_slot(obj, "Mat_FoliageThymeSilver")
    m_bloom = ensure_mat_slot(obj, "Mat_ThymeBloom")

    # 3 nested pale Zagros limestone stones framing the low cushion
    add_rock_chunk(bm, Vector((-0.34, 0.12, 0.08)), Vector((0.24, 0.18, 0.14)), m_rock, rng)
    add_rock_chunk(bm, Vector((0.36, -0.14, 0.07)), Vector((0.20, 0.16, 0.12)), m_rock2, rng)
    add_rock_chunk(bm, Vector((0.08, 0.32, 0.06)), Vector((0.18, 0.14, 0.10)), m_rock, rng)

    # Low woody stems radiating into a compact thyme cushion
    for i in range(6):
        a = (i / 6.0) * math.tau + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        add_branch_tube(
            bm,
            [Vector((0.0, 0.0, 0.0)), d * 0.18 + Vector((0.0, 0.0, 0.08)), d * 0.32 + Vector((0.0, 0.0, 0.15))],
            [0.025, 0.018, 0.010],
            m_stem,
            sides=4,
        )

    # Low silvery-green cushion pads
    cushions = [
        (Vector((0.0, 0.0, 0.18)), Vector((0.32, 0.28, 0.22)), m_sage),
        (Vector((-0.20, -0.14, 0.14)), Vector((0.24, 0.20, 0.18)), m_silver),
        (Vector((0.22, 0.12, 0.15)), Vector((0.23, 0.20, 0.18)), m_sage),
        (Vector((0.10, -0.22, 0.13)), Vector((0.20, 0.18, 0.16)), m_silver),
        (Vector((-0.14, 0.22, 0.14)), Vector((0.21, 0.18, 0.16)), m_sage),
    ]
    for pos, sc, mat_i in cushions:
        add_foliage_pad(bm, pos, sc, mat_i, rng, subdiv=2, flatten=0.62)

    # Muted dusty-lavender blossom clusters dotted sparingly across the top
    for _ in range(16):
        a = rng.uniform(0.0, math.tau)
        r = rng.uniform(0.04, 0.36)
        bz = rng.uniform(0.18, 0.33) * (1.0 - r * 0.65)
        bpos = Vector((math.cos(a) * r, math.sin(a) * r, max(0.12, bz)))
        add_foliage_pad(bm, bpos, Vector((0.042, 0.042, 0.048)), m_bloom, rng, subdiv=1, flatten=0.85)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 7. Parched Dry Grass & Thorn Scrub Tuft (cozy_foliage_tuft.glb)
# ---------------------------------------------------------------------------
def build_dry_grass_tuft(seed: int = 707) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("cozy_foliage_tuft")
    m_straw = ensure_mat_slot(obj, "Mat_GrassStraw")
    m_bleach = ensure_mat_slot(obj, "Mat_GrassBleached")
    m_ochre = ensure_mat_slot(obj, "Mat_GrassOchre")
    m_stem = ensure_mat_slot(obj, "Mat_WoodStem")

    # Radiating parched tawny / straw-tan / bleached-gold late-summer grass blades
    mats = [m_straw, m_straw, m_bleach, m_ochre]
    for i in range(28):
        a = (i / 28.0) * math.tau + rng.uniform(-0.18, 0.18)
        r0 = rng.uniform(0.02, 0.16)
        base = Vector((math.cos(a) * r0, math.sin(a) * r0, 0.0))
        h = rng.uniform(0.24, 0.52)
        w = rng.uniform(0.028, 0.048)
        arch = rng.uniform(0.10, 0.26)
        add_grass_blade(bm, base, a, h, w, arch, rng.choice(mats), segs=4)

    # A couple of dry woody thorn twigs in the center
    for i in range(4):
        a = rng.uniform(0.0, math.tau)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        add_branch_tube(
            bm,
            [Vector((0.0, 0.0, 0.0)), d * 0.10 + Vector((0.0, 0.0, 0.14)), d * 0.22 + Vector((0.0, 0.0, 0.24))],
            [0.014, 0.009, 0.004],
            m_stem,
            sides=4,
        )

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 8. Dry Zagros Thistle & Muted Herb Clump (mountain_flowers.glb)
#    (Obeys Strict Exclusion: NO bright colorful fairy-tale wildflowers!)
# ---------------------------------------------------------------------------
def build_dry_thistle_clump(seed: int = 808) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("mountain_flowers")
    m_grey = ensure_mat_slot(obj, "Mat_FoliageThistleGrey")
    m_straw = ensure_mat_slot(obj, "Mat_GrassStraw")
    m_stem = ensure_mat_slot(obj, "Mat_WoodStem")
    m_bloom = ensure_mat_slot(obj, "Mat_ThistleBloom")

    # Spiny grey-green basal rosette blades + parched straw grass
    for i in range(18):
        a = (i / 18.0) * math.tau + rng.uniform(-0.2, 0.2)
        base = Vector((math.cos(a) * 0.07, math.sin(a) * 0.07, 0.0))
        mat_i = m_grey if i % 2 == 0 else m_straw
        add_grass_blade(bm, base, a, rng.uniform(0.18, 0.34), rng.uniform(0.032, 0.052), rng.uniform(0.12, 0.24), mat_i, segs=3)

    # 5 dry woody thistle stalks with muted dried dusty-lavender heads
    for i in range(5):
        a = (i / 5.0) * math.tau + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        h = rng.uniform(0.28, 0.44)
        p0 = d * 0.05
        p1 = d * 0.12 + Vector((0.0, 0.0, h * 0.55))
        p2 = d * 0.17 + Vector((0.0, 0.0, h))
        add_branch_tube(bm, [p0, p1, p2], [0.015, 0.011, 0.008], m_stem, sides=4)
        # Small muted dried thistle cup + dusty-lavender crown
        add_foliage_pad(bm, p2 - Vector((0.0, 0.0, 0.015)), Vector((0.036, 0.036, 0.040)), m_grey, rng, subdiv=1, flatten=0.9)
        add_foliage_pad(bm, p2 + Vector((0.0, 0.0, 0.020)), Vector((0.030, 0.030, 0.032)), m_bloom, rng, subdiv=1, flatten=0.85)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 9. Harvestable Wild Cehter Thyme Bundle (cehter_thyme_bundle.glb)
# ---------------------------------------------------------------------------
def build_cehter_bundle(seed: int = 909) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("CehterThymeBundle_Mesh")
    m_stem = ensure_mat_slot(obj, "Mat_WoodStem")
    m_sage = ensure_mat_slot(obj, "Mat_FoliageThymeSage")
    m_silver = ensure_mat_slot(obj, "Mat_FoliageThymeSilver")
    m_bloom = ensure_mat_slot(obj, "Mat_ThymeBloom")
    m_twine = ensure_mat_slot(obj, "Mat_BurlapRope")

    # Sheaf of wild cehter sprigs gathered and tied with twine
    for i in range(11):
        a = (i / 11.0) * math.tau + rng.uniform(-0.2, 0.2)
        r = rng.uniform(0.03, 0.10)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        p0 = d * (r * 0.6) + Vector((0.0, 0.0, 0.0))
        p1 = d * (r * 0.35) + Vector((0.0, 0.0, 0.11))
        p2 = d * (r * 1.65) + Vector((0.0, 0.0, rng.uniform(0.28, 0.39)))
        add_branch_tube(bm, [p0, p1, p2], [0.012, 0.010, 0.006], m_stem, sides=4)
        add_foliage_pad(bm, p2 - Vector((0.0, 0.0, 0.04)), Vector((0.075, 0.070, 0.075)), rng.choice([m_sage, m_silver]), rng, subdiv=1, flatten=0.8)
        if i % 2 == 0:
            add_foliage_pad(bm, p2 + Vector((0.0, 0.0, 0.018)), Vector((0.034, 0.034, 0.036)), m_bloom, rng, subdiv=1, flatten=0.9)

    # Hemp twine wrap around waist (z = 0.11)
    ring_pts = []
    for k in range(13):
        a = (k / 12.0) * math.tau
        ring_pts.append(Vector((math.cos(a) * 0.055, math.sin(a) * 0.055, 0.11 + 0.006 * math.sin(a * 2.0))))
    add_branch_tube(bm, ring_pts, [0.014] * len(ring_pts), m_twine, sides=5, cap_end=False)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 10. Tied Dry Oak Firewood Bundle (firewood_bundle.glb)
# ---------------------------------------------------------------------------
def build_firewood_bundle(seed: int = 1010) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("firewood_bundle")
    m_dry = ensure_mat_slot(obj, "Mat_DryOakWood")
    m_bark = ensure_mat_slot(obj, "Mat_OakBarkWeathered")
    m_rope = ensure_mat_slot(obj, "Mat_BurlapRope")

    # Stacked crooked dry oak branches (oriented along X, ~0.78m long)
    offsets = [
        (0.0, 0.06, 0.052), (-0.10, 0.06, 0.046), (0.10, 0.06, 0.048),
        (-0.06, 0.14, 0.044), (0.06, 0.14, 0.045), (-0.15, 0.13, 0.038), (0.15, 0.13, 0.040),
        (0.0, 0.21, 0.044), (-0.09, 0.21, 0.038), (0.09, 0.21, 0.040),
        (0.0, 0.28, 0.038),
    ]
    for idx, (oy, oz, rad) in enumerate(offsets):
        half_l = rng.uniform(0.32, 0.40)
        pts = [
            Vector((-half_l, oy + rng.uniform(-0.02, 0.02), oz + rng.uniform(-0.01, 0.01))),
            Vector((-half_l * 0.3, oy + rng.uniform(-0.025, 0.025), oz + rng.uniform(-0.015, 0.015))),
            Vector((half_l * 0.3, oy + rng.uniform(-0.025, 0.025), oz + rng.uniform(-0.015, 0.015))),
            Vector((half_l, oy + rng.uniform(-0.02, 0.02), oz + rng.uniform(-0.01, 0.01))),
        ]
        mat_i = m_dry if idx % 2 == 0 else m_bark
        add_branch_tube(bm, pts, [rad * 0.9, rad, rad * 0.95, rad * 0.85], mat_i, sides=6, twist=0.4)

    # Two rope bindings around the bundle
    for rx in (-0.16, 0.16):
        ring_pts = []
        for k in range(15):
            a = (k / 14.0) * math.tau
            ring_pts.append(Vector((rx, math.cos(a) * 0.20, 0.16 + math.sin(a) * 0.15)))
        add_branch_tube(bm, ring_pts, [0.015] * len(ring_pts), m_rope, sides=5, cap_end=False)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 11. Village Orchard Pomegranate Tree (zagros_pomegranate_tree.glb)
# ---------------------------------------------------------------------------
def build_pomegranate_tree(seed: int = 1111) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("ZagrosPomegranateTree_Mesh")
    m_bark = ensure_mat_slot(obj, "Mat_OakBarkWeathered")
    m_olive = ensure_mat_slot(obj, "Mat_FoliageOlive")
    m_sage = ensure_mat_slot(obj, "Mat_FoliageSage")
    m_fruit = ensure_mat_slot(obj, "Mat_PomegranateFruit")

    # Multi-stemmed gnarled courtyard pomegranate trunk
    stems = [
        ([Vector((0.0, 0.0, -0.04)), Vector((0.08, 0.05, 0.55)), Vector((0.28, 0.18, 1.25)), Vector((0.55, 0.32, 1.88))], [0.13, 0.10, 0.075, 0.042]),
        ([Vector((0.0, 0.0, -0.04)), Vector((-0.09, 0.04, 0.50)), Vector((-0.34, 0.14, 1.20)), Vector((-0.62, 0.22, 1.82))], [0.12, 0.092, 0.068, 0.038]),
        ([Vector((0.0, 0.0, -0.04)), Vector((0.02, -0.10, 0.52)), Vector((0.06, -0.38, 1.18)), Vector((0.12, -0.66, 1.76))], [0.11, 0.085, 0.062, 0.035]),
    ]
    anchors = []
    for pts, rads in stems:
        add_branch_tube(bm, pts, rads, m_bark, sides=6, twist=0.7)
        anchors.append((pts[2], 0.58))
        anchors.append((pts[3], 0.72))
        # High slender arching fork
        tip = pts[3]
        top_pt = tip + Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), 0.62))
        add_branch_tube(bm, [tip, top_pt], [0.035, 0.016], m_bark, sides=5)
        anchors.append((top_pt, 0.62))

    # Airy matte dusty-olive & sage orchard canopy
    for anchor, rad in anchors:
        for _ in range(2):
            off = Vector((rng.uniform(-0.28, 0.28), rng.uniform(-0.28, 0.28), rng.uniform(-0.10, 0.20)))
            sc = Vector((rad * rng.uniform(0.75, 1.05), rad * rng.uniform(0.70, 1.0), rad * rng.uniform(0.48, 0.72)))
            add_foliage_pad(bm, anchor + off, sc, rng.choice([m_olive, m_olive, m_sage]), rng, subdiv=2, flatten=0.64)

    # 7 muted late-summer pomegranates tucked inside the canopy
    for _ in range(7):
        anchor, rad = rng.choice(anchors)
        fpos = anchor + Vector((rng.uniform(-0.42, 0.42), rng.uniform(-0.42, 0.42), rng.uniform(-0.24, 0.08)))
        add_foliage_pad(bm, fpos, Vector((0.075, 0.075, 0.080)), m_fruit, rng, subdiv=1, flatten=0.95)

    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 12. Tall Slender Valley Poplar (zagros_poplar_spindar.glb) — spîndar
# ---------------------------------------------------------------------------
def build_poplar_spindar(seed: int = 1212) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("ZagrosPoplarSpindar_Mesh")
    m_bark = ensure_mat_slot(obj, "Mat_WoodPoplarBark")
    m_olive = ensure_mat_slot(obj, "Mat_FoliagePoplarOlive")
    m_sage = ensure_mat_slot(obj, "Mat_FoliageSage")
    m_ochre = ensure_mat_slot(obj, "Mat_FoliagePoplarOchre")

    # Straight, slender pale grey trunk (~6.2m tall)
    trunk_pts = [
        Vector((0.0, 0.0, -0.06)),
        Vector((0.02, -0.01, 1.2)),
        Vector((-0.02, 0.02, 2.6)),
        Vector((0.01, 0.01, 4.1)),
        Vector((0.0, 0.0, 5.5)),
    ]
    add_branch_tube(bm, trunk_pts, [0.17, 0.135, 0.105, 0.072, 0.032], m_bark, sides=7, twist=0.25)

    # Ascending upright columnar branches & narrow vertical foliage tiers (distinct from pine/fir!)
    tiers = [
        (1.65, 0.56, 3),
        (2.45, 0.68, 4),
        (3.30, 0.72, 4),
        (4.20, 0.64, 4),
        (5.05, 0.52, 3),
        (5.78, 0.38, 2),
    ]
    mats = [m_olive, m_olive, m_sage, m_ochre]
    for z, rad, count in tiers:
        for i in range(count):
            a = (i / count) * math.tau + z * 1.1 + rng.uniform(-0.25, 0.25)
            d = Vector((math.cos(a), math.sin(a), 0.0))
            b0 = Vector((0.0, 0.0, z - 0.35))
            b1 = d * (rad * 0.55) + Vector((0.0, 0.0, z + 0.15))
            b2 = d * (rad * 0.75) + Vector((0.0, 0.0, z + 0.55))
            add_branch_tube(bm, [b0, b1, b2], [0.036, 0.022, 0.010], m_bark, sides=4)
            sc = Vector((rad * rng.uniform(0.58, 0.80), rad * rng.uniform(0.58, 0.80), rng.uniform(0.58, 0.86)))
            add_foliage_pad(bm, b2, sc, rng.choice(mats), rng, subdiv=2, flatten=0.88)

    # Rounded columnar crown tip (not a sharp conifer spire)
    add_foliage_pad(bm, Vector((0.0, 0.0, 6.18)), Vector((0.36, 0.34, 0.52)), m_ochre, rng, subdiv=2, flatten=0.90)
    return finish_mesh_obj(obj, bm)


# ---------------------------------------------------------------------------
# 13. Village Terraced Orchard Walnut/Fig Tree (zagros_orchard_walnut.glb)
# ---------------------------------------------------------------------------
def build_orchard_walnut(seed: int = 1313) -> bpy.types.Object:
    rng = random.Random(seed)
    obj, bm = create_mesh_obj("ZagrosOrchardWalnut_Mesh")
    m_bark = ensure_mat_slot(obj, "Mat_WoodBarkGrey")
    m_olive = ensure_mat_slot(obj, "Mat_FoliageOlive")
    m_sage = ensure_mat_slot(obj, "Mat_FoliageSage")
    m_russet = ensure_mat_slot(obj, "Mat_FoliageOakRusset")

    # Sturdy orchard trunk splitting at ~1.6m into broad spreading crown
    trunk_pts = [
        Vector((0.0, 0.0, -0.08)),
        Vector((0.04, -0.03, 0.58)),
        Vector((-0.03, 0.05, 1.18)),
        Vector((0.02, 0.04, 1.72)),
    ]
    add_branch_tube(bm, trunk_pts, [0.30, 0.24, 0.21, 0.17], m_bark, sides=7, twist=0.45)

    limbs = [
        (trunk_pts[3], Vector((0.92, 0.35, 0.65)), 1.65),
        (trunk_pts[3], Vector((-0.88, 0.45, 0.70)), 1.60),
        (trunk_pts[3], Vector((0.25, -0.92, 0.68)), 1.55),
        (trunk_pts[3], Vector((-0.45, -0.82, 0.72)), 1.50),
        (trunk_pts[3], Vector((0.05, 0.22, 1.00)), 1.45),
    ]
    anchors = []
    for base, dvec, length in limbs:
        d = dvec.normalized()
        p1 = base + d * (length * 0.45)
        p2 = p1 + (d + Vector((rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), 0.08))).normalized() * (length * 0.55)
        add_branch_tube(bm, [base, p1, p2], [0.11, 0.075, 0.038], m_bark, sides=6, twist=0.4)
        anchors.append((p1 + Vector((0.0, 0.0, 0.25)), 0.85))
        anchors.append((p2, 1.05))

    mats = [m_olive, m_olive, m_sage, m_russet]
    for anchor, rad in anchors:
        for _ in range(3):
            off = Vector((rng.uniform(-0.45, 0.45), rng.uniform(-0.45, 0.45), rng.uniform(-0.15, 0.32)))
            sc = Vector((rad * rng.uniform(0.72, 1.05), rad * rng.uniform(0.68, 1.0), rad * rng.uniform(0.50, 0.72)))
            add_foliage_pad(bm, anchor + off, sc, rng.choice(mats), rng, subdiv=2, flatten=0.65)

    return finish_mesh_obj(obj, bm)


ASSETS = [
    ("beru_oak.glb", build_beru_oak, (0.0, 0.0, 0.0)),
    ("zagros_oak_gnarled.glb", build_zagros_oak_gnarled, (5.5, 0.0, 0.0)),
    ("zagros_pistachio_scrub.glb", build_pistachio_scrub, (10.5, 0.0, 0.0)),
    ("zagros_juniper_ledge.glb", build_juniper_ledge, (14.5, 0.0, 0.0)),
    ("zagros_deadwood_branches.glb", build_deadwood_branches, (18.0, 0.0, 0.0)),
    ("zagros_shrub_thyme.glb", build_shrub_thyme, (0.0, 6.0, 0.0)),
    ("cozy_foliage_tuft.glb", build_dry_grass_tuft, (3.0, 6.0, 0.0)),
    ("mountain_flowers.glb", build_dry_thistle_clump, (5.5, 6.0, 0.0)),
    ("cehter_thyme_bundle.glb", build_cehter_bundle, (8.0, 6.0, 0.0)),
    ("firewood_bundle.glb", build_firewood_bundle, (10.5, 6.0, 0.0)),
    ("zagros_pomegranate_tree.glb", build_pomegranate_tree, (0.0, 12.0, 0.0)),
    ("zagros_poplar_spindar.glb", build_poplar_spindar, (5.5, 12.0, 0.0)),
    ("zagros_orchard_walnut.glb", build_orchard_walnut, (11.0, 12.0, 0.0)),
]


def main() -> None:
    os.makedirs(MODELS_DIR, exist_ok=True)
    os.makedirs(BLEND_SRC_DIR, exist_ok=True)

    # Export each asset individually at world origin
    for filename, builder, _ in ASSETS:
        reset_scene()
        builder()
        export_glb(os.path.join(MODELS_DIR, filename))

    # Build a combined gallery .blend for inspection in Blender
    reset_scene()
    for _, builder, loc in ASSETS:
        obj = builder()
        obj.location = Vector(loc)
    blend_path = os.path.join(BLEND_SRC_DIR, "zagros_vegetation_1988.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved combined source blend: {os.path.relpath(blend_path, ROOT)}")


if __name__ == "__main__":
    main()
