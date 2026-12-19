class_name HelpArt
extends Control

## The little pictures on the How to play card, drawn the way the game draws the real thing:
##   "card"  - a job card: the hens are hungry
##   "swipe" - GRAIN swiped in the letters, landing in the word bank
##   "use"   - the bank word tapped, then the card: the farmer does it, points fly up
##   "tiers" - WATER, SPRAY and SOAK for a thirsty bed: +1, +2, +3
##   "grow"  - points growing the sunflower: sprout, bud, full bloom

var scene := "card"
var _t := 0.0
var _font: Font

const INK := Color("e7eae6")
const MUTED := Color("8d958c")
const CARD := Color("1b1f25")
const TILE := Color("f4ead0")
const TILE_EDGE := Color("c9b98f")
const TILE_INK := Color("1b1d20")
const LETTER := Color("20242b")
const LETTER_EDGE := Color("2b3038")
const HEIGHTS := {"card": 104.0, "swipe": 96.0, "use": 104.0, "tiers": 128.0, "grow": 210.0}


func _ready() -> void:
	_font = ThemeDB.fallback_font
	custom_minimum_size = Vector2(0, HEIGHTS.get(scene, 100.0))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	if scene in ["swipe", "use", "grow"]:
		queue_redraw()


func _draw() -> void:
	match scene:
		"card":
			_job_card(Rect2(0, 4, size.x, 96), "feed", "FEEDING", "The hens are hungry", 0.7, false)
		"swipe":
			_swipe()
		"use":
			_use()
		"tiers":
			_tiers()
		"grow":
			_grow()


# ---------------------------------------------------------------- pieces

func _box(r: Rect2, bg: Color, edge: Color, radius: int, border := 1) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = edge
	b.set_border_width_all(border)
	b.set_corner_radius_all(radius)
	draw_style_box(b, r)


func _text(s: String, at: Vector2, fs: int, col: Color, centred := false) -> void:
	var x := at.x
	if centred:
		x -= _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2.0
	draw_string(_font, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _badge(c: Vector2, kind: String, r: float) -> void:
	draw_circle(c, r, Farm.KIND_COLORS[kind])
	Icons.draw(self, kind, c, r * 1.2, TILE_INK)


## A job card as it looks in the game, with its ring of patience.
func _job_card(r: Rect2, kind: String, title: String, line: String, left: float, lit: bool) -> void:
	var col: Color = Farm.KIND_COLORS[kind]
	_box(r, CARD, Color("7fd067") if lit else col.darkened(0.3), 14, 3 if lit else 2)
	var c := r.position + Vector2(50, r.size.y / 2.0)
	draw_arc(c, 38, -PI / 2.0, -PI / 2.0 + TAU, 48, Color(col, 0.2), 5)
	draw_arc(c, 38, -PI / 2.0, -PI / 2.0 + TAU * left, 48, col, 5)
	_badge(c, kind, 30)
	_text(title, r.position + Vector2(102, r.size.y / 2.0 - 10), 17, col)
	var fs := 24
	while fs > 15 and _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 116.0:
		fs -= 1
	_text(line, r.position + Vector2(102, r.size.y / 2.0 + 22), fs, INK)


## A word in the bank: a cream tile with a dot for each job it does.
func _bank_tile(r: Rect2, word: String, kind: String, glow: float) -> void:
	if glow > 0.0:
		_box(r.grow(4), Color(0, 0, 0, 0), Color("7fd067", glow), 14, 4)
	_box(r, TILE, TILE_EDGE, 10, 2)
	_text(word, Vector2(r.get_center().x, r.position.y + 32), 24, TILE_INK, true)
	_badge(Vector2(r.get_center().x, r.position.y + r.size.y - 16), kind, 10)


func _arrow(a: Vector2, b: Vector2, col: Color) -> void:
	draw_line(a, b, col, 4)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([b + d * 6, b - d * 12 + n * 10, b - d * 12 - n * 10]), col)


# ---------------------------------------------------------------- scenes

