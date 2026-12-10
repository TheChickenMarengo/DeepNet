# Milestone 1: The Run, Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A playable single run: jack in from the grid, fly a persona through one themed host, run operations against a live security tally, fight or slip past IC in turn-based encounters, and get out with (or without) the file.

**Architecture:** A pure-GDScript rules core (`scripts/rules/`, no Node dependencies, seeded RNG) holds all mechanics and is unit-tested headless with GUT. A `RunState` object (`scripts/run/`) drives one run: node graph, real-time timers that pause during encounters, and signals. 3D scenes (`scenes/`) only read `RunState` and send player intents to it; they never compute rules.

**Tech Stack:** Godot 4 (latest stable 4.x, recorded in `tools/godot_version.txt`), GDScript, GUT 9.x for tests, Forward+ desktop / Compatibility web export.

**Spec:** `docs/2026-12-10-netrunner-game-design.md` (design) and `docs/2026-12-10-rules-sheet.md` (rules; every number in this plan comes from it).

## Global Constraints

- Original IP only: no source game name, setting, lore, trademarks or copied rules text. Network is "the DeepNet". Host is "Kessler-Mori Financial". IC are Watcher, Shredder, Neuroburn. Programs are Probe, Spoof, Breach, Siphon, Spike.
- Rules core files (`scripts/rules/**`) must not extend Node or reference scenes; they extend `RefCounted` or `Resource`.
- All randomness goes through one injected `Dice` instance (seedable). No `randi()` / `randf()` anywhere else.
- Content (decker, deck, programs, host, IC, job) lives in `data/*.tres`, not in code.
- Third-party assets: CC0 only, listed in `CREDITS.md`.
- Desktop (Forward+) is the real look. Web (Compatibility) may reduce effects but must not error.
- Psychedelic effects have an intensity slider (0–100%, default 100%) and a flash-reduction toggle.
- Keep encounter resolution behind `Encounter` so a real-time mode can replace it later.
- Test command (from repo root): `godot --headless -d -s --path "$PWD" addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`; exit 0 = pass. Wrapped as `tools/test.sh`.

## Review Focus

1. **Pausing**: real-time timers (operations, patrols, detection rolls, shutdown countdown) must not advance during an encounter or while the game is paused or the window loses focus. → tests in Task 8.
2. **Multiple thresholds in one roll**: a host roll that jumps the tally from 4 to 16 must fire Watcher, Shredder and passive alert, in that order. → test in Task 5.
3. **Leaving mid-action**: jacking out during a download doesn't count the file; jacking out with Neuroburn engaged takes the free attack first, and if that attack fills the body track, the result is flatline, not escape. → tests in Tasks 7 and 8.
4. **Dice edge cases**: TN above 6 with no sixes gives 0 successes; TN below 2 is clamped; spending more Hacking Pool than you have is clamped; a 0-dice pool gives 0 successes and is not a critical failure. → tests in Task 2.
5. **Big rolls**: very many successes never make an operation shorter than 1 s; damage never stages past Deadly or below none; condition tracks never go past 10 or below 0. → tests in Tasks 4 and 6.

---

### Task 0: Repository, Godot and test harness

**Needs the owner first:** an empty private GitHub repository (suggested name `deepnet`). Claude attaches it with `add_repo` (access `push`) and clones it.

**Files:**
- Create: `project.godot`, `.gitignore` (Godot template + `.godot/`, `builds/`), `tools/godot_version.txt`, `tools/install_godot.sh`, `tools/test.sh`, `addons/gut/` (vendored GUT 9.x), `tests/unit/test_smoke.gd`, `CREDITS.md` (GUT listed), `README.md`
- Move: `docs/2026-12-10-netrunner-game-design.md`, `docs/2026-12-10-rules-sheet.md`, this plan → `docs/superpowers/plans/`

- [ ] **Step 1:** `tools/install_godot.sh` downloads the Linux headless-capable editor binary for the version in `tools/godot_version.txt` from the official godotengine GitHub releases, plus the matching export templates, to `~/.local/bin/godot` and the Godot templates folder. Run it. Expected: `godot --version` prints the pinned version.
- [ ] **Step 2:** Create `project.godot` (name "DeepNet", renderer Forward+, main scene set in Task 15), vendor GUT, enable the plugin.
- [ ] **Step 3:** `tests/unit/test_smoke.gd` extends `GutTest` with `test_truth(): assert_true(true)`. Run `tools/test.sh`. Expected: 1 passed, exit 0.
- [ ] **Step 4:** Commit and push to `main`: `chore: project skeleton, Godot pin, GUT harness`.

