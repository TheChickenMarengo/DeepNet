# The Living City: design

Status: approved by the owner 2026-12-22.
Extends section 6.5b (An internet city) of the game design doc.

## Why

Owner feedback: "All the other avatars in the deep net don't do anything,
there's no movement or activity." Today street avatars are capsules that circle
one spot, indoor crowds stand still, and no music or city sound was found.

**Goal:** standing still in any busy district for 30 seconds should show you
people doing things for their own reasons, and the city should react to you.

**Already decided by the owner:** the four stages below, in this order, with
mixed crowds (animated people near you, simple figures far away).

**Rules that still apply:** everything is original or CC0-style licensed; only
things that exist on a network exist here (nobody eats or drinks); web runs a
lighter version; the "reduce flashes" setting is respected.

## Stage 1: The city moves

**Built 2026-12-22.** Plan, frame times and what changed along the way:
`docs/superpowers/plans/2026-12-22-living-city-stage-1.md`.

### What you see

| Place | What people do |
|---|---|
| All streets | Walk between places at different speeds, stop, look around, move on |
| Doors | Go into walk-in buildings; others come out |
| Gates | Short queues that shuffle forward as people are let through |
| Data streams | People step on, ride to another place, and step off |
| Plazas | Groups of two to four stand and talk, then break up |
| Anywhere | Avatars flicker in as they log on, and out as they log off |
| Pulse Hall | Dancing, thickest near the stage |
| Arena | The crowd watches the fight and cheers at big hits |
| Lounges, casino, arcade | Sitting and talking, or busy at tables and machines |
| Bazaar, Exchange | Browsing stall to stall, or watching prices |

Each district has its own feel:

- **Corporate Core:** brisk, orderly, few groups, long queues.
- **The Tangle:** crowded and loose, many groups, people fixing things.
- **Data Harbour:** workers moving and pushing data cargo.
- **The Neon Strip:** the busiest; strolling, groups, people dancing outside.
- **Dead Zone:** almost empty. Sometimes one distant figure that logs off as
  you get close. The emptiness is the point.

### How it works

- **One list of citizens per district.** Each has a look, a current place, a
  destination and an activity: walking, queueing, riding, talking, watching,
  entering, or offline. They use the existing map of places and links.
- **This list is separate from the drawing code**, so it can be tested without
  graphics. Randomness goes through `Dice`, so tests repeat exactly.
- **Two ways of drawing the same citizen.** The nearest ones use the full
  animated avatar; the rest use the cheap figures in one batch. The switch
  happens at a distance, with a gap between the "near" and "far" limits so
  nobody flips back and forth, and is covered by a short glitch shimmer.
- **Animated avatars are reused from a fixed pool**, never created mid-walk.
- Districts far from you are paused. They are re-seeded with people already
  mid-activity when you arrive, so you never see a city "start up".
- Citizens steer around you and don't block doors, jobs or fights.

### Starting numbers (tune by playing)

| | Desktop | Web |
|---|---|---|
| Animated people at once (street) | 24 | 8 |
| Citizens in a busy district | 120 | 40 |
| Indoor crowd per room | 14 | 5 |

A crowd-density setting (low, normal, high) lets slower PCs turn it down.

### Animations

These are in the pack we already ship: walking, formal walking, jogging,
sprinting, dancing, talking, sitting, sitting and talking, kneeling to fix,
pushing, interacting. The pack has **no cheering or cowering** animation, so
cheering is made from jumping and casting gestures, and hiding uses the crouch.
More animations would be a separate, CC0-only choice.

## Stage 2: The city has a sound

Sound is generated in code, as the current effects are, so there is nothing to
license.

- **District hum:** each district has its own looping bed and slow music. They
  cross-fade as you travel. Core: clean and cold. Tangle: warm and buzzing.
  Harbour: deep machinery. Strip: a beat. Dead Zone: near silence, with a faint
  old modem-like whisper.
- **Things that make sound where they are:** crowd murmur, traffic passing,
  signs buzzing, streams rushing, and the bass from Pulse Hall, which is muffled
  outside and full inside.
- **Moments:** storms roll in and thunder; a blackout cuts everything to
  silence, then the hum winds back up.
- **Runs and fights:** the music tightens as the host's alert rises.
- **Settings:** separate music and ambience sliders beside the effects one.

**Risk:** music made in code can sound thin. You judge it by ear at the end of
this stage. If it isn't good enough, the fallback is CC0 music, listed in
`CREDITS.md`.

## Stage 3: The city notices you

| Your situation | What people do |
|---|---|
| Walking past | A few turn their heads |
| You have a flashy look, or a high reputation | More looks; some stop; your handle is whispered |
| Right after a big job | People stare, and the news ticker is talked about |
| Hunters are after you | People scatter and clear the street around you |
| A storm | People run for doorways or log off |
| A blackout | People freeze, crouch, or flicker out |

- Reactions spread outward like a ripple instead of happening all at once.
- They have cooldowns, so the city feels aware and not robotic.
- A scattering crowd is also a warning: it can be your first sign that a hunter
  has arrived.

## Stage 4: The city talks to you

- **Names and lives.** Nearby citizens have a handle and one or two lines of
  life: what they do, what they're after, who they work for. Written as data,
  tied to the existing companies and people.
- **Scan** a passer-by to read it. Sometimes it gives a tip or a secret.
  Company staff may notice, which draws a little heat.
- **Overheard chatter.** Short exchanges float above groups as you pass. Some
  are colour; some point to real jobs, prices or events.
- **Small jobs.** Someone approaches with a two-minute task: carry a file, find
  a missing friend, lose a tracker. Small pay. You can walk away.
- **The thief.** Someone brushes past and takes one piece of carried data.
  You're always alerted, and can chase them to get it back. They never take
  Credits, programs or story items, and at most one thief appears between runs.
- **The tail.** When a company is suspicious but there is no bounty yet, a
  watcher follows at a distance. Lose them, confront them, or lead them astray;
  ignore them and that company's heat rises.
- **Regulars.** About a dozen recurring citizens with their own routines. They
  remember you, and their lines change after you help or snub them. What they
  remember is saved with your career, and older saves still load.

**Pacing:** only one approach at a time (job, thief, tail or hunter), with a
quiet gap after each. None during story scenes.

## Not in this work

- The real-world apartment and hub (parked by the owner).
- Spoken voices, multiplayer, and conversations written live by an AI.
- Attacking ordinary citizens.

## How we'll know it works

Each stage ends with a new build for you to play, and these checks:

1. **Stage 1:** automated tests that citizens reach destinations, queues move,
   and nobody gets stuck or walks through you; screenshots of each district;
   frame rate no worse than today's by more than about 10% on the same scene.
   This environment has no real graphics card, so final smoothness is judged on
   your PC.
2. **Stage 2:** tests that sounds loop, fade and obey the sliders. You judge the
   sound itself.
3. **Stage 3:** tests that each situation triggers its reaction and respects
   cooldowns.
4. **Stage 4:** tests for the thief and tail limits, pacing, rewards, and saving
   and loading, including an old save.

All existing tests must keep passing.

## Where it lands in the code

- New: a citizen simulation (no graphics), a crowd renderer with the avatar
  pool, a city audio player, a street-encounter director, and data files for
  handles, chatter, small jobs and regulars.
- Replaces: the crowd parts of `scenes/grid/city_life.gd` and `_crowd()` in
  `scenes/interior/interior_rooms.gd`.
- Connects to: city events in `grid.gd`, `hunters.gd`, `net_touches.gd`,
  `career.gd`, `intel.gd` and `sfx.gd`.
