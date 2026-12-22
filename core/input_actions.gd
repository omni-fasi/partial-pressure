class_name InputActions
extends RefCounted
## Default controls. Registered at start-up; Settings may rebind them.
const LIST := {
	"move_forward": ["Move forward", KEY_W], "move_back": ["Move back", KEY_S], "move_left": ["Move left", KEY_A], "move_right": ["Move right", KEY_D],
	"jump": ["Jump / swim up", KEY_SPACE], "crouch": ["Crouch / swim down", KEY_CTRL], "sprint": ["Sprint", KEY_SHIFT],
	"interact": ["Use", KEY_F], "alt_interact": ["Alternate use", KEY_R], "primary": ["Use tool", -MOUSE_BUTTON_LEFT], "secondary": ["Tool option", -MOUSE_BUTTON_RIGHT],
	"inventory": ["Inventory", KEY_TAB], "build_menu": ["Build menu", KEY_Q], "rotate": ["Rotate part", KEY_E], "flashlight": ["Lamp", KEY_L],
	"suit_gas": ["Switch breathing gas", KEY_G], "helmet": ["Helmet on/off", KEY_H], "pda": ["Handbook", KEY_J], "map": ["Sonar map", KEY_M], "journal": ["Journal", KEY_N], "overlay": ["Systems overlay", KEY_O],
	"pause": ["Pause", KEY_ESCAPE], "quicksave": ["Quick save", KEY_F5],
	"slot_1": ["Slot 1", KEY_1], "slot_2": ["Slot 2", KEY_2], "slot_3": ["Slot 3", KEY_3], "slot_4": ["Slot 4", KEY_4], "slot_5": ["Slot 5", KEY_5], "slot_6": ["Slot 6", KEY_6], "slot_7": ["Slot 7", KEY_7], "slot_8": ["Slot 8", KEY_8],
	"slot_next": ["Next slot", -MOUSE_BUTTON_WHEEL_DOWN], "slot_prev": ["Previous slot", -MOUSE_BUTTON_WHEEL_UP],
}
static func event_for(code: int) -> InputEvent:
	if code < 0:
		var m := InputEventMouseButton.new(); m.button_index = -code as MouseButton
		return m
	var k := InputEventKey.new(); k.physical_keycode = code as Key
	return k
static func register(overrides: Dictionary = {}) -> void:
	for a in LIST:
		if not InputMap.has_action(a): InputMap.add_action(a)
		InputMap.action_erase_events(a)
		InputMap.action_add_event(a, event_for(overrides.get(a, LIST[a][1])))
static func key_name(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventMouseButton: return ["", "LMB", "RMB", "MMB", "Wheel up", "Wheel down"][mini(e.button_index, 5)]
		if e is InputEventKey: return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(e.physical_keycode) if DisplayServer.get_name() != "headless" else e.physical_keycode)
	return "?"
