# DeepNet: rules sheet v1.3 (v1.0 approved 2026-12-10; v1.1 movement programs and loud moves approved 2026-12-10; v1.2 easier balance, owner asked 2026-12-10; v1.3 career numbers approved 2026-12-10)

**v1.2 balance pass.** The owner asked for the game to be easier. A rules-level
simulation of 1,000 runs per play style (`tools/balance_sim.gd`) showed
v1.1 too hard: a careful player won about 64% of runs and one who fights IC
about 20%, almost always lost to the security tally reaching shutdown. v1.2
changes five numbers, marked **(v1.2)** below: host security dice, the
tally sheet spacing, IC toughness, IC initiative and the pre-made Breach
rating. The game also now offers your whole Hacking Pool by default. With
these a careful player (deceives IC) wins about 95–97% of runs and one who
attacks every IC about 67–80%.

Our own rules, written fresh. They keep the structure of the 3rd-edition
Matrix (dice pools vs target numbers, a hidden security tally, escalating IC,
initiative passes, staged damage) with our own names and numbers. The owner
approves this before any rules code is written. Numbers are a starting point
for playtesting.

## 1. Dice

- A **test** rolls a pool of six-sided dice against a **target number (TN)**.
  Each die that meets or beats the TN is a **success**.
- **TN is never below 2.**
- **Sixes explode**: a 6 is rolled again and added (6+4 = 10), and keeps
  going while it rolls 6s. This is how TNs above 6 can be hit.
- **Critical failure**: every die shows a 1 (pool of 1+ dice). The action
  fails with an extra bad effect (see each action).
- **Wound penalty**: +1 TN for every 3 boxes filled on either condition
  track (section 6), added together.

## 2. The decker

| Stat | What it does | Milestone 1 pre-made decker |
|---|---|---|
| Computer (skill) | Base dice for all DeepNet tests | 5 |
| Reaction | Initiative base | 4 |
| Intelligence | Feeds Hacking Pool | 5 |
| Willpower | Resists lethal IC and dumpshock | 4 |

- **Hacking Pool** = floor((Intelligence + deck Core) ÷ 3). Extra dice you
  add to tests.
  - In an encounter it refreshes at the start of each **turn** (all passes).
  - Outside encounters it refreshes after each operation.
- Character creation and karma come in milestone 2.

## 3. The deck ("rig") and persona

| Stat | Meaning | Limit | Pre-made |
|---|---|---|---|
| Core | Quality of the rig | 3–12 | 6 |
| Armor | Resists persona damage | ≤ Core | 3 |
| Evasion | Dodges attacks, breaks contact | ≤ Core | 4 |
| Mask | Hides you from the host | ≤ Core | 4 |
| Sensors | Spots IC sooner (detection radius bonus) | ≤ Core | 3 |
| Response boost | +1d6 initiative each | 0–3 | 1 |

- Armor + Evasion + Mask + Sensors ≤ Core × 3.
- **Connection**: *cold* (default) or *hot*. Hot gives +1d6 initiative, but
  lethal IC and dumpshock hit one damage level harder.

**Programs** (rating 1–Core). The pre-made decker has:

| Program | Use | Pre-made rating |
|---|---|---|
| Probe | Analyze host | 4 |
| Spoof | Log on, deceive IC, part of your Detection | 4 |
| Breach | Decrypt | 4 **(v1.2, was 3)** |
| Siphon | Locate and download files | 4 |
| Spike | Attack IC | 4 |

## 3a. Movement programs (v1.1, approved)

The owner decided (2026-12-10) that programs can change how you move, tied to
the rules, and that loud moves alert IC. The owner approved these numbers on 2026-12-10.

**Memory**: a deck holds at most **Core** programs (hacking and movement
together). The pre-made deck (Core 6) carries its 5 hacking programs and has
room for 1 movement program; loading more means leaving hacking programs
behind.

**Running one**: press its key (1–4). Roll the program's rating vs
TN = host Control − floor(rating ÷ 2) + wound penalty + alert modifier
(at least 2). The host does not roll.

