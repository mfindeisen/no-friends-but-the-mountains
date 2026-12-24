#!/usr/bin/env python3
"""Build a Godot-aware graphify knowledge graph for this repository.

Upstream graphifyy (0.9.133) natively extracts Python, JSON, Markdown, YAML,
and shell files, but skips GDScript (.gd), Godot scenes (.tscn), and shaders
(.gdshader/.gdshaderinc). This script runs graphify's native extractors alongside
a deterministic parser for Godot files, validates the combined extraction, and
writes graphify-out/{graph.json,GRAPH_REPORT.md,graph.html}.

Usage:
    python3 tools/build_graph.py [--no-html]
"""
from __future__ import annotations

import argparse
import collections
import glob
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any


def _ensure_graphify_importable() -> None:
    try:
        import graphify  # noqa: F401
        return
    except ImportError:
        pass

    candidates: list[Path] = []
    # uv tool install location
    uv_site = Path.home() / ".local/share/uv/tools/graphifyy/lib"
    for sp in sorted(glob.glob(str(uv_site / "python*/site-packages")), reverse=True):
        candidates.append(Path(sp))

    # Derive from `graphify` binary on PATH if installed elsewhere
    bin_path = shutil.which("graphify")
    if bin_path:
        resolved = Path(bin_path).resolve()
        for sp in sorted(glob.glob(str(resolved.parent.parent / "lib/python*/site-packages")), reverse=True):
            candidates.append(Path(sp))

    for sp in candidates:
        if sp.is_dir() and str(sp) not in sys.path:
            sys.path.insert(0, str(sp))
            try:
                import graphify  # noqa: F401
                return
            except ImportError:
                sys.path.pop(0)

    raise SystemExit(
        "Could not import graphify. Install it with: uv tool install graphifyy"
    )


_ensure_graphify_importable()

from graphify import analyze, build, cluster, detect, export, extract, ids, report, validate  # noqa: E402


SKIP_DIRS = {
    ".git",
    ".godot",
    ".agents",
    "__pycache__",
    "export_templates",
    "feature_profiles",
    "script_templates",
    "text_editor_themes",
    "graphify-out",
    "screenshots",
    "localization",
}

GDSCRIPT_KEYWORDS = {
    "if", "elif", "else", "for", "while", "match", "return", "pass", "break",
    "continue", "and", "or", "not", "in", "is", "as", "await", "yield", "var",
    "const", "func", "static", "class", "class_name", "extends", "signal",
    "enum", "true", "false", "null", "self", "super", "print", "prints",
    "printerr", "push_error", "push_warning", "assert", "range", "len", "str",
    "int", "float", "bool", "min", "max", "abs", "clamp", "lerp", "sin", "cos",
    "tan", "atan2", "sqrt", "pow", "floor", "ceil", "round", "sign", "typeof",
    "load", "preload", "weakref", "is_instance_valid", "tr", "deg_to_rad",
    "rad_to_deg", "wrapf", "wrapi", "snapped", "randf", "randi", "randf_range",
    "randi_range", "move_toward", "smoothstep", "remap", "maxf", "minf",
    "maxi", "mini", "absf", "absi", "clampf", "clampi", "lerpf", "Vector2",
    "Vector3", "Vector4", "Color", "Transform3D", "Basis", "Quaternion", "AABB",
    "Rect2", "NodePath", "StringName", "PackedStringArray", "PackedVector3Array",
    "PackedVector2Array", "PackedFloat32Array", "PackedInt32Array", "Array",
    "Dictionary", "Callable", "Signal", "Object", "Node", "Node3D", "Node2D",
    "Control", "Resource",
}

