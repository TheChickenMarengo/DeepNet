# Design: cyberpunk netrunning career game (working title "DeepNet", for now)

Date: 2026-12-10
Status: draft for approval (reviewer questions resolved)

## 1. Intent and why

A single-player PC game where you build a hacker's virtual persona and run it,
in real time, through a psychedelic 3D computer network to pull off jobs. The
rules underneath play like the Matrix rules of the 3rd-edition tabletop RPG
the owner loves: dice pools against target numbers, a hidden security tally
that climbs toward alerts, escalating intrusion countermeasures (IC), and
initiative passes in combat. Around the runs sits a career: an apartment,
a small local hub of people, jobs, money, deck upgrades and an overarching
story.

Audience now: the owner and friends. It may be released later, so it must be
legally clean from day one (section 4).

What success looks like: jacking in feels like a real place you move
through, and the tabletop's tension (each action might push the tally over
the edge) comes through the world, not a wall of numbers.

## 2. Goals, non-goals, anti-goals

Goals
- Real-time 3D movement through the network; encounters freeze into
  turn-based initiative passes.
- Rules that play like the 3rd-edition Matrix, rewritten in our own words,
  numbers and names.
- A career loop: jobs → run → payout → upgrades → harder jobs, with downtime
  in an apartment and a small hub.
- An overarching story told mostly through hub characters.
- Original world, names, art and text throughout.

Non-goals (for now)
- Physical-world combat, street samurai, magic, or a party of runners. You
  are only ever the decker.
- Multiplayer.
- Console or mobile releases.
- A fully real-time encounter mode. Wanted later (section 9), so the code
  must not make it impossible, but it is not built now.

Anti-goals: it fails even if it technically works if…
- it uses the original game's name, setting, lore, trademarks, or text
  copied from the book;
- the player mostly reads dice output instead of watching the world react;
- the psychedelic effects make the space unreadable or nauseating;
- the rules lose what makes them that edition (pools, target numbers,
  tally, escalating IC, initiative passes) by getting flattened into
  generic hit-chance and cooldowns.

## 3. Constraints

- Engine: Godot 4 (latest stable 4.x), 3D, GDScript. Free, no royalties.
- Targets: Windows, macOS, Linux desktop. Web export for sharing test builds
  with friends. Desktop (Forward+ renderer) is the real game; web builds use
  Godot's Compatibility renderer and are a rougher preview with reduced
  effects (my call). Effects should degrade gracefully, not break.
- Built by Claude in a cloud container with headless Godot for automated
  tests and exports; the owner plays it on their own computer. The rules
  engine must therefore be testable without rendering (section 6.1).
- Art: no texture-heavy assets. The look is built from geometry, emissive
  materials, lines, lighting, particles and shaders. Any third-party assets
  must be CC0 or equivalent, logged in a credits file.
- Owner is not a programmer by trade (assumption, my call). Data such as
  jobs, programs, IC and systems should live in editable resource or JSON
  files, not hard-coded, so they can tweak content.

## 4. Legal cleanliness (owner's requirement)

- Mechanics are reimplemented, not copied: our own tables, ratings, program
  names, IC names and rules text. No text, art, tables or setting from the
  book.
- Avoid terms closely identified with the original game. Network is "the
  DeepNet" (owner's pick, for now). Avoid that edition's specific names for
  security codes, IC types and programs; use our own (section 6).
- Generic genre words are fine: decker, cyberdeck, persona, IC/ICE, node,
  host, jack in.
- All names of corporations, places and characters are invented.
- **Inspiration sources (owner decided 2026-12-10):** all editions of the
  tabletop game, Neal Stephenson's *Snow Crash* and William Gibson's
  *Neuromancer* books. We take mood, themes and kinds of things (megacorp
  politics, a commercial virtual city, status shown through avatars,
  constrained AIs, data as currency), never names, invented terms, text,
  characters or plots. See the lore and intel plan for the list of terms we
  avoid.

## 5. Approaches considered

1. **Godot 4, 3D, stylized geometry (chosen).** Fits real-time flight and
   the wireframe look cheaply; free, open, exports everywhere including web.
   Trade-off: the owner runs builds locally; Claude can test logic headless
   but can't play it.
2. Browser game with Three.js. Fastest to share and to check, but a full
   game (scenes, saves, dialogue, menus) gets awkward without an engine;
   weaker path to release.
3. Godot 2D top-down or isometric. Far less art, but loses flying through
   the space, which is the core.

Owner picked 1.

## 6. The design

### 6.1 Architecture

