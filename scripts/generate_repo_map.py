#!/usr/bin/env python3
"""Generate a compact REPO_MAP.md for token-efficient Godot repository navigation."""

from __future__ import annotations

import os
import re
from pathlib import Path

EXCLUDED_DIRS = {
    ".git",
    ".godot",
    "addons",
    "build",
    "dist",
    "export",
    "exports",
    "__pycache__",
}

CODE_EXTS = {".gd", ".tscn", ".gdshader", ".gdshaderinc"}


def is_excluded(rel_parts: tuple[str, ...]) -> bool:
    return any(part in EXCLUDED_DIRS for part in rel_parts)


def collect_files(root: Path) -> list[Path]:
    found: list[Path] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDED_DIRS)
        rel_dir = Path(dirpath).relative_to(root)
        if rel_dir.parts and is_excluded(rel_dir.parts):
            continue
        for name in sorted(filenames):
            if name == "project.godot" or Path(name).suffix in CODE_EXTS:
                found.append(Path(dirpath) / name)
    return sorted(found, key=lambda p: p.relative_to(root).as_posix())


def build_tree(root: Path, files: list[Path], max_depth: int = 3) -> list[str]:
    rels = [f.relative_to(root).parts for f in files]
    node: dict = {}
    for parts in rels:
        cur = node
        for i, part in enumerate(parts):
            if i == max_depth - 1 and i < len(parts) - 1:
                cur.setdefault(f"{part}/...", None)
                break
            cur = cur.setdefault(part, {} if i < len(parts) - 1 else None)

    lines: list[str] = []

    def render(d: dict, prefix: str = "") -> None:
        dirs = sorted(k for k, v in d.items() if isinstance(v, dict))
        leaves = sorted(k for k, v in d.items() if v is None)
        entries = [(k, True) for k in dirs] + [(k, False) for k in leaves]
        for idx, (name, is_dir) in enumerate(entries):
            last = idx == len(entries) - 1
            branch = "└── " if last else "├── "
            lines.append(f"{prefix}{branch}{name}{'/' if is_dir else ''}")
            if is_dir:
                render(d[name], prefix + ("    " if last else "│   "))

    render(node)
    return lines


def parse_gd(path: Path) -> dict:
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    class_name = None
    extends = None
    export_lines: list[int] = []
    funcs: list[tuple[str, int, int]] = []

    func_pat = re.compile(r"^(\s*)(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(")
    export_pat = re.compile(r"^@export(?:_[A-Za-z0-9_]+)?(?:\([^)]*\))?\s+")
    class_pat = re.compile(r"^class_name\s+([A-Za-z_][A-Za-z0-9_]*)")
    extends_pat = re.compile(r"^extends\s+([^\s#]+)")

    # Collect raw function starts with indentation.
    raw_funcs: list[tuple[int, str, int]] = []
    top_class_starts: list[tuple[int, int]] = []
    inner_class_pat = re.compile(r"^(\s*)class\s+[A-Za-z_][A-Za-z0-9_]*")

    # Precompute triple-quoted string membership per 1-indexed line.
    in_tq: list[bool] = [False] * (len(lines) + 1)
    quote_tok: str | None = None
    for i, line in enumerate(lines, start=1):
        was_in = quote_tok is not None
        pos = 0
        while pos < len(line):
            if quote_tok is None:
                if line[pos] == "#":
                    break
                if line[pos:pos + 3] in ('"""', "'''"):
                    quote_tok = line[pos:pos + 3]
                    pos += 3
                    continue
                if line[pos] in ('"', "'"):
                    q = line[pos]
                    pos += 1
                    while pos < len(line):
                        if line[pos] == "\\":
                            pos += 2
                            continue
                        if line[pos] == q:
                            pos += 1
                            break
                        pos += 1
                    continue
            else:
                if line[pos:pos + 3] == quote_tok:
                    quote_tok = None
                    pos += 3
                    continue
            pos += 1
        in_tq[i] = was_in

    for i, line in enumerate(lines, start=1):
        if in_tq[i]:
            continue
        stripped = line.strip()
        if class_name is None:
            m = class_pat.match(stripped)
            if m and not line[0:1].isspace():
                class_name = m.group(1)
        if extends is None:
            m = extends_pat.match(stripped)
            if m and not line[0:1].isspace():
                extends = m.group(1)
        if not line[0:1].isspace() and export_pat.match(line):
            export_lines.append(i)
        fm = func_pat.match(line)
        if fm:
            indent = len(fm.group(1).expandtabs(4))
            raw_funcs.append((indent, fm.group(2), i))
        cm = inner_class_pat.match(line)
        if cm:
            top_class_starts.append((len(cm.group(1).expandtabs(4)), i))

    # Build contiguous @export blocks (allowing intervening comments/blanks).
    export_blocks: list[tuple[int, int]] = []
    if export_lines:
        start = prev = export_lines[0]
        for ln in export_lines[1:]:
            intervening = lines[prev:ln - 1]
            if all((not s.strip()) or s.lstrip().startswith("#") for s in intervening):
                prev = ln
            else:
                export_blocks.append((start, prev))
                start = prev = ln
        export_blocks.append((start, prev))

    # Determine end line for each function.
    n = len(lines)
    for indent, name, start in raw_funcs:
        end = start
        paren_depth = lines[start - 1].count("(") - lines[start - 1].count(")")
        in_sig = paren_depth > 0 or not re.sub(r"#.*$", "", lines[start - 1]).rstrip().endswith(":")
        for j in range(start + 1, n + 1):
            ln = lines[j - 1]
            if in_tq[j]:
                end = j
                continue
            if in_sig:
                end = j
                paren_depth += ln.count("(") - ln.count(")")
                if paren_depth <= 0 and re.sub(r"#.*$", "", ln).rstrip().endswith(":"):
                    in_sig = False
                continue
            stripped = ln.strip()
            if not stripped:
                continue
            cur_indent = len(ln[: len(ln) - len(ln.lstrip())].expandtabs(4))
            if cur_indent <= indent and not stripped.startswith("#"):
                break
            end = j
        # Trim trailing comment-only lines belonging to next declaration.
        while end > start and not in_tq[end] and lines[end - 1].lstrip().startswith("#"):
            end -= 1
        funcs.append((name, start, end))

    return {
        "class_name": class_name,
        "extends": extends,
        "export_blocks": export_blocks,
        "funcs": funcs,
    }


