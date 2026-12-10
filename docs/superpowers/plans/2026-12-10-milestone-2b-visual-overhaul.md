# Milestone 2b: Visual Overhaul ("Gritty 90s"), Implementation Plan

> **For agentic workers:** use superpowers:executing-plans. Steps use `- [ ]` checkboxes. TDD for everything with logic; visual tasks end with a look check (screenshots under a virtual display) and a short video for the owner.

**Status:** direction approved by the owner after the look test (2026-12-10); movement reworked per their feedback. Waiting for answers to the questions at the end.

**Goal:** Replace the stacked-shapes look with a gritty 1990s cyberpunk netrunning look: properly animated human personas, a dense grid city of corporate hosts, detailed host interiors, and a dramatic encounter freeze. The rules and gameplay don't change.

**Owner decisions (2026-12-10):**
- After seeing the mockups (claude.ai design canvas "DeepNet visual direction mockups"), the owner picked **Street ghost** and **Vector punk** as the closest persona styles.
- Lean **grittier 1990s**, not clean 1980s vector.
- Do this **next**, before the career loop.
- The game said the persona "just bobs and floats", the avatar "looks silly", and the landscape is "boring and empty, just boxes of nothing". Every task here answers one of those.
- After the look-test video (prototypes/lookdev): "looks so much better". **No flying.** Moving through the DeepNet should be fluid, like a Japanese anime: running, dashing, jumping and so on. **Programs you run can alter your movement.** (Recorded in the design doc, section 6.2.)

**Inspiration, kept original:** 1970s CRT terminals, 1980s vector arcade, and 1990s cyberpunk film, anime and tabletop netrunning art. We take the mood (rain-soaked neon, sodium light, grime, chunky decks, glitch) but no names, logos, characters or art from any existing game or film. The global constraint "Original IP only" from milestone 1 still holds.

**Architecture:**
- Rules code (`RunState`, `Encounter`, operations, tally) is untouched, except for the movement programs in Task M2, which need the owner's approval of a rules-sheet addition first.
- `Persona` movement is replaced: free flight becomes an on-foot movement controller (Task M1). Collision, node entry and detection keep working the same way.
- A persona's look becomes a **rigged, animated human figure** (`PersonaRig`). The style kit and the parts are attached to its bones.
- A shared **retro post-process** (`RetroFX`) gives every scene the 90s screen: low internal resolution, ordered dithering, scanlines, colour bleed, grain and a slight CRT curve.
- Environments get dedicated builders: `GridCity` and a detailed `CathedralKit`. Everything stays original geometry plus procedural shaders, apart from the one CC0 character and animation pack.

## Art direction (the bible every task follows)

- **Palette:** night blue-black, sodium orange, toxic green, with cyan and magenta as the netrunning accents. Gold for Kessler-Mori. Colour is lit and dirty, never flat white bloom.
- **Grime:** fog and smog layers, drifting data "rain", flickering signs, scan noise, chromatic edges, film grain. Surfaces carry procedural dirt and wear (noise in the shader, no texture files).
- **Shapes:** hard-edged, low-poly and chunky, readable silhouettes. Hosts are landmarks you can identify from 1 km away.
- **Motion:** everything that matters moves: packets on highways, sweeping searchlights, scrolling glyph pillars, idle animations on IC.
- **Screen:** a "90s screen" filter (on by default, strength slider and off switch in Settings) with low internal resolution, dither, scanlines and a slight curve. It respects "reduce flashing".

## Global constraints

- **Third-party assets:** CC0 only, listed in `CREDITS.md`. The one planned pack is **Quaternius' Universal Animation Library** (CC0, glTF, Godot-ready humanoid rig, 120+ animations). If it can't be downloaded or doesn't fit, the fallback is Kenney's CC0 character assets.
- **Performance:** desktop holds 60 fps at 1080p on a mid-range GPU. The web build drops SSR and volumetric fog, and halves particle counts, but must not error.
- **Old saves:** saved persona looks (v1) migrate to v2. Unknown or old parts fall back to the kit's defaults.
- **Accessibility:** the existing flood strength, "reduce flashing" and show-dice settings keep working. The new screen filter gets its own strength and off switch.

## Tasks

### Task 0: Get the character pack

**Needs the owner first:** this environment can't reach the pack's download host yet. Claude proposes adding the exact host (e.g. `opengameart.org` or the itch.io download host) to the "deepnet" environment. The owner approves it in the prompt.

**Files:** `assets/characters/ual/` (the GLB with the mannequin and animations, plus the licence file), `CREDITS.md`