### Task 1: Owner approves the rules sheet (gate)

- [ ] **Step 1:** Show the owner `docs/2026-12-10-rules-sheet.md`. Ask for changes.
- [ ] **Step 2:** Apply their changes to the sheet. **If any number in this plan changes, update the matching test value in this plan in the same commit.**
- [ ] **Step 3:** Mark the sheet `v1.0 (approved YYYY-MM-DD)`. Commit `docs: rules sheet approved`. No rules code before this commit.

### Task 2: Dice

**Files:** Create `scripts/rules/dice.gd`, `tests/unit/rules/test_dice.gd`

**Interfaces — Produces:**
- `class_name Dice extends RefCounted`
- `func _init(seed_value: int = 0)`: 0 means randomize.
- `func d6() -> int`: one plain die, 1–6.
- `func exploding_die() -> int`: adds again on each 6.
- `func roll(pool: int, tn: int) -> RollResult`: TN clamped to ≥ 2, pool clamped to ≥ 0.
- `class_name RollResult extends RefCounted` (`scripts/rules/roll_result.gd`): `dice: Array[int]`, `tn: int`, `successes: int`, `critical_failure: bool` (pool ≥ 1 and every die == 1).
- `static func clamp_pool_spend(requested: int, available: int) -> int` on `Dice`.
- For tests, `Dice` also has `func force_next(values: Array[int])`, which queues exact die faces that `d6()` returns before it goes back to the RNG.

- [ ] **Step 1: Failing tests**

```gdscript
func test_success_counts():
    var d = Dice.new(1); d.force_next([5, 4, 2, 6, 3])   # the 6 explodes into 6+3 = 9
    var r = d.roll(4, 4)
    assert_eq(r.successes, 3)          # 5, 4, 9
func test_tn_above_six_needs_explosion():
    var d = Dice.new(1); d.force_next([5, 5, 5])
    assert_eq(d.roll(3, 7).successes, 0)
func test_explosion_reaches_high_tn():
    var d = Dice.new(1); d.force_next([6, 2])
    assert_eq(d.roll(1, 8).successes, 1)
func test_tn_clamped_to_two():
    var d = Dice.new(1); d.force_next([1, 2])
    var r = d.roll(2, 0); assert_eq(r.tn, 2); assert_eq(r.successes, 1)
func test_critical_failure_all_ones():
    var d = Dice.new(1); d.force_next([1, 1, 1])
    assert_true(d.roll(3, 4).critical_failure)
func test_zero_pool_not_critical():
    var r = Dice.new(1).roll(0, 4); assert_eq(r.successes, 0); assert_false(r.critical_failure)
func test_pool_spend_clamped():
    assert_eq(Dice.clamp_pool_spend(5, 3), 3); assert_eq(Dice.clamp_pool_spend(-2, 3), 0)
func test_seed_reproducible():
    assert_eq(Dice.new(42).roll(10, 4).dice, Dice.new(42).roll(10, 4).dice)
```

