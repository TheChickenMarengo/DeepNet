# Milestone 2a: Persona Creator, Implementation Plan

> **For agentic workers:** use superpowers:executing-plans (or subagent-driven-development). Steps use `- [ ]` checkboxes. TDD: watch each task's tests fail before writing the code.

**Status:** draft updated with the owner's answers (2026-12-10); waiting for the go-ahead.

**Goal:** A deep, mostly cosmetic persona creator. It comes first in milestone 2, and the persona it makes is the one you fly in every run.

**Owner decisions (2026-12-10):**
- The look is mostly cosmetic. Stats don't come from looks; a few gear-driven touches show what your deck is.
- Persona first. The real-world (meat) body waits for milestone 3.
- Humanoid only for now. Keep the `archetype` field (always `&"humanoid"`) so other body types can be added later without breaking saved looks.
- Gear touches show by default, with an option to hide them.

**Architecture:**
- A `PersonaLook` resource is plain data: which parts, their sizes, colours, surfaces, extras and motion.
- `PersonaBuilder` is a pure function from `PersonaLook` (plus an optional `DeckDef` for gear touches) to a `Node3D`. It uses no randomness and no scene state, so it can be tested headless.
- The part catalogue lives in `data/parts/*.tres`. Each part is a small recipe of primitive meshes, kept in data and not in code.
- `Persona` (from milestone 1) gets its body from `PersonaBuilder` and no longer hard-codes it.
- The creator screen only edits a `PersonaLook` and shows a live preview.

**Tech:** Godot 4.7.2, GDScript, GUT 9.7.1 (as in milestone 1).

## Global constraints

- Art stays in the house style: primitive geometry, emissive materials and shaders, with no textures. Every part is built from Godot primitive meshes (box, sphere, capsule, cylinder, prism, torus) or `ImmediateMesh` lines.
- Original designs only.
- Performance budget: a persona has at most 64 mesh instances (primitive meshes; raised from 40 once wings, crowns and orbiters were counted) and 1 trail. The web build drops `smoke` and `chrome` to a plain emissive fallback.
- Everything the player picks is saved. A look saved by an older version still loads, with defaults filled in for missing fields.
- All randomness (the Randomize button) goes through `Dice`.

## What you can customise

| Area | Choices |
|---|---|
| Body | Humanoid only for now (more body types later). |
| Parts (per slot) | Head, torso, arms, legs, back. About 6 options per slot at launch (about 30 parts). |
| Proportions | Overall height, plus per-slot length, width and thickness sliders (0.6×–1.6×). |
| Surface (per part) | Neon solid, glass, wireframe, smoke (shader), liquid chrome (shader). |
| Colour | Primary, accent and glow colours; glow strength; pulse pattern (steady, breathe, heartbeat, glitch). |
| Extras | Wings (3 styles), halo or crown, orbiters (1–6 small shapes, choice of shape), aura. |
| Trail | None, ribbon, particles, data glyphs. Uses the trail colour. |
| Sigil | 3 layered shapes (choice of shape, rotation, colour). Shown on the chest, the trail and your grid marker. |
| Motion | Smooth, twitchy or floaty. Changes idle bob, banking and turn smoothing only, not speed. |
| Gear touches | Armour rating adds that many plates, Mask adds a faint shimmer, and a risky (hot) connection makes the persona flicker. On by default; a "Show gear on persona" toggle hides them (saved in the look as `show_gear`). |

Locked parts show a padlock and the reason ("Earn 5,000¥", "Finish a job for…"). The unlock rules arrive with the career loop; for 2a, every part is unlocked behind a `dev_unlock_all` setting that defaults to true.

## Tasks

### Task 1: `PersonaLook` data

**Files:** create `scripts/look/persona_look.gd`, `tests/unit/look/test_persona_look.gd`

- `class_name PersonaLook extends Resource`
- `@export` fields: `version: int`, `archetype: StringName`, `parts: Dictionary` (slot → part id), `scale: Dictionary` (slot → Vector3), `height: float`, `surfaces: Dictionary` (slot → surface id), `primary`, `accent`, `glow: Color`, `glow_strength: float`, `pulse: StringName`, `extras: Dictionary`, `trail: StringName`, `sigil: Array[Dictionary]`, `motion: StringName`, `show_gear: bool = true`
- `static func default_look() -> PersonaLook` (humanoid)
- `func clamped() -> PersonaLook` (copy with every value in range)
- `func to_dict()` / `static func from_dict(d)`, which fill missing keys with defaults and ignore unknown ones