- 1+ successes: it runs quietly.
- 0 successes: it runs, but the host notices: **+2 tally**.
- Critical failure (every die a 1): it **fizzles** and the host notices: **+2 tally**.

Each program then has a cooldown before it can run again.

| Program | Effect (r = rating) | Lasts | Cooldown | Loud |
|---|---|---|---|---|
| Blink | Teleport 3 + r m forward, through thin barriers | instant | 6 s | yes |
| Overclock | Run speed × (1.2 + 0.05 r), dashes recharge twice as fast | 2 + 0.5 r s | 12 s | yes |
| Gravity Hack | Jumps × (1.2 + 0.05 r) higher, a third jump, slow fall | 4 + r s | 12 s | no |
| Wallwalker | Wall runs don't run out, and you can run straight up walls | 3 + r s | 12 s | no |
| Tether | Zip to an anchor point within 10 + 2 r m | instant | 5 s | no |
| Rail Rider | Ride data highways 50% faster and jump between them | 5 + r s | 10 s | yes |

## 4. Hosts

- **Grade** 1–5 sets how hard the host is.
- **Security dice** = Grade + 3 (Grade 3 → 6 dice). **(v1.2, was Grade × 2 + 2)**
- Five **subsystems**, each with a rating: **Gate** (getting in and out),
  **Control** (analyzing and running the host), **Index** (finding things),
  **Vault** (files), **Relay** (devices it controls; not used in milestone 1).
- **Detection** (your hide-ability) = floor((Mask + Spoof) ÷ 2), at least 2.

**Milestone 1 host: Kessler-Mori Financial, branch office.** Grade 3,
6 security dice. Gate 6, Control 6, Index 5, Vault 7, Relay 5.

## 5. System operations and the security tally

**Every operation is a pair of rolls:**
1. You roll **Computer + Hacking Pool dice you spend** vs
   TN = subsystem rating − floor(program rating ÷ 2) + wound penalty
   + alert modifier. You need **1+ success** to succeed.
2. The host rolls its **security dice** vs TN = your Detection. **Its
   successes go on the security tally**, whether you succeeded or not.

**Operation time** (real time, outside encounters) = base seconds ÷ your
successes, minimum 1 second. On failure it takes the full base time.
You are exposed during this time: patrols keep moving.

| Operation | Subsystem | Program | Base time | Effect |
|---|---|---|---|---|
| Log on | Gate | Spoof | 6 s | Enter the host. Critical failure: +3 tally |
| Analyze host | Control | Probe | 8 s | Reveals map, tally bar, IC positions |
| Locate file | Index | Siphon | 8 s | Marks the target file's node |
| Decrypt file | Vault | Breach | 10 s | Unlocks an encrypted file |
| Download file | Vault | Siphon | 4 s per size unit | Copies the file |
| Log off | Gate | Spoof | 4 s | Clean exit, no dumpshock |
| Jack out | none | none | instant | Leave now. No tally. With lethal IC engaged, it gets one free attack first |

**Moving between nodes**: entering a node you haven't been in this run makes
the host roll **half its security dice (rounded down)** vs your Detection;
successes go on the tally. Re-entering a node is free.

**Tally sheet** (milestone 1 host; a step every 6 points, **v1.2, was 5**):

| Tally reaches | Event |
|---|---|
| 6 | Watcher IC launched |
| 12 | Shredder IC launched |
| 18 | **Passive alert**: +2 TN to all your system tests |
| 24 | Neuroburn IC launched |
| 30 | **Active alert**: +2 more TN (+4 total); all IC hunt you |
| 36 | **Shutdown**: 1d6 × 10 seconds, then you're forced out (dumpshock) |

If one roll crosses several thresholds, every event fires, in order.

## 6. Damage

Two **condition tracks**, 10 boxes each:
- **Persona track**: damage to your persona and deck. Full = your persona
  crashes, you're forced out and take dumpshock.
- **Body track**: damage to *you*. Full = flatlined (dead). It should be rare.

**Damage levels**: Light 1 box, Moderate 3, Serious 6, Deadly 10.