- [ ] **Step 2:** `tools/test.sh -gselect=test_dice` → FAIL (Dice not found).
- [ ] **Step 3:** Implement on top of `RandomNumberGenerator`.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(rules): dice pools with exploding sixes`.

### Task 3: Content types and milestone 1 data

**Files:** Create `scripts/rules/types/{decker_def,deck_def,program_def,host_def,ic_def,tally_event,job_def}.gd`, `data/decker_premade.tres`, `data/deck_premade.tres`, `data/host_kessler_mori.tres`, `data/ic_watcher.tres`, `data/ic_shredder.tres`, `data/ic_neuroburn.tres`, `data/job_halvorsen_ledger.tres`, `tests/unit/rules/test_content.gd`

**Interfaces — Produces** (all `extends Resource`, `@export` fields):
- `DeckerDef`: `computer, reaction, intelligence, willpower: int`
- `ProgramDef`: `id: StringName` (`&"probe"`, `&"spoof"`, `&"breach"`, `&"siphon"`, `&"spike"`), `rating: int`
- `DeckDef`: `core, armor, evasion, mask, sensors, response_boost: int`, `hot: bool`, `programs: Array[ProgramDef]`. Methods: `program_rating(id: StringName) -> int` (0 if missing), `detection() -> int` = max(2, floor((mask + program_rating(&"spoof")) / 2)), `validate() -> PackedStringArray` (empty if legal under rules sheet §3).
- `TallyEvent`: `at: int`, `kind: StringName` (`&"launch_ic"`, `&"passive_alert"`, `&"active_alert"`, `&"shutdown"`), `ic: ICDef` (only for `launch_ic`).
- `HostDef`: `display_name: String`, `grade: int`, `gate, control, index, vault, relay: int`, `tally_sheet: Array[TallyEvent]` (sorted by `at`), `nodes: Array[Dictionary]` (`{id: StringName, label: String, links: Array[StringName], kind: StringName}`), `entry_node: StringName`. Methods: `security_dice() -> int` = grade×2+2, `ic_rating() -> int` = grade+2, `subsystem(name: StringName) -> int`.
- `ICDef`: `id: StringName`, `display_name: String`, `family: StringName` (`&"nuisance"`, `&"harmful"`, `&"lethal"`), `condition_boxes: int = 6`.
- `JobDef`: `title: String`, `host: HostDef`, `file_id: StringName`, `file_node: StringName`, `file_size: int`, `encrypted: bool`.
- Kessler-Mori node graph (cathedral theme): `entry` (Narthex) ↔ `nave` (Nave) ↔ `index` (Index Chapel), `nave` ↔ `control` (Choir Loft), `nave` ↔ `vault` (Crypt). File `halvorsen_ledger` in `vault`, size 3, encrypted.

- [ ] **Step 1: Failing tests:** load each `.tres`. Assert the premade values from rules sheet §2–§3 (Computer 5, Reaction 4, Intelligence 5, Willpower 4; Core 6, Armor 3, Evasion 4, Mask 4, Sensors 3, boost 1, cold; Probe 4, Spoof 4, Breach 3, Siphon 4, Spike 4). `deck.detection() == 4`. `deck.validate().is_empty()`. Host `security_dice() == 8`, `ic_rating() == 5`, subsystems 6/6/5/7/5, tally sheet `at` values `[5, 10, 15, 20, 25, 30]` with kinds in sheet order. An illegal deck (armor 7 on core 6) gives a non-empty `validate()`.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement types and author the `.tres` files. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(rules): content types and milestone 1 data`.

### Task 4: System tests and operations

**Files:** Create `scripts/rules/operations.gd`, `scripts/rules/op_result.gd`, `tests/unit/rules/test_operations.gd`

**Interfaces:**
- Consumes: `Dice`, `RollResult`, `DeckerDef`, `DeckDef`, `HostDef`.
- Produces: `class_name Operations extends RefCounted`.
  - `const DEFS := { &"log_on": {sub=&"gate", prog=&"spoof", base=6.0}, &"analyze": {sub=&"control", prog=&"probe", base=8.0}, &"locate": {sub=&"index", prog=&"siphon", base=8.0}, &"decrypt": {sub=&"vault", prog=&"breach", base=10.0}, &"download": {sub=&"vault", prog=&"siphon", base=4.0}, &"log_off": {sub=&"gate", prog=&"spoof", base=4.0} }` (download base is per size unit).
  - `static func target_number(op: StringName, deck: DeckDef, host: HostDef, wound_penalty: int, alert_mod: int) -> int`: subsystem − floor(program/2) + wound + alert, clamped ≥ 2.
  - `static func resolve(op: StringName, dice: Dice, decker: DeckerDef, deck: DeckDef, host: HostDef, pool_spent: int, wound_penalty: int, alert_mod: int, size: int = 1) -> OpResult`
  - `OpResult`: `success: bool`, `decker_roll: RollResult`, `host_roll: RollResult`, `tally_added: int` (host successes, +3 if `log_on` critical failure), `duration: float` (base×size ÷ successes, min 1.0; full base×size on failure).
  - `static func node_entry_roll(dice: Dice, deck: DeckDef, host: HostDef) -> RollResult`: floor(security_dice/2) vs detection.

- [ ] **Step 1: Failing tests**

