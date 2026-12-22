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

## Round 3 RESUMED on Opus 5.6: docs/round3/round3_resume.js, run wf_8d275d98-600

Also running outside that workflow: an agent rebuilding Haldane's look (abandoned, no roads, varies with the seed) and an agent
auditing explorability and balance over many seeds (docs/BALANCE.md, tests/test_explorable.gd, tests/test_balance.gd).
Open before shipping: confirm the rt system no longer runs the game out of memory (seen 2026-12-21 21:24); check the anglerfish,
the schooner, the Sink air pocket and decor ceiling light streaks; the owner must play for fun, bots cannot judge it.

Balance audit, first pass done (docs/BALANCE.md): chapter 3 no longer kills, finds spread out, gas mixes fixed. Second pass running:
decompression from about 50 real minutes to about 10, tubes cold margin, old saves with the new find layout, titanium depth in the handbook.
For the art pass: schooner too thin, vent smoke is separate puffs, kelp hides the salvage barge, plus the list above.

**22 December 2026, night: round 3 swarm finished.** Haldane rebuilt, balance second pass done, full suite being rerun. Round 4 starts:
docs/ROUND4.md (UI rework included).

Round 4 foundation is committed (15,550 checks green). Next: builders workflow (packages 1 to 8 of docs/ROUND4.md section 6), then
integration, playtest bots, art and balance review with the questions of section 7. The balance review must look at steel: one of each of
the twelve assemblies takes 54 steel instead of 30.

## Round 3 status before that (swarm stopped at the owner's request; all 124 changed scripts compile; tests/test_boot.gd passes 4/0)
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
- Key works since the owner fixed it (commercial use is covered).
  File ~/.config/partial-pressure/elevenlabs.key (mode 600, outside the repo): never print or commit it, delete it when done.
- Done: all 64 sfx ids (92 files) and 3 music pieces (menu, town_lights, ending) installed in assets/audio.
  Flow: PP_AUDIO_OUT=assets/audio_src/staged tools/elevenlabs.py sfx|music ... then tools/audio/install.py [ids] (matches the
  loudness of the original sound so the mix holds). Nobody has listened to them yet; checked by level and spectrogram only.
- Code: Sfx.music(id, fade, loop), Sfx.stop_music(), a "Music" bus, radio voice files at Sfx.voice_path(speaker, text)
  (named by a hash of the exact line). The menu music is wired in.
- Left: call Sfx.music("town_lights") when Haldane gets power and Sfx.music("ending") at the end; a Music slider label in the
  settings window; voice Marigold's lines once main/story.gd is final; own sounds for round 3 things, which now reuse old ids.

## After round 3: round 4, "fun and balance" (planned, owner's priority)
Playtest bots that play real sessions through tests/test_e2e_kit.gd and tune numbers (gas time, travel time, costs, danger, power);
a first-30-minutes clarity review (one idea at a time, every screen explains itself in a line); an "every expedition pays" reward pass
(loot density, small finds on the way, scan targets, a moment for every find); a game-feel pass (swimming, pickup, build, switching
machines on: response, sound, light); simplification of anything that needs a paragraph to explain. No cutscenes.

## Git
Public repo github.com/omni-fasi/partial-pressure (main). Pushed up to 4ee8c4c. Local commits after that (not pushed):
round 3 groundwork (air pockets, blueprints, system slots, ROUND3 brief) and a WIP checkpoint of the stopped swarm.
Commits use the GitHub no-reply identity; push works through the repo-local gh credential helper.


## Round 4 state, 22 Dec 2026: done, version 0.4.0
- Whole suite 19263 passed, 0 failed (`tools/test_all.sh`, 11 groups, about 17 minutes). Exported build starts on the RTX, new game from the package is clean.
- Changed against the brief: ready-made rooms come dry with good air (`Sets._dry` in build/sets.gd); cables no longer burn, the workshop waits first and the last 5% of a base's battery is kept for air and lamps; death on standard keeps the pockets.
- Marigold's radio lines are recorded: `tools/audio/voice.py` holds the words, `tests/test_audio.gd` fails when a line is rewritten without a new recording.
- Not done by a human yet: playing it, listening to it in the game.
- Known weak points: one small turbine leaves the workshop waiting most of the time for a careless player; hand-built boats look clumsy (ballast tanks stick out); first opening of the build window and the map takes about 0.1 s; deepest named places up to 4 minutes apart; the 5% simulation budget is used up and the big base leaves about 1 ms of GPU time at 60 fps on High; small labels on the helm panel.
- Open questions to the owner: keep the story or make it an optional mystery; is the new interface right; Windows build; licence.

## 0.4.1: Windows, and ray tracing in exported games
- Windows export preset, `assets/icons/app.ico`, both builds through `tools/export.sh`. Tested through Proton on the RTX, not on a real Windows machine.
- Ray-traced reflections never worked in any exported build before 0.4.1: release builds of Godot leave `max_index` unknown and refuse every indexed BLAS. `Soup` in render/rt/rt_scene.gd writes the triangles out instead. Everything a hit shader reads by address must sit in a buffer the BLAS is made of, or the card is lost.
- Glowing specks in some worlds: two early exits of the trace shader did not write `out_metal`, so old graphics memory was read as metal. Every exit must write every image.
- Lesson: judge a release by running the exported game on the card, in a world, not only its menu. An `override.cfg` beside the executable with an `[autoload]` pointing at a `user://` script drives it.
