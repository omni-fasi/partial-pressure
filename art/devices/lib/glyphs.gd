class_name Glyphs
extends RefCounted
## A font baked once into a 16 x 8 grid of glyphs, so labels and screens draw text as plain quads in one draw call.
## Codes 32..126 are ASCII. 1..8 = bar filling the cell from the left in eighths, 9 = empty bar, 10 = rule, 11 = degree, 12 = cubed, 13 14 15 = right, up, down.
const COLS := 16
const ROWS := 8
const CELL := Vector2i(24, 40)
const PX := 36
const BASE := 30                          ## baseline inside a cell, px from the top
const EXTRA := {"°": 11, "³": 12, "→": 13, "▲": 14, "▼": 15, "─": 10, "█": 8, "·": 46, "–": 45, "—": 45}
static var _c := {}

var tex: ImageTexture                     ## white, alpha = coverage
var advance := PackedFloat32Array()       ## px per code

static func mono() -> Glyphs: return _font("res://assets/fonts/B612Mono-Bold.ttf")
static func label() -> Glyphs: return _font("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
static func _font(path: String) -> Glyphs:
	if not _c.has(path):
		var g := Glyphs.new(); g._bake(load(path) as Font); _c[path] = g
	return _c[path]
static func code(ch: String) -> int:
	if EXTRA.has(ch): return EXTRA[ch]
	var u := ch.unicode_at(0)
	return u if u < 128 else 63

func width(s: String, height: float) -> float:
	var w := 0.0
	for ch in s: w += advance[code(ch)]
	return w * height / CELL.y
func uv(c: int) -> Rect2: return Rect2(Vector2(c % COLS, c / COLS) / Vector2(COLS, ROWS), Vector2(1.0 / COLS, 1.0 / ROWS))

func _bake(font: Font) -> void:
	var img := Image.create(CELL.x * COLS, CELL.y * ROWS, false, Image.FORMAT_RGBA8); img.fill(Color(1, 1, 1, 0))
	advance.resize(128); advance.fill(CELL.x)
	var ts := TextServerManager.get_primary_interface()
	if font and ts:
		var line := TextLine.new()
		for c in range(32, 127): _glyph(ts, line, font, char(c), c, img)
		_glyph(ts, line, font, "°", 11, img); _glyph(ts, line, font, "³", 12, img)
	for i in range(1, 9): img.fill_rect(Rect2i(_org(i) + Vector2i(0, 7), Vector2i(CELL.x * i / 8, 26)), Color.WHITE)
	img.fill_rect(Rect2i(_org(9) + Vector2i(0, 7), Vector2i(CELL.x, 2)), Color.WHITE); img.fill_rect(Rect2i(_org(9) + Vector2i(0, 31), Vector2i(CELL.x, 2)), Color.WHITE)
	img.fill_rect(Rect2i(_org(10) + Vector2i(0, 19), Vector2i(CELL.x, 2)), Color.WHITE)
	for y in 16:
		var w := 8 - absi(y - 8)
		img.fill_rect(Rect2i(_org(13) + Vector2i(5, 12 + y), Vector2i(maxi(w * 2 - 2, 1), 1)), Color.WHITE)
		img.fill_rect(Rect2i(_org(14) + Vector2i(12 - y / 2, 12 + y), Vector2i(maxi(y, 1), 1)), Color.WHITE)
		img.fill_rect(Rect2i(_org(15) + Vector2i(12 - (15 - y) / 2, 12 + y), Vector2i(maxi(15 - y, 1), 1)), Color.WHITE)
	img.generate_mipmaps(); tex = ImageTexture.create_from_image(img)
static func _org(c: int) -> Vector2i: return Vector2i((c % COLS) * CELL.x, (c / COLS) * CELL.y)

func _glyph(ts: TextServer, line: TextLine, font: Font, ch: String, c: int, img: Image) -> void:
	line.clear(); line.add_string(ch, font, PX)
	for g in ts.shaped_text_get_glyphs(line.get_rid()):
		var rid: RID = g.font_rid; var size := Vector2i(int(g.font_size), 0); var idx: int = g.index
		advance[c] = float(g.advance)
		if not rid.is_valid() or idx == 0: return
		ts.font_render_glyph(rid, size, idx)
		var ti := ts.font_get_glyph_texture_idx(rid, size, idx)
		if ti < 0: return
		var page := ts.font_get_texture_image(rid, size, ti)
		if page == null or page.is_empty(): return
		var r := Rect2i(ts.font_get_glyph_uv_rect(rid, size, idx)); var at := Vector2i(ts.font_get_glyph_offset(rid, size, idx).round())
		var glyph := page.get_region(r); glyph.convert(Image.FORMAT_RGBA8)
		var x := maxi(at.x, 0); var y := maxi(BASE + at.y, 0)          # keep inside the cell
		img.blit_rect(glyph, Rect2i(Vector2i(0, y - BASE - at.y), Vector2i(mini(glyph.get_width(), CELL.x - x), mini(glyph.get_height() - (y - BASE - at.y), CELL.y - y))), _org(c) + Vector2i(x, y))