func _swipe() -> void:
	var letters := "KGRAIN"
	var t := minf(62.0, (size.x - 196.0) / 6.0 - 6.0)  # leaves room for the arrow and the bank slot
	var y := 14.0
	var k := fposmod(_t, 2.6) / 1.6  # the finger runs along, then rests
	var reach := clampf(k, 0.0, 1.0)
	for i in letters.length():
		var r := Rect2(i * (t + 6), y, t, t)
		_box(r, LETTER, LETTER_EDGE, 11)
		_text(letters[i], Vector2(r.get_center().x, r.position.y + t * 0.68), int(t * 0.52), INK, true)
	# The selection bar over G-R-A-I-N, growing under the finger.
	var a := Vector2(1 * (t + 6) + t / 2.0, y + t / 2.0)
	var b := Vector2(5 * (t + 6) + t / 2.0, y + t / 2.0)
	var e := a.lerp(b, reach)
	var sel := Color("8fc283", 0.38)
	draw_line(a, e, sel, t * 0.78)
	draw_circle(a, t * 0.39, sel)
	draw_circle(e, t * 0.39, sel)
	draw_circle(e + Vector2(10, 14), 12, Color(1, 1, 1, 0.55))  # the fingertip
	# Into the bank.
	var x := 6 * (t + 6) + 8
	_arrow(Vector2(x, y + t / 2.0), Vector2(x + 34, y + t / 2.0), Color(MUTED, 0.8 if reach >= 1.0 else 0.3))
	var slot := Rect2(x + 52, y - 4, 128, 72)
	if reach < 1.0:
		_box(slot, Color("1f241c"), Color("3c4a33"), 10, 1)  # an empty bank slot
	else:
		_bank_tile(slot, "GRAIN", "feed", 0.0)


func _use() -> void:
	var k := fposmod(_t, 3.0)
	var lit := k > 0.6
	_bank_tile(Rect2(4, 16, 128, 72), "GRAIN", "feed", 1.0 if k < 1.2 else 0.0)
	_arrow(Vector2(146, 52), Vector2(190, 52), Color(MUTED, 0.8))
	var card := Rect2(204, 4, size.x - 204, 96)
	_job_card(card, "feed", "FEEDING", "Hens fed!" if k > 1.2 else "The hens are hungry", 0.7, lit)
	if k > 1.2:
		var up := clampf((k - 1.2) / 1.0, 0.0, 1.0)
		var col: Color = Words.TIER_COLORS[2]
		_text("+2", card.position + Vector2(card.size.x - 56, 60 - up * 40), 34, Color(col, 1.0 - maxf(0.0, up - 0.7) / 0.3))


func _tiers() -> void:
	_badge(Vector2(44, 48), "water", 34)
	_text("Thirsty", Vector2(44, 112), 17, MUTED, true)
	var words := ["WATER", "SPRAY", "SOAK"]
	var w := (size.x - 108 - 2 * 10) / 3.0
	for i in 3:
		var r := Rect2(100 + i * (w + 10), 10, w, 70)
		var col: Color = Words.TIER_COLORS[i + 1]
		_box(r, TILE, col, 10, 3)
		_text(words[i], Vector2(r.get_center().x, r.position.y + 45), 26, TILE_INK, true)
		_text("+%d" % (i + 1), Vector2(r.get_center().x, r.end.y + 34), 28, col, true)


func _grow() -> void:
	var names := ["Sprout", "Bud", "Full bloom"]
	var n := 3
	var w := size.x / n
	for i in n:
		var c := w * (i + 0.5)
		var sway := sin(_t * 1.3 + i) * 0.2
		Sunflower.draw(self, Vector2(c, size.y - 40), 150, float(i + 1), sway)
		_text(names[i], Vector2(c, size.y - 6), 18, Color("f6c33b") if i == 2 else MUTED, true)
		if i < n - 1:
			_arrow(Vector2(c + w * 0.36, size.y - 90), Vector2(c + w * 0.6, size.y - 90), Color(MUTED, 0.6))