- [ ] **Step 1:** Download the Standard (free, CC0) Universal Animation Library, and the free Standard version of Universal Animation Library 2 if it adds movement clips (slides, vaults, wall runs). Keep only the base mannequin and the clips we use: idle, walk, jog, sprint, jump start/loop/land, roll, punch/cast, hit reactions, and any slide, vault or climb clips. Moves with no clip (wall run, air dash) get procedural poses layered on the nearest clip (Task M1).
- [ ] **Step 2:** Import it in Godot. Check the skeleton bone names and that the clips play on the mannequin with no retargeting.
- [ ] **Step 3:** Add a test that loads the GLB and asserts the skeleton and the clip names exist. Commit it, and list the pack in CREDITS.

### Task M1: Anime-style movement (replaces flying)

**Do this first, as a playable prototype with a video, before the environments.** How movement feels decides how the grid and hosts are built.

**Files:** `scenes/persona/persona.gd` (movement rewrite), `scenes/persona/move_state.gd` (pure: the state machine and its numbers), `scenes/persona/follow_camera.gd`, `prototypes/movement/` (a test course), tests

- **Moves:**
  - Run (with momentum and a lean into turns) and sprint (hold Shift).
  - Jump with variable height, a double jump (a glyph platform flashes underfoot) and coyote time.
  - Slide (Ctrl while sprinting); air dash (a short burst in any direction with an afterimage).
  - Wall run along vertical surfaces, with a wall jump off them.
  - Vault over low obstacles, and a ledge grab and climb-up.
  - **Highway riding:** jump onto a data highway and surf along it at speed, hopping off anywhere.
- **Feel:**
  - Fast acceleration, short skids and a small hitstop on landings.
  - Speed lines and a camera FOV kick when sprinting or dashing, and the camera leans with the run.
  - Animations blend so that one move flows into the next (jump → dash → wall run → land into a run).
- **Controls:**
  - Keyboard and mouse: WASD, Space jump, Shift sprint/dash, Ctrl slide, E interact. A controller is supported later.
  - The input map changes: `move_up`/`move_down` become `jump`, `sprint`, `slide` and `dash`.
- **Rules stay the same:** node entry, detection radius and operations work as now. Movement only changes how you get there. Loud moves (dash, highway riding) could make IC notice you sooner. That is an owner decision (question below), not in by default.
- **Tests:**
  - The state machine and its numbers: jump height, double jump only once, dash cooldown, wall-run time limit, slide only from a sprint, coyote time.
  - Headless physics tests on a small test course: you can clear a gap with a double jump but not a single one, and you can climb a wall with a wall run and jump.

### Task M2: Movement programs

**Needs the owner first:** this adds programs to the rules sheet (section 3), so the numbers need approval before any rules code.

- Movement programs load on the deck like the existing ones and are rated 1–Core. Each is triggered with a key, with a cooldown, and its rating scales the effect.
- **Proposed set:**
  - **Blink:** teleport a few metres forward through thin barriers, with a glitch afterimage.
  - **Overclock:** a burst of extra speed and quicker dashes for a few seconds.
  - **Gravity Hack:** higher jumps, a triple jump and a slow fall.
  - **Wallwalker:** longer wall runs, and running up walls.
  - **Tether:** a data line that zips you to an anchor point.
  - **Rail Rider:** ride data highways faster and switch between them in mid-air.
- **Tie to the rules (proposal):**
  - Running a movement program is a quick test against the host's Control, like a tiny operation, so a failure adds to the security tally.
  - Programs take deck memory, so loading Blink can mean leaving Probe behind.
  - Exact numbers go on the rules sheet for the owner to approve.
- **Tests:** each program's effect, cooldown and rating scale; the tally is added on a failed test; programs that aren't loaded can't be triggered.

### Task 1: RetroFX, the 90s screen

**Files:** `scripts/fx/retro_settings.gd` (pure: which effects are on and how strong), `shaders/retro_screen.gdshader`, `scenes/fx/retro_fx.gd`, `scripts/settings.gd` (adds `retro_strength` and `retro_enabled`), Settings panel, tests