- **Rules core**: pure GDScript classes with no scene or node dependencies
  (dice, tests, tally, IC behavior, initiative, damage). Seeded random
  number generator so runs and tests are reproducible. Unit-tested headless
  (GUT or gdUnit4, builder's pick).
- **Content data**: Godot Resources (`.tres`) or JSON for programs, deck
  hardware, IC, host templates, jobs, characters, dialogue.
- **Presentation**: 3D scenes that read the rules core's state and turn it
  into world effects (colour bleed, IC appearing, the freeze into
  encounters). The rules core never calls into presentation.
- Keep turn-based resolution behind an interface so a real-time encounter
  mode can be added later without rewriting the rules.

### 6.2 The run: how the DeepNet looks and feels

Agreed look: mostly A + C, a bit of B (mockups:
https://claude.ai/artifact/5zA9LqrAtsrbHb4oQomTms).

- **The grid (open DeepNet between systems)**: black void, neon wireframe
  grid floor, geometric nodes joined by glowing data lines. Clean and
  readable. The player picks a destination system here.
  - **Owner decided (2026-12-10): the grid is an interactive city you can
    explore as well as do jobs in**, not just a lobby between jobs. It is a
    vast information matrix that lives and breathes, with a map of nodes you
    travel between, things to interact with (information nodes left by
    runners, chat rooms with runners) and your own heists if you want.
    Safe for now; other runners are scenery for now. See the milestone 3
    plan.
- **Inside a host**: each host is its own themed place reflecting what it
  is and who owns it. Corporate bank = glass cathedral; gang server =
  graffiti junkyard; research lab = sterile hospital maze. **Owner decided
  (2026-12-10): every host gets its own look and its own layout** (no
  reskinned cathedrals). Nodes, data
  stores and IC take forms native to that theme. Host themes are built
  from reusable kits (my call: start with 3 themes).
- **The flood (psychedelic layer)**: used for meaning, not decoration (my
  proposal, owner did not object). Colour bleed and warping rise with the
  security tally; heavy floods on taking damage, dumpshock or a crash; the
  world melts into the flood palette when an encounter freezes into
  initiative passes. Must include an accessibility slider to tone down
  effects and a flash-reduction option.
- **Camera**: third-person behind the persona (as in the mockups). Hosts
  have a node graph under the hood (rooms/areas connected by passages), so
  movement is free but the rules act on which node you're in.
- **Movement (owner decided 2026-12-10, replaces free flight)**: fluid,
  anime-style traversal on foot: run, sprint, slide, jump, double jump,
  wall run, air dash, vault, and riding data highways. Grid and hosts are
  built as places to move through (rooftops, gaps, walls, rails, vertical
  spaces), not open air. **Movement programs** you load on your deck change
  how you move (e.g. blink, overclock, gravity hack); see the milestone 2b
  plan.
- **Movement has stakes** (owner decided): passing through each node is a
  test against the host, so your route raises the tally. Some IC patrol in
  real time and can be avoided by routing around them. Operations such as
  downloads take a few seconds of real time during which you're exposed.
  An encounter starts when IC detects you (proximity/detection test) or a
  tally threshold calls IC to you. Real-time timers (patrols, operation
  durations, traces) must pause cleanly when an encounter freezes.
- **HUD**: host name, security level, alert state, security tally bar
  (visible only once Analyze has revealed it, my call; otherwise only the
  world hints), condition track, loaded programs. Optional "show dice"
  toggle that logs each roll.

### 6.3 Rules (our own version, structured like that edition)

Exact numbers are the builder's to tune, keeping these structures:

- **Tests**: roll a pool of six-sided dice against a target number; each
  die meeting it is a success. 6s explode (reroll and add) so target numbers
  above 6 are possible. All 1s = critical failure.
- **Decker**: Computer skill (base pool), plus a Hacking Pool (bonus dice
  spent across a turn, refreshes each turn), Reaction and Intelligence for
  initiative.
- **Deck**: a core rating that caps everything else; persona attributes
  (four: toughness, evasion, stealth, sensors, our own names); active
  memory and storage limiting which programs can be loaded; response
  increase for extra initiative dice. Cold vs hot connection: hot gives
  extra initiative but more dangerous damage (my call: carry this over).
- **Hosts**: a security level (our own colour-free names or a 1–5 scale)
  plus a security value that sets target numbers, and ratings for several
  subsystems (access, control, index, files, slaves, our own names)
  that each action tests against.
- **System operations**: log on, locate file/node, analyze, download, edit,
  decrypt, crash IC, control device, log off, etc. Each tests a pool
  against a subsystem rating.
- **Security tally**: each system test the host rolls against you adds its
  successes to a hidden tally. Thresholds trigger events in a host-specific
  sheet: new IC, then passive alert, more IC, active alert, shutdown. This
  is the main tension engine.
- **IC**: three families mirroring that edition's spread, with our own
  names: nuisance/probe IC (raise tally, trace, slow you), harmful IC
  (damage persona or deck, corrupt programs), lethal IC (damages the
  decker's body/mind; dumpshock). Each IC also gets a themed look per host.
- **Encounters**: when IC engages or you attack, the world freezes into
  initiative order. Each participant acts in passes based on initiative
  score; extra initiative dice give extra passes. Player chooses an action
  per pass from a menu (attack program, evade, deceive, flee, jack out).
- **Damage**: condition track for persona/deck; separate track for the
  decker's own body/mind from lethal IC and dumpshock. Being forced
  offline causes dumpshock.
- **Jacking out**: always possible, costs the run; forced disconnect hurts.
- **Failure** (owner decided): death is possible but rare (body/mind track
  filled by lethal IC or dumpshock). Most bad runs end in damage, medical
  debt, fried or corrupted gear and lost reputation. Failed or abandoned
  jobs cost reputation and may close that client's offers for a while.

### 6.3a The decker (owner decided)

- Short character creation at the start: name, persona look, and a small
  point-buy over Computer skill, a couple of related skills, Reaction and
  Intelligence, plus a starting deck.
- Karma earned from jobs is spent to raise skills and attributes, as in that
  edition. Progression is both decker (karma) and deck (money).

### 6.4 Career loop

- **Jobs** come from two places: messages on your deck (faceless, side
  work and odd anonymous leads) and people in the hub (face to face; story
  jobs mostly come from here, my proposal).
- Job = objective (steal file, plant data, wipe record, open a door,
  shut down a system), target host, pay, optional complication.
- Payout → money spent on deck hardware, programs, healing and rent. The
  money is called **Credits** for now (owner decided 2026-12-10).
- Reputation affects which jobs are offered (my call).

### 6.5 Apartment and hub

- **Apartment**: small 3D room. Rest and heal, buy and install upgrades,
  load programs, read deck messages, save the game, jack in.
- **Hub**: one small explorable area (bar, market street or fixer's back
  room) with a handful of characters offering jobs, goods and story
  conversations. Dialogue in data files.
- Physical-world spaces use the same stylized look, warmer and grubbier;
  no combat there.

### 6.5a Lore and intel (owner decided 2026-12-10)

- Every corporation, company and entity in the DeepNet is fleshed out:
  what it does, its CEO, board and employees, its public face and its
  secrets.
- You can dig up information on people and companies and **use it**:
  blackmail people, or sell it for a high price. See the lore and intel plan.
- Built (2026-12-11): the lore bible (`docs/lore/world.md`, `data/lore/`:
  26 entities, 105 people, 12 connections); secrets come in four tiers
  (public, private, damaging, explosive). Sources: "Dig for dirt" in host
  rooms (worse secrets deeper), the Broker, chat-room gossip, public records
  and intel jobs. Uses: sell (rivals pay double, the fence least), blackmail
  (Credits, a cut every run, or a password; they may pay, haggle, call your
  bluff or retaliate), leak (news, small fish fired). Each company tracks heat;
  at 8+ it puts a bounty on you and its hosts start on alert. Avatar licences
  (Street, Licensed, Charter) cap what your persona shows.

### 6.5b An internet city (owner decided 2026-12-11)

- The DeepNet is today's internet (search, shops, feeds, streams, forums, AI
  assistants) walked through as your avatar. Only network things exist in
  it; people and companies live in the real world. See
  `docs/superpowers/plans/2026-12-11-internet-city.md`.
- Built: your server (the old safe house); web addresses on every node;
  licensed AI assistants (ask them, or jailbreak them for secrets at a risk);
  cookie drones and ads; avatars logging on and off; goods trading at the
  Bazaar and Pawn // Data (prices drift and move with the news; grey goods
  draw heat); walk-in lounges with regulars you talk to and trade gossip with
  (Static Lounge, the Mezzanine, Pulse Hall, Lucky 8, Ghost Channel); security
  deckers (named people; attack, trace, repair, lockdown; beat them for
  reputation, or blackmail them to stand down); the Dead Zone's ruins of the
  old net (feral IC, rich paydata, old-net secrets, relic programs) and the
  Wire Saint's shrines; the Neon Strip (Arena bets, casino, arcade, concert,
  karaoke) plus venues scattered elsewhere.
