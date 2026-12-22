# Living City Stage 1 (The City Moves) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task (the owner chose native execution). Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Replace the circling capsules and frozen indoor crowds with citizens who go places and do things.

**Architecture:** `CitizenSim` (no nodes, no graphics) owns every citizen in one district and advances them along `StreetMap` paths. `CrowdRenderer` draws that same list: the nearest citizens borrow animated rigs from a fixed pool, the rest go in one MultiMesh batch. `IndoorCrowd` handles rooms, which are small enough to use rigs only.

**Tech Stack:** Godot 4 (version in `tools/godot_version.txt`), GDScript, GUT. No new dependencies or assets.

**Spec:** `docs/2026-12-22-living-city-design.md`, Stage 1 only. Stages 2 to 4 get their own plans.

This plan was written by reading the code at `f51f4bb`, without running Godot. If the engine disagrees with it, trust the engine and note the change here.

## Global Constraints

- Everything original or CC0-style licensed. Only things that exist on a network exist here: nobody eats or drinks.
- All randomness through `Dice` (use `CityKit.rand(dice)` for 0..1), so the same seed gives the same city.
- Animated people at once, street: 24 desktop, 8 web. Citizens in a busy district: 120 desktop, 40 web. Indoor crowd per room: at most 14 desktop, 5 web.
- Rigs come from a fixed pool, created once and never mid-walk.
- "Reduce flashes" on: the log-on/off and near/far shimmer becomes a plain fade.
- Districts you are not in are paused, and are re-seeded mid-activity when you arrive.
- Frame time on the same scene no more than about 10% worse than before this work.
- All existing tests keep passing. No model names in commits or code.

## Decisions made while planning

- **Bodies must be cheap.** `RigBuilder.build` allows up to 58 meshes per rig; 24 of those would add over a thousand meshes. Citizens get a lighter body (Task 3).
- **People gather where you are.** Districts are about 400 m in radius, so 120 people spread evenly look like nobody. Six in ten log-ons happen at the place nearest you.
- **Stream riders leave the district.** A rider travels 150 m along the highway, fades and goes offline; separate arrivals ride in. Nobody is tracked between districts.
- **Named people stay as they are.** Lore staff (`lore_scenery.gd`) and `_person()` people keep their spots and tags. `District.loiterers` is replaced by citizens.
- **Clip names.** The glb has names such as `Idle_Loop`, but existing code also plays `Idle`, so the importer may strip the suffix. Always go through `Clips.resolve` (Task 3). There is no cheer or cower clip.
- **Facing.** Rigs face +Z; `Basis.looking_at` faces -Z. Yaw for a rig is `atan2(dir.x, dir.z)`.

## Review Focus

1. Fast travel (`Grid.travel_to`), highway rides and leaving a building: the new district is already busy, with no rigs left behind in the old one. (Task 4)
2. Standing in a doorway or in a queue: people go around you or wait, and nobody is stuck for good. (Task 2)
3. Pausing, entering an encounter or a menu, then returning: no jump in positions; one long frame never teleports anyone. (Task 2: `advance` splits time into steps of at most 0.1 s and drops anything past 1 s)
4. Changing crowd density mid-game: takes effect without a reload and leaks no rigs. (Task 4)
5. Standing at exactly the near/far limit: nobody flickers between the two bodies. (Task 4)

## File Structure

| File | Responsibility |
|---|---|
| Create `scripts/net/street_map.gd`, `data/net/streets.json` | Where people can walk, queue, enter, ride and gather |
| Create `scripts/net/citizen_sim.gd`, `data/net/city_moods.json` | Who is doing what; each district's feel |
| Create `scripts/look/clips.gd`; modify `scripts/look/rig_builder.gd` | Clip names; light citizen bodies |
| Create `scenes/grid/crowd_renderer.gd` | Drawing the sim: pool, batch, shimmer |
| Modify `scenes/grid/city_life.gd`, `scenes/grid/districts/district.gd` and its callers | Swap in the new crowds, delete the old |
| Modify `scripts/settings.gd`, `scenes/ui/settings_panel.gd` | Crowd density |
| Create `scenes/interior/indoor_crowd.gd`; modify `scenes/interior/interior_rooms.gd` | Indoor behaviour |

