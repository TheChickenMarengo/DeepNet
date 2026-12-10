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
flashing, show dice rolls.

## Playing a build

Builds go in `builds/` (not committed). Download the one for your system:

- **Windows:** `builds/windows/DeepNet.exe`
- **macOS:** `builds/macos/DeepNet.zip` (unsigned: right-click → Open the first time)
- **Linux:** `builds/linux/DeepNet.x86_64`
- **Web preview:** upload the contents of `builds/web/` to any static host
  (itch.io HTML5 game works). The web version has reduced effects.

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
