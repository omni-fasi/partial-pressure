extends RefCounted
## The eight standard machine parts. Only steel, wire and mechanical parts (and cells in the cell pack), so that a frame plus its parts
## never asks for something the finished machine did not cost before (tests/test_assembly.gd holds all twelve machines to that).
## Quick to make and light on steel: the pleasure is in fitting them, not in waiting for them (docs/BALANCE.md, Built by hand).
static func data() -> Dictionary:
	return {
		"part_motor": {"at": "fabricator", "in": {"copper_wire": 4, "steel_plate": 1, "mechanical_parts": 1}, "out": {"part_motor": 1}, "time": 5.0},
		"part_gearbox": {"at": "fabricator", "in": {"mechanical_parts": 2, "steel_plate": 1}, "out": {"part_gearbox": 1}, "time": 5.0},
		"part_propeller": {"at": "fabricator", "in": {"steel_plate": 1}, "out": {"part_propeller": 1}, "time": 4.0},
		"part_pump": {"at": "fabricator", "in": {"mechanical_parts": 1, "steel_plate": 1}, "out": {"part_pump": 1}, "time": 4.0},
		"part_board": {"at": "fabricator", "in": {"copper_wire": 2, "mechanical_parts": 1, "steel_plate": 1}, "out": {"part_board": 1}, "time": 5.0},
		"part_cells": {"at": "fabricator", "in": {"battery_cell": 4, "steel_plate": 1}, "out": {"part_cells": 1}, "time": 5.0},
		"part_rotor": {"at": "fabricator", "in": {"steel_plate": 2}, "out": {"part_rotor": 1}, "time": 5.0},
		"part_gauges": {"at": "fabricator", "in": {"copper_wire": 2, "mechanical_parts": 1}, "out": {"part_gauges": 1}, "time": 4.0},
	}
