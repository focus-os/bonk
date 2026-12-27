# AGENTS.md — Godot 4.8 True Native Android Game

## Project Goal
Offline-first, 3D low-poly mobile roguelike (Megabonk-style) compiled into a native Android APK using **Godot 4.8-stable** and GitHub Actions.

## Target Hardware: Samsung Galaxy Tab A9+
- **Architecture:** `arm64-v8a` only for debug APKs (faster builds, smaller downloads).
- **Screen:** 11-inch landscape, `1920x1200` (16:10).
- **Viewport Config:** Base resolution `1280x800`, landscape locked, `stretch/mode="canvas_items"`, `stretch/aspect="expand"`.
- **Tablet Ergonomics:** Anchor touch controls tightly into the bottom-left and bottom-right corners with generous touch targets (80–120px) and safe-area margins so thumbs never strain toward the middle of an 11-inch screen.

## AI-Safe Godot Architecture (Critical)
1. **Code-First Scenes (Avoid Fragile `.tscn` Edits):** Keep `scenes/main.tscn` minimal (just a root `Node3D` with `res://scripts/main.gd` attached). Construct 3D procedural meshes, lighting, camera, terrain, `MultiMeshInstance3D` props, and HUD nodes in GDScript (`scripts/`). This prevents broken `uid://` or sub-resource errors during headless CI exports.
2. **Strict Folder Layout:**
   - `scenes/main.tscn` — Minimal entry scene.
   - `scripts/config/` — Pure data tables (weapons, enemies, upgrades).
   - `scripts/world/` — Deterministic terrain math (`terrain_math.gd`) and procedural arena generation.
   - `scripts/entities/` — Player controller, enemy pools, projectiles, pickups.
   - `scripts/ui/` — Tablet touch controls, HUD, modals.
   - `scripts/main.gd` — Wires world, player, camera, and UI together.

## Adreno 619 / 60 FPS Performance Rules (Non-Negotiable)
1. **Renderer:** Use `gl_compatibility` (`Compatibility` renderer) for rock-solid stability, instant startup, and zero Vulkan shader-compile stutter on mid-range Adreno GPUs.
2. **Instancing:** Always use `MultiMeshInstance3D` for repeated props (trees, rocks), enemies, projectiles, XP gems, and blob shadows.
3. **No Heavy Dynamic Shadows:** Keep `DirectionalLight3D.shadow_enabled = false`. Use flat dark circular blob shadows projected onto `get_terrain_height(x, z)`.
4. **Low-Poly Stylized Look:** Use simple `StandardMaterial3D` with vertex colors or flat albedo, `roughness = 1.0`, `metallic = 0.0`, no expensive post-processing (no SSR, SSIL, SDFGI, or volumetric fog).
5. **Analytical Ground Collision:** Compute ground height and slope normals via pure math in `terrain_math.gd` (`get_terrain_height(x, z)`) instead of heavy mesh colliders.

## Build & Workflow Rules
- Pin Godot engine & export templates strictly to `4.8-stable`.
- Use Godot's built-in non-Gradle APK export (`gradle_build/use_gradle_build=false`) for fast CI builds.
- Keep edits strictly scoped to the requested milestone. Do not invent enemies, weapons, or title screens early.
- Commit and push directly to `main` so GitHub Actions builds a fresh downloadable APK artifact.
