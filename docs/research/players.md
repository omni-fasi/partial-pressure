# Player research: PARTIAL PRESSURE (researched 2026-12-21)

Method: web search + page fetches. Reddit was NOT reachable via search; evidence is Steam store/discussions, Klei/Unknown Worlds forums, press, and vaporlens.app review aggregates (auto-generated summaries of Steam reviews; weights = mention frequency, not percentages). Treat vaporlens as secondary evidence. Individual negative Steam reviews were not read directly.

## 1. What players love / hate in the reference games

### Stationeers (Steam: Very Positive, ~8.5k reviews)
Source: https://vaporlens.app/app/544550/stationeers.md , https://store.steampowered.com/app/544550
- LOVE: deep systems and "drug-like" addictiveness; rewarding mastery of a hard curve; realistic atmospherics; IC10 logic automation; active devs; helpful community.
- HATE: steep curve with unexplained mechanics (top complaint, ~0.32); inadequate tutorials (0.24), in-game Stationpedia outdated so players use wiki/YouTube; clunky controls (0.24) and poor UI/inventory (0.21), "a nightmare to navigate"; bugs incl. malfunctioning airlocks and save loss (0.20); harsh early punishment (0.13); low FPS in big bases (0.10); multiplayer desync.
- Beginner thread: sealed base on day one dumps atmospherics, furnace heat, fire and explosive gas on you at once; little guidance on airlocks. https://steamcommunity.com/app/544550/discussions/0/2906376154325625130 (Thread contents summarised via search snippet; not opened in full.)
- Steam discussion: even easiest difficulty means "restart more than once"; not recommended to newcomers (same search snippets; thread URL not individually verified).

### Barotrauma (Steam: Overwhelmingly Positive, ~28k)
Source: https://vaporlens.app/app/602960/barotrauma.md
- LOVE: co-op chaos stories (reactor fires, flooding), class roles that all matter, workshop/sub editor, tense sound/atmosphere, leviathan threat.
- HATE: solo play too hard/boring, bots brainless and fail to maintain sub; confusing tutorial and early deaths; toxic random servers; repetitive mid/late game; stutter/single-core CPU use; heavy-mod crashes; price.

