"""Generates and updates Iraqi Kurdistan Zagros geology 3D assets in Blender.

Models produced / updated in assets/models/:
  - zagros_mountain_peak.glb  : Broad anticlinal folded limestone ridge & stepped plateau
  - zagros_cliff_wall.glb     : Layered sedimentary limestone escarpment with angular benches & overhangs
  - limestone_rock.glb        : Blocky, angular fractured sedimentary limestone boulder & slabs
  - zagros_sikeft_cave.glb    : Dry sun-baked stratified limestone cave (preserves exact interior bounds)
  - shepherd_cairn_marker.glb : Stacked flat pale warm limestone slabs (preserves red wool rag)
  - dry_stone_wall.glb        : Pale weathered warm limestone dry-stone wall
  - stone_ruin_arch.glb       : Sun-baked limestone ruin (no lush green moss)
  - sikeft_shepherd_windbreak.glb : Pale dry limestone windbreak (no lush green moss)

Also saves the rebuilt mountain/cliff/rock sources to:
  assets/models/blend_src/zagros_variants_and_mountains.blend

Run with:
  blender.exe --background --python tools/gen_zagros_geology.py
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


# Sun-baked Iraqi Kurdistan Zagros limestone / dolomite / marl palette (sRGB -> linear)
PALETTE = {
    "Mat_LimestoneChalk": hex_to_linear("#DED5C4"),      # Chalky off-white dolomite
    "Mat_LimestoneWarmGrey": hex_to_linear("#C9C0B0"),   # Pale warm light grey limestone
    "Mat_LimestoneBuff": hex_to_linear("#C5B193"),       # Sun-baked buff / sand-tan
    "Mat_LimestoneCream": hex_to_linear("#D6C9B2"),      # Dusty cream limestone
    "Mat_LimestoneMarl": hex_to_linear("#A89275"),       # Softer pale ochre-brown marl/clay band
    "Mat_LimestoneCrevice": hex_to_linear("#8D806F"),    # Dry weathered shadow/crevice limestone
    "Mat_LimestoneScree": hex_to_linear("#B7AA96"),      # Loose talus/scree limestone
    "Mat_LimestoneLichen": hex_to_linear("#8E8A72"),     # Very sparse dry muted crevice lichen
    "Mat_LimestoneWet": hex_to_linear("#767065"),        # Darkened water-splashed limestone base
}


def make_mat(name: str, rgba: tuple, roughness: float = 0.96) -> bpy.types.Material:
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.08
    return mat


def set_mat_color(mat: bpy.types.Material, hex_str: str, roughness: float = 0.96) -> None:
    if mat is None:
        return
    mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = hex_to_linear(hex_str)
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.08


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


def value_hash(x: float, y: float, seed: int) -> float:
    n = math.sin(x * 12.9898 + y * 78.233 + seed * 37.719) * 43758.5453
    return n - math.floor(n)


def smooth_noise(x: float, y: float, seed: int) -> float:
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    a = value_hash(ix, iy, seed)
    b = value_hash(ix + 1, iy, seed)
    c = value_hash(ix, iy + 1, seed)
    d = value_hash(ix + 1, iy + 1, seed)
    return (a * (1.0 - ux) + b * ux) * (1.0 - uy) + (c * (1.0 - ux) + d * ux) * uy


def fbm(x: float, y: float, seed: int, octaves: int = 3) -> float:
    val = 0.0
    amp = 0.5
    freq = 1.0
    for o in range(octaves):
        val += amp * smooth_noise(x * freq, y * freq, seed + o * 17)
        freq *= 2.05
        amp *= 0.5
    return val


def terrace_height(h: float, steps: int, sharpness: float = 0.72) -> float:
    """Quantizes normalized height [0..1] into stepped limestone escarpments & benches."""
    s = h * steps
    idx = math.floor(s)
    frac = s - idx
    # Steep cliff riser followed by flatter gently sloping rock bench
    if frac < (1.0 - sharpness):
        t = frac / max(0.001, (1.0 - sharpness))
        # Smooth cliff riser
        eased = t * t * (3.0 - 2.0 * t) * 0.86
    else:
        t = (frac - (1.0 - sharpness)) / max(0.001, sharpness)
        # Gently sloping rock bench / marl ledge
        eased = 0.86 + t * 0.14
    return (idx + eased) / steps


def assign_strata_materials(obj: bpy.types.Object, dip_x: float = 0.08, dip_y: float = 0.04, band_h: float = 2.6, seed: int = 101) -> None:
    """Assigns horizontal / gently tilted sedimentary limestone & marl bands per face."""
    mat_names = [
        "Mat_LimestoneWarmGrey",
        "Mat_LimestoneChalk",
        "Mat_LimestoneBuff",
        "Mat_LimestoneMarl",
        "Mat_LimestoneCream",
        "Mat_LimestoneScree",
        "Mat_LimestoneCrevice",
    ]
    mats = [make_mat(n, PALETTE[n], 0.96) for n in mat_names]
    obj.data.materials.clear()
    for m in mats:
        obj.data.materials.append(m)

    # Sequence of sedimentary beds: alternating thick pale limestone, chalky dolomite, buff, and thinner marl bands
    strata_seq = [0, 2, 1, 3, 0, 4, 2, 1, 3, 4]
    max_z = max((v.co.z for v in obj.data.vertices), default=1.0)

    for poly in obj.data.polygons:
        c = poly.center
        n = poly.normal
        # Base talus/scree apron
        if c.z < max_z * 0.14 and n.z > 0.35:
            poly.material_index = 5  # Mat_LimestoneScree
            continue
        # Slanted bedding coordinate
        bed_z = c.z + c.x * dip_x + c.y * dip_y
        # Slight wavy geological fold
        bed_z += (fbm(c.x * 0.06, c.y * 0.06, seed, 2) - 0.5) * (band_h * 0.45)
        band = int(math.floor(bed_z / band_h))
        # Recessed underhangs / steep crevices get weathered dry crevice limestone
        if n.z < -0.18:
            poly.material_index = 6  # Mat_LimestoneCrevice
        else:
            poly.material_index = strata_seq[band % len(strata_seq)]


# ---------------------------------------------------------------------------
# 1. ZAGROS ANTICLINAL FOLDED MOUNTAIN RIDGE / LIMESTONE PLATEAU
#    (replaces zagros_mountain_peak.glb — NO sharp triangular Matterhorn peaks!)
# ---------------------------------------------------------------------------
def build_zagros_mountain_ridge(name: str = "zagros_mountain_peak") -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    nx, ny = 44, 26
    width = 66.0   # Long continuous folded ridge along X
    depth = 38.0   # Broad massif depth along Y
    max_h = 24.5   # Broad plateau height (not a tall narrow spire)

    verts_grid = []
    for iy in range(ny + 1):
        row = []
        v_norm = iy / ny  # 0..1
        y = (v_norm - 0.5) * depth
        # Broad anticlinal fold cross-section across Y (flat/broad-topped plateau crest)
        y_abs = abs((v_norm - 0.5) * 2.0)  # 0 at ridge spine, 1 at base
        for ix in range(nx + 1):
            u_norm = ix / nx  # 0..1
            x = (u_norm - 0.5) * width
            x_abs = abs((u_norm - 0.5) * 2.0)

            # Gentle curved ridge spine (anticlinal fold)
            spine_offset = math.sin(u_norm * math.pi * 1.4 - 0.3) * 3.2
            y_dist = abs((y - spine_offset) / (depth * 0.5))

            # Broad plateau profile: stays high across a wide top, then drops in terraced flanks
            # Along X: long continuous ridge that gently tapers only near the far ends
            x_env = 1.0 - max(0.0, (x_abs - 0.62) / 0.38) ** 1.8
            x_env = max(0.0, min(1.0, x_env))

            # Across Y: broad flat-ish / gently sloping plateau top (y_dist < 0.24), then flanks
            y_env = 1.0 - max(0.0, (y_dist - 0.20) / 0.80) ** 1.45
            y_env = max(0.0, min(1.0, y_env))

            base_profile = x_env * y_env

            # Gentle geological fold undulation along the plateau crest (never spiky)
            crest_wave = 0.84 + 0.16 * math.sin(u_norm * math.pi * 2.2 + 0.4)
            # Subtle mesa/cuesta slant across the ridge
            slant = 1.0 + 0.08 * ((v_norm - 0.5) * 2.0)

            raw_h = base_profile * crest_wave * slant

            # Macro noise for natural weathered limestone variation
            n_macro = (fbm(x * 0.07, y * 0.07, 41, 3) - 0.5) * 0.14
            raw_h = max(0.0, min(1.0, raw_h + n_macro * base_profile))

            # Prominent stepped limestone escarpments & tiered rock benches (5 strata tiers)
            # Slightly slanted strata dip along X
            dip_shift = (x / width) * 0.14
            if raw_h > 0.04:
                stepped = terrace_height(max(0.0, raw_h + dip_shift), steps=5, sharpness=0.66) - dip_shift
                h_norm = raw_h * 0.25 + max(0.0, stepped) * 0.75
            else:
                h_norm = 0.0

            # Flatten very top slightly to reinforce broad limestone plateau silhouette
            h_norm = min(h_norm, 0.90 + 0.05 * fbm(x * 0.12, y * 0.12, 77, 2))
            z = max(0.0, h_norm * max_h)
            if ix == 0 or ix == nx or iy == 0 or iy == ny:
                z = 0.0

            v = bm.verts.new((x, y, z))
            row.append(v)
        verts_grid.append(row)

    for iy in range(ny):
        for ix in range(nx):
            v00 = verts_grid[iy][ix]
            v10 = verts_grid[iy][ix + 1]
            v11 = verts_grid[iy + 1][ix + 1]
            v01 = verts_grid[iy + 1][ix]
            bm.faces.new((v00, v10, v11, v01))

    # Ensure every face on the open mountain sheet points upward (+Z)
    bm.normal_update()
    flipped = [f for f in bm.faces if f.normal.z < 0.0]
    if flipped:
        bmesh.ops.reverse_faces(bm, faces=flipped)
    bm.to_mesh(mesh)
    bm.free()

    # Flat shading accentuates angular sedimentary rock facets in pixel-art style
    for poly in mesh.polygons:
        poly.use_smooth = False

    assign_strata_materials(obj, dip_x=0.07, dip_y=0.03, band_h=3.2, seed=41)
    return obj


# ---------------------------------------------------------------------------
# 2. LAYERED SEDIMENTARY LIMESTONE CLIFF ESCARPMENT
#    (replaces zagros_cliff_wall.glb — angular stepped ledges, overhangs, talus)
# ---------------------------------------------------------------------------
def build_zagros_cliff_wall(name: str = "zagros_cliff_wall") -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    nx, nz = 32, 18
    width = 36.0
    height = 21.0
    depth = 16.0

    # Build a solid blocky escarpment with a stepped front cliff face (+Y/-Y) and flat plateau top
    # Front cliff face sits around y = -depth*0.35..+depth*0.35 with stepped horizontal strata ledges
    # and blocky vertical stress fractures.
    layers_front = []
    layers_back = []
    rng = random.Random(1988)

    # Pre-generate vertical stress-fracture block offsets along X
    block_offsets = []
    cur_off = 0.0
    for ix in range(nx + 1):
        if ix % 3 == 0:
            cur_off = rng.uniform(-1.4, 1.4)
        block_offsets.append(cur_off + rng.uniform(-0.25, 0.25))

    # Strata ledge profile across Z: alternating protruding limestone beds & recessed marl bands
    strata_protrusion = [
        2.6, 2.2, 1.7,   # Lower talus / scree base
        1.1, 1.5, 0.9,   # First limestone ledge + recessed marl
        0.5, 1.0, 0.3,   # Second stepped overhang
        -0.1, 0.5, -0.3, # Third cliff band
        -0.7, -0.2, -0.9,# Fourth strata bench
        -1.3, -1.0, -1.6,# Upper escarpment rim
        -2.2,            # Flat plateau lip
    ]

    for iz in range(nz + 1):
        v_t = iz / nz
        z_base = v_t * height
        row_f = []
        row_b = []
        for ix in range(nx + 1):
            u_t = ix / nx
            x = (u_t - 0.5) * width
            # End taper only softly so adjacent cliffs overlap into continuous escarpments
            end_fade = 1.0 - max(0.0, (abs(u_t - 0.5) * 2.0 - 0.78) / 0.22) ** 2.0
            end_fade = max(0.0, min(1.0, end_fade))

            # Gentle tilted bedding plane along X (~6 deg dip)
            dip_z = x * 0.075
            z = max(0.0, min(height, (z_base + dip_z * (1.0 - v_t * 0.35)) * (0.25 + 0.75 * end_fade)))
            if iz == 0:
                z = 0.0

            # Angular blocky protrusion for front face
            step_p = strata_protrusion[iz]
            fracture = block_offsets[ix] * (0.4 + 0.6 * (1.0 - abs(v_t - 0.5)))
            y_front = -(depth * 0.25) - step_p * end_fade - fracture * 0.65
            y_back = (depth * 0.45) + (1.0 - v_t) * 3.0 + fracture * 0.35

            row_f.append(bm.verts.new((x, y_front, z)))
            row_b.append(bm.verts.new((x, y_back, z)))
        layers_front.append(row_f)
        layers_back.append(row_b)

    # Front escarpment face
    for iz in range(nz):
        for ix in range(nx):
            bm.faces.new((
                layers_front[iz][ix],
                layers_front[iz][ix + 1],
                layers_front[iz + 1][ix + 1],
                layers_front[iz + 1][ix],
            ))
    # Back slope face
    for iz in range(nz):
        for ix in range(nx):
            bm.faces.new((
                layers_back[iz][ix + 1],
                layers_back[iz][ix],
                layers_back[iz + 1][ix],
                layers_back[iz + 1][ix + 1],
            ))
    # Broad flat-ish limestone plateau top
    for ix in range(nx):
        bm.faces.new((
            layers_front[nz][ix],
            layers_front[nz][ix + 1],
            layers_back[nz][ix + 1],
            layers_back[nz][ix],
        ))
    # Side caps
    for iz in range(nz):
        bm.faces.new((
            layers_back[iz][0],
            layers_front[iz][0],
            layers_front[iz + 1][0],
            layers_back[iz + 1][0],
        ))
        bm.faces.new((
            layers_front[iz][nx],
            layers_back[iz][nx],
            layers_back[iz + 1][nx],
            layers_front[iz + 1][nx],
        ))

    # Add scattered angular limestone talus slabs resting at the cliff base
    for i in range(9):
        tx = rng.uniform(-width * 0.42, width * 0.42)
        ty = -(depth * 0.25) - rng.uniform(2.2, 4.4)
        sx = rng.uniform(1.6, 3.4)
        sy = rng.uniform(1.2, 2.5)
        sz = rng.uniform(0.55, 1.35)
        rot = Euler((rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), rng.uniform(0, math.tau)), "XYZ")
        mat_xform = Matrix.Translation((tx, ty, sz * 0.35)) @ rot.to_matrix().to_4x4() @ Matrix.Diagonal((sx, sy, sz, 1.0))
        ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat_xform)
        # Bevel / chip vertices slightly for fractured limestone look
        for v in ret["verts"]:
            v.co.x += rng.uniform(-0.22, 0.22)
            v.co.y += rng.uniform(-0.22, 0.22)
            v.co.z = max(0.0, v.co.z + rng.uniform(-0.12, 0.12))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = False

    assign_strata_materials(obj, dip_x=0.075, dip_y=0.02, band_h=2.4, seed=202)
    return obj


# ---------------------------------------------------------------------------
# 3. BLOCKY ANGULAR SEDIMENTARY LIMESTONE BOULDER / FRACTURED SLABS
#    (replaces limestone_rock.glb — NO rounded blobby pancakes!)
# ---------------------------------------------------------------------------
def build_limestone_rock(name: str = "limestone_rock") -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    rng = random.Random(303)

    def add_fractured_slab(center: Vector, size: Vector, yaw: float, tilt: tuple) -> None:
        # Create an angular 7-to-9 sided flat-topped sedimentary limestone slab
        sides = rng.randint(6, 8)
        bottom_verts = []
        mid_verts = []
        top_verts = []
        rot = Euler((tilt[0], tilt[1], yaw), "XYZ").to_matrix()
        for i in range(sides):
            ang = (i / sides) * math.tau + rng.uniform(-0.18, 0.18)
            r_scale = rng.uniform(0.76, 1.12)
            px = math.cos(ang) * size.x * 0.5 * r_scale
            py = math.sin(ang) * size.y * 0.5 * r_scale
            # Bottom slightly wider (stable weathered base)
            vb = rot @ Vector((px * 1.08, py * 1.08, -size.z * 0.5)) + center
            # Middle bedding fracture notch
            vm_scale = rng.uniform(0.94, 1.06)
            vm = rot @ Vector((px * vm_scale, py * vm_scale, rng.uniform(-0.08, 0.08) * size.z)) + center
            # Flat/gently slanted top bedding plane
            vt = rot @ Vector((px * 0.88, py * 0.88, size.z * 0.5 + rng.uniform(-0.05, 0.05) * size.z)) + center
            vb.z = max(0.0, vb.z)
            bottom_verts.append(bm.verts.new(vb))
            mid_verts.append(bm.verts.new(vm))
            top_verts.append(bm.verts.new(vt))

        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((bottom_verts[i], bottom_verts[j], mid_verts[j], mid_verts[i]))
            bm.faces.new((mid_verts[i], mid_verts[j], top_verts[j], top_verts[i]))
        bm.faces.new(list(reversed(bottom_verts)))
        bm.faces.new(top_verts)

    # Stacked & stepped angular sedimentary limestone outcrop (~3.2 x 2.3 x 1.8m)
    add_fractured_slab(Vector((0.0, 0.0, 0.42)), Vector((3.0, 2.2, 0.86)), 0.12, (0.04, -0.03))
    add_fractured_slab(Vector((-0.15, 0.08, 1.12)), Vector((2.35, 1.75, 0.68)), -0.25, (0.05, 0.04))
    add_fractured_slab(Vector((-0.28, -0.06, 1.62)), Vector((1.45, 1.15, 0.42)), 0.38, (-0.03, 0.05))
    # Fractured talus slab resting beside the base
    add_fractured_slab(Vector((1.22, -0.58, 0.24)), Vector((1.15, 0.82, 0.48)), 0.85, (0.14, -0.10))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = False

    assign_strata_materials(obj, dip_x=0.09, dip_y=0.04, band_h=0.58, seed=303)
    return obj


# ---------------------------------------------------------------------------
# 4. UPDATE EXISTING GEOLOGY & STONE PROPS IN PLACE (preserving exact geometry)
# ---------------------------------------------------------------------------
def update_sikeft_cave() -> None:
    path = os.path.join(MODELS_DIR, "zagros_sikeft_cave.glb")
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=path)

    # Update materials to dry sun-baked Zagros limestone & marl (NO green moss, NO cool blue-slate)
    color_map = {
        "Mat_CaveLimestone": ("#CCC2B2", 0.96),  # Pale warm light grey limestone
        "Mat_CaveOchre":     ("#BEA98B", 0.95),  # Sun-baked buff / pale ochre marl
        "Mat_CaveInterior":  ("#8A7E6E", 0.97),  # Dry dusty shadowed limestone (warm undertone)
        "Mat_CaveMoss":      ("#9C8E78", 0.96),  # Dry weathered marl / dusty crevice stone (no lush moss)
    }
    for mat in bpy.data.materials:
        for prefix, (hx, rough) in color_map.items():
            if mat.name.startswith(prefix):
                if prefix == "Mat_CaveMoss":
                    # Rename so WorldStyle classifies as STONE instead of FOLIAGE
                    mat.name = "Mat_CaveMarlCrevice"
                set_mat_color(mat, hx, rough)
                break

    # Subtle horizontal bedding-plane stratification on outer cliff shell only
    # (keep interior walkable chamber radius untouched!)
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            for v in obj.data.vertices:
                # Only subtly terrace outer upper cliff facade (z > 2.2 and radius > 5.0)
                r_xy = math.hypot(v.co.x, v.co.y)
                if v.co.z > 2.2 and r_xy > 5.2:
                    strata_step = math.sin(v.co.z * 2.8 + v.co.x * 0.22) * 0.14
                    v.co.x += (v.co.x / r_xy) * strata_step
                    v.co.y += (v.co.y / r_xy) * strata_step
            obj.data.update()

    export_glb(path)


def restyle_stone_prop(filename: str, mapping: dict) -> None:
    path = os.path.join(MODELS_DIR, filename)
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=path)
    for mat in bpy.data.materials:
        for prefix, spec in mapping.items():
            if mat.name.startswith(prefix):
                new_name, hx, rough = spec
                if new_name:
                    mat.name = new_name
                set_mat_color(mat, hx, rough)
                break
    export_glb(path)


def _add_stepping_slab(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    top_z: float,
    bot_z: float,
    rx: float,
    ry: float,
    yaw_deg: float,
    top_mat_idx: int,
    wet_mat_idx: int,
    rng: random.Random,
    water_z: float = -0.67,
) -> None:
    """Create a flat-topped, water-worn stratified Zagros limestone stepping boulder.

    Blender coordinates: X = across river, Y = along river (-Godot Z), Z = up (Godot Y).
    """
    sides = rng.randint(8, 11)
    yaw = math.radians(yaw_deg)
    cos_y, sin_y = math.cos(yaw), math.sin(yaw)

    def to_world(lx: float, ly: float, lz: float) -> Vector:
        wx = cx + lx * cos_y - ly * sin_y
        wy = cy + lx * sin_y + ly * cos_y
        return Vector((wx, wy, lz))

    # Build 4 vertical rings: flat inner top, bevelled rim, mid-waterline shoulder, broad buried base
    rings_def = [
        (0.78, top_z),                          # inner flat walkable crown
        (1.00, top_z - rng.uniform(0.05, 0.08)), # chipped upper bevel rim
        (1.09, min(top_z - 0.16, water_z + 0.03)),  # waterline shoulder
        (1.22, bot_z),                          # broad riverbed anchor
    ]

    angles = []
    radii = []
    phase = rng.uniform(0.0, math.tau)
    for i in range(sides):
        a = phase + math.tau * (i + rng.uniform(-0.22, 0.22)) / sides
        r = rng.uniform(0.84, 1.06)
        angles.append(a)
        radii.append(r)

    ring_verts = []
    for r_idx, (scale_xy, z_base) in enumerate(rings_def):
        ring = []
        for i in range(sides):
            jitter_r = 1.0 if r_idx == 0 else rng.uniform(0.95, 1.05)
            lx = math.cos(angles[i]) * rx * radii[i] * scale_xy * jitter_r
            ly = math.sin(angles[i]) * ry * radii[i] * scale_xy * jitter_r
            z_jit = rng.uniform(-0.010, 0.010) if r_idx == 0 else rng.uniform(-0.025, 0.025)
            ring.append(bm.verts.new(to_world(lx, ly, z_base + z_jit)))
        ring_verts.append(ring)

    # Flat top center vertex
    v_top = bm.verts.new(to_world(0.0, 0.0, top_z + rng.uniform(0.004, 0.012)))
    for i in range(sides):
        j = (i + 1) % sides
        f = bm.faces.new((v_top, ring_verts[0][i], ring_verts[0][j]))
        f.material_index = top_mat_idx

    # Connect rings top -> bottom
    for r_idx in range(len(ring_verts) - 1):
        upper = ring_verts[r_idx]
        lower = ring_verts[r_idx + 1]
        for i in range(sides):
            j = (i + 1) % sides
            f = bm.faces.new((upper[i], lower[i], lower[j], upper[j]))
            avg_z = (upper[i].co.z + lower[i].co.z) * 0.5
            f.material_index = wet_mat_idx if avg_z < (water_z + 0.08) else top_mat_idx


def build_river_stepping_stones(name: str = "river_stepping_stones") -> bpy.types.Object:
    """Natural Zagros limestone stepping-stone ford across the Chapter 1 mountain river.

    Origin sits at (river_x = -12.6, y = 0.0, z = 1.5) in Godot world space.
    Water surface at z = 1.5 is y = -0.67; riverbed is y = -1.25.
    """
    rng = random.Random(198809)
    bm = bmesh.new()

    mats = [
        make_mat("Mat_LimestoneWarmGrey", PALETTE["Mat_LimestoneWarmGrey"], 0.95),
        make_mat("Mat_LimestoneChalk", PALETTE["Mat_LimestoneChalk"], 0.95),
        make_mat("Mat_LimestoneBuff", PALETTE["Mat_LimestoneBuff"], 0.95),
        make_mat("Mat_LimestoneCream", PALETTE["Mat_LimestoneCream"], 0.95),
        make_mat("Mat_LimestoneWet", PALETTE["Mat_LimestoneWet"], 0.68),
    ]
    wet_idx = 4

    # Main walkable stepping stones from west bank (x = -3.45) to east bank (x = +3.48)
    # Format: (x, godot_z, top_y, rx, rz, yaw_deg, mat_idx)
    # Note: Blender Y = -godot_z
    main_stones = [
        (-3.48,  0.05, -0.18, 0.56, 0.62,  14.0, 2),  # West upper bank threshold slab
        (-2.54, -0.14, -0.36, 0.46, 0.54, -18.0, 0),  # West bank-edge step
        (-1.62,  0.15, -0.48, 0.42, 0.50,  22.0, 1),  # Water stone 1 (west)
        (-0.76, -0.16, -0.49, 0.41, 0.48, -28.0, 3),  # Water stone 2 (west-mid)
        ( 0.10,  0.12, -0.48, 0.45, 0.52,   8.0, 0),  # Water stone 3 (broad central boulder)
        ( 0.96, -0.14, -0.49, 0.41, 0.48,  34.0, 1),  # Water stone 4 (east-mid)
        ( 1.78,  0.14, -0.47, 0.43, 0.50, -16.0, 2),  # Water stone 5 (east)
        ( 2.64, -0.09, -0.35, 0.47, 0.55,  19.0, 0),  # East bank-edge step
        ( 3.52,  0.04, -0.16, 0.56, 0.62, -11.0, 3),  # East upper bank threshold slab
    ]

    for (sx, gz, top_y, rx, rz, yaw, m_idx) in main_stones:
        _add_stepping_slab(
            bm,
            cx=sx,
            cy=-gz,
            top_z=top_y,
            bot_z=-1.40,
            rx=rx,
            ry=rz,
            yaw_deg=yaw,
            top_mat_idx=m_idx,
            wet_mat_idx=wet_idx,
            rng=rng,
        )

    # Secondary half-submerged flank boulders & bank anchor cobbles (visual grounding in the current)
    flank_stones = [
        (-2.98,  0.66, -0.34, 0.34, 0.30,  42.0, 0),
        (-2.12, -0.78, -0.54, 0.38, 0.32, -31.0, 2),
        (-1.18,  0.76, -0.57, 0.35, 0.28,  17.0, 1),
        (-0.28, -0.82, -0.59, 0.34, 0.30,  52.0, 0),
        ( 0.58,  0.80, -0.58, 0.38, 0.31, -24.0, 3),
        ( 1.44, -0.76, -0.56, 0.33, 0.29,  38.0, 1),
        ( 2.26,  0.72, -0.46, 0.36, 0.32, -45.0, 2),
        ( 3.08, -0.64, -0.28, 0.35, 0.30,  26.0, 0),
        # Low nearly-submerged current breakers slightly upstream/downstream
        (-0.82,  1.08, -0.63, 0.28, 0.24,  12.0, 4),
        ( 0.92, -1.06, -0.62, 0.30, 0.25, -19.0, 4),
        (-1.95,  0.96, -0.61, 0.26, 0.24,  63.0, 4),
        ( 1.96, -0.98, -0.61, 0.27, 0.24, -55.0, 4),
    ]

    for (sx, gz, top_y, rx, rz, yaw, m_idx) in flank_stones:
        _add_stepping_slab(
            bm,
            cx=sx,
            cy=-gz,
            top_z=top_y,
            bot_z=-1.40,
            rx=rx,
            ry=rz,
            yaw_deg=yaw,
            top_mat_idx=m_idx,
            wet_mat_idx=wet_idx,
            rng=rng,
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()

    for m in mats:
        mesh.materials.append(m)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def main() -> None:
    import sys
    os.makedirs(BLEND_SRC_DIR, exist_ok=True)

    if "--only-stepping-stones" in sys.argv:
        reset_scene()
        build_river_stepping_stones("river_stepping_stones")
        export_glb(os.path.join(MODELS_DIR, "river_stepping_stones.glb"))
        return

    # 1. Mountain ridge
    reset_scene()
    build_zagros_mountain_ridge("zagros_mountain_peak")
    export_glb(os.path.join(MODELS_DIR, "zagros_mountain_peak.glb"))

    # 2. Cliff escarpment
    reset_scene()
    build_zagros_cliff_wall("zagros_cliff_wall")
    export_glb(os.path.join(MODELS_DIR, "zagros_cliff_wall.glb"))

    # 3. Limestone boulder / slabs
    reset_scene()
    build_limestone_rock("limestone_rock")
    export_glb(os.path.join(MODELS_DIR, "limestone_rock.glb"))

    # 3b. River stepping stones crossing
    reset_scene()
    build_river_stepping_stones("river_stepping_stones")
    export_glb(os.path.join(MODELS_DIR, "river_stepping_stones.glb"))

    # Save combined .blend source for mountains, cliffs, and rocks
    reset_scene()
    mtn = build_zagros_mountain_ridge("zagros_mountain_peak")
    mtn.location = (0.0, 0.0, 0.0)
    cliff = build_zagros_cliff_wall("zagros_cliff_wall")
    cliff.location = (60.0, 0.0, 0.0)
    rock = build_limestone_rock("limestone_rock")
    rock.location = (-45.0, 0.0, 0.0)
    blend_out = os.path.join(BLEND_SRC_DIR, "zagros_variants_and_mountains.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_out)
    print(f"Saved {os.path.relpath(blend_out, ROOT)}")

    # 4. Update Şikeft cave
    update_sikeft_cave()

    # 5. Restyle cairn, dry stone wall, stone ruin arch, and windbreak to warm dry Zagros limestone
    restyle_stone_prop("shepherd_cairn_marker.glb", {
        "Mat_CairnStone1": (None, "#D4CBB9", 0.96),
        "Mat_CairnStone2": (None, "#BEB39F", 0.96),
        "Mat_CairnStone3": (None, "#CBB99B", 0.95),
    })
    restyle_stone_prop("dry_stone_wall.glb", {
        "Mat_LimestoneDark": (None, "#A59886", 0.96),
        "Mat_Limestone":     (None, "#C8BEB0", 0.96),
    })
    restyle_stone_prop("stone_ruin_arch.glb", {
        "Mat_Limestone":     (None, "#CCC3B4", 0.96),
        "Mat_LimestoneWarm": (None, "#C8B69A", 0.95),
        "Mat_LimestoneDark": (None, "#A29583", 0.96),
        "Mat_MossMuted":     ("Mat_LimestoneLichen", "#948F78", 0.96),
    })
    restyle_stone_prop("sikeft_shepherd_windbreak.glb", {
        "Mat_WallStone1": (None, "#C8BFB0", 0.96),
        "Mat_WallStone2": (None, "#B2A592", 0.96),
        "Mat_WallStone3": (None, "#CEBEA4", 0.95),
        "Mat_WallMoss":   ("Mat_WallStoneLichen", "#938E77", 0.96),
    })


if __name__ == "__main__":
    main()
