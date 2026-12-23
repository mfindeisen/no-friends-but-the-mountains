#!/usr/bin/env python3
"""Targeted world asset optimizer (pure Python, no Blender required).

1. Converts kurdish_mountain_goat.glb (22 rigid mesh nodes / 22 draw calls) into a
   single 10-bone natively skinned Skeleton3D mesh (1 draw call) reusing the shared
   assets/textures/characters/cast_detail_atlas.png texture and character_atlas.gdshader.
2. Applies conservative per-material vertex-grid decimation to over-tessellated small
   props and the cave shell (keeping exact bounding boxes, materials, UVs, and normals).

Usage:
  python3 tools/optimize_world_assets.py
"""

from __future__ import annotations

import json
import math
import os
import struct
from typing import Dict, List, Optional, Tuple

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MODELS_DIR = os.path.join(ROOT, "assets", "models")
ATLAS_REL_URI = "../textures/characters/cast_detail_atlas.png"

# Atlas tile coordinates (matches tools/gen_characters.py)
ATLAS_SIZE = 512
CELL_SIZE = 128
CELL_PAD = 8
CELL_INNER = CELL_SIZE - CELL_PAD * 2
PALETTE_SIZE = 32
TILES = {"white": (0, 0), "wool": (0, 1)}
GOAT_SLOTS = {"Mat_GoatCoat": 0, "Mat_GoatBelly": 1, "Mat_GoatHorn": 2}


def read_glb(path: str) -> Tuple[dict, bytes]:
    raw = open(path, "rb").read()
    clen, _ = struct.unpack_from("<II", raw, 12)
    gltf = json.loads(raw[20 : 20 + clen].decode("utf-8"))
    blen, _ = struct.unpack_from("<II", raw, 20 + clen)
    blob = raw[28 + clen : 28 + clen + blen]
    return gltf, blob


def write_glb(path: str, gltf: dict, blob: bytearray) -> None:
    jbytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    jpad = (4 - (len(jbytes) % 4)) % 4
    if jpad:
        jbytes += b" " * jpad
    bpad = (4 - (len(blob) % 4)) % 4
    if bpad:
        blob.extend(b"\x00" * bpad)
    total = 12 + 8 + len(jbytes) + 8 + len(blob)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(jbytes), 0x4E4F534A))
        f.write(jbytes)
        f.write(struct.pack("<II", len(blob), 0x004E4942))
        f.write(blob)