- Internal render scale 0.5–1.0 (a SubViewport or Godot's 3D scaling), with 4×4 Bayer dithering against a reduced palette, scanlines, RGB edge split, grain and a vignette plus slight barrel curve.
- On the Compatibility renderer, a cheaper version: scanlines, grain and vignette.
- **Tests:** the settings are saved and clamped. `reduce_flashes` disables flicker and grain pulses. The shader loads on both renderers (a headless load check).

### Task 2: PersonaRig, an animated human

**Files:** `scenes/persona/persona_rig.gd`, `scenes/persona/persona_anim.gd` (AnimationTree setup), tests

- `PersonaRig` instances the mannequin and builds an `AnimationTree`:
  - **Locomotion:** the movement states from Task M1 drive it: idle, walk, run, sprint, jump, fall, land, slide, wall run, air dash, vault and highway ride. Each blends smoothly into the next.
  - **Banking:** a procedural roll from sideways velocity (already in Persona).
  - **One-shots:** cast, hit, evade roll, jack-out (a dissolve shader breaks the body into rising voxels).
  - **Idle variety:** breathing, a weight shift, a glance, picked on a timer by the rig's own seeded `Dice` (kept apart from the run's dice, so looks never touch gameplay rolls).
- `Persona` keeps its CharacterBody3D, collision and movement exactly as they are. Only `visual` changes from `PersonaBuilder` shapes to a `PersonaRig`.
- **Tests:** speed 0 → idle state; sprinting → sprint state; airborne → jump or fall; `play_cast()` → cast one-shot active; `play_jack_out()` emits `finished` after the dissolve. Persona speed tests still pass (looks never change speed).

### Task 3: Style kits, Street ghost and Vector punk

**Files:** `scripts/look/style_kit.gd`, `data/kits/street_ghost.tres`, `data/kits/vector_punk.tres`, `scripts/look/persona_look.gd` (v2), `shaders/persona_circuit.gdshader`, `shaders/persona_vector_edge.gdshader`, tests

- **Street ghost:** dark matte bodysuit with emissive circuit lines (procedural, triplanar), a long data-coat with swinging tails (SpringBoneSimulator3D), a visor, and a blade or deck on the back. Options: coat length and cut, visor style, hood, collar, circuit pattern, the back item.
- **Vector punk:** a hard-edged faceted body drawn with glowing edges (edge shader plus an inverted-hull outline), a spiked crest that springs as you move, a studded jacket, and glitch scan bands. Options: crest shape and height, jacket, spikes, edge thickness, scan colour.
- Shared options carried over from milestone 2a: colours (main, accent, glow), glow strength and pulse, trail, the three-layer sigil (now worn as a back patch and a grid marker), motion style (adjusts the idle stance, run style and landing, never speed), and the gear toggle (armour shows as plating on the coat or jacket).
- `PersonaLook` v2 adds `kit` and per-kit options. A v1 look migrates: its colours, sigil, trail, motion and gear toggle are kept, the kit is Street ghost, and the shapes reset.
- **Tests:** both kits build within budget (≤ 70k triangles, ≤ 12 materials); v1 → v2 migration keeps the colours and sigil; options are clamped; the gear toggle hides the plating.

### Task 4: Creator rework

**Files:** `scenes/ui/persona_creator.gd`, `scenes/ui/orbit_preview.gd`, tests

- First choose a kit (two big cards with turntable previews), then the tabs for that kit plus the shared tabs.
- The preview plays the idle animation. Move test plays run → jump → air dash → land → cast.
- Restyled to the 90s deck look (Task 8 fonts and panels).
- Undo, randomize, presets and Done keep working (the existing tests are updated).

### Task 5: The grid city (built for running)

**Files:** `scenes/grid/grid_city.gd`, `scenes/grid/landmarks.gd`, `shaders/grid_floor.gdshader` (rework), `shaders/data_rain.gdshader`, `shaders/sky_smog.gdshader`, tests

- **Built to move through:** rooftops at jumpable heights, gaps, walls to run along, and highways you can ride between districts. You choose a route to each host instead of flying there.
- **Ground:** a dirty grid floor that fades into fog, with puddle-like reflective patches (SSR on desktop, a cheap fake on web).
- **Sky:** a smog layer lit sodium-orange from below, and a low hazy moon or sun with scan stripes. Data rain falls through it.
- **Skyline:**
  - Each host is a landmark: Kessler-Mori is a stepped gold ziggurat with a beacon; Halberd Security a black monolith with a red searchlight; Civic Transit stacked turning rings; Redline Clinic a cracked pink crystal.
  - Twenty or so filler arcology blocks with lit window grids and flickering neon signs (made-up brands, procedural text).