_RE_CLASS_NAME = re.compile(r"^\s*class_name\s+([A-Za-z_]\w*)", re.MULTILINE)
_RE_EXTENDS = re.compile(r'^\s*extends\s+("[^"]+"|[A-Za-z_]\w*)', re.MULTILINE)
_RE_SIGNAL = re.compile(r"^\s*signal\s+([A-Za-z_]\w*)")
_RE_ENUM = re.compile(r"^\s*enum\s+([A-Za-z_]\w*)")
_RE_FUNC = re.compile(r"^(?P<indent>\s*)(?:static\s+)?func\s+(?P<name>[A-Za-z_]\w*)\s*\(")
_RE_CONST_PRELOAD = re.compile(
    r"^\s*const\s+([A-Za-z_]\w*)\s*(?::\s*[A-Za-z_][\w.]*)?\s*=\s*(?:preload|load)\(\s*\"(res://[^\"]+)\"\s*\)"
)
_RE_VAR_TYPE = re.compile(
    r"^\s*(?:@[\w().,\s\"'=-]+\s+)*(?:static\s+)?var\s+([A-Za-z_]\w*)\s*:\s*([A-Za-z_]\w*)"
)
_RE_RES_PATH = re.compile(r'"(res://[^"]+)"')
_RE_CALL_DOT = re.compile(r"\b([A-Za-z_]\w*)\.([A-Za-z_]\w*)\s*\(")
_RE_CALL_BARE = re.compile(r"(?<![.\w])([A-Za-z_]\w*)\s*\(")
_RE_CONST_TYPE = re.compile(r"\b([A-Z][A-Za-z0-9_]*)\.(?:new|([a-z_][A-Za-z0-9_]*))\s*\(")
_RE_TYPE_ANNOT = re.compile(r":\s*([A-Z][A-Za-z0-9_]*)\b|->\s*([A-Z][A-Za-z0-9_]*)\b")
_RE_SIGNAL_CONN = re.compile(r"\.([A-Za-z_]\w*)\.connect\s*\(")
_RE_SIGNAL_EMIT = re.compile(r"\b([A-Za-z_]\w*)\.emit\s*\(")
_RE_TSCN_EXT = re.compile(
    r'^\[ext_resource\s+[^\]]*type="(?P<type>[^"]+)"[^\]]*path="(?P<path>res://[^"]+)"[^\]]*id="(?P<id>[^"]+)"'
)
_RE_TSCN_EXT_ALT = re.compile(
    r'^\[ext_resource\s+[^\]]*path="(?P<path>res://[^"]+)"[^\]]*id="(?P<id>[^"]+)"'
)
_RE_TSCN_CONN = re.compile(
    r'^\[connection\s+signal="(?P<signal>[^"]+)"\s+from="(?P<from>[^"]+)"\s+to="(?P<to>[^"]+)"\s+method="(?P<method>[^"]+)"'
)
_RE_SHADER_INCLUDE = re.compile(r'^\s*#include\s+"(res://[^"]+)"', re.MULTILINE)


def _strip_gd_comment(line: str) -> str:
    in_str: str | None = None
    i = 0
    while i < len(line):
        ch = line[i]
        if in_str:
            if ch == "\\":
                i += 2
                continue
            if ch == in_str:
                in_str = None
        else:
            if ch in ('"', "'"):
                in_str = ch
            elif ch == "#":
                return line[:i]
        i += 1
    return line


def _rel(root: Path, path: Path) -> str:
    return path.relative_to(root).as_posix()


def _res_to_rel(res_path: str) -> str:
    return res_path.removeprefix("res://").lstrip("/")


def _file_node_id(rel_path: str) -> str:
    return ids.make_id(rel_path)


def _sym_node_id(rel_path: str, name: str) -> str:
    return ids.make_id(rel_path, name)


def _parse_project_godot(root: Path) -> tuple[dict[str, str], str | None]:
    cfg = root / "project.godot"
    autoloads: dict[str, str] = {}
    main_scene: str | None = None
    if not cfg.exists():
        return autoloads, main_scene
    section = ""
    for raw in cfg.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1].strip()
            continue
        if "=" not in line:
            continue
        key, val = [p.strip() for p in line.split("=", 1)]
        val_unq = val.strip('"')
        if section == "autoload" and "res://" in val_unq:
            autoloads[key] = _res_to_rel(val_unq.lstrip("*"))
        elif section == "application" and key == "run/main_scene" and "res://" in val_unq:
            main_scene = _res_to_rel(val_unq)
    return autoloads, main_scene


