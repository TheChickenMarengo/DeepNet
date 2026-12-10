# Milestone 3: Career Loop and the Living DeepNet, Implementation Plan

> **For agentic workers:** use superpowers:executing-plans. Steps use `- [ ]` checkboxes. TDD for everything with logic; visual tasks end with a look check (screenshots under a virtual display) and a short video for the owner.

**Status:** built (2026-12-10) on branch claude/milestone-3-career; builds published. Not yet merged into main.

**Deferred (not built this milestone):** Data Brokerage 3+ "better leads"; paydata in host side rooms (Task 6 Step 3); job complications with real effects; districts building over several frames (the Harbour now takes about 60 ms). Courier runs and highway taps are repeatable by design.

**Goal:** Turn one job into a career, inside a DeepNet that feels alive. You create a decker, take jobs or plan your own heists, earn Credits, buy programs and deck upgrades, grow your skills with karma, and save between runs. Once you're jacked in, the DeepNet is a vast information city. A map links its nodes and you can travel between them. It has districts to explore, things to interact with, information left by other runners, chat rooms, and corporate hosts, each with its own look and layout. Fights hit hard and look great.

**Owner decisions (2026-12-10):**
- Next after the visual overhaul: the career loop (design doc §7, step 2).
- The money is called **Credits** for now.
- **Every host gets its own look and its own layout.** The first three: Redline Clinic, a gang server and Kessler-Mori ("fine for now").
- **When jacked in, the DeepNet is an explorable online city**, a vast information matrix that lives and breathes. You can interact with things and **do your own heists if you want**. **A map with nodes you travel between.**
- **No graffiti.** Instead: **information nodes** where people and runners have left information, and **chat rooms** with other runners.
- **The open city is safe for now** (no city security).
- **Other runners are scenery for now** (they move around and post in chat, but you can't talk to them face to face).
- **Fights: weighty, satisfying hits, good animations, and unique effects for each ability.**
- **Keep it simple: no rent and no passing days for now.**
- Already decided earlier: short character creation with point-buy, karma for skills and money for the deck (§6.3a); several save slots plus optional hardcore (§6.7); save between runs, never mid-run.

**Architecture:**
- **`Career`** (pure data, saved): decker, deck, Credits, karma, reputation, owned programs, known leads, finished jobs and heists, flags, nodes discovered. Everything between runs reads and writes it. `RunState` stays the rules engine for one run. A run is started from the career, and its result (data stolen, damage, tally) is paid back into it.
- **`NetMap`** (pure data): the DeepNet as a graph of **nodes** (districts, public nodes, information nodes, chat hubs, host gates) joined by **data highways**. It drives both the 3D city and the map screen. Nodes are data files, so the DeepNet can keep growing.
- **The 3D city is streamed by district:** only the district you're in, plus its neighbours' skylines, is built at once. That lets it be big without slowing the web build.
- **`JobDef` grows** (objective, target host, pay, karma, required reputation, complication), and **`LeadDef`** is new: a heist you found yourself (target host, what's worth stealing, who buys it). Both are data, plus a generator for repeatable side work.
- **`HostDef` grows** a theme id. Each theme has its own kit (`scenes/host/themes/<theme>/`) that builds rooms from the host's node graph, as `CathedralKit` does now.
- Rules additions go into the rules sheet first (Task 0) and need the owner's OK, as before.

## Global constraints

- Original IP only. Companies, districts, runners, chat handles and lore are our own inventions.
- CC0 third-party assets only, listed in `CREDITS.md`. **Sound is new in this milestone**: weighty hits need impact sounds. Claude will propose adding one CC0 sound source's download host to the environment, and the owner approves it in the prompt.
- Old saves: a persona look saved in milestone 2 is kept when a career is created.
- Performance: desktop 60 fps at 1080p; the web build may thin out traffic and particles but must not error.
- Every task keeps the full test suite green. Balance is checked with `tools/balance_sim.gd`, which is extended to whole careers.

## Tasks

### Task 0: Rules sheet v1.3, career numbers (needs the owner's approval)

**Files:** `docs/2026-12-10-rules-sheet.md`

- [ ] **Step 1:** Write a §10 "Career" section:
  - **Character creation:** point-buy over Computer, two related skills (proposed: Electronics for deck repairs and upgrades, Data Brokerage for better prices and better leads), Reaction, Intelligence and Willpower, with limits. Choose a starting deck.
  - **Payouts:** Credits by host grade and objective, a bonus for a clean run (tally under the first threshold), less for a partial result. Karma per job. **Heists:** what stolen data sells for, by host grade and how valuable the data is, with a fence's cut.
  - **Costs:** karma to raise a skill or attribute (new rating × 2 for skills, × 3 for attributes, proposed); program prices by rating (rating² × 100 Credits, proposed), deck upgrades by Core, healing and repairs. No rent.
  - **Reputation:** rises with successful jobs and heists, falls when you fail or get dumpshocked. It unlocks higher-grade jobs and better leads.
  - **Damage between runs:** healing and repairs at the safe house cost Credits and take effect at once (no days pass).
- [ ] **Step 2:** Run the career simulation (Task 1, Step 4) and tune it so a careful new decker can afford a first upgrade after 2–3 jobs.
- [ ] **Step 3:** Show the owner the numbers in plain words, and only code them after they say OK.

### Task 1: Career data and the run loop

**Files:** `scripts/career/career.gd`, `scripts/career/job_board.gd`, `scripts/career/lead_def.gd`, `scripts/career/payout.gd`, `scripts/rules/types/job_def.gd`, `data/jobs/*.tres`, `data/leads/*.tres`, `tools/balance_sim.gd`, tests

- [ ] **Step 1:** `Career` holds the decker, deck, Credits, karma, reputation, owned programs, known leads, finished jobs and heists, discovered nodes and flags. Pure and fully unit-tested.
- [ ] **Step 2:** `JobDef` adds objective (steal file, plant data, wipe record, crash a system), pay, karma, minimum reputation and complication. The run checks the objective: plant and wipe are new operations with the same pair of rolls as download.
- [ ] **Step 3:** `JobBoard` lists the jobs on offer, filtered by reputation and finished story jobs, plus generated side jobs that refresh after each run.
- [ ] **Step 4:** `Payout.apply(career, run_result)` pays Credits and karma and applies damage and reputation. Extend `balance_sim.gd` to play a 10-job career and report Credits, karma and win rate per grade.

### Task 2: Character creation

**Files:** `scenes/ui/decker_creator.gd`, `scenes/main/main.gd`, tests

- [ ] **Step 1:** New career flow: name, then the persona creator (the milestone 2 one), then point-buy (with a "recommended" button), then the starting deck. A saved milestone 2 look is offered as the starting look.
- [ ] **Step 2:** The title screen gains New career, Continue and Load. The current pre-made decker becomes the "recommended" build.

### Task 3: Saving

**Files:** `scripts/career/save_game.gd`, `scenes/ui/save_slots.gd`, tests

- [ ] **Step 1:** Save and load a career to numbered slots (`user://saves/`), with a version number and migration. Saving happens only at the safe house, between runs.
- [ ] **Step 2:** Hardcore mode: one slot, saved automatically after every run. Being flatlined deletes it and shows a career summary.
- [ ] **Step 3:** Tests: round trip, a corrupt file shows an error and is not loaded, hardcore deletion.

### Task 4: The living DeepNet (the city you jack into)

**Do this early, as a playable prototype with a video.** How the DeepNet feels decides the rest.

**Files:** `scripts/net/net_map.gd`, `data/net/*.tres` (nodes and highways), `scenes/grid/net_city.gd` (grows out of `grid.gd`), `scenes/grid/districts/*.gd`, `scenes/grid/nodes/*.gd`, `scenes/ui/net_map_screen.gd`, shaders, tests

- [ ] **Step 1: The map.** `NetMap` lays the DeepNet out as nodes joined by data highways. The **map screen** (M key) shows it as a glowing network: districts, public nodes, information nodes, chat hubs and host gates. Nodes you haven't found yet show as static until you discover them. Pick a node you've visited to travel there: a short, fast ride along the highways (skippable), then you arrive on foot. Travel is free and safe.
- [ ] **Step 2: Districts**, each a big space with its own look, purpose and movement playground, streamed in as you approach:
  - **Corporate core:** towering glass data spires, the big hosts' gates, and fast highways.
  - **The sprawl:** dense, cluttered, low rooftops full of gaps, rails and small public nodes.
  - **Dead zone:** broken, abandoned grid floating over the void. You platform across it, and old caches hide there.
  - **Data harbour:** stacks of shipping-container data blocks and crane arms, where information is bought and sold.
- [ ] **Step 3: It lives and breathes:**
  - data traffic flows visibly along highways and between hosts (packets, streams, bursts when a host is busy);
  - hosts pulse brighter when they're on alert, including after your own runs;
  - other runners (scenery) run, ride highways and loiter at public nodes;
  - adverts and news crawl across the towers, and the news reacts to your heists ("Redline Clinic reports a data breach");
  - occasional events: a data storm sweeping a district, a node flickering offline, a corporate convoy of packets on a highway.
- [ ] **Step 4: Public nodes** you walk up to and use (these replace menus between runs):
  - **Safe house:** save, heal and repair for Credits, and change your loaded programs.
  - **Job board:** public data kiosks listing jobs, some anonymous, in more than one district.
  - **Warez market:** buy programs and deck upgrades; sell stolen data to a fence.
  - **Info broker:** pay Credits for a host's layout, its IC or a weak subsystem before a run.
- [ ] **Step 5: Information nodes** (replace graffiti): places in the city where people and runners have left information. Walk up to one to read it. Content:
  - runners' notes and warnings ("Kessler's vault IC hits like a truck; bring Evade");
  - rumours and **leads** for your own heists (Task 6);
  - lore about the companies and the city;
  - passwords and shortcuts that make a host easier.
  - Some hide in hard-to-reach spots where movement programs help, and some are encrypted until you have a high enough skill.
  - Finding them fills in the map. Content is written in data files so it can grow.
- [ ] **Step 6: Chat rooms:** chat hubs in the city (a smoky bar-like node, a hacker forum node) open a chat window with scripted runner channels. Runners (scenery, our own invented handles) chat, brag about runs, trade tips and react to things you've done. You can post from a few reply choices to ask about a host or a lead, and sometimes get a tip or a lead back. No real online players; it's all written content.
- [ ] **Step 7: Other things to do:**
  - **Data caches** hidden on rooftops and in the dead zone, worth Credits or a rare program;
  - **courier runs** across districts against the clock, for Credits;
  - **tapping a highway:** siphon a stray packet for a few Credits, as a small skill test.
- [ ] **Step 8:** Every host has a gate in the city, and you can enter any of them with or without a job.

### Task 5: New hosts, each with its own look and layout

**Files:** `scenes/host/themes/<theme>/*_kit.gd`, `data/hosts/*.tres`, `scenes/host/host_scene.gd`, shaders, tests per kit (floors, passages walkable, every room reachable)

- [ ] **Redline Clinic (grade 1–2), "sterile hospital maze":** white tiled corridors, curtained wards, flickering operating lights, a cold-storage vault. Tight corners and low walls make it slide and vault territory.
- [ ] **Kessler-Mori Financial (grade 3), the data cathedral:** keep it, and give it a second layout so repeat visits differ.
- [ ] **A gang server (grade 2), "junkyard":** car-wreck towers, burning barrels, chain-link catwalks and a scrapyard crane. Lots of vertical routes and wall runs. (Gang name to be invented.)
- [ ] Each kit builds from the host's node graph, so new layouts are data and the same kit can make several hosts.
- [ ] Each host has its own tally sheet and IC set, and the mixes are checked in `balance_sim.gd`.
- Later milestones: Civic Transit (rings, a moving train-yard maze) and Halberd Security (grade 5, a fortress) as end-game targets.

### Task 5a: Enemy designs and battle animations

Today's IC are simple shapes that bob, and a fight is the persona playing one
casting clip with a beam. The owner wants interesting enemies and **weighty,
satisfying hits, good animations and unique effects for each ability**.

**Files:** `scenes/host/ic/*.gd` (one scene per IC design), `scenes/fx/battle/*.gd`, `scenes/host/battle_director.gd`, `scenes/persona/persona_animator.gd`, `assets/audio/` (CC0), shaders, tests

- [ ] **Step 1: Mockups first.** A design canvas of IC concepts and battle moments for the owner to pick from before anything is built. Original designs only:
  - **Each IC family has a clear silhouette:** nuisance IC (Watchers) are spindly, many-eyed sentries and drones; harmful IC (Shredders) are bladed, predatory constructs; lethal IC (Neuroburn) are tall, wrong-looking figures crackling with red feedback.
  - **Each host theme dresses its IC:** gilded statues and censer drones in the cathedral, surgical arms and gurney-hounds in the clinic, junk-built dogs and a scrap golem at the gang server.
  - **IC behave like creatures:** idle (scanning, twitching), patrol, a visible "noticed you" tell before they roll, hunt, attack, flinch, and a distinct death for each (shatter, burn out into glyphs, collapse into code).
- [ ] **Step 2: IC rigs** built from our own low-poly parts and procedural motion (bone chains, springy limbs, IK legs). Any CC0 creature pack used is listed in CREDITS.
- [ ] **Step 3: Weight and impact**, the core of "satisfying":
  - **hit-stop:** a few frames' freeze on contact, longer for bigger hits;
  - **screen shake and camera punch** scaled to damage;
  - **knockback and stagger** on whoever is hit;
  - **impact frames:** a one-frame flash and silhouette burst on big hits and criticals;
  - **sparks, shards and code debris** that fly and fall;
  - **impact sounds** layered by damage level, with a deep thud for Serious and Deadly hits.
  - Misses look like misses: a whiff, a dodge or a deflection, never nothing happening.
- [ ] **Step 4: Battle director.** Each action is staged like an anime fight:
  - a camera move per action (a close-up on the IC's tell, a sweep around you on Attack, a slow-motion dodge on Evade);
  - short cut-ins for big moments (a critical hit, a crash, an IC destroyed);
  - dice results burst out as glowing glyphs in the scene.
- [ ] **Step 5: Unique effects for every ability:**
  - **Spike (Attack):** forms in your hand and is thrown, slashed or fired depending on your persona style.
  - **Evade:** a dash with afterimages.
  - **Deceive:** your persona glitches into the host's colours.
  - **Jack out:** a burst of code as you tear free.
  - **Operations:** each has its own visual: Probe sends scanning rings, Siphon draws a stream of data into your hand, Breach cracks a lock of glyphs.
  - **Movement programs:** each has its own look and sound: Blink (a tear in space), Overclock (a heat haze and speed lines), Gravity Hack (floating debris), Wallwalker (glowing footprints), Tether (a light line), Rail Rider (sparks).
  - Each fight action has hit, miss and critical versions.
- [ ] **Step 6: IC moves:** each IC design gets its own attack: a Watcher's scan beam that paints you, a Shredder's lunge and slash, a Neuroburn's neural lance with a red screen flood. Your persona's hit reactions scale with damage: a flinch for Light, a stagger for Serious, a collapse on a crash.
- [ ] **Step 7:** Fights stay snappy: a battle speed setting (1×, 2× or skip animations), and "reduce flashing" tones down impact frames, cut-ins and floods.
- [ ] **Step 8:** Video for the owner of a full fight against each IC.

### Task 6: Your own heists

**Files:** `scripts/career/lead_def.gd`, `scripts/run/run_state.gd`, host kits, `scenes/ui/heist_board.gd`, tests

- [ ] **Step 1: Leads.** You find leads in information nodes, chat rooms and from the info broker. A lead names a host, what's worth stealing there (a file, a password list, research data) and who might buy it. Leads go into a **heist board** in your safe house.
- [ ] **Step 2: Plan it yourself:** pick a lead, buy intel if you like, choose which programs to load, and go. No client and no deadline.
- [ ] **Step 3: Paydata:** hosts also hold optional data in side rooms, so exploring a host is worth the risk even without a lead. Downloading it costs tally like any operation.
- [ ] **Step 4: Selling:** stolen data sells to a fence at the warez market, for less than a job pays, but you choose the target. Big heists change the world: the host is on higher alert for a while, the news mentions it, and runners talk about it in chat.

### Task 7: Upgrades and the deck screen

**Files:** `scenes/ui/deck_screen.gd`, `scenes/ui/shop.gd`, tests

- [ ] **Step 1:** Deck screen (at the safe house): see deck stats and memory, and load or unload hacking and movement programs within Core. Spend karma on skills.
- [ ] **Step 2:** Shop at the warez market: programs by rating, deck upgrades (Core and stat points), and repairs. Prices come from the rules sheet.

### Task 8: HUD and messages

- [ ] In the city: Credits, karma, the current district and the nearest point of interest, plus a small compass toward a chosen map node. In hosts: the job or heist objective and its payout. After each run, a career summary (pay, karma, reputation change, news headline).

### Task 9: Review, builds and video

- [ ] Whole-branch review by a fresh reviewer, fix findings.
- [ ] Export all four builds, smoke-test the web build in Chromium, and replace the builds on the builds branch.
- [ ] Video for the owner:
  - create a decker;
  - explore the DeepNet: the map, travelling between nodes, reading an information node, a chat room, a cache, a courier run;
  - find a lead and do your own heist;
  - fight with the new IC and effects;
  - get paid, buy a program, save.

## Order of work

0 (owner approves the numbers) → 4 Steps 1–3 (map, districts and life: prototype and video) and 5a Step 1 (IC mockups) → 1 → 2 → 3 → 4 Steps 4–8 → 5a (impact, director, effects and the first IC set) → 5 (one host at a time, each with its IC and a short video) → 6 → 7 → 8 → 9.

## Open questions

None blocking. The gang's name, the runners' handles and the chat writing are left to the builder, and the owner can change them at any time.