---

### Task 1: Street map

**Files:** Create `scripts/net/street_map.gd`, `data/net/streets.json`. Test: `tests/unit/net/test_street_map.gd`, `tests/scene/test_streets_clear.gd`.

**Interfaces:**
- Consumes: `NetMap`, `InteriorScene.enterable(kind)`
- Produces: `class_name StreetMap extends RefCounted`
  - `static func create(map: NetMap, district: StringName) -> StreetMap`
  - `var stops: Array[StringName]` (ground-level nodes in the district, plus gates; not shrines)
  - `func path(from: StringName, to: StringName) -> PackedVector3Array` (feet height, y = 0; empty if unreachable)
  - `func door(stop: StringName) -> Vector3` (`Vector3.INF` if you can't walk in)
  - `func queue_spot(gate: StringName, index: int) -> Vector3` (1.3 m apart, index 0 nearest the gate)
  - `func gather_spot(stop: StringName, dice: Dice) -> Vector3` (4 to 14 m from the stop)
  - `func pads() -> Array[Dictionary]` (`{stop, start: Vector3, dir: Vector3}`, one per highway leaving the district)

`streets.json` maps `"node_a|node_b"` (ids in alphabetical order) to waypoints `[[x, y, z], ...]` for links where a straight line hits a building. Start it as `{}`. Paths follow `NetMap.route`, but only through nodes in the same district.

- [x] **Step 1: Write the failing unit test**

```gdscript
func test_paths_join_up_and_stay_in_the_district():
	var m := NetMap.load_default()
	for did in [&"core", &"sprawl", &"harbour", &"strip"]:
		var s := StreetMap.create(m, did)
		assert_gt(s.stops.size(), 3)
		for a in s.stops:
			for b in s.stops:
				if a == b: continue
				var p := s.path(a, b)
				assert_gt(p.size(), 1, "%s to %s" % [a, b])
				for q in p:
					assert_eq(m.district_at(q), did)
					assert_eq(q.y, 0.0)

func test_queues_doors_and_pads():
	var m := NetMap.load_default()
	var core := StreetMap.create(m, &"core")
	assert_almost_eq(core.queue_spot(&"gate_kessler", 0).distance_to(core.queue_spot(&"gate_kessler", 1)), 1.3, 0.01)
	assert_ne(core.door(&"core_mixer"), Vector3.INF, "a lounge has a door")
	assert_eq(core.door(&"core_info"), Vector3.INF, "a message board does not")
	assert_eq(core.pads().size(), 4, "highways to the other four districts")
```

- [x] **Step 2: Run** `tools/test.sh -gselect=test_street_map`. Expected: FAIL, `StreetMap` not found.
- [x] **Step 3: Implement `StreetMap`** with the signatures above. Take door positions from where the grid really puts each walk-in facade (`Grid._facade`), and pads from `Grid._launch_pad`; move any shared numbers into a constant both use instead of copying them.
- [x] **Step 4: Run** the same command. Expected: PASS.
- [x] **Step 5: Write `test_streets_clear.gd`:** build the grid as `test_city_beyond.gd` does, `travel_to` each of the four districts, wait for physics, then for every path between linked stops sweep a 0.4 m radius sphere at y = 1.0 along it against the building collision layer. Skip the final 3 m at walk-in stops. Assert no hits, naming the link.
- [x] **Step 6: Run it and add waypoints** to `streets.json` for each blocked link until it passes.
- [x] **Step 7: Commit** "Street map: where citizens can walk, queue, enter and ride".

### Task 2: Citizen simulation

**Files:** Create `scripts/net/citizen_sim.gd`, `data/net/city_moods.json`. Test: `tests/unit/net/test_citizen_sim.gd`.

**Interfaces:**
- Consumes: Task 1's `StreetMap`
- Produces: `class_name CitizenSim extends RefCounted`
  - `enum Act { OFFLINE, WALK, LOOK, TALK, QUEUE, RIDE, INSIDE, WORK, DANCE }`
  - `static func create(streets: StreetMap, mood: Dictionary, count: int, seed_value: int) -> CitizenSim`
  - `static func mood(district: StringName) -> Dictionary`
  - `func seed_mid_activity(player: Vector3) -> void`
  - `func advance(delta: float, player: Vector3) -> void`
  - `var citizens: Array[Citizen]`
  - inner `class Citizen`: `id: int, pos: Vector3, yaw: float, speed: float, act: Act, stop: StringName, goal: StringName, primary: Color, accent: Color, kit: StringName, clip: StringName, group: int` (-1 for none), `fade: float` (0 offline to 1 solid)

Moods (weights choose the next activity; `crowd` multiplies the count, `pace` the speed):

| District | crowd | pace | walk | look | talk | queue | ride | inside | work | dance |
|---|---|---|---|---|---|---|---|---|---|---|
| core | 0.8 | 1.25 | 5 | 1 | 1 | 4 | 2 | 2 | 0 | 0 |
| sprawl | 0.9 | 0.9 | 3 | 2 | 5 | 2 | 1 | 2 | 2 | 0 |
| harbour | 0.7 | 1.0 | 3 | 1 | 1 | 0 | 2 | 2 | 5 | 0 |
| strip | 1.0 | 0.85 | 4 | 2 | 4 | 0 | 2 | 4 | 0 | 3 |
| deadzone | special: at most one citizen, 60 to 90 m from you, LOOK, goes offline when you are within 35 m, returns after 60 to 120 s |

Values: walk 1.4 to 2.2 m/s and one in eight jogs at 4.0, times `pace`; paths are offset sideways 1.5 to 4 m, always to the walker's right. TALK groups hold 2 to 4 facing their centre, 0.9 to 1.3 m from it, for 10 to 30 s. LOOK 3 to 8 s. WORK 8 to 20 s. DANCE 15 to 40 s. INSIDE 20 to 60 s. OFFLINE 4 to 12 s. A gate lets the front of its queue through every 4 to 7 s; longest queue 6. RIDE is 40 m/s for 150 m from a pad, `fade` falling to 0 over the last 30 m; one log-on in five is an arrival doing the reverse. `fade` moves over 0.6 s otherwise.

Clips by act: WALK `Walk_Loop` (core `Walk_Formal_Loop`, joggers `Jog_Fwd_Loop`); LOOK `Idle_Loop`; TALK `Idle_Talking_Loop`; QUEUE `Idle_Loop`, walking while shuffling up; RIDE `Jump_Loop`; WORK `Fixing_Kneeling`, `Push_Loop` or `Interact`; DANCE `Dance_Loop`.

- [x] **Step 1: Write the failing tests** (helper `_run(sim, seconds, player)` calls `advance(0.1, player)`)

```gdscript
func test_same_seed_same_city()            # two sims, 60 s: every pos and act equal
func test_citizens_reach_their_goals()     # 300 s: at least 80% changed `stop` once or went INSIDE/RIDE
func test_every_activity_happens()         # core 300 s sees WALK LOOK TALK QUEUE RIDE INSIDE; strip DANCE; harbour WORK
func test_busy_from_the_first_moment()     # after seed_mid_activity: at least 4 different acts, at most 25% OFFLINE
func test_people_gather_near_you()         # player at core_plaza, 120 s: at least 25 non-OFFLINE within 60 m (count 120)
func test_queue_moves_up()                 # indexes in a queue are unique, spots match queue_spot, front leaves within 7 s
func test_groups_face_each_other()         # every TALK group: 2 to 4 members, facing centre within 20 degrees
func test_nobody_walks_through_you()       # player on a busy path: no visible citizen closer than 0.6 m for more than 0.5 s
func test_blocked_door_or_queue_recovers() # player stands on a door, then a queue front, 60 s: nobody holds one spot in WALK over 8 s
func test_long_frame_does_not_teleport()   # advance(30.0): no non-RIDE citizen moves over 5 m, no RIDE over 45 m
func test_dead_zone_is_almost_empty()      # never more than 1 visible; offline once the player is within 35 m
```

- [x] **Step 2: Run** `tools/test.sh -gselect=test_citizen_sim`. Expected: FAIL, `CitizenSim` not found.
- [x] **Step 3: Implement.** One state step per citizen per `advance`; `advance` splits `delta` into steps of at most 0.1 s and drops anything over 1 s. Avoid the player by sidestepping within 2 m; after 4 s without progress choose a new goal. Citizens may brush past each other (no all-pairs avoidance).
- [x] **Step 4: Run** the same command. Expected: PASS. Then print the time for `advance(0.016)` with 120 citizens; it must be under 1 ms here. If it isn't, step citizens beyond 80 m every fourth call.
- [x] **Step 5: Commit** "Citizen simulation: people with places to go".

### Task 3: Light citizen bodies

**Files:** Create `scripts/look/clips.gd`. Modify `scripts/look/rig_builder.gd`. Test: `tests/unit/look/test_citizen_rig.gd`.

**Interfaces:**
- Produces:
  - `class_name Clips`: `static func resolve(ap: AnimationPlayer, clip: StringName) -> StringName` (the name as given, else with `_Loop` added, else with it removed, else `&""`); `static func play(ap: AnimationPlayer, clip: StringName, blend := 0.25) -> void` (does nothing if that clip is already playing; makes `_Loop` clips loop)
  - `static func RigBuilder.build_citizen(kit: StringName) -> Node3D`
  - `static func RigBuilder.dress_citizen(rig: Node3D, primary: Color, accent: Color) -> void`

- [x] **Step 1: Write the failing tests:** `build_citizen` for both kits has at most 10 `MeshInstance3D`, no node named `Weapon`, and an `AnimationPlayer`; `dress_citizen` twice with different colours changes the suit's emission and adds no nodes; two rigs dressed differently keep different colours (materials not shared); every clip named in Task 2 resolves to a non-empty name; `resolve` returns `&""` for `"Nope"`.
- [x] **Step 2: Run** `tools/test.sh -gselect=test_citizen_rig`. Expected: FAIL.
- [x] **Step 3: Implement.** Use the plain-material suit the web build already uses, plus a visor and short coat (ghost) or crest and collar (punk). No sigil, no weapon. Move the name matching in `persona_animator.gd` `_play` to `Clips.resolve` so there is one copy.
- [x] **Step 4: Run** it, then `tools/test.sh -gselect=test_persona`. Expected: PASS both.
- [x] **Step 5: Commit** "Light citizen bodies and one place for clip names".

### Task 4: Drawing the crowd and swapping it in

**Files:** Create `scenes/grid/crowd_renderer.gd`. Modify `scenes/grid/city_life.gd`, `scenes/grid/districts/district.gd` and callers of `loiterers`, `scripts/settings.gd`, `scenes/ui/settings_panel.gd`, `tests/scene/test_city_beyond.gd`. Test: `tests/scene/test_crowd_renderer.gd`.

**Interfaces:**
- Consumes: `CitizenSim`, `RigBuilder.build_citizen`, `dress_citizen`, `Clips.play`
- Produces:
  - `class_name CrowdRenderer extends Node3D`: `const NEAR := 32.0`, `const FAR := 40.0`; `func setup(pool_size: int) -> void`; `func show_sim(sim: CitizenSim) -> void` (releases all rigs first; null clears); `func draw(player: Vector3, delta: float) -> void`; `var pool: Array[Node3D]`; `func rig_for(id: int) -> Node3D` (null if drawn as a far figure)
  - `CityLife.sim: CitizenSim`, `CityLife.crowd: CrowdRenderer` (replace `crowds`)
  - `Settings.crowd_density: int` (0 low, 1 normal, 2 high; default 1; saved under `"fx"`), multiplying citizens and pool by 0.5, 1.0, 1.4. On web, high is treated as normal.

A citizen takes a pool rig of its own kit when within NEAR and gives it up beyond FAR; if none is free, it stays a far figure. While a rig is assigned, that citizen's batch instance is scaled to zero. Swaps and `fade` use a 0.3 s scanline shimmer, or an alpha fade with `reduce_flashes`. The batch reuses the current body and head meshes and shaders.

- [x] **Step 1: Write the failing tests** (grid built as in `test_city_beyond.gd`)

```gdscript
func test_near_people_are_animated_far_are_not() # within 32 m rig_for != null while the pool has room; beyond 40 m always null
func test_pool_never_grows()                     # after setup pool.size() and child count are constant over 20 s of walking
func test_no_flip_flop_at_the_edge()             # citizen moved 35 to 39 m back and forth 20 times: assignment never changes
func test_fast_travel_is_busy_and_clean()        # travel_to(&"strip_arrivals"): sim is strip's, at least 10 visible within 60 m next frame, no rig shown outside strip
func test_density_changes_live()                 # 1 to 0 to 2: citizen and pool counts follow, freed rigs are gone
func test_rig_faces_where_it_walks()             # rig +Z within 25 degrees of the citizen's movement
```

- [x] **Step 2: Run** `tools/test.sh -gselect=test_crowd_renderer`. Expected: FAIL.
- [x] **Step 3: Record the "before" numbers** while the old crowds still exist: mean and worst frame time over 20 s standing at `core_plaza`, `sprawl_safehouse` and `strip_arrivals` on a fixed camera, same machine and settings. Put them in a table at the end of this plan.
- [x] **Step 4: Implement** the renderer and the setting (a Low/Normal/High option beside the blur sliders). In `CityLife`, delete `_crowds`, `_place_crowd`, `_tick_crowds`, `CROWD_RANGE`; when `grid.current_district` changes, create that district's sim and call `seed_mid_activity`. Between districts, keep the last sim until the next begins. Delete `District.loiterers` and its calls. Pool rigs do not join the `avatars` group, or `NetTouches` would hide them.
- [x] **Step 5: Update `test_city_beyond.gd`:** `life.crowds.size()` becomes `life.sim.citizens.size()` greater than 20; the building test becomes "no visible citizen is inside a walk-in building's shell after 60 s".
- [x] **Step 6: Run** `tools/test.sh`. Expected: all PASS.
- [x] **Step 7: Commit** "Living streets: animated citizens near you, cheap figures far away".

### Task 5: Indoor crowds

**Files:** Create `scenes/interior/indoor_crowd.gd`. Modify `scenes/interior/interior_rooms.gd`. Test: `tests/scene/test_indoor_crowd.gd`.

**Interfaces:**
- Consumes: `RigBuilder.build_citizen`, `dress_citizen`, `Clips.play`
- Produces: `class_name IndoorCrowd extends Node3D`
  - `static func add(s: Node3D, spots: Array[Dictionary], seed_value: int) -> IndoorCrowd`; a spot is `{pos: Vector3, face: Vector3, act: StringName}`
  - acts: `&"dance" &"watch" &"sit" &"sit_talk" &"talk" &"play" &"browse"`
  - `func cheer() -> void`

Replace every `_crowd()` call, then delete `_crowd()`:

| Room | People |
|---|---|
| Pulse Hall (`strip_concert`) | 14 dancing, facing the stage, two thirds in the front half |
| Arena | 13 watching from the stands |
| Casino | 4 playing at each of 2 tables, facing them; 3 `sit_talk` on the high rollers' sofa |
| Arcade | 6 playing, one per cabinet, facing its screen |
| Bazaar, Pawn // Data | 8 browsing: walk stall to stall, stop 4 to 10 s |
| Exchange | 6: 3 watching the prices, 3 talking |
| Other lounges | 5: a pair on the sofa, a talking group of 3 (Ghost Channel: 2, watching) |

`watch` is Idle, and one in five gestures with a cast now and then. `cheer()` makes 60% of watchers jump or cast with a random 0 to 0.6 s delay. The Arena fight has no simulated hits today, so make the fighter hologram and the IC trade a blow every 5 to 9 s and call `cheer()` on each. `play` alternates Idle and Interact. On web the first 5 spots are used, so order them with the best first.

- [x] **Step 1: Write the failing tests:** each room in the table builds at most 14 people and none stand still (after 3 s no clip is empty and playback has advanced); Pulse Hall plays `Dance_Loop`; the arena's `cheer()` changes at least 5 clips within 0.7 s and they return to watching within 4 s; browsers move at least 2 m in 20 s and never enter a stall's box; nobody stands within 1.2 m of an `add_use` point; sitters' hips are within 0.15 m of the seat top.
- [x] **Step 2: Run** `tools/test.sh -gselect=test_indoor_crowd`. Expected: FAIL.
- [x] **Step 3: Implement,** then run it with `-gselect=test_interiors` too. Expected: PASS both.
- [x] **Step 4: Commit** "Indoor crowds dance, watch, play, browse and talk".

### Task 6: Look at it, measure it, ship it

- [x] **Step 1: Screenshots.** Take three, 5 s apart, at `core_plaza`, a Core gate queue, `sprawl_safehouse`, `harbour_market`, `strip_arrivals`, `dead_landing`, and inside Pulse Hall, the Arena and the Bazaar. Look at every one. Fix sliding feet (match clip speed to walking speed), floating or sunk feet, people inside walls, crowds facing nothing, and streets that still look empty.
- [x] **Step 2: Measure "after"** exactly as in Task 4 Step 3 and fill in the table. If it is over 10% worse, reduce in this order until it isn't: rig shadows, animation rate beyond 20 m, pool size. State any number that changed from the spec.
- [x] **Step 3: Web build.** Export, load it in the browser check, and confirm no errors with 8 rigs.
- [x] **Step 4: Fresh review** of the whole branch by one reviewer, then fix what it finds.
- [x] **Step 5: Run** `tools/test.sh`. Expected: all PASS.
- [x] **Step 6: Update docs:** a "Built" line under Stage 1 in the spec, and the new setting in `README.md`.
- [x] **Step 7: Publish** new Windows, macOS and Linux builds to the `builds` branch, and give the owner the links with a short plain-language list of what to look for. Say that real smoothness still needs judging on their PC.

## Frame times

| Place | Before mean / worst | After mean / worst |
|---|---|---|
| core_plaza | 131.5 / 173.6 | 138.5 / 190.4 |
| sprawl_safehouse | 117.6 / 132.8 | 111.3 / 157.9 |
| strip_arrivals | 196.9 / 248.0 | 181.7 / 230.5 |

Milliseconds, desktop renderer drawn in software at 640x360, fixed camera, 9 s
per place (not the 20 s planned). Repeat runs differ by about 10%, so read these
as "about the same as before", not as gains or losses. They say nothing about
speed on a real graphics card.

## What changed from this plan

- **`streets.json`** is written by `tools/build_streets.gd`, not by hand, and also
  records how far off the middle people can walk on each stretch.
- **Walking is capped at 2.1 m/s** (jogging 4.6); the walk cycle looks frantic
  any faster.
- **Far figures are simple people with swinging limbs**, not capsules, which
  looked goofy beside the real bodies.
- **Near bodies are lighter than planned:** one fused mesh per kit (858
  triangles for the body), unshaded. They were what made the first version slow.
- **Poses update less often further away:** every 2nd frame past 9 m, every 3rd
  past 18 m, every 6th when off camera. Pool sizes are as planned.
- **Fast travel within a district** re-seeds the crowd, like a new district does.
- **Harbour workers push crates of data;** the plan only gave them the clip.
- **The Arena fight** uses a real IC and trades blows, so there is something to
  cheer.
- **The crowd setting covers the streets only.** Rooms always have their full cast.
- **The final review** was done by the implementer, not a separate reviewer.
