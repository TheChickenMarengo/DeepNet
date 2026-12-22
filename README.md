# DeepNet

A single-player cyberpunk netrunning game in Godot 4. You fly your persona,
in real time, through a psychedelic network called the DeepNet, crack hosts
for jobs, and fight intrusion countermeasures (IC) in turn-based encounters.
The rules play like a classic 3rd-edition tabletop "decking" system, rewritten
from scratch in our own words and numbers.

- Design: `docs/2026-12-10-netrunner-game-design.md`
- Rules: `docs/2026-12-10-rules-sheet.md`
- Current plan: `docs/superpowers/plans/2026-12-10-milestone-1-the-run.md`

## Milestone 1: the run

One job, one host. Jack in from the grid, log on to Kessler-Mori Financial's
glass cathedral, find and decrypt the Halvorsen ledger in the crypt, download
it, and get out before the security tally brings the place down on you.

## Your persona

The first time you jack in, you make your persona: pick head, torso, arms,
legs and back; stretch each part; choose what each part is made of (neon,
glass, wireframe, smoke or liquid chrome); pick colours, glow and pulse; add
wings, a halo, orbiters or an aura; choose a flight trail, your three-layer
sigil and how you move. Drag the preview to turn it, scroll to zoom, and press
Fly test to see it move. Randomize, Undo and up to ten saved looks are there
too. "Show gear on persona" (Extras tab) shows or hides armour plates, the
disguise shimmer and the hot-connection flicker. Change your look any time
from the title screen's Persona button. The look is cosmetic only.

## Controls

| Key | Action |
|---|---|
| Mouse | Look |
| W A S D | Fly forward, left, back, right |
| Space / Ctrl (or C) | Up / down |
| E | Operations menu (in a host) or enter a host (on the grid) |
| Q | Analyze host (shows the security tally) |
| J | Jack out |
| Esc | Pause menu and settings |

In an encounter, time freezes: pick Attack, Evade, Deceive or Jack out, and
how many Hacking Pool dice to throw in.

Settings (title screen or pause menu): psychedelic effect strength, reduce
flashing, show dice rolls, and how many people are on the city's streets (choose
Low if the game runs slowly).

## Playing a build

`tools/export.sh` writes the builds to `builds/` (not committed). Download the
one for your system:

- **Windows:** `DeepNet.exe`. Windows SmartScreen may warn because the game
  isn't signed: click "More info", then "Run anyway".
- **macOS:** `DeepNet.zip`, unzip it. It's not notarized: the first time,
  right-click (or Control-click) DeepNet.app and choose Open, then Open again.
  If macOS still refuses, go to System Settings → Privacy & Security and click
  "Open Anyway".
- **Linux:** `DeepNet.x86_64`. Make it executable (`chmod +x`) and run it.
- **Web preview:** upload the contents of `builds/web/` to any static host
  (an itch.io "HTML" project works: zip the folder's contents and upload with
  "This file will be played in the browser"). Threads are off, so no special
  server headers are needed. The web version uses the simpler renderer and
  has reduced effects.

## Development

```bash
tools/install_godot.sh --templates   # pinned Godot + export templates
tools/test.sh                        # all tests, headless
tools/export.sh                      # all builds into builds/
```

Open the project in the Godot editor to play from source (F5).

Content (decker, deck, host, IC, job) lives in `data/*.tres` and can be edited
in the Godot editor's inspector. `tools/build_m1_data.gd` regenerates the
milestone 1 data from scratch (overwrites edits).