### Subnautica / Below Zero / Subnautica 2
- LOVE: fear of the deep as deliberate design, dread of leaving the base, thalassophobia. https://reddit.birdcat.cafe/r/patientgamers/comments/1jlfa9r/subnauticas_unique_relationship_with_fear_is_pure/mk4xr4s/?context=3 (Reddit mirror)
- HATE: Below Zero lost its fear after first leviathan encounter (Steam thread https://steamcommunity.com/app/848450/discussions/0/3004425113447962378); audio logs/dialogue deflate tension while hiding (PC Gamer on Subnautica 2: https://www.pcgamer.com/uk/games/survival-crafting/subnautica-2-could-become-a-chilling-horror-game-if-only-it-would-shut-up/); builder tool hard to find, tedious moving materials between bases (UW forums https://forums.unknownworlds.com/discussion/155568).
- Note: Subnautica pressure is only vehicle crush depth + hull integrity limits; no gas/pipe simulation. Steam page: https://store.steampowered.com/app/264710/

### Oxygen Not Included (Steam: Overwhelmingly Positive, ~49k)
Source: https://vaporlens.app/app/457140/oxygen_not_included.md ; Klei forums https://forums.kleientertainment.com/forums/topic/132991-terrible-performance-in-late-game-and-how-to-prioritize-projects-and-mitigate-issues/
- LOVE: interdependent gas/liquid/heat simulation, creative problem solving, charm/humour, replayability via seeds, hundreds-to-thousands of hours.
- HATE: steep curve with weak tutorial (top complaint); late-game lag (2019-2024 forum threads, "AI lag" where dupes slow down); late-game monotony/boredom when resources unlimited (https://steamcommunity.com/app/457140/discussions/0/5051317596394504333 thread title "End game is easy and boring", via search); heat management; scheduling/priority frustration; patches breaking mods/saves.

### Space Engineers (Steam: Very Positive, ~86k per aggregator)
Source: https://vaporlens.app/app/244850/space_engineers
- LOVE: building freedom (48 mentions), creativity (43), Workshop mods (34), physics-driven depth, helpful community.
- HATE: tutorial/UI (29 mentions, top), DLC cost and devs prioritising DLC over fixes (19+16), bugs/crashes (15+12+10), poor optimisation (19), survival mechanics "lack severity" (search snippet).

### Closest genre neighbour: Surviving the Abyss (Steam: Mixed, ~63% of ~810; Early Access)
Source: https://vaporlens.app/app/1254320/surviving_the_abyss.md ; https://store.steampowered.com/app/1254320
- LOVE: Lovecraftian 1976 seabed atmosphere, sound, light-vs-dark loop, power/oxygen/food juggling.
- HATE: thin content/replayability (top), resource-scarcity death spirals, weak tutorial (power connections unclear), no autosave, clunky UI, tedious tunnelling, late-game FPS drops.

### Cross-cutting patterns (all five + neighbour)
1. Weak onboarding is the #1 or #2 complaint in every one of them.
2. Players tolerate high difficulty if failure is legible and mastery is visible.
3. Late-game performance with big player-built structures is a universal complaint.
4. UI/inventory friction is called out for Stationeers, SE, Surviving the Abyss.
5. Late game goes boring when pressure vanishes (ONI) or content runs out (Barotrauma, Abyss).
6. Atmosphere (sound, dread, darkness) is what players remember in water games.

## 2. Existing underwater base/survival games and the gap
Verified via Steam store pages unless noted.
- Subnautica (264710): exploration + builder; pressure = depth limits only; no gas network.
- Barotrauma (602960): 2D submarine crew sim; flooding/fire/reactor; no seabed base building or gas simulation.
- Surviving the Abyss (1254320): top-down seabed colony builder; oxygen/power/food; abstracted resources (vaporlens), Mixed reviews, thin content.
- HADAL (4028630): Europa under-ice submarine crew, leaks/pressure breaches, Early Access (listing via search).
- Benthos (4276370): co-op alien-ocean submarine + base building, coming soon, no reviews.
- Underwater (2814010): Mariana Trench survival horror, released 11 Jun 2026, 2 reviews.
- Seabed Settlers: city-builder with pressure/habitats, unreleased, TBA (Steam page found via search; app id not captured).
- Saturation (4606660): ~2h saturation-diver welding horror, coming soon (a different, tiny game).
- Project Into the Void (4943800): first-person saturation diving sim, unreleased.
- Sunkenland, The Subminer, Aquamarine, Abysses: Meridian: exist, shallow on engineering (from search blurbs only, not opened).
GAP (my inference, not a finding by any source): nobody found combines (a) first-person engineering with a real per-compartment gas model (O2/CO2/N2/He, partial pressures), (b) pipes + power grid, (c) flooding and moon pools as a core mechanic, and (d) later submarine building. Stationeers-style depth exists only on land/space; underwater games are abstract on life support. Caveat: searches are not exhaustive; Steam search pages show only a first page and some are unreleased/unlisted.

## 3. Name check
Searches run 2026-12-21: web search, Steam store search, itch.io search.
- "Partial Pressure": NO exact match found on Steam search (43 results, none titled so), itch.io search, or general web search. Near names: ComPressure (1528120, steam-logic puzzler), Pressure (224220), Pressure Works (5133090, unreleased), Pawsmic Pressure and Under Pressure (itch, jam games). Not verified: GOG, Epic, Google Play, app stores, trademark databases, domain, social handles, non-game uses (it is a standard physics/diving term, so expect SEO noise). VERDICT: appears free as a game title; do a trademark/domain check before committing.
- "Benthic": no exact Steam match (4 results). A free itch.io browser game "Benthic" exists (jaakkorf.itch.io/benthic) plus an incremental prototype. Near: Benthos (4276370, co-op sub game, same theme). Usable but crowded by Benthos.
- "Saturation": TAKEN by Steam app 4606660 (underwater saturation-diver horror, coming soon). Avoid.
- "Ambient": no Steam title exactly "Ambient" (many soundtracks "Ambient ..."); unsearchable and generic. Avoid.
- "Nine Bar": no exact Steam match (528 results, first page checked). Not searched on itch/web. Likely free but low confidence.
- "Hadal Station": no exact match; neighbours HADAL (4028630, Europa sub game), Abyssal Station (5772260, Dec 2026), would collide thematically with HADAL.
Ranking by safety: Partial Pressure > Nine Bar (unverified further) > Benthic > Hadal Station > Ambient > Saturation.

## 4. Design lessons (each tied to evidence)
1. Ship a guided first hour that teaches one system at a time (power, then one sealed room, then air, then pipes), never a sealed-base-on-day-one dump; the Stationeers newcomer pain is all systems at once. https://steamcommunity.com/app/544550/discussions/0/2906376154325625130
2. Put an up-to-date, searchable in-game manual (Stationpedia-style) with live links from every device, since stale in-game docs push players to wikis/YouTube. https://vaporlens.app/app/544550/stationeers.md
3. Make every hazard legible without a wiki: show pressure, ppO2, ppCO2, flood level and trend on a wrist/helmet HUD and per-room panels, with colour bands and time-to-unsafe. (Stationeers/ONI "weak tutorial" top complaint.) https://vaporlens.app/app/457140/oxygen_not_included.md
4. Design for recoverable failure: always leave an emergency path (bailout bottle, sealed locker, repair kit, rescue-by-moonpool) so one mistake is a lesson not a restart. https://steamcommunity.com/app/544550/discussions/0/2906376154325625130 and Abyss "unavoidable death spirals" https://vaporlens.app/app/1254320/surviving_the_abyss.md
5. Provide difficulty/scenario options (no-death training, gentle leaks, hardcore) from day one; Stationeers is "not recommended to newcomers" even on easy. https://vaporlens.app/app/544550/stationeers.md
6. Budget performance from the start: simulate gas per compartment/network (not per voxel), sleep stable zones, cap tick cost, and test on a 500-room base; late-game lag is the universal complaint. https://forums.kleientertainment.com/forums/topic/132991-terrible-performance-in-late-game-and-how-to-prioritize-projects-and-mitigate-issues/ , https://vaporlens.app/app/244850/space_engineers
7. Invest early in UI: radial/hotbar tools, inventory that works under stress, clear build-mode ghosting; Stationeers "poor UI/clunky controls" is ~0.21-0.24 of complaints. https://vaporlens.app/app/544550/stationeers.md
8. Make pipe laying low-tedium: snap/auto-route, bulk placement, blueprint copy, visible flow arrows and leak highlights; ONI/SE players beg for tools rather than less depth. https://vaporlens.app/app/457140/oxygen_not_included.md
9. Give atmospheric dread teeth that persist: keep a lethal ocean threat (depth, cold, current, creatures, imploding hull) that never becomes trivial, because Below Zero lost fear after one encounter. https://steamcommunity.com/app/848450/discussions/0/3004425113447962378
10. Let silence do the work: no narration or audio logs while the player is hiding/under threat, and let creaking hull, pressure groans and pump hum carry tension. https://www.pcgamer.com/uk/games/survival-crafting/subnautica-2-could-become-a-chilling-horror-game-if-only-it-would-shut-up/
11. Make flooding a spectacle and a puzzle: visible water rise, bulkhead doors, pumps, moon-pool equalisation; Barotrauma's memorable moments are breaches and fires. https://vaporlens.app/app/602960/barotrauma.md
12. Keep the late game from going slack: introduce escalating depth tiers/new biome hazards that demand new gas mixes (heliox/trimix, deco), larger projects, and submarine logistics, since ONI/Barotrauma/Abyss late games are criticised as boring/repetitive. https://vaporlens.app/app/457140/oxygen_not_included.md , https://vaporlens.app/app/1254320/surviving_the_abyss.md
13. Offer logic/automation (sensors, controllers, simple scripting or visual logic) as the mastery reward; IC10 is among Stationeers' most praised features. https://vaporlens.app/app/544550/stationeers.md
14. Plan mod/Workshop support in the architecture (data-driven items, gases, sub parts); mods are the top replayability driver in Barotrauma and Space Engineers. https://vaporlens.app/app/602960/barotrauma.md , https://vaporlens.app/app/244850/space_engineers
15. Make solo play first-class (no required co-op, no brainless NPC crew); Barotrauma solo is "too hard and boring" with bots that fail. https://vaporlens.app/app/602960/barotrauma.md
16. Reduce hauling tedium between modules: pipe/conveyor-style transfer, shared storage network, tubes linking habitats, so base expansion is not carrying items (Below Zero cargo request). https://forums.unknownworlds.com/discussion/155568
17. Autosave frequently with multiple rolling slots and version-safe saves; missing autosave, save loss and patch-corrupted saves recur in Abyss, Stationeers, ONI. https://vaporlens.app/app/1254320/surviving_the_abyss.md , https://vaporlens.app/app/457140/oxygen_not_included.md
18. Ship enough content variety (events, biomes, equipment) before 1.0 or price accordingly; Abyss's top complaint is thin replayability and it sits at Mixed. https://vaporlens.app/app/1254320/surviving_the_abyss.md
19. Do not gate core features behind DLC or let DLC outrank bug fixing; this is a named resentment in Space Engineers and Barotrauma. https://vaporlens.app/app/244850/space_engineers
20. Teach real physics honestly (Dalton partial pressures, narcosis, oxygen toxicity, deco) and keep numbers physically correct; "realistic and educational" is praised in both Stationeers and ONI, and ONI inconsistencies get flagged. https://vaporlens.app/app/457140/oxygen_not_included.md

## 5. Unverified / gaps
- No Reddit threads reached; no individual negative Steam reviews read (aggregator summaries only).
- Review counts/ratings are from search-page snapshots and vary by date.
- Seabed Settlers, Sunkenland, The Subminer, Aquamarine details are from search blurbs only.
- Name check excludes trademark databases, domains, GOG/Epic/mobile, and social handles.