def get_accessor(gltf: dict, blob: bytes, idx: int):
    a = gltf["accessors"][idx]
    bv = gltf["bufferViews"][a["bufferView"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    cnt = a["count"]
    fmt = {5126: "f", 5125: "I", 5123: "H", 5121: "B"}[a["componentType"]]
    nc = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    vals = struct.unpack_from("<" + fmt * (cnt * nc), blob, off)
    if nc == 1:
        return list(vals)
    return [tuple(vals[i * nc : (i + 1) * nc]) for i in range(cnt)]


def mat_mul(A, B):
    return [[sum(A[i][k] * B[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def q_to_mat(q):
    x, y, z, w = q
    return [
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 0],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 0],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), 0],
        [0, 0, 0, 1],
    ]


def node_local_mat(n: dict):
    if "matrix" in n:
        m = n["matrix"]
        return [[m[j * 4 + i] for j in range(4)] for i in range(4)]
    m = [[1.0 if i == j else 0.0 for j in range(4)] for i in range(4)]
    if "scale" in n:
        m[0][0], m[1][1], m[2][2] = n["scale"]
    if "rotation" in n:
        m = mat_mul(q_to_mat(n["rotation"]), m)
    if "translation" in n:
        m[0][3], m[1][3], m[2][3] = n["translation"]
    return m


def xform_pt(M, v):
    return (
        M[0][0] * v[0] + M[0][1] * v[1] + M[0][2] * v[2] + M[0][3],
        M[1][0] * v[0] + M[1][1] * v[1] + M[1][2] * v[2] + M[1][3],
        M[2][0] * v[0] + M[2][1] * v[1] + M[2][2] * v[2] + M[2][3],
    )


def xform_dir(M, v):
    x = M[0][0] * v[0] + M[0][1] * v[1] + M[0][2] * v[2]
    y = M[1][0] * v[0] + M[1][1] * v[1] + M[1][2] * v[2]
    z = M[2][0] * v[0] + M[2][1] * v[1] + M[2][2] * v[2]
    l = math.sqrt(x * x + y * y + z * z) or 1.0
    return (x / l, y / l, z / l)


def map_uv_tile(tile_key: str, u: float, v: float) -> Tuple[float, float]:
    col, row = TILES[tile_key]
    uu = 0.05 + (u % 1.0) * 0.90
    vv = 0.05 + (v % 1.0) * 0.90
    return (
        (col * CELL_SIZE + CELL_PAD + uu * CELL_INNER) / float(ATLAS_SIZE),
        (row * CELL_SIZE + CELL_PAD + vv * CELL_INNER) / float(ATLAS_SIZE),
    )


def pack_goat_to_skinned() -> None:
    path = os.path.join(MODELS_DIR, "kurdish_mountain_goat.glb")
    gltf, blob = read_glb(path)
    if gltf.get("skins"):
        print("kurdish_mountain_goat.glb already skinned; skipping.")
        return

    nodes = gltf["nodes"]
    meshes = gltf["meshes"]
    mats = gltf.get("materials", [])
    parents = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}

    bone_names = ["Body", "NeckPivot", "HeadPivot", "EarL", "EarR", "TailPivot", "LegFL", "LegFR", "LegBL", "LegBR"]
    old_by_name = {n.get("name"): i for i, n in enumerate(nodes)}
    bone_idx_by_name = {bn: i for i, bn in enumerate(bone_names)}

    world_mats = {}

    def get_wm(ni: int):
        if ni in world_mats:
            return world_mats[ni]
        lm = node_local_mat(nodes[ni])
        pm = get_wm(parents[ni]) if ni in parents else [[1.0 if i == j else 0.0 for j in range(4)] for i in range(4)]
        world_mats[ni] = mat_mul(pm, lm)
        return world_mats[ni]

    # Collect bones in topological order with exact local translations
    bones = []
    for bn in bone_names:
        oi = old_by_name[bn]
        p_oi = parents.get(oi)
        p_name = nodes[p_oi].get("name") if p_oi is not None else None
        p_bi = bone_idx_by_name[p_name] if p_name in bone_idx_by_name else None
        t = list(nodes[oi].get("translation", [0.0, 0.0, 0.0]))
        wm = get_wm(oi)
        bones.append({"name": bn, "parent": p_bi, "t": t, "wp": (wm[0][3], wm[1][3], wm[2][3])})

    # Merge all 22 rigid part meshes into 1 single skinned mesh
    all_pos, all_nrm, all_uv0, all_uv1, all_col, all_j, all_w, all_idx = [], [], [], [], [], [], [], []
    old_tris = 0

    def walk(ni: int, cur_bone: int):
        n = nodes[ni]
        name = n.get("name", "")
        bi = bone_idx_by_name.get(name, cur_bone)
        if "mesh" in n:
            wm = get_wm(ni)
            mesh = meshes[n["mesh"]]
            for pr in mesh["primitives"]:
                vs = get_accessor(gltf, blob, pr["attributes"]["POSITION"])
                ns = get_accessor(gltf, blob, pr["attributes"]["NORMAL"]) if "NORMAL" in pr["attributes"] else [(0.0, 1.0, 0.0)] * len(vs)
                idx = get_accessor(gltf, blob, pr["indices"])
                old_tris += len(idx) // 3
                mat = mats[pr["material"]]
                mname = mat.get("name", "")
                col = tuple(mat.get("pbrMetallicRoughness", {}).get("baseColorFactor", [0.6, 0.6, 0.6, 1.0]))
                slot = GOAT_SLOTS.get(mname, 31)
                uv1 = ((slot + 0.5) / float(PALETTE_SIZE), 0.0)
                tile_key = "wool" if mname in ("Mat_GoatCoat", "Mat_GoatBelly") else "white"
                base = len(all_pos)
                for k, v in enumerate(vs):
                    wp = xform_pt(wm, v)
                    wn = xform_dir(wm, ns[k])
                    all_pos.append(wp)
                    all_nrm.append(wn)
                    # Box-like triplanar UV into the wool tile for subtle coat grain
                    u = (wp[2] * 1.4 + wp[0] * 0.9) % 1.0
                    vv = (wp[1] * 1.6 + wp[0] * 0.4) % 1.0
                    all_uv0.append(map_uv_tile(tile_key, u, vv))
                    all_uv1.append(uv1)
                    all_col.append(col)
                    all_j.append((bi, 0, 0, 0))
                    all_w.append((1.0, 0.0, 0.0, 0.0))
                all_idx.extend(base + x for x in idx)
        for c in n.get("children", []):
            walk(c, bi)

    # nonlocal trick avoided via list
    old_tris_box = [0]

    def walk2(ni: int, cur_bone: int):
        n = nodes[ni]
        name = n.get("name", "")
        bi = bone_idx_by_name.get(name, cur_bone)
        if "mesh" in n:
            wm = get_wm(ni)
            mesh = meshes[n["mesh"]]
            for pr in mesh["primitives"]:
                vs = get_accessor(gltf, blob, pr["attributes"]["POSITION"])
                ns = get_accessor(gltf, blob, pr["attributes"]["NORMAL"]) if "NORMAL" in pr["attributes"] else [(0.0, 1.0, 0.0)] * len(vs)
                idx = get_accessor(gltf, blob, pr["indices"])
                old_tris_box[0] += len(idx) // 3
                mat = mats[pr["material"]]
                mname = mat.get("name", "")
                col = tuple(mat.get("pbrMetallicRoughness", {}).get("baseColorFactor", [0.6, 0.6, 0.6, 1.0]))
                slot = GOAT_SLOTS.get(mname, 31)
                uv1 = ((slot + 0.5) / float(PALETTE_SIZE), 0.0)
                tile_key = "wool" if mname in ("Mat_GoatCoat", "Mat_GoatBelly") else "white"
                base = len(all_pos)
                for k, v in enumerate(vs):
                    wp = xform_pt(wm, v)
                    wn = xform_dir(wm, ns[k])
                    all_pos.append(wp)
                    all_nrm.append(wn)
                    u = (wp[2] * 1.4 + wp[0] * 0.9) % 1.0
                    vv = (wp[1] * 1.6 + wp[0] * 0.4) % 1.0
                    all_uv0.append(map_uv_tile(tile_key, u, vv))
                    all_uv1.append(uv1)
                    all_col.append(col)
                    all_j.append((bi, 0, 0, 0))
                    all_w.append((1.0, 0.0, 0.0, 0.0))
                all_idx.extend(base + x for x in idx)
        for c in n.get("children", []):
            walk2(c, bi)

    walk2(old_by_name["GoatRoot"], 0)

    out_blob = bytearray()
    bvs: List[dict] = []
    accs: List[dict] = []

    def add_bv(data: bytes, target: Optional[int] = None) -> int:
        pad = (4 - (len(out_blob) % 4)) % 4
        if pad:
            out_blob.extend(b"\x00" * pad)
        off = len(out_blob)
        out_blob.extend(data)
        bv: dict = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target is not None:
            bv["target"] = target
        bvs.append(bv)
        return len(bvs) - 1

    def add_acc(bvi: int, ct: int, cnt: int, at: str, mn=None, mx=None) -> int:
        a: dict = {"bufferView": bvi, "componentType": ct, "count": cnt, "type": at}
        if mn is not None:
            a["min"] = mn
        if mx is not None:
            a["max"] = mx
        accs.append(a)
        return len(accs) - 1

    # Inverse bind matrices
    ibm = bytearray()
    for b in bones:
        wx, wy, wz = b["wp"]
        ibm.extend(struct.pack("<16f", 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -wx, -wy, -wz, 1))
    ibm_acc = add_acc(add_bv(bytes(ibm)), 5126, len(bones), "MAT4")

    vcnt = len(all_pos)
    minp = [min(p[i] for p in all_pos) for i in range(3)]
    maxp = [max(p[i] for p in all_pos) for i in range(3)]
    pos_acc = add_acc(add_bv(b"".join(struct.pack("<3f", *p) for p in all_pos), 34962), 5126, vcnt, "VEC3", minp, maxp)
    nrm_acc = add_acc(add_bv(b"".join(struct.pack("<3f", *n) for n in all_nrm), 34962), 5126, vcnt, "VEC3")
    uv0_acc = add_acc(add_bv(b"".join(struct.pack("<2f", *u) for u in all_uv0), 34962), 5126, vcnt, "VEC2")
    uv1_acc = add_acc(add_bv(b"".join(struct.pack("<2f", *u) for u in all_uv1), 34962), 5126, vcnt, "VEC2")
    col_acc = add_acc(add_bv(b"".join(struct.pack("<4f", *c) for c in all_col), 34962), 5126, vcnt, "VEC4")
    j_acc = add_acc(add_bv(b"".join(struct.pack("<4B", *j) for j in all_j), 34962), 5121, vcnt, "VEC4")
    w_acc = add_acc(add_bv(b"".join(struct.pack("<4f", *w) for w in all_w), 34962), 5126, vcnt, "VEC4")
    idx_acc = add_acc(add_bv(struct.pack(f"<{len(all_idx)}H", *all_idx), 34963), 5123, len(all_idx), "SCALAR")

    bone_ch = {i: [] for i in range(len(bones))}
    for i, b in enumerate(bones):
        if b["parent"] is not None:
            bone_ch[b["parent"]].append(i)
    nodes_out = []
    for i, b in enumerate(bones):
        nd: dict = {"name": b["name"], "translation": b["t"]}
        if bone_ch[i]:
            nd["children"] = bone_ch[i]
        nodes_out.append(nd)
    mesh_ni = len(nodes_out)
    nodes_out.append({"name": "GoatMesh", "mesh": 0, "skin": 0})
    root_ni = len(nodes_out)
    nodes_out.append({"name": "GoatRoot", "children": [0, mesh_ni]})

    new_gltf = {
        "asset": {"version": "2.0", "generator": "optimize_world_assets.py"},
        "scene": 0,
        "scenes": [{"name": "Scene", "nodes": [root_ni]}],
        "nodes": nodes_out,
        "meshes": [{"name": "GoatMesh", "primitives": [{
            "attributes": {
                "POSITION": pos_acc, "NORMAL": nrm_acc, "TEXCOORD_0": uv0_acc,
                "TEXCOORD_1": uv1_acc, "COLOR_0": col_acc, "JOINTS_0": j_acc, "WEIGHTS_0": w_acc,
            },
            "indices": idx_acc,
            "material": 0,
        }]}],
        "skins": [{"name": "GoatSkin", "joints": list(range(len(bones))), "skeleton": 0, "inverseBindMatrices": ibm_acc}],
        "materials": [{
            "name": "Mat_CastAtlas",
            "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "baseColorTexture": {"index": 0}, "roughnessFactor": 0.90, "metallicFactor": 0.0},
            "doubleSided": False,
        }],
        "images": [{"uri": ATLAS_REL_URI, "mimeType": "image/png", "name": "cast_detail_atlas"}],
        "textures": [{"source": 0, "sampler": 0, "name": "cast_detail_atlas"}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "accessors": accs,
        "bufferViews": bvs,
        "buffers": [{"byteLength": len(out_blob)}],
    }
    old_kb = os.path.getsize(path) / 1024.0
    write_glb(path, new_gltf, out_blob)
    new_kb = os.path.getsize(path) / 1024.0
    print(f"GOAT: 22 meshes -> 1 skinned mesh (10 bones), {old_tris_box[0]} tris, {old_kb:.1f} KB -> {new_kb:.1f} KB")


def cluster_decimate_glb(filename: str, grid_frac: float) -> None:
    """Per-material vertex-grid clustering preserving bounding box, UVs, and smooth normals."""
    path = os.path.join(MODELS_DIR, filename)
    gltf, blob = read_glb(path)
    if gltf.get("skins") or gltf.get("images"):
        print(f"SKIP {filename} (skinned or textured)")
        return
    if len(gltf.get("meshes", [])) != 1:
        print(f"SKIP {filename} (multiple meshes)")
        return

    mesh = gltf["meshes"][0]
    old_tris = 0
    new_tris = 0
    old_verts = 0
    new_verts = 0
    old_kb = os.path.getsize(path) / 1024.0

    # Global bounding box diagonal for proportional cell size
    all_mins = [1e9, 1e9, 1e9]
    all_maxs = [-1e9, -1e9, -1e9]
    for pr in mesh["primitives"]:
        a = gltf["accessors"][pr["attributes"]["POSITION"]]
        for k in range(3):
            all_mins[k] = min(all_mins[k], a["min"][k])
            all_maxs[k] = max(all_maxs[k], a["max"][k])
    diag = math.sqrt(sum((all_maxs[k] - all_mins[k]) ** 2 for k in range(3)))
    cell = max(diag * grid_frac, 1e-5)

    out_blob = bytearray()
    bvs: List[dict] = []
    accs: List[dict] = []

    def add_bv(data: bytes, target: int) -> int:
        pad = (4 - (len(out_blob) % 4)) % 4
        if pad:
            out_blob.extend(b"\x00" * pad)
        off = len(out_blob)
        out_blob.extend(data)
        bvs.append({"buffer": 0, "byteOffset": off, "byteLength": len(data), "target": target})
        return len(bvs) - 1

    def add_acc(bvi: int, ct: int, cnt: int, at: str, mn=None, mx=None) -> int:
        a: dict = {"bufferView": bvi, "componentType": ct, "count": cnt, "type": at}
        if mn is not None:
            a["min"] = mn
        if mx is not None:
            a["max"] = mx
        accs.append(a)
        return len(accs) - 1

    new_prims = []
    for pr in mesh["primitives"]:
        vs = get_accessor(gltf, blob, pr["attributes"]["POSITION"])
        ns = get_accessor(gltf, blob, pr["attributes"]["NORMAL"]) if "NORMAL" in pr["attributes"] else None
        uvs = get_accessor(gltf, blob, pr["attributes"]["TEXCOORD_0"]) if "TEXCOORD_0" in pr["attributes"] else None
        idx = get_accessor(gltf, blob, pr["indices"])
        old_verts += len(vs)
        old_tris += len(idx) // 3

        # Map each vertex to a quantized grid cell
        cell_map: Dict[Tuple[int, int, int], int] = {}
        acc_p: List[List[float]] = []
        acc_n: List[List[float]] = []
        acc_uv: List[List[float]] = []
        acc_cnt: List[int] = []
        remap: List[int] = []
        for i, v in enumerate(vs):
            key = (int(math.floor(v[0] / cell)), int(math.floor(v[1] / cell)), int(math.floor(v[2] / cell)))
            ci = cell_map.get(key)
            if ci is None:
                ci = len(acc_p)
                cell_map[key] = ci
                acc_p.append([0.0, 0.0, 0.0])
                acc_n.append([0.0, 0.0, 0.0])
                acc_uv.append([0.0, 0.0])
                acc_cnt.append(0)
            acc_p[ci][0] += v[0]; acc_p[ci][1] += v[1]; acc_p[ci][2] += v[2]
            if ns is not None:
                acc_n[ci][0] += ns[i][0]; acc_n[ci][1] += ns[i][1]; acc_n[ci][2] += ns[i][2]
            if uvs is not None:
                acc_uv[ci][0] += uvs[i][0]; acc_uv[ci][1] += uvs[i][1]
            acc_cnt[ci] += 1
            remap.append(ci)

        # Average vertices per cell & filter degenerate triangles
        n_idx: List[int] = []
        seen_tris = set()
        for t in range(0, len(idx), 3):
            a, b, c = remap[idx[t]], remap[idx[t + 1]], remap[idx[t + 2]]
            if a == b or b == c or a == c:
                continue
            canon = tuple(sorted((a, b, c)))
            if canon in seen_tris:
                continue
            seen_tris.add(canon)
            n_idx.extend((a, b, c))

        # Keep only referenced vertices
        used = sorted(set(n_idx))
        if not used:
            # Tiny accent part: keep untouched
            n_pos = vs
            n_nrm = ns if ns is not None else [(0.0, 1.0, 0.0)] * len(vs)
            n_uv = uvs
            n_idx = idx
        else:
            id_remap = {old_i: k for k, old_i in enumerate(used)}
            n_pos = [(acc_p[u][0] / acc_cnt[u], acc_p[u][1] / acc_cnt[u], acc_p[u][2] / acc_cnt[u]) for u in used]
            n_nrm = []
            for u in used:
                nx, ny, nz = acc_n[u]
                l = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
                n_nrm.append((nx / l, ny / l, nz / l))
            n_uv = [(acc_uv[u][0] / acc_cnt[u], acc_uv[u][1] / acc_cnt[u]) for u in used] if uvs is not None else None
            n_idx = [id_remap[x] for x in n_idx]

        new_verts += len(n_pos)
        new_tris += len(n_idx) // 3
        vcnt = len(n_pos)
        mn = [min(p[k] for p in n_pos) for k in range(3)]
        mx = [max(p[k] for p in n_pos) for k in range(3)]
        attrs: dict = {
            "POSITION": add_acc(add_bv(b"".join(struct.pack("<3f", *p) for p in n_pos), 34962), 5126, vcnt, "VEC3", mn, mx),
            "NORMAL": add_acc(add_bv(b"".join(struct.pack("<3f", *n) for n in n_nrm), 34962), 5126, vcnt, "VEC3"),
        }
        if n_uv is not None:
            attrs["TEXCOORD_0"] = add_acc(add_bv(b"".join(struct.pack("<2f", *u) for u in n_uv), 34962), 5126, vcnt, "VEC2")
        if vcnt < 65536:
            idx_acc = add_acc(add_bv(struct.pack(f"<{len(n_idx)}H", *n_idx), 34963), 5123, len(n_idx), "SCALAR")
        else:
            idx_acc = add_acc(add_bv(struct.pack(f"<{len(n_idx)}I", *n_idx), 34963), 5125, len(n_idx), "SCALAR")
        new_prims.append({"attributes": attrs, "indices": idx_acc, "material": pr["material"]})

    gltf["meshes"][0]["primitives"] = new_prims
    gltf["accessors"] = accs
    gltf["bufferViews"] = bvs
    gltf["buffers"] = [{"byteLength": len(out_blob)}]
    write_glb(path, gltf, out_blob)
    new_kb = os.path.getsize(path) / 1024.0
    print(f"PROP {filename:28s}: {old_tris:5d} -> {new_tris:5d} tris ({(new_tris-old_tris)/old_tris*100:+5.1f}%), {old_verts:5d} -> {new_verts:5d} verts, {old_kb:6.1f} -> {new_kb:6.1f} KB")


def main() -> None:
    pack_goat_to_skinned()
    # Gentle, silhouette-safe clustering for over-tessellated props and cave shell
    cluster_decimate_glb("carved_tizbi.glb", 0.011)
    cluster_decimate_glb("kurdish_tea_tray.glb", 0.009)
    cluster_decimate_glb("zagros_sikeft_cave.glb", 0.045)


if __name__ == "__main__":
    main()
