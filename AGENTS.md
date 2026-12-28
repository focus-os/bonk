# AGENTS.md

## Environment
- `godot` (4.8-stable) is preinstalled via `.agents/environment.json` in `PATH` or `~/.local/bin/godot`. **NEVER download Godot binaries.**

## Token-Efficient Workflow
1. Read `REPO_MAP.md` first before exploring files.
2. Inspect only the specific line ranges needed; avoid opening full `.tscn`, `.tres`, `.import`, or `.uid` files unless required.
3. Verify edits with `bash scripts/verify.sh` (never raw verbose Godot stdout). Use `--all` for full checks or `--import` after adding assets.
4. Run `python3 scripts/generate_repo_map.py` before committing when files or functions change.
5. Keep final replies terse.

## Stack & Target Rules
- **Engine:** Godot 4.8-stable, typed GDScript, Jolt Physics target, shadowless Mobile/Compatibility (`gl_compatibility`, `DirectionalLight3D.shadow_enabled = false`) targeting 60 FPS on Galaxy Tab A9+ (Adreno 619, `arm64-v8a`, `1280x800` landscape `canvas_items`/`expand`).
- **Instancing & Math:** Use `MultiMeshInstance3D` for repeated meshes/entities/blob shadows and analytical `terrain_math.gd` ground height. No SSR/SSIL/SDFGI/volumetric fog.
- **Code-First Scenes:** Keep `scenes/main.tscn` minimal (root `Node3D` + `res://scripts/main.gd`). Build meshes, lighting, camera, and HUD in GDScript.
- **Layout:** `scripts/{config,world,entities,ui,audio,shaders,tools}/`, `scripts/main.gd`.
- **Builds:** Non-Gradle APK export (`gradle_build/use_gradle_build=false`). Commit and push to `main` for GitHub Actions APK builds.
