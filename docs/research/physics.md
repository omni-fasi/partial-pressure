# Physics research for Partial Pressure (underwater Stationeers)

Legend: [S] = seen on the cited page this session. [K] = from memory/general knowledge, NOT verified, check before shipping. [C] = computed here from physical constants.
Search tooling returned thin results for primary manuals (NOAA, Navy), so many numbers are [K]. Pressures in bar absolute (1 bar = 100 kPa = 750 mmHg).
Core: R = 8.314 J/mol/K; n = PV/RT; 1 m3 of gas at 1 bar, 293 K = 41.6 mol [C]. Seawater rho = 1025 kg/m3, g = 9.81.

## 1. Oxygen (ppO2)
| ppO2 (bar) | Effect |
|---|---|
| < 0.10 | Unconsciousness within minutes, little or no warning, death [K]; Navy manual: hypoxia gives "little or no warning" [S] |
| 0.10-0.14 | Confusion, cyanosis, poor coordination, euphoria, no self-awareness [K] |
| 0.14-0.16 | Reduced judgement and night vision; "hypoxic" in dive standards [K] |
| 0.16-0.21 | 0.16 is the usual accepted minimum, 0.21 is sea-level normal [K] |
| 0.35-0.5 | Typical saturation-habitat target range (fire risk and lung toxicity low) [K] |
| >0.5 for days | Pulmonary toxicity (cough, chest soreness); "very long exposures at 1.3-1.4 mostly lung" [S] |
| 1.3 | Navy closed-circuit rebreather max [S] |
| 1.4 | Working-dive limit (green zone, <=1.4) [S] |
| 1.4-1.6 | Yellow zone; 1.5-1.6 only at full rest e.g. deco [S] |
| > 1.6 | Red zone: convulsion risk (grand mal) [S] |

CNS toxicity symptoms [S dan.org]: flashing lights/tunnel vision, tinnitus, confusion, nausea, vertigo, numbness, lip twitching, convulsion. Exercise, immersion, CO2 retention and cold raise risk [S Navy excerpt via scubaboard].
NOAA 1991 single-exposure limits, minutes [K, only 1.3 and 1.6 confirmed by DAN: 180 and 45 min "normal"; 240 and 120 "exceptional"]:
0.6:720, 0.7:570, 0.8:450, 0.9:360, 1.0:300, 1.1:240, 1.2:210, 1.3:180, 1.4:150, 1.5:120, 1.6:45.
A 2025 NOAA-endorsed revision of the 1.3 limit exists (Diving & Hyperbaric Medicine); numbers not retrieved. Navy exercising exposure 1.7 bar for 4 h on 100% O2 at 7.6 m [S].
Pulmonary dose: OTU = t_min * ((ppO2-0.5)/0.5)^0.83; ~850 OTU/day single day, ~300 OTU/day for multi-day [K].
Sources: https://dan.org/health-medicine/health-resources/diseases-conditions/oxygen-toxicity/ , https://repository.library.noaa.gov/view/noaa/76255 , https://www.osha.gov/commercial-diving/more
GAME VALUE: hypoxia stages at ppO2 0.16 / 0.12 / 0.10 (impaired / blackout timer 60 s / dead). cns += dt/limit(ppO2) using the table above (linear interpolation), x1.5 if working or ppCO2 > 1 kPa; convulsion roll at cns >= 100%; cns decays with half-life 90 min below 0.5 bar [K]. Pulmonary dose via OTU above, only matters in multi-day saturation. Habitat O2 setpoint 0.35-0.5 bar, hard-clamp supply so ppO2 never above 1.4.

