class_name SunClock
extends Control

## The day's timer at the top: a little sun sinking to the horizon, and the time left until
## sunset. Near the end it turns amber, then red (not on easy, where it stays calm).

var farm: Farm
var calm := false  ## easy: no warning colours
var _font: Font
var _t := 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if farm == null:
		return
	var left := farm.time_left
	var k := farm.daylight()
	var col := Color("f6c33b")
	var ink := Color("e7eae6")
	if not calm and left < farm.day_length * 0.1:
		ink = Color("ec6f5e")
		ink.a = 0.65 + 0.35 * sin(_t * 8.0)
	elif not calm and left < farm.day_length * 0.25:
		ink = Color("f2a33a")
	# The horizon, and the sun dropping towards it.
	var hx := Vector2(6, size.y * 0.62)
	var w := 40.0
	var sun := Vector2(hx.x + w / 2.0, hx.y - (1.0 - k) * 22.0)
	draw_circle(sun, 9, col.lerp(Color("ee8a5a"), k))
	draw_rect(Rect2(hx.x - 2, hx.y, w + 4, 14), Color("111317"))
	draw_line(hx, hx + Vector2(w, 0), Color("6f9e4c"), 3)
	var secs := ceili(left)
	var txt := "%d:%02d" % [secs / 60, secs % 60]
	draw_string(_font, Vector2(54, size.y * 0.5 + 4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)
	draw_string(_font, Vector2(54, size.y - 8), "to sunset", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("8d958c"))