- **Data highways:** curved tubes with packets flowing along them (MultiMesh) and other decker personas running along rooftops and riding the highways (the same rig, random kits and colours, picked by a seeded `Dice` of their own, since all randomness goes through `Dice`).
- **Ridges:** wireframe mountain lines on the horizon.
- **HUD:** a radar showing hosts and your bearing to the target.
- **Tests:** every landmark exists and is enterable only for Kessler-Mori (the grid test still passes); traffic stays within a node budget; the radar bearing points to the target.

### Task 6: The data cathedral (built for running)

**Files:** `scenes/host/themes/cathedral/cathedral_kit.gd` (rework), `shaders/stained_data.gdshader`, `shaders/glyph_pillar.gdshader`, `scenes/host/ic_models.gd`, tests

- **Built to move through:** side galleries, a choir loft you reach by wall-running or climbing, ledges, and pews and rubble to vault. Routes between rooms can avoid an IC's beam.
- **Architecture:** nested gothic arches and ribbed vaults per room (procedural meshes), and pillars scrolling hex glyphs. A stained-glass wall is made of animated data blocks, and gold light beams fall through dust motes.
- **Floor and grime:** a reflective floor, plus grime and wear on every surface.
- **The crypt:** darker and greener, holding the data store as a gold reliquary that opens when you decrypt.
- **IC models, each animated:**
  - Watcher: an eye-lantern on a chain, with an iris that tracks you.
  - Shredder: a bladed sentinel statue that unfolds its blades when it hunts.
  - Neuroburn: a dark winged figure with a burning red core.
  - Each shows its detection cone as a faint sweeping beam.
- **Tests:** one room per node and the existing host tests still pass; every IC kind builds a model with an `AnimationPlayer` that has `idle` and `hunt`; detection cone length = the detection radius.

### Task 7: The freeze (encounter presentation)

**Files:** `scenes/ui/encounter_panel.gd` (restyle), `scenes/fx/freeze_fx.gd`, `scenes/ui/dice_tray.gd`, tests

- When an encounter starts:
  - The world desaturates and slows to a still (the RetroFX freeze parameter).
  - The camera cuts to a two-shot of you and the IC.
  - The persona and IC take combat stances.
- **Actions:** each plays its animation and effect.
  - Attack: a cast animation and a beam to the target.
  - Evade: the dodge roll.
  - Deceive: a glitch shimmer.
  - Jack out: the dissolve.
  - When you get hit: a hit reaction and the colour split.
- **UI:**
  - Programs as chunky deck cards.
  - An initiative strip.
  - A green-phosphor log.
  - A dice tray that shows the rolled dice tumbling, with exploding sixes stacking.
- **Tests:** the encounter panel tests still pass; starting an encounter sets the freeze on and the camera to the two-shot; ending it restores both; each action triggers the matching animation call.

### Task 8: 90s deck HUD and fonts

**Files:** `scenes/ui/theme_util.gd`, HUD, ops menu, dice log, title, briefing, result screens, `assets/fonts/` (add Share Tech Mono and VT323, both OFL), `CREDITS.md`

- **Style:** panels look like a 1990s cyberdeck, with hard bevels and amber and green readouts. The title screen shows a slow camera drift over the grid city behind the menu.
- **Tests:** the existing HUD tests still pass; fonts load.

### Task 9: Performance, web and the owner's look

- **Budgets and fallbacks:** profile the grid and the cathedral, and keep the desktop budget. Check the web build's fallbacks, with no errors in Chromium.
- **Video:** record a new video under the autopilot (as before) showing the creator, the grid city, the cathedral and a fight. Send it to the owner.
- **Builds:** export all four builds and commit.

## Out of scope (still coming)

- The career loop (jobs, money, upgrades, more hosts, saving), the apartment and hub, the story.
- **Balance:** separately from this plan, the milestone 1 rules make the run very hard: logging on and analyzing usually wake two guards at the entry within seconds. This needs the owner's call before any numbers change. It can be a small task before or after this plan.

## Questions for the owner

1. The "90s screen" filter: on by default, or off by default with an option?
2. Should other deckers' traffic on the grid be just scenery for now, or would you like them to sometimes interact (later milestone)?
3. Movement programs: tie them to the rules (a quick host test that can raise the alarm, and they take deck memory), or keep them as simple abilities with cooldowns?
4. Should loud moves (dashing, highway riding) make IC notice you sooner, so sneaking matters?

## Order of work

1. Task M1 as a playable prototype, plus a video for the owner.
2. Then Tasks 0–4 (character, screen, rig, kits, creator) and Task M2 once its rules are approved.
3. Then Tasks 5–9.