```gdscript
func test_tn_locate():        # Index 5 − floor(4/2) = 3
    assert_eq(Operations.target_number(&"locate", deck, host, 0, 0), 3)
func test_tn_with_penalties(): # Vault 7 − 1 + 1 + 2 = 9
    assert_eq(Operations.target_number(&"decrypt", deck, host, 1, 2), 9)
func test_tn_floor_two():      # a deck with Spike 12 vs a low subsystem still gives TN 2
func test_duration_divides_by_successes():  # force 2 successes on analyze → 4.0 s
func test_duration_min_one_second():        # force 20 successes on download size 3 → 1.0
func test_failure_full_duration():          # force 0 successes on decrypt → 10.0, success false
func test_host_successes_go_to_tally():     # force host dice → tally_added equals host successes
func test_log_on_crit_fail_adds_three():
func test_node_entry_uses_half_security_dice(): # host_roll.dice.size() == 4
func test_pool_spent_adds_dice():           # decker_roll.dice.size() == computer + spent (clamped to pool)
```

  Hacking Pool for the premade decker = floor((5 + 6) / 3) = 3. Expose it as `static func hacking_pool(decker: DeckerDef, deck: DeckDef) -> int` with `test_hacking_pool_premade` asserting 3.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(rules): system operations and tally contributions`.

### Task 5: Security tally and alerts

**Files:** Create `scripts/rules/security_tally.gd`, `tests/unit/rules/test_tally.gd`

**Interfaces — Produces:** `class_name SecurityTally extends RefCounted`
- `signal event_fired(event: TallyEvent)`
- `func _init(sheet: Array[TallyEvent])`
- `var value: int` (read-only from outside by convention), `var alert: StringName` (`&"none"`, `&"passive"`, `&"active"`), `var shutdown_triggered: bool`
- `func add(points: int) -> Array[TallyEvent]`: returns and emits every newly crossed event in sheet order. Ignores points ≤ 0.
- `func alert_modifier() -> int`: none 0, passive +2, active +4.

- [ ] **Step 1: Failing tests:** `test_single_threshold` (add 5 → one launch_ic Watcher). `test_multiple_thresholds_in_order` (add 4, then add 12 → [launch Watcher, launch Shredder, passive_alert], `alert == &"passive"`, `alert_modifier() == 2`). `test_no_double_fire` (add 5, add 0, add 1 → second and third return empty). `test_active_alert_modifier_four`. `test_shutdown_flag` (add 30 → `shutdown_triggered`). `test_negative_ignored`.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(rules): security tally with ordered threshold events`.

### Task 6: Damage, condition tracks, dumpshock

**Files:** Create `scripts/rules/damage.gd`, `scripts/rules/condition_track.gd`, `tests/unit/rules/test_damage.gd`

**Interfaces — Produces:**
- `class_name ConditionTrack extends RefCounted`: `func _init(boxes: int)`, `var filled: int`, `var boxes: int`, `func apply(n: int) -> void` (clamped 0..boxes), `func is_full() -> bool`, `func wound_penalty() -> int` = floor(filled/3).
- `class_name Damage extends RefCounted`:
  - `enum Level { NONE, LIGHT, MODERATE, SERIOUS, DEADLY }`, `const BOXES := {Level.NONE: 0, Level.LIGHT: 1, Level.MODERATE: 3, Level.SERIOUS: 6, Level.DEADLY: 10}`
  - `static func stage(level: Level, steps: int) -> Level`: clamped to NONE..DEADLY.
  - `static func resolve_attack(dice: Dice, attack_pool: int, attack_tn: int, power: int, base: Level, evasion_pool: int, resist_pool: int) -> AttackResult`, following rules sheet §6 steps 1–4.
  - `AttackResult` (`scripts/rules/attack_result.gd`): `hit: bool`, `final_level: Level`, `boxes: int`, plus the three `RollResult`s.
  - `static func dumpshock(dice: Dice, willpower: int, hot: bool, grade: int) -> AttackResult`: no attack or evasion roll; Moderate (Serious if hot) at power grade×2, resisted by Willpower.

