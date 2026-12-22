extends RefCounted
## Papers left in Haldane: the town's last year (1976) and what KESTREL's crew wrote while they took it apart for spares.
## Merged with every other file in data/logs by world/sites.gd. Same fields as logs.gd.
static func data() -> Dictionary:
	return {
		"city_shift": {"title": "Power house, shift log", "author": "R. Hale, shift engineer", "date": "Apr 1976", "site": "city",
			"text": "03:50 North well head pressure climbing. Bled it off. 04:15 Gas in the hall sump, alarm on panel 2. Asked for the well to be shut in. 04:30 Turbine two tripped, vibration. 04:38 Floor plates lifting by turbine two. Breakers open on every building. 04:40 Everyone out by the tube. Turbine one left on the south well, valve open. Whoever reads this, shut it."},
		"city_evac": {"title": "Notice, town office", "author": "Haldane site manager", "date": "Aug 1976", "site": "city",
			"text": "Haldane is closed. Remaining crew go up in the Halcyon's bell on the 14th. Leave personal effects. The records room is full of gas from the north well and its hatch is the only seal: do not open it. Power house breakers are open. The lab stays shut on its door actuator. Keys at the dock office."},
		"city_notice": {"title": "Notice board, dormitory A", "author": "Social committee", "date": "Mar 1976", "site": "city",
			"text": "Film night in the mess, Friday 20:00: Jaws. Bring a cushion. No shark jokes in the tube. Darts final postponed, the board is in the workshop being glued. Dormitory B: the upper floor hatch stays shut at night, you know why."},
		"city_dag": {"title": "Tag on the turbine set", "author": "Dag Ruud", "date": "20 Jan", "site": "city",
			"text": "Main bearing and the exciter board out of this set for KESTREL's pumps. The windings were burnt already. To run it again: four lots of mechanical parts for a bearing, two boards for the exciter, six spools of wire to rewind it. Open the south well valve outside or it will not turn. The street cable is cut outside the workshop. D.R."},
		"city_base": {"title": "Tag on the ladder", "author": "Dag Ruud", "date": "22 Jan", "site": "city",
			"text": "Dormitory A upstairs still holds a bubble. Old heliox, thin, do not breathe it long. Left two vents, a regulator and our spare bank on the west wall. The street window up there is torn: weld it first or the bank goes into the sea. Close the dormitory A breaker and the vents blow the room down to the floor. Bunks are ours. D.R."},
		"city_teo": {"title": "Note on a table", "author": "Teo Vance", "date": "28 Jan", "site": "city",
			"text": "Swam the tram tube from the mess to the power house. The dormitory doors to it are welded up. The roof is down between the mess and the workshop, you can get out to the street there. Car 2 still on the rail by the mess. A lamp post came down on the street cable outside the workshop and burnt through it. Weld it or nothing west of there gets power. T.V."},
		"city_hollis": {"title": "Note on the bench", "author": "Hollis Brandt", "date": "2 Feb", "site": "city",
			"text": "They built their own survey vehicles here. The drawings are in the plan chest against the back wall, dry. The lab across the street is held shut by its door actuator. It opens itself when the power house runs and its breaker is closed. Mirela wants the foam recipe from in there. H.B."},
		"city_mirela": {"title": "Note under the hatch", "author": "Mirela Costin", "date": "5 Feb", "site": "city",
			"text": "Sampled the records room through the hatch. No oxygen. CO2 near a thousand kPa, helium, hydrogen: the north well's gas, kept since 1976. Helmet stays on, the whole time. The tape rack is on the reading table. Do not light anything up there. M.C."},
		"city_lab": {"title": "Lab book, last page", "author": "E. Marsh, materials lab", "date": "Apr 1976", "site": "city",
			"text": "Batch 41 of the syntactic foam passes at 600 bar. Microspheres 38 percent by volume, cured in autoclave 2. Recipe and press settings to the plan chest. Door actuator on the lab circuit as ordered: no power, no entry. Samples counted every night since the last ones went missing."},
		"city_dock": {"title": "Dock board", "author": "Dock office", "date": "Aug 1976", "site": "city",
			"text": "Tender LASS on the blocks, shaft seal out, starboard plate stove in by the gantry. Not to be moved until the yard sends a crew. Keys on the hook. Gantry tested to 12 tonnes, March."},
	}