def _iter_files(root: Path, suffixes: tuple[str, ...]) -> list[Path]:
    found: list[Path] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
        for fn in sorted(filenames):
            if fn.endswith(suffixes):
                found.append(Path(dirpath) / fn)
    return found


def _extract_godot(root: Path, existing_node_ids: set[str], existing_file_map: dict[str, str]) -> dict[str, Any]:
    nodes: dict[str, dict[str, Any]] = {}
    edges: list[dict[str, Any]] = []
    edge_keys: set[tuple[str, str, str]] = set()

    def add_node(nid: str, label: str, source_file: str, line: int = 1, file_type: str = "code", **extra: Any) -> str:
        if nid not in nodes:
            node = {
                "id": nid,
                "label": label,
                "file_type": file_type,
                "source_file": source_file,
                "source_location": f"L{line}",
                "_origin": "ast",
            }
            node.update(extra)
            nodes[nid] = node
        return nid

    def add_edge(src: str, dst: str, relation: str, source_file: str, line: int | None = None, confidence: str = "EXTRACTED") -> None:
        if src == dst:
            return
        key = (src, dst, relation)
        if key in edge_keys:
            return
        edge_keys.add(key)
        e: dict[str, Any] = {
            "source": src,
            "target": dst,
            "relation": relation,
            "confidence": confidence,
            "source_file": source_file,
            "_origin": "ast",
        }
        if line is not None:
            e["source_location"] = f"L{line}"
        edges.append(e)

    autoloads, main_scene = _parse_project_godot(root)

    gd_files = _iter_files(root, (".gd",))
    tscn_files = _iter_files(root, (".tscn",))
    shader_files = _iter_files(root, (".gdshader", ".gdshaderinc"))

    # Pass 1: register all file nodes, class names, functions, signals, enums.
    rel_to_file_nid: dict[str, str] = dict(existing_file_map)
    class_to_rel: dict[str, str] = {}
    class_to_nid: dict[str, str] = {}
    # rel -> {func_name: node_id}
    file_funcs: dict[str, dict[str, str]] = {}
    # rel -> {signal_name: node_id}
    file_signals: dict[str, dict[str, str]] = {}
    # rel -> {const_name: target_rel}
    file_preloads: dict[str, dict[str, str]] = {}
    # rel -> {var_name: type_name}
    file_var_types: dict[str, dict[str, str]] = {}
    # rel -> owner node id (class node if class_name else file node)
    file_owner: dict[str, str] = {}
    # rel -> extends raw string
    file_extends: dict[str, str] = {}
    # rel -> parsed lines
    gd_lines: dict[str, list[str]] = {}

    for p in gd_files:
        rel = _rel(root, p)
        text = p.read_text(encoding="utf-8", errors="replace")
        lines = text.splitlines()
        gd_lines[rel] = lines

        fnid = _file_node_id(rel)
        rel_to_file_nid[rel] = fnid
        add_node(fnid, p.name, rel, 1)

        m_cls = _RE_CLASS_NAME.search(text)
        owner = fnid
        if m_cls:
            cname = m_cls.group(1)
            cls_line = text[:m_cls.start()].count("\n") + 1
            cnid = _sym_node_id(rel, cname)
            add_node(cnid, cname, rel, cls_line)
            add_edge(fnid, cnid, "contains", rel, cls_line)
            class_to_rel[cname] = rel
            class_to_nid[cname] = cnid
            owner = cnid
        file_owner[rel] = owner

        m_ext = _RE_EXTENDS.search(text)
        if m_ext:
            file_extends[rel] = m_ext.group(1).strip('"')

        funcs: dict[str, str] = {}
        sigs: dict[str, str] = {}
        preloads: dict[str, str] = {}
        var_types: dict[str, str] = {}

        for idx, raw in enumerate(lines, 1):
            code = _strip_gd_comment(raw)
            if not code.strip():
                continue

            m_sig = _RE_SIGNAL.match(code)
            if m_sig:
                sname = m_sig.group(1)
                snid = _sym_node_id(rel, f"signal_{sname}")
                add_node(snid, sname, rel, idx)
                add_edge(owner, snid, "contains", rel, idx)
                sigs[sname] = snid
                continue

            m_enum = _RE_ENUM.match(code)
            if m_enum:
                ename = m_enum.group(1)
                enid = _sym_node_id(rel, ename)
                add_node(enid, ename, rel, idx)
                add_edge(owner, enid, "contains", rel, idx)
                continue

            m_fn = _RE_FUNC.match(code)
            if m_fn and len(m_fn.group("indent")) == 0:
                fname = m_fn.group("name")
                fn_nid = _sym_node_id(rel, fname)
                add_node(fn_nid, fname, rel, idx)
                add_edge(owner, fn_nid, "method", rel, idx)
                funcs[fname] = fn_nid
                continue

            m_pre = _RE_CONST_PRELOAD.match(code)
            if m_pre:
                preloads[m_pre.group(1)] = _res_to_rel(m_pre.group(2))
                continue

            m_vt = _RE_VAR_TYPE.match(code)
            if m_vt:
                var_types[m_vt.group(1)] = m_vt.group(2)

        file_funcs[rel] = funcs
        file_signals[rel] = sigs
        file_preloads[rel] = preloads
        file_var_types[rel] = var_types

    # Map autoload singleton names to their script rel path & owner node id.
    autoload_rel: dict[str, str] = {}
    for name, rel in autoloads.items():
        if rel in file_owner:
            autoload_rel[name] = rel
            class_to_rel.setdefault(name, rel)
            class_to_nid.setdefault(name, file_owner[rel])

    # Register shader files.
    for p in shader_files:
        rel = _rel(root, p)
        snid = _file_node_id(rel)
        rel_to_file_nid[rel] = snid
        add_node(snid, p.name, rel, 1)

    for p in shader_files:
        rel = _rel(root, p)
        text = p.read_text(encoding="utf-8", errors="replace")
        src_nid = rel_to_file_nid[rel]
        for m in _RE_SHADER_INCLUDE.finditer(text):
            tgt_rel = _res_to_rel(m.group(1))
            if tgt_rel in rel_to_file_nid:
                line = text[:m.start()].count("\n") + 1
                add_edge(src_nid, rel_to_file_nid[tgt_rel], "imports_from", rel, line)

    # Register scene files.
    for p in tscn_files:
        rel = _rel(root, p)
        snid = _file_node_id(rel)
        rel_to_file_nid[rel] = snid
        add_node(snid, p.name, rel, 1)

    # Project root node for autoloads + main scene.
    proj_nid = _file_node_id("project.godot")
    add_node(proj_nid, "project.godot", "project.godot", 1)
    for name, rel in autoloads.items():
        if rel in rel_to_file_nid:
            add_edge(proj_nid, rel_to_file_nid[rel], "references", "project.godot")
    if main_scene and main_scene in rel_to_file_nid:
        add_edge(proj_nid, rel_to_file_nid[main_scene], "references", "project.godot")

    # Resolve tscn ext_resources and connections.
    for p in tscn_files:
        rel = _rel(root, p)
        src_nid = rel_to_file_nid[rel]
        ext_scripts: list[str] = []
        for idx, raw in enumerate(p.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            m = _RE_TSCN_EXT.match(raw) or _RE_TSCN_EXT_ALT.match(raw)
            if m:
                tgt_rel = _res_to_rel(m.group("path"))
                tgt_nid = rel_to_file_nid.get(tgt_rel)
                if tgt_nid:
                    add_edge(src_nid, tgt_nid, "imports_from", rel, idx)
                    if tgt_rel.endswith(".gd"):
                        ext_scripts.append(tgt_rel)
                continue
            mc = _RE_TSCN_CONN.match(raw)
            if mc:
                method = mc.group("method")
                for srel in ext_scripts:
                    if method in file_funcs.get(srel, {}):
                        add_edge(src_nid, file_funcs[srel][method], "calls", rel, idx)
                        break

    # Pass 2: GDScript inheritance, imports/preloads, res:// references, and calls.
    for rel, lines in gd_lines.items():
        fnid = rel_to_file_nid[rel]
        owner = file_owner[rel]
        funcs = file_funcs[rel]
        preloads = file_preloads[rel]
        var_types = file_var_types[rel]

        # extends
        ext = file_extends.get(rel)
        if ext:
            if ext.startswith("res://"):
                tgt_rel = _res_to_rel(ext)
                if tgt_rel in file_owner:
                    add_edge(owner, file_owner[tgt_rel], "inherits", rel, 1)
                    add_edge(fnid, rel_to_file_nid[tgt_rel], "imports_from", rel, 1)
            elif ext in class_to_nid:
                add_edge(owner, class_to_nid[ext], "inherits", rel, 1)
                add_edge(fnid, rel_to_file_nid[class_to_rel[ext]], "imports_from", rel, 1)

        current_fn_nid: str = owner
        local_types: dict[str, str] = {}

        for idx, raw in enumerate(lines, 1):
            code = _strip_gd_comment(raw)
            if not code.strip():
                continue

            m_fn = _RE_FUNC.match(code)
            if m_fn and len(m_fn.group("indent")) == 0:
                current_fn_nid = funcs.get(m_fn.group("name"), owner)
                local_types = {}
                # Capture typed parameters: foo(bar: SomeType)
                for m_ta in _RE_TYPE_ANNOT.finditer(code):
                    tname = m_ta.group(1) or m_ta.group(2)
                    if tname in class_to_nid:
                        add_edge(fnid, rel_to_file_nid[class_to_rel[tname]], "imports_from", rel, idx)
                for m_p in re.finditer(r"([A-Za-z_]\w*)\s*:\s*([A-Z][A-Za-z0-9_]*)", code):
                    if m_p.group(2) in class_to_rel:
                        local_types[m_p.group(1)] = m_p.group(2)
                continue

            # Track local typed var declarations
            m_lvt = _RE_VAR_TYPE.match(code)
            if m_lvt and m_lvt.group(2) in class_to_rel:
                local_types[m_lvt.group(1)] = m_lvt.group(2)

            # All res:// path references (scripts, scenes, shaders, dialogue JSON, data JSON)
            for m_res in _RE_RES_PATH.finditer(code):
                tgt_rel = _res_to_rel(m_res.group(1))
                tgt_nid = rel_to_file_nid.get(tgt_rel)
                if tgt_nid:
                    add_edge(fnid, tgt_nid, "imports_from", rel, idx)
                elif tgt_rel in existing_file_map:
                    add_edge(fnid, existing_file_map[tgt_rel], "imports_from", rel, idx)

            # Static / class type annotations
            for m_ta in _RE_TYPE_ANNOT.finditer(code):
                tname = m_ta.group(1) or m_ta.group(2)
                if tname in class_to_rel and class_to_rel[tname] != rel:
                    add_edge(fnid, rel_to_file_nid[class_to_rel[tname]], "imports_from", rel, idx)

            # Dotted calls: Singleton.foo(), ClassName.foo(), typed_var.foo(), PreloadConst.foo()
            for m_cd in _RE_CALL_DOT.finditer(code):
                recv, meth = m_cd.group(1), m_cd.group(2)
                if meth in GDSCRIPT_KEYWORDS:
                    continue
                target_rel: str | None = None
                if recv in autoload_rel:
                    target_rel = autoload_rel[recv]
                elif recv in class_to_rel:
                    target_rel = class_to_rel[recv]
                elif recv in preloads:
                    target_rel = preloads[recv]
                elif recv in local_types and local_types[recv] in class_to_rel:
                    target_rel = class_to_rel[local_types[recv]]
                elif recv in var_types and var_types[recv] in class_to_rel:
                    target_rel = class_to_rel[var_types[recv]]
                elif recv == "self":
                    target_rel = rel

                if target_rel and target_rel in file_funcs:
                    if meth == "new":
                        add_edge(current_fn_nid, file_owner[target_rel], "calls", rel, idx)
                    elif meth in file_funcs[target_rel]:
                        add_edge(current_fn_nid, file_funcs[target_rel][meth], "calls", rel, idx)
                    elif target_rel != rel:
                        add_edge(fnid, rel_to_file_nid[target_rel], "imports_from", rel, idx)

            # Bare calls within same script (or inherited class)
            for m_cb in _RE_CALL_BARE.finditer(code):
                name = m_cb.group(1)
                if name in GDSCRIPT_KEYWORDS:
                    continue
                if name in funcs:
                    add_edge(current_fn_nid, funcs[name], "calls", rel, idx)
                elif ext and ext in class_to_rel:
                    parent_rel = class_to_rel[ext]
                    if name in file_funcs.get(parent_rel, {}):
                        add_edge(current_fn_nid, file_funcs[parent_rel][name], "calls", rel, idx)

    # Filter out any edges whose endpoints are missing from both our nodes and native nodes.
    valid_ids = set(nodes.keys()) | existing_node_ids
    clean_edges = [e for e in edges if e["source"] in valid_ids and e["target"] in valid_ids]
    return {"nodes": list(nodes.values()), "edges": clean_edges}


def _label_communities(G: Any, communities: dict[int, list[str]]) -> dict[int, str]:
    labels: dict[int, str] = {}
    used: collections.Counter[str] = collections.Counter()
    for cid, members in sorted(communities.items()):
        buckets: collections.Counter[str] = collections.Counter()
        for nid in members:
            data = G.nodes[nid]
            sf = str(data.get("source_file", "")).replace("\\", "/")
            parts = sf.split("/")
            if len(parts) >= 2 and parts[0] in ("scripts", "scenes", "assets", "tools", "docs", "dialogue"):
                key = f"{parts[0]}/{parts[1]}" if parts[0] in ("scripts", "scenes", "assets") and len(parts) >= 3 else parts[0]
            elif parts and parts[0]:
                key = parts[0]
            else:
                key = "misc"
            buckets[key] += 1
        top = buckets.most_common(1)[0][0] if buckets else f"community-{cid}"
        used[top] += 1
        labels[cid] = top if used[top] == 1 else f"{top} ({used[top]})"
    return labels


def _git_commit(root: Path) -> str | None:
    try:
        res = subprocess.run(
            ["git", "rev-parse", "--short", "HEAD"],
            cwd=root,
            capture_output=True,
            text=True,
            check=True,
        )
        return res.stdout.strip() or None
    except Exception:
        return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Build graphify knowledge graph for this Godot project.")
    parser.add_argument("--no-html", action="store_true", help="Skip generating graphify-out/graph.html")
    args = parser.parse_args()

    root = Path(__file__).resolve().parent.parent
    out_dir = root / "graphify-out"
    out_dir.mkdir(parents=True, exist_ok=True)

    # 1. Native graphify detection & extraction (Python, JSON, Markdown, YAML, shell).
    detection = detect.detect(root, cache_root=root)
    code_paths = [Path(p) for p in detection.get("files", {}).get("code", [])]
    native = extract.extract(code_paths, cache_root=root, root=root) if code_paths else {"nodes": [], "edges": []}

    existing_node_ids: set[str] = {n["id"] for n in native.get("nodes", []) if isinstance(n, dict) and "id" in n}
    existing_file_map: dict[str, str] = {}
    for n in native.get("nodes", []):
        sf = n.get("source_file", "")
        if sf and n.get("label") == Path(sf).name:
            existing_file_map[sf.replace("\\", "/")] = n["id"]

    # Also register markdown/doc/json files present on disk so res:// edges can link to them.
    doc_nodes: list[dict[str, Any]] = []
    for sub in ("dialogue", "data", "docs"):
        d = root / sub
        if not d.is_dir():
            continue
        for p in sorted(d.rglob("*")):
            if not p.is_file() or p.suffix not in (".json", ".md"):
                continue
            rel = _rel(root, p)
            if rel in existing_file_map:
                continue
            nid = _file_node_id(rel)
            existing_file_map[rel] = nid
            existing_node_ids.add(nid)
            doc_nodes.append({
                "id": nid,
                "label": p.name,
                "file_type": "document" if p.suffix == ".md" else "code",
                "source_file": rel,
                "source_location": "L1",
                "_origin": "ast",
            })

    # 2. Deterministic Godot extraction (.gd, .tscn, .gdshader, .gdshaderinc, project.godot).
    godot = _extract_godot(root, existing_node_ids, existing_file_map)

    combined = {
        "nodes": list(native.get("nodes", [])) + doc_nodes + godot["nodes"],
        "edges": list(native.get("edges", [])) + godot["edges"],
    }

    # Drop any stray edge whose endpoints are missing before validation.
    all_ids = {n["id"] for n in combined["nodes"]}
    combined["edges"] = [e for e in combined["edges"] if e["source"] in all_ids and e["target"] in all_ids]

    errors = validate.validate_extraction(combined)
    if errors:
        print(f"Validation warnings ({len(errors)}):", file=sys.stderr)
        for err in errors[:10]:
            print(f"  - {err}", file=sys.stderr)

    # 3. Build, cluster, analyze, and export via graphify APIs.
    G = build.build([combined], directed=True, dedup=False, root=root)
    communities = cluster.cluster(G)
    cohesion = cluster.score_all(G, communities) if hasattr(cluster, "score_all") else {cid: 0.0 for cid in communities}
    community_labels = _label_communities(G, communities)
    god_node_list = analyze.god_nodes(G, top_n=15)
    surprise_list = analyze.surprising_connections(G, communities=communities, top_n=8)
    suggested = analyze.suggest_questions(G, communities, community_labels, top_n=7)
    commit = _git_commit(root)

    # Record Godot files in detection counts for an accurate report.
    det_report = dict(detection)
    gd_count = len(_iter_files(root, (".gd",)))
    tscn_count = len(_iter_files(root, (".tscn",)))
    shader_count = len(_iter_files(root, (".gdshader", ".gdshaderinc")))
    det_report["total_files"] = detection.get("total_files", 0) + gd_count + tscn_count + shader_count

    graph_json_path = out_dir / "graph.json"
    export.to_json(
        G,
        communities,
        str(graph_json_path),
        force=True,
        built_at_commit=commit,
        community_labels=community_labels,
    )
    (out_dir / ".graphify_labels.json").write_text(
        json.dumps({str(k): v for k, v in community_labels.items()}, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    report_md = report.generate(
        G,
        communities,
        cohesion,
        community_labels,
        god_node_list,
        surprise_list,
        det_report,
        {"input": 0, "output": 0},
        str(root),
        suggested_questions=suggested,
        built_at_commit=commit,
    )
    (out_dir / "GRAPH_REPORT.md").write_text(report_md, encoding="utf-8")

    html_written = False
    if not args.no_html:
        html_written = bool(
            export.to_html(
                G,
                communities,
                str(out_dir / "graph.html"),
                community_labels=community_labels,
            )
        )

    print(f"Graph built: {G.number_of_nodes()} nodes, {G.number_of_edges()} edges, {len(communities)} communities")
    print(f"  Godot files indexed: {gd_count} .gd, {tscn_count} .tscn, {shader_count} .gdshader/.gdshaderinc")
    print(f"  Native graphify files: {len(code_paths)} code + {len(doc_nodes)} doc/data nodes")
    print(f"  Outputs: {graph_json_path.relative_to(root)}, graphify-out/GRAPH_REPORT.md" + (", graphify-out/graph.html" if html_written else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