- [ ] **Step 1: Failing tests:** `test_stage_clamps` (DEADLY+2 → DEADLY, LIGHT−3 → NONE). `test_miss_on_zero_attack_successes`. `test_miss_when_evasion_ties`. `test_two_net_successes_stage_up` (forced dice: attacker 4, evader 2 → Moderate → Serious before resist). `test_resist_stages_down` (resist 4 successes → down 2). `test_resisted_to_none_is_zero_boxes`. `test_track_clamps_and_full` (apply 15 on 10 → filled 10, full). `test_wound_penalty` (filled 7 → 2). `test_dumpshock_hot_is_serious_base`.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(rules): staged damage, condition tracks, dumpshock`.

### Task 7: Encounter engine (turn-based)

**Files:** Create `scripts/rules/encounter.gd`, `scripts/rules/ic_instance.gd`, `scripts/rules/combatant.gd`, `tests/unit/rules/test_encounter.gd`

**Interfaces:**
- Consumes: `Dice`, `Damage`, `ConditionTrack`, `SecurityTally`, `DeckerDef`, `DeckDef`, `HostDef`, `ICDef`.
- Produces:
  - `class_name ICInstance extends RefCounted`: `def: ICDef`, `rating: int`, `track: ConditionTrack` (6), `node: StringName`, `state: StringName` (`&"patrol"`, `&"hunting"`, `&"engaged"`, `&"lost_track"`, `&"deceived"`, `&"destroyed"`), `lost_track_until: float`.
  - `class_name Encounter extends RefCounted`
    - `signal pass_started(pass_index: int)`, `signal actor_turn(actor: Variant)` (`&"decker"` or an `ICInstance`), `signal log(text: String)` (every roll, for "show dice"), `signal ended(outcome: StringName)` (`&"cleared"`, `&"jacked_out"`, `&"persona_crashed"`, `&"flatlined"`).
    - `func _init(dice: Dice, decker: DeckerDef, deck: DeckDef, host: HostDef, tally: SecurityTally, persona: ConditionTrack, body: ConditionTrack, ic: Array[ICInstance])`
    - `func start() -> void`: rolls initiative (rules sheet §8), begins pass 1, runs IC actions until it's the decker's turn or the encounter ends.
    - `func player_action(action: StringName, target: ICInstance, pool_spent: int) -> void`: `&"attack"`, `&"evade"`, `&"deceive"`, `&"jack_out"`. Then advances through IC actions to the next decker turn or the end.
    - `func pool_remaining() -> int`
    - `static func decker_initiative(dice, decker, deck) -> int`, `static func ic_initiative(dice, rating, grade) -> int`
- Decker always acts before IC on equal scores.
- Every decker test adds the wound penalty `persona.wound_penalty() + body.wound_penalty()` to its TN.

- [ ] **Step 1: Failing tests:**
  - `test_decker_initiative_dice_count`: premade cold → Reaction 4 + 2d6. Hot → 3d6.
  - `test_ic_initiative`: rating 5, grade 3 → 10 + 2d6.
  - `test_passes_drop_by_ten`: forced scores decker 23, IC 12. Pass 1: D(23), IC(12). Pass 2: D(13), IC(2). Pass 3: D(3) only. Assert the sequence `[D, IC, D, IC, D]`.
  - `test_wound_penalty_raises_tns`: persona filled 3 + body filled 3 → attack TN is IC rating + 2.
  - `test_tie_decker_first`
  - `test_pool_refreshes_each_turn`
  - `test_attack_destroys_ic_after_six_boxes` → `state == &"destroyed"`, encounter ends `&"cleared"` if it was the only IC.
  - `test_watcher_adds_tally_on_its_pass`
  - `test_deceive_success_adds_one_tally_and_releases_ic`
  - `test_evade_sets_lost_track`
  - `test_jack_out_with_neuroburn_takes_free_attack` (forced dice give a hit → body track filled > 0, outcome `&"jacked_out"`).
  - `test_jack_out_free_attack_can_flatline` (body pre-filled 9, forced hit → outcome `&"flatlined"`).
  - `test_persona_full_ends_crashed`
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(rules): turn-based encounter engine with initiative passes`.

### Task 8: RunState: one run, real time

**Files:** Create `scripts/run/run_state.gd`, `tests/unit/run/test_run_state.gd`

