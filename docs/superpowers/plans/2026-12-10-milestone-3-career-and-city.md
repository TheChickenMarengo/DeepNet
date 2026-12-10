# Milestone 3: Career Loop and the Open City, Implementation Plan

> **For agentic workers:** use superpowers:executing-plans. Steps use `- [ ]` checkboxes. TDD for everything with logic; visual tasks end with a look check (screenshots under a virtual display) and a short video for the owner.

**Status:** draft, waiting for the owner's answers to the questions at the end and their approval of the rules-sheet numbers (Task 0).

**Goal:** Turn one job into a career. You create a decker, take jobs for Credits, buy programs and deck upgrades, grow your skills with karma, and save between runs. Several corporate hosts each have their own look and layout. The grid becomes a city worth exploring for its own sake, with jobs, shops, secrets and people in it.

**Owner decisions (2026-12-10):**
- Next after the visual overhaul: the career loop (design doc §7, step 2).
- The money is called **Credits** for now.
- **Every host gets its own look and its own layout.**
- **The grid is an interactive city you can explore as well as do jobs in.**
- **Better, more interesting enemy (IC) designs and battle animations** (Task 5a).
- Already decided earlier: short character creation with point-buy, karma for skills and money for the deck (§6.3a); several save slots plus optional hardcore (§6.7); save between runs, never mid-run.

**Architecture:**
- **`Career`** (pure data, saved): decker, deck, Credits, karma, reputation, owned programs, finished jobs, story flags, found secrets. Everything between runs reads and writes it. `RunState` stays the rules engine for one run. A run is started from the career, and its result (file, damage, tally) is paid back into it.
- **`JobDef` grows:** objective type, target host, pay, karma, required reputation, optional complication. Jobs are data files (`data/jobs/`). A small generator fills in repeatable side jobs from templates.
- **`HostDef` grows:** a theme id. Each theme has its own kit (`scenes/host/themes/<theme>/`) that builds rooms and passages from the host's node graph, like `CathedralKit` does now. `HostScene` picks the kit by theme.
- **The grid becomes `GridCity`:** districts, public places with their own interactions (job board, warez market, info broker), secrets, ambient traffic and city security. Saving and the menus between runs happen at a **safe house node** in the city. The physical apartment comes in milestone 4.
- Rules additions go into the rules sheet first (Task 0) and need the owner's OK, as before.

## Global constraints

- Original IP only. Host companies, districts and characters are our own inventions.
- CC0 third-party assets only, listed in `CREDITS.md`.
- Old saves: a persona look saved in milestone 2 is kept when a career is created.
- Performance: desktop 60 fps at 1080p; the web build may thin out city traffic and particles but must not error.
- Every task keeps the full test suite green. Balance is checked with `tools/balance_sim.gd`, which is extended to whole careers.

## Tasks

### Task 0: Rules sheet v1.3, career numbers (needs the owner's approval)

**Files:** `docs/2026-12-10-rules-sheet.md`

- [ ] **Step 1:** Write a §10 "Career" section:
  - **Character creation:** point-buy over Computer, two related skills (proposed: Electronics for deck repairs and upgrades, Data Brokerage for better prices and info), Reaction, Intelligence and Willpower, with limits. Choose a starting deck.
  - **Payouts:** Credits by host grade and objective, bonus for a clean run (tally under the first threshold), penalty for a partial result. Karma per job.
  - **Costs:** karma to raise a skill or attribute (new rating × 2 for skills, × 3 for attributes, proposed); prices of programs by rating (rating² × 100 Credits, proposed), deck upgrades by Core, healing, and rent per week.
  - **Reputation:** rises with successful jobs and falls when you fail or get dumpshocked. It unlocks higher-grade jobs.
  - **Damage between runs:** body damage heals with rest (one box per day) or paid treatment; persona damage is repaired for Credits.
- [ ] **Step 2:** Run the career simulation (Task 1, Step 4) and tune it so a careful new decker can afford a first upgrade after 2–3 jobs.
- [ ] **Step 3:** Show the owner the numbers in plain words, and only code them after they say OK.

### Task 1: Career data and the run loop

**Files:** `scripts/career/career.gd`, `scripts/career/job_board.gd`, `scripts/career/payout.gd`, `scripts/rules/types/job_def.gd`, `data/jobs/*.tres`, `tools/balance_sim.gd`, tests

- [ ] **Step 1:** `Career` holds the decker, deck, Credits, karma, reputation, owned programs, a day counter, finished jobs and flags. Pure and fully unit-tested.
- [ ] **Step 2:** `JobDef` adds objective (steal file, plant data, wipe record, crash a system), pay, karma, minimum reputation and complication. The run checks the objective: plant and wipe are new operations with the same pair of rolls as download.
- [ ] **Step 3:** `JobBoard` lists the jobs on offer, filtered by reputation and finished story jobs, plus generated side jobs that refresh each day.
- [ ] **Step 4:** `Payout.apply(career, run_result)` pays Credits and karma, applies damage and reputation, and advances the day. Extend `balance_sim.gd` to play a 10-job career and report Credits, karma and win rate per grade.