def parse_tscn(path: Path) -> list[str]:
    text = path.read_text(encoding="utf-8", errors="replace").splitlines()
    ext_scripts: dict[str, str] = {}
    nodes: list[dict] = []
    cur: dict | None = None

    ext_pat = re.compile(r'^\[ext_resource\s+(.*)\]$')
    node_pat = re.compile(r'^\[node\s+(.*)\]$')
    attr_pat = re.compile(r'([A-Za-z_][A-Za-z0-9_]*)="([^"]*)"')
    script_pat = re.compile(r'^script\s*=\s*ExtResource\("?([^"\)]+)"?\)')

    for line in text:
        s = line.strip()
        if s.startswith("["):
            if cur is not None:
                nodes.append(cur)
                cur = None
            em = ext_pat.match(s)
            if em:
                attrs = dict(attr_pat.findall(em.group(1)))
                res_id = attrs.get("id")
                res_path = attrs.get("path", "")
                if res_id and (attrs.get("type") == "Script" or res_path.endswith(".gd")):
                    ext_scripts[res_id] = res_path
                continue
            nm = node_pat.match(s)
            if nm:
                attrs = dict(attr_pat.findall(nm.group(1)))
                inst = re.search(r'instance=ExtResource\("?([^"\)]+)"?\)', nm.group(1))
                cur = {
                    "name": attrs.get("name", "?"),
                    "type": attrs.get("type", "Instance" if inst else ""),
                    "parent": attrs.get("parent"),
                    "script": None,
                }
            continue
        if cur is not None:
            sm = script_pat.match(s)
            if sm:
                cur["script"] = ext_scripts.get(sm.group(1), sm.group(1))

    if cur is not None:
        nodes.append(cur)

    lines: list[str] = []
    for node in nodes:
        parent = node["parent"]
        if parent is None:
            depth = 0
        elif parent == ".":
            depth = 1
        else:
            depth = parent.count("/") + 2
        indent = "  " * depth
        label = f"{node['name']} [{node['type']}]" if node["type"] else node["name"]
        if node["script"]:
            label += f" -> {node['script']}"
        lines.append(f"{indent}- {label}")
    return lines


def parse_shader(path: Path) -> dict:
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    shader_type = None
    render_mode = None
    uniforms: list[str] = []
    funcs: list[tuple[str, int, int]] = []

    st_pat = re.compile(r"^\s*shader_type\s+([A-Za-z0-9_]+)\s*;")
    rm_pat = re.compile(r"^\s*render_mode\s+([^;]+);")
    uni_pat = re.compile(r"^\s*uniform\s+[A-Za-z0-9_]+\s+([A-Za-z_][A-Za-z0-9_]*)")
    fn_pat = re.compile(r"^\s*void\s+(vertex|fragment)\s*\(\s*\)")

    brace_depth = 0
    active_fn: tuple[str, int] | None = None

    for i, raw in enumerate(lines, start=1):
        line = re.sub(r"//.*", "", raw)
        if shader_type is None:
            m = st_pat.match(line)
            if m:
                shader_type = m.group(1)
        if render_mode is None:
            m = rm_pat.match(line)
            if m:
                render_mode = " ".join(m.group(1).split())
        um = uni_pat.match(line)
        if um:
            uniforms.append(um.group(1))
        if active_fn is None:
            fm = fn_pat.match(line)
            if fm:
                active_fn = (fm.group(1), i)
        opens = line.count("{")
        closes = line.count("}")
        if active_fn is not None:
            start_depth = brace_depth
            brace_depth += opens - closes
            if (opens > 0 or start_depth > 0) and brace_depth <= 0:
                funcs.append((active_fn[0], active_fn[1], i))
                active_fn = None
                brace_depth = 0
        else:
            brace_depth = max(0, brace_depth + opens - closes)

    return {
        "shader_type": shader_type,
        "render_mode": render_mode,
        "uniforms": uniforms,
        "funcs": funcs,
    }


