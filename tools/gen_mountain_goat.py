"""Generates an articulated stylized Kurdish mountain goat (bizin) 3D asset in Blender.

Model produced in assets/models/:
  - kurdish_mountain_goat.glb : Low-poly sculpted mountain goat with articulated pivots
    (Body, NeckPivot, HeadPivot, EarL, EarR, TailPivot, LegFL, LegFR, LegBL, LegBR),
    swept-back curved horns, chin beard, angled hind hocks, and shaggy coat silhouette.

Also saves source blend file to:
  assets/models/blend_src/kurdish_mountain_goat.blend

Run with:
  blender --background --python tools/gen_mountain_goat.py
"""

import math
import os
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
    return (
        srgb_to_linear(int(h[0:2], 16) / 255.0),
        srgb_to_linear(int(h[2:4], 16) / 255.0),
        srgb_to_linear(int(h[4:6], 16) / 255.0),
        1.0,
    )


def make_mat(name: str, hex_str: str, roughness: float = 0.92) -> bpy.types.Material:
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = hex_to_linear(hex_str)
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.08
    return mat


def create_mesh_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, parent=None, loc=(0.0, 0.0, 0.0)) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = loc
    if parent is not None:
        obj.parent = parent
    return obj


def create_empty(name: str, parent=None, loc=(0.0, 0.0, 0.0)) -> bpy.types.Object:
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    if parent is not None:
        obj.parent = parent
    return obj


def add_lofted_tube(bm: bmesh.types.BMesh, rings: list, cap_start: bool = True, cap_end: bool = True) -> None:
    """Builds a faceted organic tube from a list of (center_vec, rx, ry, rot_euler) ring specs.
    Each ring is an 8-sided cross-section aligned around its local Z axis."""
    sides = 8
    vert_rings = []
    for center, rx, ry, rot in rings:
        mat_r = rot.to_matrix()
        ring = []
        for i in range(sides):
            ang = (i / sides) * math.tau + math.pi / sides
            p_local = Vector((math.cos(ang) * rx, math.sin(ang) * ry, 0.0))
            v = bm.verts.new(center + mat_r @ p_local)
            ring.append(v)
        vert_rings.append(ring)

    for r_idx in range(len(vert_rings) - 1):
        r0 = vert_rings[r_idx]
        r1 = vert_rings[r_idx + 1]
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    if cap_start and vert_rings:
        bm.faces.new(list(reversed(vert_rings[0])))
    if cap_end and vert_rings:
        bm.faces.new(vert_rings[-1])


def add_profile_along_y(bm: bmesh.types.BMesh, sections: list, sides: int = 8) -> None:
    """Lofts cross-sections along Blender +Y (forward in Godot -Z):
    each section is (y, z_center, half_w, half_h, top_pinch, bottom_drop)."""
    vert_rings = []
    for y, zc, hw, hh, top_pinch, bot_drop in sections:
        ring = []
        for i in range(sides):
            ang = (i / sides) * math.tau + math.pi / sides
            cx = math.cos(ang)
            cz = math.sin(ang)
            px = cx * hw * (1.0 - top_pinch * max(0.0, cz))
            pz = zc + cz * hh - (bot_drop if cz < -0.25 else 0.0)
            ring.append(bm.verts.new((px, y, pz)))
        vert_rings.append(ring)

    for idx in range(len(vert_rings) - 1):
        r0 = vert_rings[idx]
        r1 = vert_rings[idx + 1]
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    bm.faces.new(list(reversed(vert_rings[0])))
    bm.faces.new(vert_rings[-1])