## 2. Carbon dioxide (ppCO2) and human metabolism
| ppCO2 | Effect |
|---|---|
| 0.04 kPa | Outdoor air (0.04%) [K] |
| 0.3 kPa (2.3 mmHg) | ISS headache-risk target: 7-day average < 2.5 mmHg keeps headache risk < 1% [S NASA brief]; ISS requirement < 3 mmHg, actual range 1-9 mmHg [S] |
| 0.7 kPa (5.3 mmHg, 0.7%) | NASA 180-day SMAC, "safe, unlikely to cause symptoms" [S ntrs 20100036637] |
| 0.5% SEV | Traditional submarine continuous-exposure goal (US Navy) [K] |
| 1-2 kPa | Breathing rate up, mild headache; DAN: at 2% plus breathing resistance more than half of divers symptomatic (nausea, dizziness, anxiety, headache, memory loss), five stopped [S dan.org/?p=3782] |
| 3-5 kPa | Heavy dyspnoea, headache, impaired judgement; 5 kPa used as a test scenario inspired level [S, DHM study] |
| 6-8 kPa | Confusion, panic, vomiting [K] |
| > 10 kPa (80 mmHg) | Respiratory centre depressed, unconscious, death [S OSHA: stimulant at 15-40 mmHg, depressant above 80 mmHg] |
Effects follow ppCO2, not %: 1% at 4 bar is 4 kPa. Hence "sea-level equivalent" limits are conservative at depth. 1968 Navy 7-atm chamber held 8.8 mmHg (1.17 kPa) with LiOH [S, DTIC AD0672554].
Human rates (STP litres; mol = L/22.4) [K unless noted]:
| State | O2 L/min | CO2 L/min | O2 mol/min | CO2 mol/min |
|---|---|---|---|---|
| Sleep | 0.20 | 0.16 | 0.009 | 0.007 |
| Rest | 0.25-0.30 | 0.21-0.25 | 0.012 | 0.010 |
| Light work | 0.8 | 0.7 | 0.036 | 0.031 |
| Heavy swim/work | 2.0-3.0 | 1.8-2.7 | 0.09-0.13 | 0.08-0.12 |
ISS design average, 24 h all-activity: O2 0.84 kg/person-day (range 0.49-1.25), CO2 1.0 kg/person-day (0.52-1.5) [S NASA NTRS] = 0.018 mol/min O2 and 0.016 mol/min CO2 [C]. Respiratory quotient 0.85-0.92 [S, NASA uses 0.92].
Sources: https://www.nasa.gov/wp-content/uploads/2023/12/ochmo-tb-004-carbon-dioxide.pdf (PDF unreadable via fetch), https://ntrs.nasa.gov/citations/20100036637 , https://dan.org/?p=3782
GAME VALUE: O2 use mol/min = 0.0112 * met, CO2 = 0.85 * that, met = 1 rest, 3 working, 8 hard. ppCO2 = nCO2*R*T/V. Symptom steps at 0.5 / 1 / 2 / 4 / 8 kPa (warning, headache + 20% faster O2, impaired, collapse risk, unconscious). A 100 m3 room has 4160 mol gas, so one idle diver raises CO2 by ~0.14 kPa/hour at 1 bar: scrubbing matters within hours.