### Task 2: Character creation

**Files:** `scenes/ui/decker_creator.gd`, `scenes/main/main.gd`, tests

- [ ] **Step 1:** New career flow: name, then the persona creator (the milestone 2 one), then point-buy (with a "recommended" button), then the starting deck. A saved milestone 2 look is offered as the starting look.
- [ ] **Step 2:** The title screen gains New career, Continue and Load. The current pre-made decker becomes the "recommended" build.

### Task 3: Saving

**Files:** `scripts/career/save_game.gd`, `scenes/ui/save_slots.gd`, tests

- [ ] **Step 1:** Save and load a career to numbered slots (`user://saves/`), with a version number and migration. Saving happens only at the safe house, between runs.
- [ ] **Step 2:** Hardcore mode: one slot, saved automatically after every run. Being flatlined deletes it and shows a career summary.
- [ ] **Step 3:** Tests: round trip, a corrupt file shows an error and is not loaded, hardcore deletion.

### Task 4: The open city (GridCity)

**Do this early, as a playable prototype with a video.** How the city feels decides the rest.

**Files:** `scenes/grid/grid_city.gd` (grows out of `grid.gd`), `scenes/grid/districts/*.gd`, `scenes/grid/places/*.gd`, shaders, tests

- [ ] **Step 1: Districts.** Split the city into 3–4 districts, each with its own look and movement playground. Examples: a corporate core of tall glass towers and highways; a low, dense, cluttered sprawl of rooftops, gaps and rails; a dead zone of broken grid with platforming over the void; a harbour of container stacks and cranes. Highways link them.
- [ ] **Step 2: Public places** you walk up to and use (replaces menus between runs):
  - **Safe house:** save, rest and heal, change your loaded programs, and read deck messages (anonymous jobs).
  - **Job board:** a public data kiosk listing jobs.
  - **Warez market:** buy programs and deck upgrades for Credits.
  - **Info broker:** pay Credits for a hint about a host (its layout, IC or a weak subsystem) before a job.
- [ ] **Step 3: Things to find:**
  - **Data caches** hidden on rooftops and in hard-to-reach spots, worth Credits or a rare program. Movement programs open new routes to them.
  - **Graffiti tags** left by other deckers as collectibles. Some hint at secrets or story.
  - **Courier runs and time trials:** carry a packet across the city before a timer runs out, for Credits.
- [ ] **Step 4: Life:** ambient traffic (other personas running, riding and loitering, with simple "hello" lines), data packets, and adverts on the towers.
- [ ] **Step 5: City security (see question 3):** "GridWatch" patrols near corporate districts that notice loud moves. If they catch you they fine you Credits or chase you off. You can't be killed in the open city.
- [ ] **Step 6:** Every host you can enter has a gate in the city. Hosts you have no job for can still be entered for paydata (Task 6), at your own risk.

### Task 5: New hosts, each with its own look and layout

**Files:** `scenes/host/themes/<theme>/*_kit.gd`, `data/hosts/*.tres`, `scenes/host/host_scene.gd`, shaders, tests per kit (floors, passages walkable, every room reachable)

Start with three hosts (see question 1). Proposal:
- [ ] **Redline Clinic (grade 1–2), "sterile hospital maze":** white tiled corridors, curtained wards, flickering operating lights, a cold-storage vault. Tight corners and low walls: slide and vault territory. IC: orderly-like Watchers, a surgeon-like Shredder.
- [ ] **Kessler-Mori Financial (grade 3), the data cathedral:** keep it, and give it a second layout so repeat jobs differ.
- [ ] **Rust Saints gang server (grade 2), "graffiti junkyard":** car-wreck towers, burning barrels, chain-link catwalks and a scrapyard crane. Lots of vertical routes and wall runs. IC: junk-built hounds.
- [ ] Each kit builds from the host's node graph, so new layouts are data and the same kit can make several hosts.
- [ ] Each host has its own tally sheet and IC set, and the mixes are checked in `balance_sim.gd`.
- Later milestones: Civic Transit (rings, a moving train-yard maze) and Halberd Security (grade 5, a fortress) as end-game targets.

### Task 5a: Enemy designs and battle animations

Today's IC are simple shapes that bob, and a fight is the persona playing one
casting clip with a beam. The owner wants more interesting enemies and
battles.

**Files:** `scenes/host/ic/*.gd` (one scene per IC design), `scenes/fx/battle/*.gd`, `scenes/host/battle_director.gd`, `scenes/persona/persona_animator.gd`, shaders, tests