**Interfaces:**
- Consumes: everything in Tasks 2–7, `JobDef`.
- Produces: `class_name RunState extends RefCounted`
  - Signals: `node_entered(node_id: StringName)`, `operation_started(op: StringName, duration: float)`, `operation_finished(result: OpResult)`, `tally_changed(value: int)`, `tally_event(event: TallyEvent)`, `ic_spawned(ic: ICInstance)`, `ic_moved(ic: ICInstance)`, `encounter_started(enc: Encounter)`, `encounter_ended(outcome: StringName)`, `shutdown_countdown(seconds_left: float)`, `run_ended(outcome: StringName, has_file: bool)` (`&"success"`, `&"failed"`, `&"dumpshocked"`, `&"flatlined"`), `dice_log(text: String)`.
  - State: `current_node: StringName`, `logged_on: bool`, `analyzed: bool`, `file_located: bool`, `file_decrypted: bool`, `has_file: bool`, `tally: SecurityTally`, `persona: ConditionTrack`, `body: ConditionTrack`, `ic: Array[ICInstance]`, `encounter: Encounter` (null when none), `paused: bool`.
  - `func _init(job: JobDef, decker: DeckerDef, deck: DeckDef, dice: Dice)`
  - `func move_to(node_id: StringName) -> bool`: false if not linked or not logged on or an operation is running. The first visit makes a node entry roll.
  - `func start_operation(op: StringName, pool_spent: int) -> bool`: false if one is running, in an encounter, or not valid here (locate/decrypt/download require the right flags and, for decrypt/download, being in `job.file_node`). Resolves immediately and adds the tally at the start. Effects land when the timer completes.
  - `func jack_out() -> void`
  - `func tick(delta: float) -> void`: advances the operation timer, IC patrols/hunting (move one node every 4 s along the shortest path), detection rolls every 2 s for IC in the decker's node (milestone 1 detection = same node; the scene radius in Task 11 gates when `report_proximity` is called), and the shutdown countdown. **Does nothing if `paused` or `encounter != null`.**
  - `func report_proximity(ic: ICInstance, within_radius: bool) -> void`: scenes call it for real-distance detection; RunState rolls on the 2 s cadence while true.
  - `func detection_radius() -> float` = max(4.0, 12.0 − deck.sensors).
  - Tally events: `launch_ic` spawns an `ICInstance` at `host.entry_node` in state `hunting`. `active_alert` sets every IC to hunting. `shutdown` starts a countdown of d6×10 s; at zero → dumpshock → `run_ended(&"dumpshocked", false)`.
  - Operations receive `wound_penalty = persona.wound_penalty() + body.wound_penalty()` and `alert_mod = tally.alert_modifier()`.
  - Success = `has_file` and the run ends by log off or jack out → `&"success"`. Leaving without the file → `&"failed"`.

- [ ] **Step 1: Failing tests:**
  - `test_cannot_move_before_log_on`
  - `test_first_visit_rolls_tally_revisit_free`
  - `test_operation_effect_lands_after_duration` (tick until done → `file_located`)
  - `test_tick_ignored_while_paused`, `test_tick_ignored_during_encounter` (operation timer and shutdown countdown unchanged)
  - `test_tally_launch_spawns_hunting_ic_at_entry`
  - `test_hunting_ic_moves_one_node_per_four_seconds`
  - `test_detection_success_starts_encounter`
  - `test_jack_out_mid_download_no_file` → `run_ended(&"failed", false)`
  - `test_full_happy_path` (forced dice: log on, move to index, locate, move to vault, decrypt, download, log off → `&"success", true`)
  - `test_shutdown_countdown_dumpshocks`
  - `test_detection_radius_premade` → 9.0
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(run): RunState orchestrating a real-time run`.

### Task 9: Persona flight and camera

**Files:** Create `scenes/persona/persona.tscn`, `scenes/persona/persona.gd`, `scenes/persona/follow_camera.gd`, `tests/scene/test_persona.gd`

**Interfaces — Produces:** `Persona` (`CharacterBody3D`): free 6-direction flight (WASD + Space/Ctrl for up/down, mouse to look), acceleration and drag (max speed 14 m/s, accel 30 m/s², drag 4 per s), `var input_enabled: bool`. A third-person spring-arm camera 4 m behind and 1.2 m above, smoothed. Body: glowing low-poly humanoid built from primitive meshes with an emissive cyan material. Input actions are defined in `project.godot`: `move_forward`, `move_back`, `move_left`, `move_right`, `move_up`, `move_down`, `interact` (E), `analyze` (Q), `menu` (Esc).

- [ ] **Step 1: Failing tests:** instantiate the scene headless. Simulate `move_forward` for 1 s of physics frames → position moved forward more than 5 m. With `input_enabled = false` → position unchanged.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(scene): flyable persona with follow camera`.