**An attack:**
1. Attacker rolls their pool vs TN = defender's Evasion (IC defending: TN
   = IC rating). 0 successes = miss.
2. Defender rolls **Evasion** dice vs TN = attack power. If the defender's
   successes ≥ the attacker's, it's a miss.
3. Net successes = attacker − defender. Each **2 net successes stage damage
   up** one level (past Deadly adds nothing).
4. Defender rolls a **resistance** pool vs TN = attack power. Each **2
   successes stage damage down** one level. Below Light = no damage.
   - Persona damage: resist with **Armor**.
   - Body damage: resist with **Willpower**.

**Dumpshock** (forced out by a persona crash or shutdown): body damage,
Moderate (Serious if hot), power = host Grade × 2, resisted with Willpower.

## 7. IC (milestone 1)

IC **rating** = host Grade + 2 (milestone 1: rating 5).

| IC | Family | When engaged |
|---|---|---|
| Watcher | Nuisance | Doesn't attack. Each of its passes it rolls its rating vs your Detection and adds the successes to the tally |
| Shredder | Harmful | Attacks your persona: Moderate damage, power = rating |
| Neuroburn | Lethal | Attacks your body: Light damage (Moderate if hot), power = rating. While engaged, you can't jack out without taking one free attack |

Each IC has a 4-box condition track **(v1.2, was 6)**. Your Spike attack does Moderate damage at
power = Spike rating, resisted with the IC's rating dice.

**Patrols and detection (real time)**: IC drift along paths between nodes.
Their detection radius is 12 m minus your Sensors (in metres, at least 4).
Every 2 seconds you're inside it, the IC rolls its rating vs your Detection.
Any success → encounter. When a tally event launches IC, it is created at
the host's entry node and heads for you. Once there is an active alert, every
IC moves toward you.

**Loud moves (v1.1, approved)**: an air dash, a Blink, starting Overclock or Rail
Rider, riding a data highway, or landing from higher than 6 m is loud. For
1.5 seconds afterwards every IC's detection radius is **doubled**, and any IC
that has you inside its radius rolls at once instead of waiting for its next
2-second roll.

## 8. Encounters (turn-based)

When an encounter starts, real time freezes: patrols, operation timers,
shutdown countdowns and traces all stop.

- **Initiative** = Reaction + d6 × (1 + Response boost + 1 if hot). For IC:
  rating + d6 × (1 + floor(Grade ÷ 2)) **(v1.2, was rating × 2 + …)**.
- **Passes**: everyone with a score above 0 acts, highest first. After each
  pass, scores drop by 10, and anyone still above 0 acts again. Ties: decker
  first. When nobody is above 0, the **turn** ends: reroll initiative,
  refresh Hacking Pool.
- **Your actions** (one per pass):
  - **Attack** (Spike): Computer + pool vs TN = IC rating. Section 6 rules.
  - **Evade**: Evasion + pool vs TN = IC rating. 1+ net success over the
    IC's rating roll vs TN = your Evasion → the encounter ends for that IC,
    and it loses track of you for 10 seconds.
  - **Deceive** (Spoof): Computer + pool vs TN = IC rating. Success → that IC
    takes you for a legitimate user. The encounter ends for it, and +1
    tally. Critical failure: +3 tally.
  - **Jack out**: as in section 5.
- **IC actions**: Watcher scans (section 7). Shredder and Neuroburn attack.
- An encounter ends when every engaged IC is destroyed, evaded or deceived,
  or when you leave. Real time resumes.

## 9. The milestone 1 job

"Pull the Halvorsen ledger from Kessler-Mori's branch office." The file is
encrypted, 3 size units, in the vault node. To succeed: locate, decrypt,
download, then log off or jack out with the file. Leaving without it is a
failed job. Getting forced out loses it.

## 10. Career (v1.3, approved by the owner 2026-12-10)

Numbers will be re-checked with
a career simulation (`tools/balance_sim.gd`) once the career code exists.

**Character creation**
- Attributes (Reaction, Intelligence, Willpower) start at 1. Spend **10
  points**, each attribute at most 6.