- [ ] **Step 1: Mockups first.** A design canvas of IC concepts and battle moments for the owner to pick from before anything is built (as with the visual overhaul). Proposed direction, original designs only:
  - **Each IC family has a clear silhouette** that reads from across a room: nuisance IC (Watchers) are spindly, many-eyed sentries and drones; harmful IC (Shredders) are bladed, predatory constructs; lethal IC (Neuroburn) are tall, wrong-looking figures that crackle with red feedback.
  - **Each host theme dresses its IC:** in the cathedral, gilded saint-statues and censer drones; in the clinic, surgical arms and gurney-hounds; in the gang server, junk-built dogs and a graffiti golem. Same rules, different bodies.
  - **IC behave like creatures:** idle (scanning, twitching), patrol, notice you (a tell before they roll), hunt, attack, flinch, and a distinct death for each (shatter, burn out into glyphs, collapse into code).
- [ ] **Step 2: IC rigs.** Built from our own low-poly parts and procedural motion (bone chains, springy limbs, inverse kinematics for legs), so no outside art is needed. Any CC0 creature pack used is listed in CREDITS.
- [ ] **Step 3: Battle director.** When an encounter freezes, a director stages each action like an anime fight:
  - a camera move per action (close-up on the IC's tell, a sweep around your persona on Attack, a slow-motion dodge on Evade);
  - short cut-ins for big moments (a critical hit, a crash, an IC destroyed);
  - dice results shown in the scene as glowing glyphs, not just in the panel.
- [ ] **Step 4: Your moves get their own animations and effects:**
  - **Attack:** a Spike program forms in your hand and is thrown, slashed or fired depending on your persona style.
  - **Evade:** a dash with afterimages.
  - **Deceive:** your persona glitches into the host's colours.
  - **Jack out:** a burst of code as you tear free.
  - Each of these has hit, miss and critical versions.
- [ ] **Step 5: IC moves:** each IC design gets its own attack (Watcher scan beam that paints you, Shredder lunge and slash, Neuroburn neural lance with a red screen flood), plus hit reactions on your persona scaled to the damage (Light flinch, Serious stagger, a crash collapse).
- [ ] **Step 6:** Keep fights snappy: every animation can be sped up or skipped (setting: battle speed 1×/2×/skip), and "reduce flashing" tones down cut-ins and floods.
- [ ] **Step 7:** Video for the owner of a full fight against each IC.

### Task 6: Paydata and free roaming in hosts

**Files:** `scripts/run/run_state.gd`, host kits, tests

- [ ] **Step 1:** Hosts hold optional paydata in side rooms. Downloading it is an operation with a tally cost, and it sells at the warez market. This makes exploring a host worth the risk, even off-job.
- [ ] **Step 2:** Entering a host with no job is allowed. The host's security is the same; there's simply no client to pay you.

### Task 7: Upgrades and the deck screen

**Files:** `scenes/ui/deck_screen.gd`, `scenes/ui/shop.gd`, tests

- [ ] **Step 1:** Deck screen (at the safe house): see deck stats and memory, and load or unload hacking and movement programs within Core. Spend karma on skills.
- [ ] **Step 2:** Shop at the warez market: programs by rating, deck upgrades (Core and stat points), and repairs. Prices come from the rules sheet.

### Task 8: HUD and messages

- [ ] Credits, karma and day on the city HUD; job objective and pay on the host HUD; deck messages pop up when a new anonymous job arrives; a career summary after each run (pay, karma, reputation change).

### Task 9: Review, builds and video

- [ ] Whole-branch review by a fresh reviewer, fix findings.
- [ ] Export all four builds, smoke-test the web build in Chromium, replace the builds on the builds branch (owner decided they get replaced).
- [ ] Video for the owner: create a decker, explore the city (a cache, a courier run, the market), take a job at the board, run the clinic, get paid, buy a program, save.

## Order of work

0 (owner approves the numbers) → 4 (city prototype and video) and 5a Step 1 (IC mockups) → 1 → 2 → 3 → 5a (battle director and the first IC set) → 5 (one host at a time, each with its IC and a short video) → 6 → 7 → 8 → 9.

## Questions for the owner

1. **Which three hosts first?** Proposed: Redline Clinic (hospital maze), Rust Saints (gang junkyard) and Kessler-Mori (the cathedral, plus a second layout). Different picks or names are welcome.
2. **What should the city have?** Proposed: districts, safe house, job board, warez market, info broker, hidden data caches, graffiti collectibles, courier runs, ambient traffic. Anything to add or drop?
3. **Should the open city be dangerous?** Proposed: GridWatch patrols that fine you or chase you off for loud moves near corporate districts, but never kill you. The other options are completely safe, or as dangerous as a host.
4. **Other deckers in the city:** just scenery for now (proposed), or people you can talk to and get jobs from? Talking characters fit milestone 4 (hub and story) better.
5. **Enemies and battles:** what would you most like fights to feel like? Proposed: anime-style staging (camera moves, cut-ins, slow-motion dodges), with a speed and skip setting so they never drag. Mockups come first either way.
6. **Rent and days:** should time pass (rent due weekly, body damage heals with rest), or keep it simple with no rent for now?