- Approved next (2026-12-22): the living city, in four stages: people with
  purpose, sound, a city that notices you, people who talk to you. See
  `docs/2026-12-22-living-city-design.md`.

### 6.6 Story

An overarching plot is wanted. The plot itself is not yet written; it goes
in the last milestone and needs the owner. The structure must support story
jobs with prerequisites, story flags and branching dialogue.

### 6.7 Saving

Save between runs (in the apartment), not mid-run (my call; keeps run
tension). Normal multiple reloadable save slots (owner decided), plus an
optional hardcore mode: one save slot, death ends the career.

## 7. Build order (owner agreed in principle)

1. **The run**: one host, the grid, flying, a handful of operations,
   2–3 IC, the tally, encounters. Must be fun before anything else.
2. **Career loop**: jobs, payouts, upgrades, multiple hosts, saving.
3. **Apartment and hub**.
4. **Story**.

Each milestone ends with a desktop build and a web build the owner can play.
Milestone 1 starts with a short written rules sheet (our version of the
rules, with numbers) that the owner approves before rules code is written
(my call: the owner knows the edition better than Claude's memory of it).

## 8. Left to the builder

- Exact numbers and balance for all rules.
- Test framework, folder layout, code style.
- Shader and effect techniques for the look and the flood.
- Specific programs, IC and host content beyond the structures above.
- Input scheme details (keyboard/mouse first; controller support later).

## 9. Later, not now

- Fully real-time encounter mode as an option.
- More host themes, more hub areas.
- Controller support, Steam release work.