- Skills start at 0. Spend **10 points**, each skill at most 6 at creation:
  - **Computer:** base dice for every DeepNet test.
  - **Electronics:** each point takes 10% off repairs and deck upgrades.
  - **Data Brokerage:** each point adds 5% to what the fence pays, and opens
    better leads at 3+.
- The milestone 1 decker (Computer 5, Reaction 4, Intelligence 5,
  Willpower 4) is the "recommended" build.
- Choose a starting deck, all Core 6 with the same five hacking programs and
  one movement program:
  - **Balanced:** Armor 3, Evasion 4, Mask 4, Sensors 3. This is today's
    pre-made deck.
  - **Ghost:** Armor 2, Evasion 3, Mask 6, Sensors 4. Hard to notice,
    fragile in a fight.
  - **Bruiser:** Armor 5, Evasion 5, Mask 2, Sensors 3. Easy to notice,
    tough in a fight.
- You start with **500 Credits** and reputation 0.

**Jobs**
- Pay = **600 × host grade** Credits. A clean run (tally never reached the
  first threshold) pays **+25%**.
- Karma = **host grade + 1**, +1 for a clean run.
- Reputation: **+ host grade** for a success, −2 for a failed job, −3 for
  being dumpshocked.
- A job needs reputation of at least **(grade − 1) × 5**: grade 1 needs 0,
  grade 2 needs 5, grade 3 needs 10.

**Heists (your own)**
- Stolen data is worth **500 × host grade × size** (small 1, medium 2,
  large 3). The fence pays **60%** of that, plus Data Brokerage.
- Paydata found in side rooms: **150 × host grade** per unit.
- Karma = host grade. Reputation as for jobs.

**Costs**
- Raise a skill to rating N: **N × 2 karma**. Raise an attribute to N:
  **N × 3 karma**.
- A program at rating R costs **R² × 100 Credits**. For example, rating 3
  is 900, rating 4 is 1,600 and rating 6 is 3,600. Upgrading costs the
  difference.
- Deck upgrades: raise Core to C for **C² × 150 Credits** (Core 7 is
  7,350). Raise one deck stat to N for **N × 500 Credits**.
- Heal body damage for **100 Credits a box**. Repair persona damage for
  **50 Credits a box**. Both take effect at once.
- No rent.

**What that feels like:** a grade 1 job pays 600–750 Credits and 2–3
karma. After two or three jobs you can buy a rating 4 movement program or
raise Spike. A grade 3 job like the Halvorsen ledger (1,800–2,250 Credits)
opens after about eight jobs. (The draft said "about four"; the career
simulation, `CAREER=1 tools/balance_sim.gd`, shows eight with these rules:
five grade 1 jobs to reach reputation 5, then three grade 2 jobs.)

**Extras (added 2026-12-10, owner asked; numbers can change):**
- **Paydata:** side rooms (dead ends that aren't the entry or the file's
  room) may hold 1–2 units. "Grab paydata" is an operation (Index, Siphon,
  3 s per unit). It sells at the Exchange for 150 × grade per unit, if you get
  out on your own (lost when forced out).
- **Free runs:** at any host gate you have no job for, go in anyway: no
  client, no pay, no reputation (−3 if dumpshocked), just paydata.
- **Better leads (Data Brokerage 3+):** the Broker sells one big lead (size
  3) per host each run, for 100 × grade Credits.
- **Complications:** "clean" (the client pays half if the host notices you,
  i.e. the tally reaches its first threshold); "rival" (the host starts at
  tally 4, the job pays 25% more); "moved" (the file isn't in the vault;
  Locate tells you which room).

**Courier runs:** at most 3 per run (owner decided 2026-12-10). Taking a
packet uses one, delivered or not; the count resets after your next host run.
Highway taps stay uncapped (20 s cooldown).

**Hosts so far (simulated win rates: careful play / attacking every IC):**
- Redline Clinic, grade 1, IC +1, alarms every 4: about 99% / 99%. The starter.
- Rustjaw Collective, grade 2, IC +1, alarms every 6: about 98% / 80–92%.
- Kessler-Mori Financial, grade 3, alarms every 6: about 97% / 67–80%.
