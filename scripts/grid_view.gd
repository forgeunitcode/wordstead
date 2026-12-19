class_name GridView
extends Control

## Draws the Board and turns swipes into selections. Swipe across a word, or tap its first
## letter and then its last.

signal picked(cells: Array)  ## a straight line of two or more cells
signal touched  ## any press, for sounds

var board: Board
var cell := 80.0
var origin := Vector2.ZERO

var _drag_from := Vector2i(-1, -1)
var _drag_to := Vector2i(-1, -1)
var _dragging := false
var _anchor := Vector2i(-1, -1)  ## the first tap of tap-then-tap
var _flip := {}  ## cell -> 0..1, letters turning over when they change
var _glow: Array = []  ## [{cells, color, t}] found words fading out
var _shake := 0.0
var _font: Font
var _pulse := 0.0
## Letters that gently pulse to show where to look, when nothing in the bank fits a card.
var hint_cells: Array = []:
	set(v):
		if v != hint_cells:
			hint_cells = v
			queue_redraw()

## The two looks for the letters, picked in Settings: dark tiles with pale letters, or cream
## tiles (like the word bank's) with dark letters.
const LOOKS := {
	"dark": {"tile": Color("20242b"), "edge": Color("2b3038"), "ink": Color("e7eae6"), "turn": Color("2f3a2e"), "select": Color("8fc283"), "select_a": 0.35},
	"light": {"tile": Color("f4ead0"), "edge": Color("c9b98f"), "ink": Color("1b1d20"), "turn": Color("d9cba3"), "select": Color("5b9e4c"), "select_a": 0.45},
}

var look := "dark":
	set(v):
		look = v if LOOKS.has(v) else "dark"
		queue_redraw()


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_board(b: Board) -> void:
	board = b
	_flip.clear()
	_glow.clear()
	_anchor = Vector2i(-1, -1)
	queue_redraw()


func _layout() -> void:
	if board == null:
		return
	cell = floorf(minf(size.x / board.cols, size.y / board.rows))
	origin = ((size - Vector2(board.cols, board.rows) * cell) / 2.0).floor()


func _cell_at(pos: Vector2) -> Vector2i:
	var p := ((pos - origin) / cell).floor()
	var c := Vector2i(int(p.x), int(p.y))
	return c if board and board.inside(c) else Vector2i(-1, -1)