def parse_project_godot(path: Path) -> dict:
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    section = ""
    autoloads: list[str] = []
    renderer: dict[str, str] = {}
    physics: dict[str, str] = {}
    inputs: list[str] = []
    seen_inputs: set[str] = set()

    sec_pat = re.compile(r"^\[([^\]]+)\]$")
    kv_pat = re.compile(r'^([A-Za-z0-9_./"-]+)\s*=\s*(.*)$')

    for raw in lines:
        s = raw.strip()
        if not s or s.startswith(";"):
            continue
        sm = sec_pat.match(s)
        if sm:
            section = sm.group(1)
            continue
        km = kv_pat.match(s)
        if not km:
            continue
        key, val = km.group(1).strip('"'), km.group(2).strip()
        if section == "autoload":
            autoloads.append(f"{key}={val}")
        elif section == "rendering" and key.startswith("renderer/rendering_method"):
            renderer[key] = val.strip('"')
        elif section == "physics" and "physics_engine" in key:
            physics[key] = val.strip('"')
        elif section == "input" and key not in seen_inputs:
            # Input keys can span multiple lines with `{...}` dict values.
            if val.startswith("{"):
                seen_inputs.add(key)
                inputs.append(key)

    return {
        "autoloads": autoloads,
        "renderer": renderer,
        "physics": physics,
        "inputs": inputs,
    }


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    files = collect_files(root)

    out: list[str] = ["# REPO_MAP", ""]
    out.append("## Tree")
    out.append("```text")
    out.extend(build_tree(root, files))
    out.append("```")
    out.append("")

    proj_file = root / "project.godot"
    if proj_file.exists():
        pg = parse_project_godot(proj_file)
        out.append("## project.godot")
        if pg["renderer"]:
            ren = ", ".join(f"{k}={v}" for k, v in pg["renderer"].items())
        else:
            ren = "default"
        if pg["physics"]:
            phy = ", ".join(f"{k}={v}" for k, v in pg["physics"].items())
        else:
            phy = "default"
        out.append(f"- renderer: {ren}")
        out.append(f"- physics: {phy}")
        out.append(f"- autoloads: {', '.join(pg['autoloads']) if pg['autoloads'] else 'none'}")
        out.append(f"- inputs: {', '.join(pg['inputs']) if pg['inputs'] else 'none'}")
        out.append("")

    gd_files = [f for f in files if f.suffix == ".gd"]
    if gd_files:
        out.append("## GDScript")
        for f in gd_files:
            rel = f.relative_to(root).as_posix()
            info = parse_gd(f)
            hdr = f"### {rel}"
            meta_parts: list[str] = []
            if info["class_name"]:
                meta_parts.append(f"class_name {info['class_name']}")
            if info["extends"]:
                meta_parts.append(f"extends {info['extends']}")
            if info["export_blocks"]:
                blocks = ", ".join(f"L{a}-L{b}" if a != b else f"L{a}" for a, b in info["export_blocks"])
                meta_parts.append(f"@export {blocks}")
            out.append(hdr + (f" ({'; '.join(meta_parts)})" if meta_parts else ""))
            if info["funcs"]:
                funcs_str = ", ".join(f"{name}:L{s}-L{e}" for name, s, e in info["funcs"])
                out.append(f"- {funcs_str}")
        out.append("")

    tscn_files = [f for f in files if f.suffix == ".tscn"]
    if tscn_files:
        out.append("## Scenes")
        for f in tscn_files:
            rel = f.relative_to(root).as_posix()
            out.append(f"### {rel}")
            out.extend(parse_tscn(f))
        out.append("")

    shader_files = [f for f in files if f.suffix in {".gdshader", ".gdshaderinc"}]
    if shader_files:
        out.append("## Shaders")
        for f in shader_files:
            rel = f.relative_to(root).as_posix()
            info = parse_shader(f)
            parts: list[str] = []
            if info["shader_type"]:
                parts.append(f"type={info['shader_type']}")
            if info["render_mode"]:
                parts.append(f"mode={info['render_mode']}")
            if info["uniforms"]:
                parts.append(f"uniforms=[{', '.join(info['uniforms'])}]")
            if info["funcs"]:
                fn_str = ", ".join(f"{n}:L{s}-L{e}" for n, s, e in info["funcs"])
                parts.append(f"fns=[{fn_str}]")
            out.append(f"- {rel}: {'; '.join(parts)}" if parts else f"- {rel}")
        out.append("")

    map_path = root / "REPO_MAP.md"
    map_path.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8")
    print(f"Wrote {map_path.name} ({len(files)} files)")


if __name__ == "__main__":
    main()