### Task 10: The grid (vector void)

**Files:** Create `scenes/grid/grid.tscn`, `scenes/grid/grid.gd`, `scenes/grid/host_icon.tscn`, `shaders/grid_floor.gdshader`, `tests/scene/test_grid.gd`

**Interfaces:**
- Consumes: `Persona`, `JobDef`.
- Produces: `Grid` emits `signal host_chosen(host: HostDef)` when the persona enters a host icon's trigger area and presses `interact`. A black void with a WorldEnvironment glow, an infinite neon wireframe floor shader (cyan lines that fade with distance), data lines as emissive `ImmediateMesh`/`MeshInstance3D` strips, and 4 decorative host icons (geometric shapes). Only the Kessler-Mori icon (a gold cube) is enterable. Others show "No contract here".
- [ ] **Step 1: Failing test:** instantiate, put the persona in the Kessler-Mori trigger, send `interact` → `host_chosen` emitted with the host resource.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(scene): the grid`.

### Task 11: Host scene, cathedral theme

**Files:** Create `scenes/host/host_scene.tscn`, `scenes/host/host_scene.gd`, `scenes/host/themes/cathedral/{narthex,nave,chapel,choir,crypt}.tscn`, `scenes/host/node_area.gd`, `scenes/host/ic_avatar.tscn`, `scenes/host/ic_avatar.gd`, `scenes/host/data_store.tscn`, `tests/scene/test_host_scene.gd`

**Interfaces:**
- Consumes: `RunState`, `Persona`, `HostDef`.
- Produces: `HostScene.setup(run: RunState)`. Each `HostDef.nodes` entry maps to a themed room scene (by `kind`), joined by passages, laid out along a path. Glass arches from translucent emissive meshes, a reflective floor, gold light. `NodeArea` (Area3D per room) calls `run.move_to(id)` when the persona enters it. If the move is refused (an operation is running), the passage blocks with a shimmering barrier. `ICAvatar` per `ICInstance`: Watcher = floating eye-lantern, Shredder = bladed sentinel statue, Neuroburn = dark winged figure with a red core. Each moves between rooms in response to `ic_moved`, and every physics frame the scene calls `run.report_proximity(ic, distance <= run.detection_radius())`. The data store (gold reliquary) sits in the file's room.
- [ ] **Step 1: Failing tests:** setup with a test `RunState` → one room per host node. Entering the nave area after log-on → `run.current_node == &"nave"`. An `ic_spawned` signal → one `ICAvatar` child, placed in the entry room.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(scene): cathedral host theme`.

### Task 12: HUD, operations menu, dice log

**Files:** Create `scenes/ui/hud.tscn`, `scenes/ui/hud.gd`, `scenes/ui/ops_menu.tscn`, `scenes/ui/ops_menu.gd`, `scenes/ui/dice_log.tscn`, `tests/scene/test_hud.gd`

**Interfaces:**
- Consumes: `RunState` signals.
- Produces: HUD matching the mockups (font Chakra Petch from Google Fonts, OFL, bundled and listed in `CREDITS.md`): host name, grade, alert state, condition tracks (10 boxes each, persona and body), loaded programs. **The tally bar is hidden until `run.analyzed`.** Ops menu (opens with `interact`) lists operations valid in the current node, with a Hacking Pool spinner (0..pool), and calls `run.start_operation`. An operation progress ring shows while it runs. Dice log panel toggled in settings ("Show dice"), fed by `dice_log`.
- [ ] **Step 1: Failing tests:** tally bar hidden before analyze and visible after. Ops menu in `entry` before log-on lists only Log on. In `vault` with the file located, it lists Decrypt.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(ui): HUD, operations menu, dice log`.

### Task 13: Encounter UI (the freeze)

**Files:** Create `scenes/ui/encounter_panel.tscn`, `scenes/ui/encounter_panel.gd`, `tests/scene/test_encounter_panel.gd`

**Interfaces:**
- Consumes: `Encounter` signals, `RunState.encounter_started/ended`.
- Produces: on `encounter_started`, sets `persona.input_enabled = false` and `get_tree().paused` stays false (RunState already ignores `tick`). Shows an initiative strip (actors in pass order), the pass and turn numbers, an action bar (Attack / Evade / Deceive / Jack out) with a target selector and a pool spinner, and a roll readout. It calls `encounter.player_action`. On end, input comes back.
- [ ] **Step 1: Failing tests:** encounter start → action bar visible, persona input disabled. Clicking Attack with a target → `player_action` received (use a GUT double of `Encounter`). `ended` → panel hidden, input enabled.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(ui): turn-based encounter panel`.

