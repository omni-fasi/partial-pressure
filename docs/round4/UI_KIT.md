# UI kit: panels bolted into the lander

Reference: 6-starter-base.jpg. Cream enamel, orange trim, brass gauges, green tubes, black engraved plates. Never a dark web card.

## The rule that prevents most mistakes: two surfaces
| surface | where | text | states | fills |
|---|---|---|---|---|
| enamel | every `UIWindow` | `INK INK_DIM INK_ACTION` | `INK_OK INK_WARN INK_BAD`, `UITheme.ink_level(n)` | `FACE FACE_2 FACE_3`, line `SEAM` |
| bakelite | HUD, tubes, slots, charts | `TEXT DIM` | `OK WARN BAD`, `UITheme.level_color(n)` | `BG BG_2 BG_3`, line `LINE` |

- `UITheme.label(text)` and `text()` without a colour take the colour of what they stand on. Pass one only when it means something.
- Lamps, tubes and badges always use the bright colours. Bright yellow or green text on enamel cannot be read: use ink, or put it on a tube.
- Levels everywhere: 0 fine, 1 caution, 2 danger. A lamp also knows -1, dark.
- Nothing under 18 px (`label()` lifts smaller sizes; `draw_string` does not, so take care). Headings 26. `tests/test_ui.gd` checks.
- Themes: `UITheme.enamel()` (windows have it), `UITheme.theme()` (dark), `UITheme.tube()` (green).
- In `ui/windows` preload `res://ui/widgets/kit.gd`, not `main/menu_kit.gd`: same calls (`section cell put slider toggle choice dropdown ask Lamp`), in ink.

## Parts
| part | how |
|---|---|
| Window | extend `UIWindow`: panel, trim, screws and nameplate are there. Set `min_size` with 48 px for the sides. |
| Machine window | extend `ui/widgets/machine_window.gd`: `status_block()` (lamp, reason, priority, main switch), `footer()` (name). |
| Heading | `UITheme.heading("Queue")` stencil; `Kit.section("Queue")` with a line. |
| Nameplate | `UITheme.nameplate("Bay 2")`, black with cream letters. |
| Set-in sheet | `UITheme.block(pad)` holds things that belong together. |
| Key | `UITheme.button(text, act, kind)`: normal, primary (one per window, orange), danger, quiet. |
| Key group | `Button` with `toggle_mode` and a `ButtonGroup`, or `Kit.choice()`: the chosen one is pushed in and orange. |
| Switch | `CheckButton`. Main switch: the same with `theme_type_variation = "BigSwitch"`. |
| Fader | `HSlider`, at least 34 high. |
| Field | `LineEdit`: a small green screen. |
| Setting | `ControlRow.make(device, control)` builds toggle, slider, number, enum, action and `text` (`max`, `placeholder`). |
| Gauge | `Gauge.make("air", 0, 230, "bar", 160)`, `g.bands = [[0, 28, 2]]`, then `g.put(value)` as often as you like. `scale_to()` changes the range. 140 px or more. |
| Lamp | `Lamp.make(26)`, `put(level)`; `pulse = true` makes a red one breathe. |
| Tube | `Tube.make("Lander")`, then `lines([["O2", "35.0", "kPa", 0], ...])` or add to `body`. For live numbers. |
| Graph | `Graph`, on a tube only. |
| List line | `ListRow.make()`, fill `box`, signals `chosen`, `twice`. Own lines: `UITheme.row_box(on, hot)`. |
| Slot | `Slot`, `SlotGrid`: dark trays on enamel. |
| Badge | `Badge.make("power", UITheme.NET_COLORS.power, 40)`: a bright symbol on a black socket. |
| Cost | `CostRow`; set `dark = true` on a HUD plate. |
| Own surface | `UITheme.key_box()`, `well_box()`, `Bevel.make(kind, colour, side, top, radius)`. |

All are flat shapes and SVG, redrawn only on change. The two shaders (`ui/shaders/enamel`, `tube`) shade one rectangle each.

## HUD
Air and depth, always. Everything else has a reason and a time: see the constants at the top of `ui/hud.gd`.
Room alarms come through `Events.alarm`, marks through `Game.ui.add_mark`. A mark brings the heading tape by itself.
Journal key: tap opens the journal, hold shows the goal. `ui/widgets/power_watch.gd` says "Battery low" and "Power is out" once each.

## Writing
Plain, dry, short, sentence case. Plates and headings turn into capitals by themselves (`uppercase`), so write them normally.
One number per fact. If a gauge shows it, the tube does not.
