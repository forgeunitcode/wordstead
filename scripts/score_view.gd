class_name ScoreView
extends Control

## The counter at the top: a sunflower that grows as points come in, the points so far, and how
## many it takes to reach the next stage. Points fly in from the farm in red, yellow or green
## (main.gd), and the counter flashes that colour when they land.

var score := 0
var goal := 6  ## the day's needs: the most points is three each
var _shown := 0.0
var _bump := 0.0
var _bump_col := Color.WHITE
var _font: Font
var _t := 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bump(col: Color) -> void:
	_bump = 1.0
	_bump_col = col


## Where flying points should land.
func target() -> Vector2:
	return position + Vector2(size.x * 0.4, size.y * 0.45)


func _process(delta: float) -> void:
	_t += delta
	_shown = move_toward(_shown, float(score), delta * 8.0)
	_bump = maxf(0.0, _bump - delta * 2.5)
	queue_redraw()


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("181b21").lerp(_bump_col, _bump * 0.3)
	box.border_color = Color("2b3038").lerp(_bump_col, _bump)
	box.set_border_width_all(2)
	box.set_corner_radius_all(16)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var g := Sunflower.growth(_shown, goal)
	Sunflower.draw(self, Vector2(40, size.y - 8), size.y * 0.95, g, sin(_t * 1.3) * 0.3)
	var fs := int(30 + _bump * 6)
	var txt := str(roundi(_shown))
	draw_string(_font, Vector2(84, size.y * 0.52), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("e7eae6").lerp(_bump_col, _bump))
	# What the next stage takes.
	var stage := int(floor(g))
	var note := "Full bloom!"
	if stage < 3:
		var need := ceili(Farm.GRADE_AT[stage] * goal * 3)
		note = "%s at %d" % [Sunflower.NAMES[stage + 1], need]
	draw_string(_font, Vector2(84, size.y - 12), note, HORIZONTAL_ALIGNMENT_LEFT, size.x - 92, 16, Color("f6c33b") if stage >= 3 else Color("8d958c"))