**Tests:**
- the default look is humanoid with every slot filled
- clamping of scales, height and glow
- `from_dict` of an old dict with missing keys
- `from_dict` with unknown keys
- a round trip keeps equality

### Task 2: Part catalogue

**Files:** create `scripts/look/part_def.gd`, `scripts/look/part_catalog.gd`, `tools/build_parts.gd`, `data/parts/*.tres`, `tests/unit/look/test_part_catalog.gd`

- `PartDef` fields:
  - `id`, `slot`, `archetypes` (the archetypes it's offered with first)
  - `pieces: Array[Dictionary]`, each `{shape, size, offset, rotation, role}`, where role is `primary`, `accent` or `glow`
  - `attach: Dictionary` (named attachment points)
  - `unlock: StringName`
- `PartCatalog.parts_for(slot)`. Every part declares `archetypes = [&"humanoid"]` for now.
- Around 30 parts in total. They are generated by `tools/build_parts.gd`, like milestone 1's data.

**Tests:**
- every slot has at least 4 parts
- every piece's shape is a known primitive
- no part exceeds 8 pieces
- ids are unique

### Task 3: `PersonaBuilder`

**Files:** create `scripts/look/persona_builder.gd`, `shaders/persona_smoke.gdshader`, `shaders/persona_chrome.gdshader`, `tests/unit/look/test_persona_builder.gd`

- `static func build(look: PersonaLook, deck: DeckDef = null, web := false) -> Node3D`
- Parts are placed on archetype attachment points and scaled per slot. Each surface maps to a material: on the web build, smoke and chrome fall back to emissive. Extras, the sigil (a `Sprite3D`-free mesh decal), armour plates (count = `deck.armor`), the Mask shimmer and the hot flicker are added as children with known names.

**Tests:**
- mesh count stays within 64 for the biggest possible look
- armour 3 gives 3 plates
- a hot deck adds the flicker node
- `show_gear = false` adds no plates, shimmer or flicker
- web mode uses no shader materials
- the same look gives the same tree (deterministic)

### Task 4: Motion styles and trail

**Files:** create `scenes/persona/persona_motion.gd`, `scenes/persona/persona_trail.gd`, tests in `tests/scene/test_persona.gd`

- Motion styles change idle bob, bank angle and turn smoothing. Speed, acceleration and drag are unchanged.
- The trail is a ribbon or particles that follow the persona.

**Tests:**
- every motion style gives the same distance flown in 1 s (no gameplay effect)
- the trail exists only when chosen

### Task 5: Persona uses the look

**Files:** modify `scenes/persona/persona.gd`

- `Persona.apply_look(look, deck)` swaps in the built body.
- Milestone 1's body becomes the Humanoid default.

**Tests:**
- the existing persona tests still pass
- `apply_look` replaces the body node

### Task 6: Creator screen

**Files:** create `scenes/ui/persona_creator.gd`, `scenes/ui/orbit_preview.gd`, `tests/scene/test_persona_creator.gd`

- Layout: a live 3D preview on the left (drag to orbit, scroll to zoom, a "fly test" button that runs a short animation). Tabs on the right: Parts, Shape, Surface, Colour, Extras, Trail, Sigil, Motion.
- Buttons: Randomize (all, or the current tab only), Undo/Redo (50 steps), Reset tab, and Save / Load preset (up to 10 presets in `user://looks/`).
- Gear touches show in the preview using the current deck, with the "Show gear on persona" toggle on the Extras tab.
- Works with mouse and keyboard; a controller can come later.

**Tests:**
- changing a slider updates the preview within one frame
- undo restores the previous look
- Randomize with a seeded `Dice` is reproducible
- saving and loading a preset round-trips

### Task 7: Game flow

**Files:** modify `scenes/main/main.gd`, `README.md`

- Title → "New persona" or "Continue" → creator → job briefing → grid → run.
- The pause menu gets a read-only look preview.
- The persona you made is the one on the grid and in the host.
- The grid marker shows your sigil.

**Tests:**
- the main flow test passes through the creator
- the grid persona has the saved look

### Task 8: Builds and the owner's look

- Export all four builds. Check the creator on the web build: shader fallbacks apply, and there are no errors.
- Tell the owner how to try it.

## Out of scope for 2a (later in milestone 2 or 3)

- Unlock rules (money, karma, job rewards): they come with the career loop. The fields exist now.
- Name and skill point-buy: these are character creation proper and come next in milestone 2. The creator leaves room for them as tabs.
- Real-world body: milestone 3.
- A controller or gamepad: later.

## Owner answers

1. Humanoid only for now; keep it simple.
2. Gear touches show by default, with an option to hide them.
