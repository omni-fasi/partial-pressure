class_name Medium
extends RefCounted
## What surrounds a point in the world: open sea, or air/water inside a compartment.
var wet := true
var pressure := Defs.ATM          ## kPa absolute
var temp := 288.15
var structure: Structure          ## null in the open sea
var comp: Compartment             ## null in the open sea
var surface_y := 0.0              ## world y of the water surface above/below this point (0 = sea surface)
var pos := Vector3.ZERO
## Partial pressure of a gas here, kPa (0 when wet).
func partial(gas: int) -> float: return 0.0 if wet or comp == null else comp.partial(gas)
func in_sea() -> bool: return comp == null
## True in the air or water under a pocket of trapped gas (comp is then an AirPocket and structure is null).
func in_pocket() -> bool: return comp is AirPocket