func _center(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell


## Letters in `cells` turn over to show their new letter.
func flip(cells: Array, delay := 0.0) -> void:
	for i in cells.size():
		_flip[cells[i]] = -delay - i * 0.035


## A found word glows in its need's colour, then fades.
func glow(cells: Array, color: Color) -> void:
	_glow.append({"cells": cells, "color": color, "t": 0.0})


func shake() -> void:
	_shake = 1.0


func _process(delta: float) -> void:
	_pulse += delta
	var busy := _dragging or _anchor != Vector2i(-1, -1) or _shake > 0.0 or not _flip.is_empty() or not _glow.is_empty() or not hint_cells.is_empty()
	for c in _flip.keys():
		_flip[c] += delta * 3.2
		if _flip[c] >= 1.0:
			_flip.erase(c)
	for g in _glow:
		g["t"] += delta
	_glow = _glow.filter(func(g): return g["t"] < 1.1)
	_shake = maxf(0.0, _shake - delta * 3.0)
	if busy:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if board == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var c := _cell_at(event.position)
		if event.pressed:
			if c.x < 0:
				return
			_dragging = true
			_drag_from = c
			_drag_to = c
			touched.emit()
		elif _dragging:
			_dragging = false
			var line := board.line(_drag_from, _drag_to)
			if line.size() >= 2:
				_anchor = Vector2i(-1, -1)
				picked.emit(line)
			elif _anchor == Vector2i(-1, -1) or _anchor == _drag_from:
				# A tap: the first end of tap-then-tap (tapping it again lets go).
				_anchor = Vector2i(-1, -1) if _anchor == _drag_from else _drag_from
			else:
				var tapped := board.line(_anchor, _drag_from)
				_anchor = Vector2i(-1, -1)
				if tapped.size() >= 2:
					picked.emit(tapped)
		queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var c := _cell_at(event.position)
		if c.x < 0:
			# Off the grid: keep the line going towards the finger.
			var p: Vector2 = ((event.position - origin) / cell).floor()
			c = Vector2i(clampi(int(p.x), 0, board.cols - 1), clampi(int(p.y), 0, board.rows - 1))
		if c != _drag_to:
			_drag_to = c
			if board.line(_drag_from, _drag_to).size() > 1:
				touched.emit()
		queue_redraw()
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()
		queue_redraw()


func _draw() -> void:
	if board == null:
		return
	_layout()
	if cell < 8.0:
		return  # not laid out yet
	var off := Vector2(sin(_shake * 28.0) * 10.0 * _shake, 0.0)
	draw_set_transform(off)
	var pad := maxf(2.0, cell * 0.05)
	var r := cell * 0.18
	var lk: Dictionary = LOOKS[look]
	var tile: Color = lk["tile"]
	var ink: Color = lk["ink"]
	var select: Color = lk["select"]
	var sel_a: float = lk["select_a"]

	# Found words glow first, under the tiles' letters.
	var lit := {}
	for g in _glow:
		var a: float = clampf(1.0 - (g["t"] - 0.35) / 0.75, 0.0, 1.0)
		for c in g["cells"]:
			lit[c] = Color(g["color"], a)

	for y in board.rows:
		for x in board.cols:
			var c := Vector2i(x, y)
			var rect := Rect2(origin + Vector2(x, y) * cell + Vector2(pad, pad), Vector2(cell, cell) - Vector2(pad, pad) * 2.0)
			var fill := tile
			if lit.has(c):
				fill = tile.lerp(lit[c], lit[c].a * 0.85)
			# A changing letter shrinks to a line and opens again with its new letter.
			var squash := 1.0
			if _flip.has(c):
				var t: float = clampf(_flip[c], 0.0, 1.0)
				squash = absf(cos(t * PI))
				if t > 0.0:
					fill = fill.lerp(lk["turn"], 1.0 - squash)
			var rr := rect
			rr.size.y *= squash
			rr.position.y += rect.size.y * (1.0 - squash) / 2.0
			_round_rect(rr, r, fill)
			_round_rect_outline(rr, r, lk["edge"])
			if squash > 0.15:
				var fs := int(cell * 0.52)
				var letter := board.at(c)
				var w := _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var base := rect.get_center() + Vector2(-w / 2.0, fs * 0.36)
				draw_set_transform(off + Vector2(0, rect.get_center().y * (1.0 - squash)), 0.0, Vector2(1.0, squash))
				draw_string(_font, base, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink if not lit.has(c) else Color("111317").lerp(ink, 1.0 - lit[c].a))
				draw_set_transform(off)

	# Where to look: a soft gold ring breathing round the hinted letters.
	if not hint_cells.is_empty():
		var a := 0.35 + 0.45 * (0.5 + 0.5 * sin(_pulse * 4.0))
		for c in hint_cells:
			var hr := Rect2(origin + Vector2(c) * cell + Vector2(pad, pad), Vector2(cell, cell) - Vector2(pad, pad) * 2.0).grow(2.0)
			_edge_box.draw_center = false
			_edge_box.border_color = Color("f2c14b", a)
			_edge_box.set_border_width_all(4)
			_edge_box.set_corner_radius_all(int(r))
			draw_style_box(_edge_box, hr)
		_edge_box.set_border_width_all(1)

	# The current selection: a rounded bar under the finger.
	var sel: Array = []
	if _dragging:
		sel = board.line(_drag_from, _drag_to)
	if _anchor != Vector2i(-1, -1) and not _dragging:
		sel = [_anchor]
	if not sel.is_empty():
		var a := _center(sel[0])
		var b := _center(sel[sel.size() - 1])
		var thick := cell * 0.78
		draw_line(a, b, Color(select, sel_a), thick)
		draw_circle(a, thick / 2.0, Color(select, sel_a))
		draw_circle(b, thick / 2.0, Color(select, sel_a))
		if _anchor != Vector2i(-1, -1) and not _dragging:
			draw_arc(a, thick / 2.0, 0.0, TAU, 32, select, 3.0)
	draw_set_transform(Vector2.ZERO)


## One box of each kind, reused: drawing copies its values at once.
var _fill_box := StyleBoxFlat.new()
var _edge_box := StyleBoxFlat.new()


func _round_rect(rect: Rect2, radius: float, color: Color) -> void:
	var sb := _fill_box
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, rect)


func _round_rect_outline(rect: Rect2, radius: float, color: Color) -> void:
	var sb := _edge_box
	sb.draw_center = false
	sb.border_color = color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, rect)
