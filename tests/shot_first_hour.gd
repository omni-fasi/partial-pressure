extends "res://tests/test_e2e_first_room.gd"
## The goal card of the first hour in the real game, as a new player meets it: the first goal, the first rock, the wet room's steps.
## PNGs go to user://shots/first_hour/.
const OUT := "user://shots/first_hour/%s.png"
func run() -> void:
	await boot()
	await frames(120); await T.shot(OUT % "1_gauge", 10)
	st.facts.merge({"gauge": true, "feed": true, "helmet": true, "dived": true}); p.toggle_helmet()
	await go_to(lw(Vector3(1.25, 1.5, -7.0))); await frames(60)
	if st.current.get("pos") is Vector3: look(st.current.pos)
	print("  ", objective(), ": ", st.current.get("text")); await T.shot(OUT % "2_ore", 10)
	for id: String in ["ore", "smelt", "stow", "frame", "fit", "spin", "wire"]: st.done[id] = true
	take(dev("locker").inventory(), "steel_plate"); for id: String in ["steel_plate", "mechanical_parts", "copper_wire", "electronics", "glass"]: pockets().add(id, 40)
	st._advance(); await _room(); await frames(90)
	await go_to(lw(Vector3(-1.5, 3.2, 8.0))); look(lw(Vector3(-1.25, 3.7, 1.25))); await frames(60)
	print("  ", objective(), ": ", st.current.get("text")); await T.shot(OUT % "3_drain", 10)
	Game.ui.open("handbook", {"article": "fd_first_room"}); await T.shot(OUT % "4_handbook", 16)
	Game.ui.close_all(); await shut()
