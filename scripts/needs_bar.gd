class_name NeedsBar
extends Control

## The cards between the farm and the bank: one per need, with a picture of what's wrong.
## With a bank word picked up, the cards it fits light up in red, yellow or green for how good
## it would be there; tap one to use it. Hints only ever name words that are hidden in the
## letters right now, so a word a card suggests can always be found.

signal tapped(need: Dictionary)

var farm: Farm
var difficulty := "normal"  ## easy: cards list the words to find. hard: no hints at all.
var selected := ""  ## the bank word picked up, if any
## Given a kind of need, the words hidden in the letters right now that do it, plainest first.
var words_in_letters: Callable
var _font: Font
var _rects: Array = []  ## [Rect2, need]
var _box := StyleBoxFlat.new()
var _t := 0.0

const SURFACE := Color("181b21")
const EDGE := Color("2b3038")
const INK := Color("e7eae6")
const MUTED := Color("8d958c")


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for r in _rects:
			if r[0].has_point(event.position):
				tapped.emit(r[1])
				accept_event()
				return


func _draw() -> void:
	_rects.clear()
	if farm == null:
		return
	var needs: Array = farm.active
	var gap := 10.0
	if needs.is_empty():
		var msg := "Watch the farm. Something will need doing soon." if not farm.finished else ""
		var w := _font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(_font, Vector2((size.x - w) / 2.0, size.y / 2.0 + 7), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, MUTED)
		return
	var rows := 1 if needs.size() <= 2 else 2
	var card_h := minf(104.0, (size.y - gap * (rows - 1)) / rows)
	var card_w := (size.x - gap) / 2.0
	var top := (size.y - (card_h * rows + gap * (rows - 1))) / 2.0
	for i in needs.size():
		var n: Dictionary = needs[i]
		var col := i % 2
		var row := i / 2
		var w := card_w if needs.size() > 1 else size.x
		var rect := Rect2(col * (card_w + gap), top + row * (card_h + gap), w, card_h)
		_rects.append([rect, n])
		_card(rect, n)


func _card(rect: Rect2, n: Dictionary) -> void:
	var col: Color = n["color"]
	var late: bool = n["late"]
	var busy: bool = n["busy"]
	var tier := 0 if selected == "" or busy else Words.tier(selected, n["kind"])
	var tc: Color = Words.TIER_COLORS[tier]
	var dim := selected != "" and tier == 0
	_box.bg_color = SURFACE.lerp(tc, 0.12) if tier > 0 else SURFACE
	_box.border_color = tc if tier > 0 else (col if late else EDGE)
	_box.set_border_width_all(3 if tier > 0 else (2 if late else 1))
	_box.set_corner_radius_all(12)
	var r := rect
	if tier > 0:
		r = rect.grow(sin(_t * 6.0) * 1.5 + 1.5)
	draw_style_box(_box, r)
	var fade := 0.4 if dim or busy else 1.0
	# The picture of what's wrong, in its job's colour (the same as its bubble on the farm and
	# the little pictures under bank words), with a ring round it that runs down as it waits.
	var ic := Vector2(rect.position.x + 40, rect.get_center().y)
	var k := clampf(float(n["left"]) / float(n["patience"]), 0.0, 1.0)
	var hurry := not busy and not late and k < 0.25
	var ring_col: Color = Words.TIER_COLORS[1] if late or hurry else col
	if hurry:
		ring_col.a = 0.6 + 0.4 * sin(_t * 10.0)
	draw_arc(ic, 31, 0, TAU, 48, Color(EDGE, fade), 5)
	if busy:
		draw_arc(ic, 31, 0, TAU, 48, Color(Words.TIER_COLORS[int(n["tier"])], 0.8), 5)
	elif late:
		draw_arc(ic, 31, 0, TAU, 48, Color(ring_col, fade), 5)
	elif k > 0.0:
		draw_arc(ic, 31, -PI / 2.0, -PI / 2.0 + TAU * k, 48, Color(ring_col, fade), 5)
	draw_circle(ic, 25, Color(col, fade))
	Icons.draw(self, n["kind"], ic, 30, Color(Color("1b1d20"), fade))

	var x := rect.position.x + 82
	var inner := rect.end.x - x - 10
	draw_string(_font, Vector2(x, rect.position.y + 22), Farm.KIND_NAMES[n["kind"]], HORIZONTAL_ALIGNMENT_LEFT, inner, 14, Color(col.lightened(0.15), fade))
	draw_multiline_string(_font, Vector2(x, rect.position.y + 44), n["hint"], HORIZONTAL_ALIGNMENT_LEFT, inner, 19, 2, Color(INK, fade))

	var line_y := rect.end.y - 12
	if busy:
		draw_string(_font, Vector2(x, line_y), "Doing it: " + str(n["word"]), HORIZONTAL_ALIGNMENT_LEFT, inner, 17, Words.TIER_COLORS[int(n["tier"])])
	elif tier > 0:
		var tag: String = "+%d %s" % [tier, Words.TIER_NAMES[tier]]
		draw_string(_font, Vector2(x, line_y), tag, HORIZONTAL_ALIGNMENT_LEFT, inner, 18, tc)
	else:
		var tip := _tip(n)
		if tip != "":
			draw_string(_font, Vector2(x, line_y), tip, HORIZONTAL_ALIGNMENT_LEFT, inner, 17, Color(Words.TIER_COLORS[1] if late else Color("c5ccc4"), fade))


## The hint line. Easy: the words to look for. Normal: nothing at first, a first letter half
## way, a whole word once late. Hard: no hints. Only words hidden in the letters are named.
func _tip(n: Dictionary) -> String:
	if difficulty == "hard":
		return "Late" if n["late"] else ""
	var hidden: Array = words_in_letters.call(n["kind"]) if words_in_letters.is_valid() else []
	if hidden.is_empty():
		return "Late" if n["late"] else ""
	var plain: String = hidden[0]
	if difficulty == "easy":
		return "Find: " + ", ".join(hidden)
	if n["late"]:
		return "Late · find " + plain
	if int(n["reveal"]) >= 1:
		return "Find " + plain[0] + " " + "_ ".repeat(plain.length() - 1).strip_edges()
	return ""
