# Handoff (2026-12-21, soft stop before the Claude Code update to Opus 5.6)

Read this first in the next session, then docs/ROUND3.md (the current round's brief), docs/CONTRACT.md, docs/DESIGN.md.

## What the owner wants (in their words, condensed)
- "Stationeers, but underwater": manage O2, CO2, N2, pressure, electricity, build bases and submarines. A real game, made with love.
- Round 3 ask: exploration (caves, an underwater city, more objects, more things to find), not just farm and build; and every modern
  reflection/shading technique (spec occlusion, micro-shadowing, horizon occlusion, SSR/Hi-Z/stochastic, box-projected probes, planar,
  hardware RT hybrid, Fresnel). "Blow my limit": token cost is not a concern; swarm it (Haiku small, Sonnet bigger, Opus biggest; prefers Opus).
- Then: "balanced, fun, actually entertaining, doesn't confuse the player, simple, understandable, good looking, good mechanics, mainly
  in the water. Every expedition outside brings something nice. No cutscenes, just gameplay." (docs/ROUND3.md section 0 has the rules.)
- Paid ElevenLabs plan with commercial use; "make the best sounds ever". Publishing is undecided ("maybe").
- Laptop: 7 GB RAM, RTX 3050 Mobile. The owner felt lag once: keep tools/gd (idle priority, one engine at a time) and never run godot raw.

## Round 3 status (swarm stopped at the owner's request; all 124 changed scripts compile; tests/test_boot.gd passes 4/0)
Finished (reports in docs/round3/finished_reports.json): **progression** (blueprint locks, data tapes, research bench, banner, journal,
map places), **pois** (54 finds of 15 kinds, 32 buried caches, 208 checks), **life** (cave/vent/town/deep species, life_list()).
Stopped partway (their work is on disk; transcripts show where each was; agent ids below are in
~/.claude/projects/-home-omni/090a4cbf-19e9-48d7-85dd-4fe48bd6c63f/subagents/workflows/wf_55f0ccf2-a6e/agent-<id>.jsonl):
| area | id | how far |
|---|---|---|
| rt (hardware RT hybrid reflections, render/rt/) | a2d4e8feed6acb998 | 286 steps; reading Godot's SBT / trace_rays source |
| probes (box-projected probes, env tiers, graphics settings) | a1792ecc73badc4bf | 310 steps; headless test passes, GPU shots next |
| surface (spec occlusion, micro-shadowing, horizon occl., Fresnel) | aae164ecdc963274c | 300 steps; taking "after" shots |
| water (planar reflection, Snell window, moon pool from below) | a38483cc8de14b96b | 336 steps; waiting on its final run |
| caves (Sink, tubes, Fissure, terrain holes, pockets) | a626ae71ead1f5a21 | 354 steps; polishing Sink rim and pocket look |
| city (Haldane, sites.gd log merge + map API) | adf2645ecdb78840c | 459 steps; reworking its shot harness |
| gear (reel, chem light, buoy, pinger, detector, lift bag, scooter) | aadf5737b2be8e54c | 460 steps; reworking its test on real terrain |
| story (5 chapters) | a825d76a415a705ff | 185 steps; logs and handbook next |
| devices (ROV, sonar mast, recompression chamber) | a6beb78498c50b34f | 289 steps; about to write its data file |
| decor (30+ furnishings, Sonnet) | a96acb2ac90359ad9 | 18 steps; barely started |
Not started: the 3 integration agents (play/e2e + test_all, art direction + tour + icons, performance) and the Haiku proofread.

### How to resume
docs/round3/round3_workflow.js is the exact script that ran (briefs, COMMON rules, REPORT schema, integration and proofread prompts).
Relaunch only the 10 unfinished builders with the same briefs plus a preface: "A previous agent with this brief was stopped partway.
Its work is on disk. Read the tail of its transcript <path> to see where it was, check your files and tests, and finish the job."
Then run the Integrate phase (pass all 13 reports, the 3 finished ones from docs/round3/finished_reports.json) and the Proofread phase.
Then: tools/test_all.sh, tests/shot_game.gd tour (look at it), tools/export.sh, commit, push.

## Sound (ElevenLabs)
- Key: ~/.config/partial-pressure/elevenlabs.key (mode 600, outside the repo; never print it, never commit it, delete it when done).
  The key has its own 20-credit cap (spent) and lacks user_read/voices_read. The owner was asked to raise the cap to about 10,000 and
  enable Sound Effects, Text to Speech, Voices read, Music (and User read). Check first with `tools/elevenlabs.py sfx ... --only ui_click`.
- Tool: tools/elevenlabs.py (sfx / tts / music / quota / voices / check; caches raw mp3 in assets/audio_src/ which git ignores;
  levels to per-kind loudness targets, short clips by RMS; writes assets/audio/<id>.ogg and <id>_vN.ogg, which audio/sfx.gd picks at random).
- Manifest: tools/audio/sfx.json, 64 ids, 92 generations, about 3,400 credits (cost about 10 credits per second of audio).
  Done so far: ui_good, ui_click (v1), ui_hover. Run the rest in 3 parallel batches (see sfx_groups idea: split ids in 3, `--only`).
- Next: sounds for round-3 ids (grep Sfx.play/attach_loop ids that have no file in assets/audio), a voice for the radio
  (tts manifest tools/audio/voice.json; radio filter built in; needs a voice id: voices_read permission or a known premade id),
  sparse music (menu, Haldane lights coming on, the ending) which needs a Music bus and a small API in audio/sfx.gd.
- Credits: put "Sound effects and voice: ElevenLabs (commercial licence)" in CREDITS.md.

## After round 3: round 4, "fun and balance" (planned, owner's priority)
Playtest bots that play real sessions through tests/test_e2e_kit.gd and tune numbers (gas time, travel time, costs, danger, power);
a first-30-minutes clarity review (one idea at a time, every screen explains itself in a line); an "every expedition pays" reward pass
(loot density, small finds on the way, scan targets, a moment for every find); a game-feel pass (swimming, pickup, build, switching
machines on: response, sound, light); simplification of anything that needs a paragraph to explain. No cutscenes.

## Git
Public repo github.com/omni-fasi/partial-pressure (main). Pushed up to 4ee8c4c. Local commits after that (not pushed):
round 3 groundwork (air pockets, blueprints, system slots, ROUND3 brief) and a WIP checkpoint of the stopped swarm.
Commits use the GitHub no-reply identity; push works through the repo-local gh credential helper.