## 3. Nitrogen, narcosis, helium, hydrogen
Air narcosis [S Wikipedia table, https://en.wikipedia.org/wiki/Nitrogen_narcosis]:
| Total bar on air | Depth | Effect |
|---|---|---|
| 1-2 | 0-10 m | none |
| 2-4 | 10-30 m | mild impairment, euphoria |
| 4-6 | 30-50 m | slow responses, errors, overconfidence |
| 6-8 | 50-70 m | sleepy, confusion, hallucinations |
| 8-10 | 70-90 m | stupor, memory loss |
| 10+ | 90+ m | blackout, death |
Relative narcotic potency (N2 = 1): He 0.045, H2 0.55-0.6 [S same page]; O2 treated ~1 for planning [K]. ppN2 on air at 30 m = 3.2 bar [C].
Helium: low narcosis, but HPNS below ~150 m (500 ft) with tremors, myoclonus, somnolence, EEG change; depth component significant past ~300 m (1000 ft); compression-rate component above a few m/min [S, https://en.wikipedia.org/wiki/High-pressure_nervous_syndrome]. Mitigation: slow compression with stops, add N2 (trimix) or H2 (hydreliox); heat worsens [S]. Voice: speed of sound in He ~1000 m/s vs 343, formants shift up ~2-3x (squeaky); intelligibility needs unscramblers [K]. Heat: He conducts ~6x air (0.15 vs 0.026 W/m/K), so comfort temp rises to ~30-32 C at depth and divers get cold fast; heliox suits need heating [K]. Gas density limit: recommended <= 5.2 g/L, absolute 6.2 g/L (breathing work) [K, Anthony & Mitchell]. Density g/L = P*M/(RT).
GAME VALUE: narc = ppN2 + 0.55 ppH2 + 0.045 ppHe (O2 ignored). Stages at narc 2.4 / 3.2 / 4.7 / 6.3 / 7.9 bar (feel, error, impaired, stupor, blackout). HPNS: tremor chance when total pressure > 16 bar with He > 50% unless N2 >= 10%; compression rate limit 1 bar/min above 10 bar. Voice pitch x(1 + 1.5*xHe). Skin heat loss multiplier = 1 + 4*xHe. Density warning 5.2 g/L.

## 4. Decompression
Haldane/Schreiner: dP/dt = k (Pamb_N2 - P), k = ln2 / T_half. Per tick: P += (Pamb_N2 - P) * (1 - 2^(-dt/T)). Pamb_N2 = (Pamb - ppH2O 0.063 - ppO2 - ppCO2...) i.e. inert fraction * (Pamb - 0.063) [C]. Bühlmann ZH-L16 N2 half-times, min: 4, 8, 12.5, 18.5, 27, 38.3, 54.3, 77, 109, 146, 187, 239, 305, 390, 498, 635 [K; list partly confirmed: https://en.wikipedia.org/wiki/B%C3%BChlmann_decompression_algorithm]. Limit per compartment M = a + Pamb/b [K].
Game 3-compartment set (approximations of ZH-L16 slots, [K], tune by playtest):
| Compartment | T_half | a | b | M at surface | 
|---|---|---|---|---|
| Fast (spinal/joint synovial) | 5 min | 1.1 | 0.51 | ~3.1 |
| Medium | 40 min | 0.55 | 0.85 | ~1.7 |
| Slow (fat, joints) | 240 min | 0.35 | 0.93 | ~1.4 |
Original Haldane rule: tissue N2 / ambient total pressure may reach 2:1 [K; the 2:1 ratio was not found in search].
Ascent: 9 m/min (30 fsw/min) Navy/NOAA, 10 m/min Bühlmann [K], safety stop 3-5 min at 5 m [K]. Saturation: tissues full after ~6 half-times of the slowest compartment (~1 day for 240 min, ~3 days for 635 min) [C]; after that one ascent time is fixed. Aquarius (hatch 14 m, floor 18 m, ambient ~2.5 bar, ambient-pressure habitat) needs >17 h to decompress [S FIU https://environment.fiu.edu/aquarius/working-with-aquarius/ , https://environment.fiu.edu/aquarius/working-with-aquarius/_assets/arb_factsheet_2019.pdf ] i.e. ~1 m/h average [C]. Navy heliox saturation tables ascend ~ 6 fsw/h at depth slowing near surface, and ppO2 kept ~0.4-0.6 during ascent [K].
DCS symptoms [K]: Type I joint pain (bends), itching/skin marbling, fatigue, swelling; Type II neurological (numbness, weakness, paralysis, vertigo), "chokes" (cough, chest pain), shock, unconsciousness. Onset within 1 h in most cases, treated by recompression plus 100% O2. Rapid ascent also risks lung overexpansion/arterial gas embolism at the last 10 m (pressure ratio 2).
GAME VALUE: stress = max_i (P_i - Pamb)/(M_i - Pamb) in each compartment; < 0.5 fine, 0.5-1 amber (bubbles, itch), > 1 DCS onset with probability 0.5%/s rising, symptoms by which compartment tripped (fast = neuro/chokes, slow = joint pain). Ascent speed 9 m/min soft cap. Breathing 100% O2 or high ppO2 (<= 1.6, rest) reduces inert gas fast. Habitat at depth caches the saturation state; show "time to surface" = 1 m/h x depth for saturated crew.

## 5. Water pressure, temperature and light by depth
P(z) = 1.013 + rho*g*z/1e5 = 1.013 + 0.1005*z bar (add ~0.7% density at 1500 m from compressibility, 4.6e-10/Pa [K]) [C].
| Depth m | P bar abs | P kPa | Typical temp C [K] | Blue light left (Kd 0.03) |
|---|---|---|---|---|
| 0 | 1.0 | 101 | -2 to 28 by latitude | 100% |
| 10 | 2.0 | 201 | 20-27 tropics | 74% |
| 30 | 4.0 | 402 | 15-25 | 41% |
| 100 | 11.1 | 1100 | 12-20, thermocline | 5% |
| 200 | 21.1 | 2100 | 10-15 | 0.25% |
| 500 | 51.3 | 5130 | 6-9 | ~0 |
| 1000 | 101.5 | 10150 | 4-5 | black |
| 1500 | 151.8 | 15180 | 3-4 | black |
Light: I(z) = I0*exp(-Kd*z). Pure/clear-ocean Kd per metre [K, within the range implied by sources]: red 650 nm ~0.35-0.45, orange ~0.25, green 550 nm ~0.06-0.07, blue 470 nm ~0.02-0.03; coastal water raises blue/green Kd to 0.1-0.3 and absorbs blue first (green/brown). Sourced: >50% visible energy lost in first 10 m, red essentially gone by ~40 m, ~1% of visible light (blue) reaches 100 m in clear tropical water, 10% at 90 m in Jerlov Type I water [S https://manoa.hawaii.edu/exploringourfluidearth/physical/ocean-depths/light-ocean , https://en.wikipedia.org/wiki/Ocean_optics]. 1% depth = 4.6/Kd [C]: blue ~150 m, red ~12 m. Photic limit ~ 200 m, human eye sees to ~600-1000 m of faint blue [K].
GAME VALUE: P_bar(z) = 1.013 + 0.1005 z. T(z) = 4 + (Tsurf - 4) * exp(-z/250) for z>0 (Tsurf 12-26 by biome; deep floor ~3 C at 1500 m). Light colour: rgb *= exp(-[0.40, 0.065, 0.025] * z * turbidity), turbidity 1 (open ocean) to 6 (coastal). Ambient light < 1% at ~150 m, so need lamps from ~100 m.

## 6. Life support chemistry
Soda lime: CO2 + Ca(OH)2 -> CaCO3 + H2O, needs water [S https://en.wikipedia.org/wiki/Soda_lime]. Stoichiometry 44 g CO2 per 74 g Ca(OH)2; typical product 75% CaO, 20% water, 3% NaOH [S]. dH = -113 kJ/mol CO2 [C from formation enthalpies, liquid water]. Practical capacity ~100-150 L CO2/kg (4.5-6.7 mol/kg) [K, theoretical ~ 260]; slows below ~10 C, so cold hulls bite [K]. Canister dies progressively with a "breakthrough" front.
LiOH: 2LiOH + CO2 -> Li2CO3 + H2O, 48 g LiOH per 44 g CO2 (theoretical 0.92 kg/kg, practical ~0.6-0.75) [C/K], dH -95 (vapour) to -138 kJ/mol (liquid water) [C]. Single-use, light, needs moisture.
Amine/zeolite regenerables: ISS CDRA uses zeolite swing beds (heat to regenerate); amine resin SA9T is regenerable, has ammonia off-gassing issues [S https://ntrs.nasa.gov/api/citations/20240005153/downloads/CO2_Scrubber_ICES_Final_Draft_2024%20Update.pdf]. Capacity quoted in L/kg [S]; ISS CDRA nominal ~4 kg CO2/day for 4 crew? [K]. Swing power: 0.5-1 kWh/kg CO2 [K].
Electrolysis: 2H2O -> 2H2 + O2. dG = 237 kJ/mol H2O, thermoneutral 1.48 V, practical 1.7-2.0 V [K]. Real systems ~50 kWh/kg H2 [S DOE: 55 kWh/kg status 2022, 51 target 2026, 46 ultimate https://www.energy.gov/eere/fuelcells/technical-targets-proton-exchange-membrane-electrolysis ; ABB: ~50]. Per mol O2: 2 mol H2 = 4.03 g -> 0.20 kWh/mol O2 (0.73 MJ) [C]. One resting diver (0.0112 mol/min O2) needs 137 W of electrolysis and releases 0.50 L/min H2 [C]; waste heat ~35% of input.
H2 hazards: flammable 4-75% in air at 1 atm, detonable 18.2-58.9%, 3.9-95.8% in pure O2, min ignition energy 0.02 mJ [S https://www.energy.gov/eere/fuelcells/articles/safetygram-gaseous-hydrogen , OECD]. Burning 1 mol H2 = 242 kJ LHV [K]. Hyperbaric: limits hold by mole fraction; deep mixes with <4% O2 cannot burn [K], so burn risk depends on ppO2 [unverified threshold]; game: no ignition if ppO2 < 0.1 bar.
Sabatier: CO2 + 4H2 -> CH4 + 2H2O, dH = -165 kJ/mol CO2, 300-400 C Ni/Ru catalyst [K]. ISS Sabatier closes ~50% of O2 loop because H2 from electrolysis is half the need; methane vented [K].
Desalination (seawater 35 g/L): thermodynamic minimum ~1.1 kWh/m3 at 0% recovery, ~1.6 at 50% [K]; practical RO 3-4 kWh/m3 [K]. 1 diver uses ~3 L/day drinking plus ~1 L O2-water [C]; negligible energy, but RO membranes need 55-70 bar feed: free pressure at depth ( >600 m ) lets you desalinate without pumps ("in-situ RO") [K].
GAME VALUE: scrubber: soda lime 5 mol CO2/kg, LiOH ~14 mol/kg practical [K], heat 113 kJ/mol -> ~16 W per resting diver; capacity depletes, efficiency x0.5 below 10 C. Electrolyser: 733 kJ per mol O2 (203 Wh), outputs 2 mol H2/mol O2, 35% to heat. H2 explosion: if xH2 in [0.04, 0.75] and spark, release 242 kJ/mol H2, dP = Q(gamma-1)/V. Sabatier: -165 kJ/mol CO2, converts 4H2+CO2 -> CH4 + 2 H2O. RO: 3.5 kWh/m3 (1 diver-day = 14 Wh).

## 7. Power underwater (plausible electrical W)
| Source | Output | Notes |
|---|---|---|
| Hydrothermal vent thermoelectric | measured 2.6-3.9 W in a 15 min vent test [S https://www.mdpi.com/2077-1312/11/5/994/html]; fluid 380-400 C; one vent ~10 MW thermal [S]; 2-5% TEG efficiency -> 1-5 kW per vent in game | scale by vent size; fouling by sulfide |
| Current turbine | P = 0.5*rho*A*v^3*Cp, Cp 0.3-0.4 [C]: 3 m rotor (7 m2): 1.3 kW at 1 m/s, 10 kW at 2 m/s, 0.1 W at 0.1 m/s [C] | deep currents are 0.05-0.3 m/s so need straits/canyons |
| Batteries | Li-ion 150-250 Wh/kg, 300-600 Wh/L [K]; lead-acid 30-40 Wh/kg [K] | sub endurance: 100 kWh = 1 kW for 4 days |
| RTG | Pu-238 ~0.57 W thermal/g; ~6% efficiency: MMRTG 110 W elec [K] | Sr-90 subsea beacons 10-100 W [K], weak and expensive |
| Small fission reactor | 1-10 kWe space microreactors (Kilopower) [K]; naval reactors tens of MW thermal | water is perfect heat sink; late game |
| Solar | useless below ~40 m | surface buoy only 200 W/m2 daylight [K] |
| Diesel/fuel cell | H2/O2 fuel cell 0.5-1 kWh/kg system [K] | Closes the electrolysis loop |
Human thermal load 80-120 W each [K].
GAME VALUE: vent 3 kW (max 20), current turbine 180 W per m2 swept at 1 m/s, scale ^3, battery 200 Wh/kg, RTG 100 W/20 kg, micro-reactor 25 kW. Habitat heat = crew + electronics + scrubbers; cooling to sea is easy.

## 8. Hull and leaks
| | 1-atm (shirtsleeve) | Ambient-pressure (wet/open-bottom) |
|---|---|---|
| Hull | Thick steel/titanium/acrylic, wall t = P r / sigma_allow (thin-wall cylinder; 152 bar, r 2 m, 500 MPa allow -> ~0.06 m) [C]; crush depth ~1.5x test depth [K] | Thin, only keeps gas in; must keep P_room >= P_water |
| Crew | Normal pressure, no decompression, high-pressure leaks lethal | Saturation, narcosis, deco, helium cost, but cheap structure |
| Failure | Catastrophic implosion in milliseconds [K] | Flooding; gas bubbles out slowly |
Typical failure: penetrations, hatches, gaskets, and viewports; not the hull plate [K]. Aquarius is ambient with internal pressure matched to water [S].
Orifice: Q = Cd*A*sqrt(2*dP/rho), Cd 0.6 sharp-edged, 0.8-0.95 rounded [K]. rho 1025: v = 14.0*sqrt(dP_bar) m/s (dP in bar). 1 cm2 hole: 30 m (dP 3): 24 m/s, 1.5 L/s; 100 m: 44 m/s, 2.6 L/s; 1500 m (dP 150): 171 m/s, 10 L/s [C]. Flow rate saturates by cavitation near very high dP [K].
Gas leak out of pressurised room (air to sea or vacuum), choked: mdot = Cd*A*P*sqrt(gamma/(R_s*T))*(2/(gamma+1))^((gamma+1)/(2*(gamma-1))), when P_in/P_out > 1.89 [K]; use for room venting to lower pressure.
Moon pool: air-water interface sits at depth d_if where water pressure = room pressure: d_if = (P_room - 1.013)/0.1005 m below sea level [C]. If pool opening depth D > d_if, pool stays dry only down to d_if; if P_room > P_water(D) gas bubbles out until equal; if P_room < P_water(D), the pool rises toward the room floor and floods when P_room < P_water at the floor. Gas lost = V_pool * (P_room - P_amb)/P_amb [C].
Flooding of a sealed room: air compresses isothermally: V_air = V0 * P0 / P_amb; water rises f = 1 - P0/Pamb until the room is full [C]. A room sealed at 1 bar at 30 m floods to 75% [C].
GAME VALUE: leak Q = 0.65*A*sqrt(2*dP/1025) m3/s water in; gas leak uses mass flow, switch to choked when ratio > 1.89. Water entering raises room pressure via compression (P = n R T / (V0 - V_water)). Moon pool depth rule: d_if above. Pressure hull failure at P_amb > 1.5 * rated, with warning creaks above 1.1 and rivet-popping/leak onset at 1.25.

## 9. Ballast, buoyancy, trim
Neutral if sum(m) = rho_w * V_disp. Main ballast tanks (open to sea when diving) are flooded to submerge, blown with HP air to surface; air at 200-300 bar [K]. Free-air volume to blow a tank of V at depth z: V*(1.013 + 0.1005 z) m3 at 1 bar, i.e. 10 m3 tank at 100 m needs 110 m3 free air, 0.55 m3 of 200 bar bottle [C]. Blow slows as pressure rises, expanding air chills and ices strainers: Thresher's partial failure of emergency blow due to icing contributed to its 1963 loss [S https://en.wikipedia.org/wiki/Emergency_main_ballast_tank_blow]. Post-Thresher redesign 7x faster [S]. Trim tanks/variable ballast shift water fore/aft and compensate for density, consumption, hull compression; neutral buoyancy is unstable if hull compresses more than seawater (sinks deeper) [K]. Seawater density 1025 +/- 3 kg/m3 with salinity/temperature; sinks into dense cold water: +0.7% at 1500 m [C/K]. Ballast water mass for 1 m3 net: 1025 kg. Dive plane forces ~ speed^2.
GAME VALUE: net_lift_kg = rho_w*(V_hull + V_air_in_ballast) - m_total, accel = net_lift*g/(m_total + 0.5*rho*V) with drag 0.5*rho*Cd*A*v^2. Blow consumes bottles per formula above; allow emergency blow only if bottle pressure > P_amb + 10 bar. Trim as 2 tanks with fore/aft moments; pitch from sum of m_i*x_i.

Key external links: https://www.nap.edu/read/12529/chapter/10 (NASA SMAC), https://apps.dtic.mil/sti/pdfs/AD0672554.pdf (Navy 7 atm), https://www.hydrogen.energy.gov/pdfs/46676.pdf (electrolysis), https://www.mdpi.com/2077-1312/11/5/994/html (vent TEG).