### Task 14: The flood (psychedelic layer) and accessibility

**Files:** Create `scripts/fx/flood_controller.gd`, `shaders/flood_post.gdshader`, `scenes/fx/flood_layer.tscn`, `scenes/ui/settings.tscn`, `scenes/ui/settings.gd`, `scripts/settings.gd` (autoload `Settings`), `tests/unit/fx/test_flood_controller.gd`

**Interfaces — Produces:**
- `class_name FloodController extends RefCounted`: `func target_intensity(tally_ratio: float, damage_pulse: float, in_encounter: bool) -> float` = clamp(max(tally_ratio × 0.6, damage_pulse, 1.0 if in_encounter else 0.0), 0, 1) × `Settings.flood_strength`. `func pulse_on_damage(boxes: int) -> void` sets `damage_pulse` = min(1, boxes / 6.0), which decays at 0.8 per second in `update(delta)`. `var intensity: float` eases toward the target at 2.0 per second.
- `Settings` autoload: `flood_strength: float = 1.0` (0..1), `reduce_flashes: bool = false`, `show_dice: bool = false`, saved to `user://settings.cfg`.
- `flood_post.gdshader` (full-screen `ColorRect` on a `CanvasLayer`): hue-cycling colour bleed, edge warping and chromatic split scaled by `intensity`. With `reduce_flashes`, the hue cycle slows 4× and damage pulses are capped at 0.4. On the Compatibility renderer it falls back to a colour tint only.
- [ ] **Step 1: Failing tests:** `target_intensity(0.5, 0, false) == 0.3`. Encounter → 1.0. `flood_strength 0` → 0. A pulse decays to 0 within 1.25 s. With `reduce_flashes`, a pulse is capped at 0.4.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** Commit `feat(fx): flood layer with intensity and flash-reduction settings`.

### Task 15: Game flow, end screens, builds

**Files:** Create `scenes/main/main.tscn`, `scenes/main/main.gd`, `scenes/ui/title.tscn`, `scenes/ui/run_result.tscn`, `export_presets.cfg`, `tools/export.sh`, `tests/scene/test_main_flow.gd`. Modify: `project.godot` (main scene), `README.md` (controls, how to run, how to share the web build), `CREDITS.md`.

**Interfaces — Produces:** `Main` drives Title → Job briefing (job title and objective text from `JobDef`, plus a Cold/Hot connection toggle that sets `deck.hot` on a duplicate of the premade deck) → Grid → Host (creates `RunState` with `Dice.new()`, wires HostScene, HUD, EncounterPanel, FloodLayer) → Run result screen (Success / Failed / Dumpshocked / Flatlined, with the run's tally and damage) → back to Title. Esc opens a pause menu that sets `run.paused = true` and `get_tree().paused = true`. Losing window focus pauses the same way.
- [ ] **Step 1: Failing tests:** `Main` goes Title → Grid on "Jack in". A forced `run_ended(&"success", true)` → the result screen shows "Success". Window focus loss → `run.paused == true`.
- [ ] **Step 2–4:** FAIL → implement → PASS.
- [ ] **Step 5:** `tools/export.sh` exports `builds/linux/`, `builds/windows/`, `builds/macos/` (Forward+) and `builds/web/` (Compatibility, threads off so it runs on plain static hosting such as itch.io). Run it. Expected: four builds, no export errors. Run the full test suite → all pass.
- [ ] **Step 6:** Commit `feat: milestone 1 playable run, desktop and web builds`. Push. Tell the owner where the builds are and how to run them.

---

**After milestone 1:** the owner plays it and gives feedback. Then separate plans for milestone 2 (career loop: character creation and karma, jobs, money, upgrades, more hosts and the 2 remaining host themes, saving with hardcore mode), milestone 3 (apartment and hub) and milestone 4 (story).