def build_goat() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Material names are clean so MountainGoat can recolor coat/belly/horn/hoof per animal,
    # and WorldStyle.stylize_character adds subtle rim lighting.
    mat_coat = make_mat("Mat_GoatCoat", "#3B3430", 0.94)
    mat_belly = make_mat("Mat_GoatBelly", "#C6BA9F", 0.94)
    mat_horn = make_mat("Mat_GoatHorn", "#B8A88C", 0.86)
    mat_hoof = make_mat("Mat_GoatHoof", "#23201E", 0.78)
    mat_eye = make_mat("Mat_GoatEye", "#181614", 0.30)

    root = create_empty("GoatRoot", loc=(0.0, 0.0, 0.0))

    # --- 1. BODY (center at z = 0.56 m; Blender +Y = forward = Godot -Z) ---
    body_pivot = create_empty("Body", parent=root, loc=(0.0, 0.0, 0.56))

    bm_body = bmesh.new()
    # Sculpted lean mountain-goat torso with pronounced shoulders/withers, slight rib swell,
    # sloped rump, and shaggy lower coat skirt.
    add_profile_along_y(bm_body, [
        (-0.42, -0.02, 0.055, 0.075, 0.25, 0.00),  # Rump end
        (-0.34,  0.01, 0.125, 0.135, 0.22, 0.01),  # Haunch
        (-0.18,  0.00, 0.140, 0.155, 0.18, 0.03),  # Flank / belly
        ( 0.02,  0.00, 0.152, 0.168, 0.16, 0.04),  # Barrel ribs
        ( 0.22,  0.03, 0.145, 0.172, 0.22, 0.04),  # Deep chest & withers
        ( 0.36,  0.02, 0.112, 0.135, 0.20, 0.02),  # Brisket front
        ( 0.42,  0.01, 0.055, 0.072, 0.18, 0.00),  # Front tip
    ], sides=8)
    create_mesh_obj("BodyMesh", bm_body, mat_coat, parent=body_pivot)

    # Lighter shaggy underside / chest patch
    bm_belly = bmesh.new()
    add_profile_along_y(bm_belly, [
        (-0.24, -0.11, 0.070, 0.055, 0.10, 0.01),
        (-0.04, -0.13, 0.105, 0.068, 0.10, 0.02),
        ( 0.18, -0.11, 0.102, 0.072, 0.10, 0.02),
        ( 0.33, -0.05, 0.072, 0.062, 0.10, 0.00),
    ], sides=6)
    create_mesh_obj("BellyPatch", bm_belly, mat_belly, parent=body_pivot)

    # --- 2. NECK PIVOT (at front withers/chest: local (0, +0.29, +0.08)) ---
    neck_pivot = create_empty("NeckPivot", parent=body_pivot, loc=(0.0, 0.29, 0.08))

    bm_neck = bmesh.new()
    # Neck rises forward (+Y) and upward (+Z) from (0,0,0) to HeadPivot at (0, 0.21, 0.26)
    add_lofted_tube(bm_neck, [
        (Vector((0.0, -0.05, -0.04)), 0.102, 0.125, Euler((math.radians(-42), 0, 0), "XYZ")),
        (Vector((0.0,  0.05,  0.07)), 0.082, 0.100, Euler((math.radians(-46), 0, 0), "XYZ")),
        (Vector((0.0,  0.14,  0.17)), 0.068, 0.082, Euler((math.radians(-50), 0, 0), "XYZ")),
        (Vector((0.0,  0.21,  0.28)), 0.060, 0.072, Euler((math.radians(-54), 0, 0), "XYZ")),
    ])
    create_mesh_obj("NeckMesh", bm_neck, mat_coat, parent=neck_pivot)

    # --- 3. HEAD PIVOT (at top of neck) ---
    head_pivot = create_empty("HeadPivot", parent=neck_pivot, loc=(0.0, 0.21, 0.26))

    bm_head = bmesh.new()
    # Wedge-shaped goat skull & tapered muzzle pointing forward (+Y) and slightly downward (-Z)
    add_profile_along_y(bm_head, [
        (-0.07,  0.02, 0.054, 0.058, 0.15, 0.01),  # Back of skull / poll
        ( 0.02,  0.03, 0.070, 0.074, 0.18, 0.02),  # Brow / jaw cheek
        ( 0.11, -0.01, 0.056, 0.056, 0.18, 0.00),  # Bridge of nose
        ( 0.20, -0.05, 0.038, 0.040, 0.12, 0.00),  # Muzzle
        ( 0.25, -0.07, 0.026, 0.028, 0.10, 0.00),  # Nose tip
    ], sides=6)
    create_mesh_obj("HeadMesh", bm_head, mat_coat, parent=head_pivot)

    # Pale muzzle / nose bridge highlight for clear face readability in twilight
    bm_face = bmesh.new()
    add_profile_along_y(bm_face, [
        (0.11, -0.022, 0.044, 0.034, 0.10, 0.00),
        (0.20, -0.054, 0.034, 0.030, 0.10, 0.00),
        (0.255, -0.072, 0.024, 0.024, 0.10, 0.00),
    ], sides=6)
    create_mesh_obj("MuzzleMesh", bm_face, mat_belly, parent=head_pivot)

    # Dark nose pad
    bm_nose = bmesh.new()
    bmesh.ops.create_icosphere(bm_nose, subdivisions=1, radius=0.022,
                               matrix=Matrix.Translation((0.0, 0.255, -0.072)) @ Matrix.Diagonal((1.1, 0.7, 0.8, 1.0)))
    create_mesh_obj("NosePad", bm_nose, mat_hoof, parent=head_pivot)

    # Characteristic Kurdish goat chin beard (rihê bizinê) tucked cleanly under the jaw
    bm_beard = bmesh.new()
    add_lofted_tube(bm_beard, [
        (Vector((0.0, 0.145, -0.055)), 0.022, 0.028, Euler((math.radians(8), 0, 0), "XYZ")),
        (Vector((0.0, 0.155, -0.100)), 0.016, 0.018, Euler((math.radians(12), 0, 0), "XYZ")),
        (Vector((0.0, 0.165, -0.142)), 0.006, 0.007, Euler((math.radians(16), 0, 0), "XYZ")),
    ])
    create_mesh_obj("GoatBeard", bm_beard, mat_coat, parent=head_pivot)

    # Eyes (left and right)
    for side_name, sx in [("EyeL", -0.056), ("EyeR", 0.056)]:
        bm_e = bmesh.new()
        bmesh.ops.create_icosphere(bm_e, subdivisions=1, radius=0.015,
                                   matrix=Matrix.Translation((sx, 0.075, 0.022)))
        create_mesh_obj(side_name, bm_e, mat_eye, parent=head_pivot)

    # Swept-back curved scimitar mountain goat horns (distinctive Zagros silhouette!)
    for side_name, sx in [("HornL", -1.0), ("HornR", 1.0)]:
        bm_h = bmesh.new()
        add_lofted_tube(bm_h, [
            (Vector((sx * 0.028,  0.025, 0.082)), 0.021, 0.026, Euler((math.radians(22), sx * math.radians(14), 0), "XYZ")),
            (Vector((sx * 0.052, -0.020, 0.155)), 0.018, 0.021, Euler((math.radians(48), sx * math.radians(22), 0), "XYZ")),
            (Vector((sx * 0.078, -0.095, 0.210)), 0.014, 0.016, Euler((math.radians(74), sx * math.radians(26), 0), "XYZ")),
            (Vector((sx * 0.098, -0.180, 0.228)), 0.009, 0.010, Euler((math.radians(98), sx * math.radians(28), 0), "XYZ")),
            (Vector((sx * 0.112, -0.245, 0.212)), 0.004, 0.004, Euler((math.radians(114), sx * math.radians(30), 0), "XYZ")),
        ])
        create_mesh_obj(side_name, bm_h, mat_horn, parent=head_pivot)

    # Medium-long expressive Kurdish goat ears (pivoted so they flick independently!)
    for side_name, sx in [("EarL", -1.0), ("EarR", 1.0)]:
        ear_pivot = create_empty(side_name, parent=head_pivot, loc=(sx * 0.056, -0.005, 0.052))
        bm_ear = bmesh.new()
        add_lofted_tube(bm_ear, [
            (Vector((0.0, 0.0, 0.0)),           0.016, 0.010, Euler((0, sx * math.radians(108), 0), "XYZ")),
            (Vector((sx * 0.065, 0.010, -0.022)), 0.026, 0.011, Euler((0, sx * math.radians(114), 0), "XYZ")),
            (Vector((sx * 0.125, 0.018, -0.052)), 0.019, 0.009, Euler((0, sx * math.radians(122), 0), "XYZ")),
            (Vector((sx * 0.158, 0.022, -0.072)), 0.007, 0.005, Euler((0, sx * math.radians(126), 0), "XYZ")),
        ])
        create_mesh_obj(side_name + "Mesh", bm_ear, mat_coat, parent=ear_pivot)

    # --- 4. SHORT UPTURNED GOAT TAIL ---
    tail_pivot = create_empty("TailPivot", parent=body_pivot, loc=(0.0, -0.39, 0.05))
    bm_tail = bmesh.new()
    add_lofted_tube(bm_tail, [
        (Vector((0.0,  0.00, 0.00)), 0.030, 0.024, Euler((math.radians(52), 0, 0), "XYZ")),
        (Vector((0.0, -0.06, 0.06)), 0.026, 0.018, Euler((math.radians(40), 0, 0), "XYZ")),
        (Vector((0.0, -0.10, 0.12)), 0.010, 0.008, Euler((math.radians(32), 0, 0), "XYZ")),
    ])
    create_mesh_obj("TailMesh", bm_tail, mat_coat, parent=tail_pivot)

    # --- 5. FOUR ARTICULATED LEGS (resting cleanly at z = 0.0 in world space) ---
    # Front legs: straight athletic mountain-goat forelimbs tucked cleanly into shoulders
    for name, sx in [("LegFL", -0.094), ("LegFR", 0.094)]:
        leg_pivot = create_empty(name, parent=body_pivot, loc=(sx, 0.24, -0.06))
        # Pivot is at world z = 0.50; ground is local z = -0.50
        bm_leg = bmesh.new()
        add_lofted_tube(bm_leg, [
            (Vector((-sx * 0.18,  0.01,  0.06)), 0.044, 0.054, Euler((0, 0, 0), "XYZ")),
            (Vector((0.0,  0.00, -0.08)), 0.045, 0.052, Euler((0, 0, 0), "XYZ")),
            (Vector((0.0,  0.00, -0.18)), 0.036, 0.042, Euler((0, 0, 0), "XYZ")),
            (Vector((0.0, -0.01, -0.28)), 0.027, 0.031, Euler((0, 0, 0), "XYZ")),  # Knee
            (Vector((0.0, -0.01, -0.44)), 0.023, 0.025, Euler((0, 0, 0), "XYZ")),  # Fetlock
        ])
        create_mesh_obj(name + "Mesh", bm_leg, mat_coat, parent=leg_pivot)

        bm_hf = bmesh.new()
        add_lofted_tube(bm_hf, [
            (Vector((0.0, -0.01, -0.43)), 0.024, 0.026, Euler((0, 0, 0), "XYZ")),
            (Vector((0.0,  0.00, -0.50)), 0.028, 0.034, Euler((0, 0, 0), "XYZ")),
        ])
        create_mesh_obj(name + "Hoof", bm_hf, mat_hoof, parent=leg_pivot)

    # Hind legs: distinct angled mountain-goat thigh + hock bend tucked smoothly into haunch
    for name, sx in [("LegBL", -0.098), ("LegBR", 0.098)]:
        leg_pivot = create_empty(name, parent=body_pivot, loc=(sx, -0.27, -0.04))
        # Pivot is at world z = 0.52; ground is local z = -0.52
        bm_leg = bmesh.new()
        add_lofted_tube(bm_leg, [
            (Vector((-sx * 0.18,  0.02,  0.07)), 0.048, 0.064, Euler((0, 0, 0), "XYZ")),
            (Vector((0.0,  0.02, -0.05)), 0.054, 0.068, Euler((0, 0, 0), "XYZ")),  # Thigh
            (Vector((0.0,  0.04, -0.16)), 0.040, 0.050, Euler((0, 0, 0), "XYZ")),  # Stifle
            (Vector((0.0, -0.05, -0.28)), 0.027, 0.035, Euler((0, 0, 0), "XYZ")),  # Hock back
            (Vector((0.0, -0.03, -0.46)), 0.023, 0.026, Euler((0, 0, 0), "XYZ")),  # Lower shin
        ])
        create_mesh_obj(name + "Mesh", bm_leg, mat_coat, parent=leg_pivot)

        bm_hf = bmesh.new()
        add_lofted_tube(bm_hf, [
            (Vector((0.0, -0.03, -0.45)), 0.024, 0.027, Euler((0, 0, 0), "XYZ")),
            (Vector((0.0, -0.02, -0.52)), 0.028, 0.035, Euler((0, 0, 0), "XYZ")),
        ])
        create_mesh_obj(name + "Hoof", bm_hf, mat_hoof, parent=leg_pivot)

    os.makedirs(BLEND_SRC_DIR, exist_ok=True)
    blend_path = os.path.join(BLEND_SRC_DIR, "kurdish_mountain_goat.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved {os.path.relpath(blend_path, ROOT)}")

    glb_path = os.path.join(MODELS_DIR, "kurdish_mountain_goat.glb")
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=False,  # Keep pivot hierarchy intact for procedural animation!
        export_yup=True,
    )
    print(f"Exported {os.path.relpath(glb_path, ROOT)}")


if __name__ == "__main__":
    build_goat()
