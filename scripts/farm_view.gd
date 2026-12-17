class_name FarmView
extends Control

## Draws the farm from a Farm, and shows each job being done: the farmer walks to the spot,
## the view leans in, and the job happens (water runs down the ditch to the bed, the crow
## flies off, grain scatters for the hens). Everything is drawn in code, on a 720 x 440 plan
## scaled to fit.

signal action_done(need: Dictionary)

const W := 720.0
const H := 440.0
const HOME := Vector2(122, 222)
const ZOOM := 1.28

var farm: Farm
## need id -> tier: needs the selected bank word would fit, shown bigger.
var highlight := {}
var _t := 0.0
var _scale := 1.0
var _offset := Vector2.ZERO
var _font: Font
var _parts: Array = []  ## little dots: {p, v, life, max, col, r, g}
var _travel: Array = []  ## dots running along a path: {path, t, speed, col, r}
var _flyers: Array = []  ## {p, v, life}
var _pings: Array = []  ## rings drawn round a spot: {p, t, col}

## The farmer: where they are, and the jobs waiting for them.
var _me := HOME
var _queue: Array = []  ## [need]
var _job := {}  ## {need, phase: walk|act, t, from, to, len}
var _idle := 0.0
var _face := 1.0  ## 1 facing right, -1 left
## The view leans in on the job: zoom 1..ZOOM around _focus.
var _zoom := 1.0
var _focus := Vector2(W / 2.0, H / 2.0)
var _base_o := Vector2.ZERO
var _base_s := 1.0

const BED_X := [240.0, 345.0, 450.0]
const BED_Y := 268.0
const BED_W := 90.0
const BED_H := 70.0
const DITCH: Array[Vector2] = [Vector2(578, 222), Vector2(548, 252), Vector2(250, 252)]
const OUTLINE := Color(0.07, 0.07, 0.09, 0.55)

## Grass tufts and flowers, placed once so they don't jump around.
var _tufts: Array = []


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 70:
		var p := Vector2(r.randf_range(0, W), r.randf_range(205, H))
		var on_bed := p.x > 230 and p.x < 550 and p.y > 255 and p.y < 345
		var in_pen := p.x > 565 and p.y > 280
		if not on_bed and not in_pen:
			_tufts.append([p, r.randi_range(0, 9)])


func set_farm(f: Farm) -> void:
	farm = f
	_parts.clear()
	_travel.clear()
	_flyers.clear()
	_pings.clear()
	_queue.clear()
	_job = {}
	_me = HOME
	_zoom = 1.0
	highlight = {}
	queue_redraw()


func busy() -> bool:
	return not _job.is_empty() or not _queue.is_empty()


## Where a need happens, on the plan.
func spot(n: Dictionary) -> Vector2:
	var bed: int = n["bed"]
	match n["kind"]:
		"sow", "water", "pick", "shoo", "weed":
			return Vector2(BED_X[bed] + BED_W / 2.0, BED_Y - 8.0)
		"dig":
			return Vector2(552, 226)
		"feed":
			return Vector2(105, 236)
		"milk":
			return Vector2(205, 172)
		"mend":
			return Vector2(578, 282)
		"shear":
			return Vector2(648, 312)
	return Vector2(W / 2.0, H / 2.0)


## Where the farmer stands to do it.
func _stand(n: Dictionary) -> Vector2:
	var bed: int = n["bed"]
	match n["kind"]:
		"sow", "water", "pick", "shoo", "weed":
			return Vector2(BED_X[bed] + BED_W / 2.0 - 18, BED_Y + BED_H + 26)
		"dig":
			return Vector2(526, 274)
		"feed":
			return Vector2(160, 352)
		"milk":
			return Vector2(178, 238)
		"mend":
			return Vector2(552, 372)
		"shear":
			return Vector2(612, 408)
	return HOME


## Where a need happens, in the parent's coordinates (for points flying to the counter).
func screen_point(n: Dictionary) -> Vector2:
	return position + _base_o + (spot(n) + Vector2(0, -40)) * _base_s


func ping(n: Dictionary) -> void:
	_pings.append({"p": spot(n), "t": 0.0, "col": n["color"]})


## Queue a job for the farmer. action_done fires when it's done.
func play(n: Dictionary) -> void:
	_queue.append(n)


func _start_next() -> void:
	if _queue.is_empty():
		return
	var n: Dictionary = _queue.pop_front()
	var to := _stand(n)
	_job = {"need": n, "phase": "walk", "t": 0.0, "from": _me, "to": to,
		"len": clampf(_me.distance_to(to) / 520.0, 0.15, 0.8)}


func _effects(n: Dictionary) -> void:
	var bed: int = n["bed"]
	var big: bool = n["tier"] == 3
	var mid := Vector2(BED_X[maxi(bed, 0)] + BED_W / 2.0, BED_Y + BED_H / 2.0)
	match n["kind"]:
		"water":
			var path := PackedVector2Array([Vector2(610, 216)] + DITCH)
			path[path.size() - 1] = Vector2(BED_X[bed] + BED_W / 2.0, 252)
			path.append(Vector2(BED_X[bed] + BED_W / 2.0, BED_Y + 26))
			for i in (40 if big else 26):
				_travel.append({"path": path, "t": -i * 0.03, "speed": 1.2, "col": Color("8fd0f5"), "r": 5.0})
			_burst(mid, Color("8fd0f5"), 30 if big else 18, 90.0, 140.0, 1.0, 4.5)
		"sow":
			for i in (22 if big else 14):
				_parts.append({"p": Vector2(BED_X[bed] + 10 + randf() * (BED_W - 20), BED_Y - 30 - randf() * 30),
					"v": Vector2(randf_range(-10, 10), 50), "life": 0.9, "max": 0.9, "col": Color("f0d890"), "r": 3.5, "g": 260.0})
		"pick":
			for i in (12 if big else 7):
				var from := Vector2(BED_X[bed] + 15 + randf() * (BED_W - 30), BED_Y + 20 + randf() * 40)
				_travel.append({"path": PackedVector2Array([from, from + Vector2(0, -70), Vector2(95, 130)]), "t": -i * 0.06,
					"speed": 0.85, "col": [Color("f08a3c"), Color("8cc56a"), Color("f2a33a")][n.get("crop", 0)], "r": 8.0})
		"shoo":
			_flyers.append({"p": Vector2(BED_X[bed] + BED_W / 2.0, BED_Y + 22), "v": Vector2(randf_range(120, 200) * (1 if randf() < 0.5 else -1), -240), "life": 1.8})
			_burst(Vector2(BED_X[bed] + BED_W / 2.0, BED_Y + 22), Color("2a2a30"), 12, 110.0, 30.0, 0.8, 3.5)
		"weed":
			_burst(mid, Color("3d6b2a"), 28, 160.0, 320.0, 1.1, 4.5)
		"dig":
			_burst(Vector2(555, 240), Color("6b4a2f"), 30, 170.0, 340.0, 1.1, 5.0)
			for i in 18:
				_travel.append({"path": PackedVector2Array([Vector2(610, 216)] + DITCH), "t": 0.3 - i * 0.05, "speed": 0.9, "col": Color("8fd0f5"), "r": 4.0})
		"feed":
			for i in (34 if big else 22):
				_parts.append({"p": Vector2(150, 330), "v": Vector2(randf_range(-160, 40), randf_range(-170, -60)),
					"life": 1.1, "max": 1.1, "col": Color("f0d27a"), "r": 3.5, "g": 380.0})
		"milk":
			_burst(Vector2(205, 230), Color("ffffff"), 20, 80.0, 160.0, 1.0, 4.0)
		"mend":
			_burst(Vector2(578, 340), Color("ffe27a"), 22, 130.0, 120.0, 0.8, 3.5)
		"shear":
			for i in 16:
				_parts.append({"p": Vector2(645, 340) + Vector2(randf_range(-24, 24), randf_range(-14, 14)),
					"v": Vector2(randf_range(-60, 60), randf_range(-90, -30)), "life": 1.8, "max": 1.8, "col": Color("f8f5ec"), "r": 9.0, "g": -10.0})
	if big:
		_burst(spot(n) + Vector2(0, 20), Color("ffe08a"), 26, 150.0, 60.0, 1.2, 3.0)


func _burst(at: Vector2, col: Color, n: int, speed: float, gravity: float, life: float, size_px := 3.0) -> void:
	for i in n:
		var a := randf() * TAU
		_parts.append({"p": at, "v": Vector2(cos(a), sin(a) - 0.6) * speed * randf_range(0.4, 1.0),
			"life": life, "max": life, "col": col, "r": randf_range(size_px * 0.6, size_px * 1.2), "g": gravity})


func _process(delta: float) -> void:
	_t += delta
	# The farmer's jobs: walk there, then do it.
	if _job.is_empty() and not _queue.is_empty():
		_start_next()
	if not _job.is_empty():
		_idle = 0.0
		_job["t"] += delta
		var n: Dictionary = _job["need"]
		if _job["phase"] == "walk":
			var k := clampf(_job["t"] / _job["len"], 0.0, 1.0)
			var prev := _me
			_me = _job["from"].lerp(_job["to"], k * k * (3.0 - 2.0 * k))
			if absf(_me.x - prev.x) > 0.01:
				_face = signf(_me.x - prev.x)
			if k >= 1.0:
				_job["phase"] = "act"
				_job["t"] = 0.0
				_face = signf(spot(n).x - _me.x) if absf(spot(n).x - _me.x) > 4 else _face
				_effects(n)
		elif _job["t"] >= 1.05:
			_job = {}
			action_done.emit(n)
	else:
		_idle += delta
		if _idle > 2.0 and _me.distance_to(HOME) > 2.0:
			var prev := _me
			_me = _me.move_toward(HOME, 140.0 * delta)
			_face = signf(_me.x - prev.x) if absf(_me.x - prev.x) > 0.01 else _face
	# Lean in on the job being done, ease back out after.
	var want := 1.0
	if not _job.is_empty() and _job["phase"] == "act":
		want = ZOOM
		_focus = _focus.lerp((spot(_job["need"]) + _me) / 2.0, minf(1.0, delta * 6.0))
	_zoom = lerpf(_zoom, want, minf(1.0, delta * 5.0))

	for p in _parts:
		p["v"].y += p["g"] * delta
		p["p"] += p["v"] * delta
		p["life"] -= delta
	_parts = _parts.filter(func(p): return p["life"] > 0.0)
	for d in _travel:
		d["t"] += delta * d["speed"]
	_travel = _travel.filter(func(d): return d["t"] < 1.0)
	for f in _flyers:
		f["p"] += f["v"] * delta
		f["v"].y -= 40.0 * delta
		f["life"] -= delta
	_flyers = _flyers.filter(func(f): return f["life"] > 0.0)
	for p in _pings:
		p["t"] += delta
	_pings = _pings.filter(func(p): return p["t"] < 1.2)
	queue_redraw()


# ------------------------------------------------------------------ drawing helpers

## Draw at plan point `at` with an extra stretch, inside the current lean-in.
func _tf(at := Vector2.ZERO, sx := 1.0, sy := 1.0) -> void:
	draw_set_transform(_base_o + at * _base_s, 0.0, Vector2(_base_s * sx, _base_s * sy))


func _oval(c: Vector2, rx: float, ry: float, col: Color) -> void:
	_tf(c, rx / 10.0, ry / 10.0)
	draw_circle(Vector2.ZERO, 10.0, col)
	_tf()


func _shadow(c: Vector2, rx: float, ry := 0.0) -> void:
	_oval(c, rx, ry if ry > 0.0 else rx * 0.28, Color(0.1, 0.16, 0.05, 0.28))


## A rectangle with a top-to-bottom gradient.
func _grad_rect(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _draw() -> void:
	_scale = minf(size.x / W, size.y / H)
	_offset = Vector2((size.x - W * _scale) / 2.0, size.y - H * _scale)
	_base_s = _scale * _zoom
	_base_o = _offset + _focus * (1.0 - _zoom) * _scale
	var progress := 0.0
	if farm:
		progress = farm.daylight()  # the sun crosses the sky as the day runs out

	# Sky and grass fill the whole box, whatever its shape.
	var sky := _sky(progress)
	_grad_rect(Rect2(Vector2.ZERO, size), sky.darkened(0.18), sky.lightened(0.12))
	draw_rect(Rect2(0, _base_o.y + 185 * _base_s, size.x, size.y), Color("6f9e4c"))
	_tf()

	var sun := Vector2(60 + progress * 600, 178 - sin(progress * PI) * 140)
	for i in 4:
		draw_circle(sun, 22 + i * 10, Color(1, 0.93, 0.6, 0.10))
	draw_circle(sun, 20, Color("ffe08a"))
	_clouds()
	# Far hills, a line of trees, near hills.
	draw_colored_polygon(PackedVector2Array([Vector2(-300, 200), Vector2(-300, 150), Vector2(60, 128), Vector2(260, 150), Vector2(470, 118), Vector2(1000, 140), Vector2(1000, 200)]), Color("86a9a0").lerp(sky, 0.35))
	for i in 14:
		var x := -20.0 + i * 56.0 + (i % 3) * 9.0
		var y := 168.0 - (i % 2) * 6.0
		draw_rect(Rect2(x - 2, y, 4, 14), Color("5a4630"))
		draw_circle(Vector2(x, y - 4), 14 + (i % 3) * 3, Color("4f7d3d"))
		draw_circle(Vector2(x - 5, y - 9), 8 + (i % 2) * 2, Color("5f9048"))
	draw_colored_polygon(PackedVector2Array([Vector2(-300, 230), Vector2(-300, 182), Vector2(150, 170), Vector2(380, 186), Vector2(600, 168), Vector2(1000, 180), Vector2(1000, 230)]), Color("6a9a48"))
	_grad_rect(Rect2(-400, 195, W + 800, 260), Color("72a24e"), Color("5d8c40"))
	for t in _tufts:
		var p: Vector2 = t[0]
		if t[1] < 2:
			draw_circle(p, 2.2, [Color("f4e27a"), Color("f2f0ea")][t[1]])
		else:
			draw_line(p, p + Vector2(-3, -6), Color("4f7f38"), 1.6)
			draw_line(p, p + Vector2(2, -7), Color("4f7f38"), 1.6)
	# A path from the barn.
	draw_colored_polygon(PackedVector2Array([Vector2(78, 200), Vector2(106, 200), Vector2(205, 440), Vector2(120, 440)]), Color("b39668"))
	draw_colored_polygon(PackedVector2Array([Vector2(84, 200), Vector2(100, 200), Vector2(180, 440), Vector2(140, 440)]), Color("bfa474"))

	_barn()
	_pond_and_ditch()
	_cow()
	for i in 3:
		_bed(i)
	_coop()
	_pen()
	_farmer_and_fx()
	_markers()
	_tf()
	_action_label()
	draw_set_transform(Vector2.ZERO)


func _sky(p: float) -> Color:
	var dawn := Color("f3c99a")
	var noon := Color("9fd0ee")
	var dusk := Color("ee9f74")
	return dawn.lerp(noon, p * 2.0) if p < 0.5 else noon.lerp(dusk, (p - 0.5) * 2.0)


func _clouds() -> void:
	for i in 3:
		var x := fmod(80.0 + i * 260.0 + _t * (6.0 + i * 2.0), W + 200.0) - 100.0
		var y := 40.0 + i * 22.0
		for o in [[0, 0, 14], [16, -6, 17], [34, 0, 13], [18, 4, 14]]:
			draw_circle(Vector2(x + o[0], y + o[1] + 2), o[2], Color(0.75, 0.8, 0.88, 0.35))
			draw_circle(Vector2(x + o[0], y + o[1]), o[2], Color(1, 1, 1, 0.85))


func _barn() -> void:
	_shadow(Vector2(92, 204), 80, 12)
	var wall := Rect2(30, 104, 120, 98)
	_grad_rect(wall, Color("c04f42"), Color("9e3a30"))
	for i in 8:
		var x := 30.0 + i * 15.0
		draw_line(Vector2(x, 106), Vector2(x, 200), Color(0, 0, 0, 0.12), 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(16, 108), Vector2(90, 50), Vector2(164, 108)]), Color("6f2622"))
	draw_polyline(PackedVector2Array([Vector2(16, 108), Vector2(90, 50), Vector2(164, 108)]), Color("f1e6d2"), 4)
	draw_rect(Rect2(68, 140, 44, 62), Color("efe3cc"))
	draw_rect(Rect2(72, 144, 36, 58), Color("8f3329"))
	draw_line(Vector2(72, 144), Vector2(108, 202), Color("efe3cc"), 3)
	draw_line(Vector2(108, 144), Vector2(72, 202), Color("efe3cc"), 3)
	draw_rect(Rect2(77, 78, 26, 22), Color("efe3cc"))
	draw_rect(Rect2(80, 81, 20, 16), Color("3e271a"))
	draw_rect(wall, OUTLINE, false, 1.5)


func _cow() -> void:
	var full := farm != null and farm.cow_full
	var b := Vector2(205, 210)
	_shadow(b + Vector2(6, 30), 46)
	for x in [-24, -10, 12, 24]:
		draw_line(b + Vector2(x, 8), b + Vector2(x, 28), Color("3a3a3a"), 5)
		draw_line(b + Vector2(x - 2, 28), b + Vector2(x + 2, 28), Color("222222"), 3)
	_oval(b, 36, 20, Color("f6f3ec"))
	_oval(b + Vector2(-12, -6), 9, 7, Color("2e2e2e"))
	_oval(b + Vector2(12, 5), 7, 6, Color("2e2e2e"))
	var nod := sin(_t * 1.5) * 1.5
	draw_circle(b + Vector2(38, -12 + nod), 12, Color("f6f3ec"))
	_oval(b + Vector2(46, -7 + nod), 7, 5, Color("f2b8b0"))
	draw_circle(b + Vector2(36, -16 + nod), 2, Color("222222"))
	draw_line(b + Vector2(30, -22 + nod), b + Vector2(26, -28 + nod), Color("d9cfb8"), 3)
	draw_line(b + Vector2(-34, -4), b + Vector2(-40, 10 + sin(_t * 3) * 3), Color("d9d3c6"), 2)
	draw_circle(b + Vector2(0, 16), 8.0 if full else 4.0, Color("f2a8a0"))


func _pond_and_ditch() -> void:
	_oval(Vector2(640, 216), 78, 28, Color("4f8a3c"))
	_oval(Vector2(640, 214), 70, 23, Color("3f86b8"))
	_oval(Vector2(632, 210), 54, 15, Color("5aa3d4"))
	for i in 3:
		var x := 600.0 + i * 34.0 + sin(_t + i) * 4.0
		draw_line(Vector2(x, 212 + i * 3), Vector2(x + 14, 212 + i * 3), Color(1, 1, 1, 0.35), 1.5)
	_oval(Vector2(668, 220), 8, 3, Color("6fae4c"))
	for i in 5:
		var x := 700.0 + i * 4.0
		draw_line(Vector2(x, 222), Vector2(x - 2 + sin(_t * 2 + i), 200 + (i % 2) * 6), Color("4c7a34"), 2)
	var blocked := farm != null and farm.ditch_blocked
	var pts := PackedVector2Array([Vector2(600, 218)] + DITCH)
	draw_polyline(pts, Color("5a3d26"), 13)
	draw_polyline(pts, Color("3f7fa8") if not blocked else Color("6b5a44"), 8)
	if blocked:
		draw_circle(Vector2(555, 242), 14, Color("5e4129"))
		draw_circle(Vector2(544, 249), 10, Color("6e4d31"))
		draw_circle(Vector2(566, 235), 9, Color("6e4d31"))
		draw_circle(Vector2(552, 238), 4, Color("8a6a48"))
	else:
		for i in 7:
			var k := fmod(_t * 0.25 + i / 7.0, 1.0)
			draw_circle(_along(pts, k), 1.8, Color(1, 1, 1, 0.55))


func _along(pts: PackedVector2Array, k: float) -> Vector2:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var want := clampf(k, 0.0, 1.0) * total
	for i in pts.size() - 1:
		var seg := pts[i].distance_to(pts[i + 1])
		if want <= seg:
			return pts[i].lerp(pts[i + 1], want / maxf(seg, 0.001))
		want -= seg
	return pts[pts.size() - 1]


func _bed(i: int) -> void:
	var b: Dictionary = farm.beds[i] if farm else {"stage": "empty", "crop": i, "growth": 0.0, "weeds": false, "crow": false, "wilted": false, "guard": false}
	var stage: String = b["stage"]
	var x: float = BED_X[i]
	var dry := stage == "thirsty"
	var soil := Color("6b4a2f") if not dry else Color("a07f55")
	if stage in ["growing", "ripe"]:
		soil = Color("553923")
	_shadow(Vector2(x + BED_W / 2.0, BED_Y + BED_H + 4), BED_W * 0.6, 7)
	draw_rect(Rect2(x - 5, BED_Y - 5, BED_W + 10, BED_H + 10), Color("8a6338"))
	draw_rect(Rect2(x - 5, BED_Y - 5, BED_W + 10, 4), Color("a87c48"))
	_grad_rect(Rect2(x, BED_Y, BED_W, BED_H), soil.lightened(0.06), soil.darkened(0.12))
	for r in 3:
		var y := BED_Y + 12 + r * 22
		draw_line(Vector2(x + 6, y + 8), Vector2(x + BED_W - 6, y + 8), soil.darkened(0.3), 2)
		draw_line(Vector2(x + 6, y + 10), Vector2(x + BED_W - 6, y + 10), soil.lightened(0.12), 1)
	if dry:
		for k in 5:
			var cx := x + 12 + k * 17
			draw_polyline(PackedVector2Array([Vector2(cx, BED_Y + 10), Vector2(cx + 5, BED_Y + 26), Vector2(cx - 2, BED_Y + 40), Vector2(cx + 3, BED_Y + 58)]), Color("6d5133"), 1.5)
	if b["guard"]:
		# A little scarecrow keeps watch (a best word kept this bed safe).
		var g := Vector2(x + BED_W - 8, BED_Y - 4)
		draw_line(g, g + Vector2(0, -26), Color("7a5a36"), 2.5)
		draw_line(g + Vector2(-9, -18), g + Vector2(9, -18), Color("7a5a36"), 2.5)
		draw_circle(g + Vector2(0, -28), 5, Color("e9c98a"))
		draw_colored_polygon(PackedVector2Array([g + Vector2(-8, -31), g + Vector2(8, -31), g + Vector2(0, -38)]), Color("c9a24a"))
	var wilt: bool = b["wilted"]
	for r in 3:
		for k in 3:
			var p := Vector2(x + 16 + k * 29, BED_Y + 16 + r * 22)
			match stage:
				"sown", "thirsty":
					draw_circle(p + Vector2(0, 4), 2.4, Color("f0d890"))
				"growing", "ripe":
					_plant(p, b["crop"], 1.0 if stage == "ripe" else 0.25 + 0.75 * b["growth"], wilt, stage == "ripe")
	if b["weeds"]:
		for k in 4:
			var p := Vector2(x + 10 + k * 24, BED_Y + 30 + (k % 2) * 18)
			for a in [-0.55, -0.2, 0.2, 0.55]:
				draw_line(p, p + Vector2(sin(a + sin(_t * 3 + k) * 0.12) * 14, -16), Color("2f5a22"), 3)
	if b["crow"]:
		_crow(Vector2(x + BED_W / 2.0, BED_Y + 22 + absf(sin(_t * 6.0)) * -3.0), 1.3)


func _plant(p: Vector2, crop: int, g: float, wilt: bool, ripe: bool) -> void:
	var leaf := Color("5fae47") if not wilt else Color("a08f4a")
	match crop:
		0:  # carrot: feathery tops, orange shoulders when ripe
			if ripe:
				draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 4), p + Vector2(5, 4), p + Vector2(0, 14)]), Color("f08a3c"))
			for a in [-0.5, -0.15, 0.2, 0.5]:
				draw_line(p + Vector2(0, 5), p + Vector2(sin(a) * 10 * g, 5 - 15 * g), leaf, 2.5)
		1:  # cabbage: a round head in layers
			draw_circle(p + Vector2(0, 3), 3.0 + 7.0 * g, leaf.darkened(0.15))
			draw_circle(p + Vector2(0, 2), 2.0 + 5.0 * g, leaf.lightened(0.15) if ripe else leaf)
			draw_arc(p + Vector2(0, 2), 1.5 + 3.5 * g, 0.5, 2.6, 8, leaf.darkened(0.2), 1.2)
		2:  # pumpkin: a vine leaf, then the pumpkin
			draw_circle(p + Vector2(-5, -1), 3.0 + 3.5 * g, leaf)
			if g > 0.6 or ripe:
				var c := p + Vector2(4, 5)
				var r := 3.0 + 5.0 * g
				var col := Color("f2a33a") if ripe else Color("c9c45a")
				_oval(c, r * 1.2, r, col)
				draw_line(c + Vector2(0, -r), c + Vector2(0, r), col.darkened(0.25), 1.2)
				draw_line(c + Vector2(0, -r), c + Vector2(1, -r - 3), Color("5a7a2a"), 2)


func _crow(p: Vector2, s: float) -> void:
	var flap := sin(_t * 18.0) * 6.0
	draw_colored_polygon(PackedVector2Array([p + Vector2(-13, 0) * s, p + Vector2(-2, -9 - flap) * s, p + Vector2(2, -2) * s]), Color("1b1b1f"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(13, 0) * s, p + Vector2(2, -9 - flap) * s, p + Vector2(-2, -2) * s]), Color("1b1b1f"))
	draw_circle(p, 6.5 * s, Color("26262b"))
	draw_circle(p + Vector2(6, -4) * s, 4.2 * s, Color("26262b"))
	draw_circle(p + Vector2(7, -5) * s, 1.2 * s, Color("f2f2f2"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(9, -5) * s, p + Vector2(16, -3) * s, p + Vector2(9, -2) * s]), Color("e0b040"))


func _coop() -> void:
	_shadow(Vector2(105, 314), 56, 8)
	draw_colored_polygon(PackedVector2Array([Vector2(50, 263), Vector2(105, 230), Vector2(160, 263)]), Color("8c5a32"))
	draw_polyline(PackedVector2Array([Vector2(50, 263), Vector2(105, 230), Vector2(160, 263)]), Color("f1e6d2"), 3)
	_grad_rect(Rect2(60, 260, 90, 52), Color("d4a96c"), Color("b88b52"))
	for i in 6:
		draw_line(Vector2(60, 268 + i * 8), Vector2(150, 268 + i * 8), Color(0, 0, 0, 0.08), 1)
	draw_rect(Rect2(95, 282, 20, 30), Color("5a3a22"))
	draw_line(Vector2(90, 312), Vector2(120, 330), Color("8a6338"), 3)
	if farm:
		for i in mini(farm.eggs, 5):
			_oval(Vector2(64 + i * 11, 322), 4.5, 5.5, Color("f7efdc"))
	var hungry := farm != null and farm.hens_hungry
	for i in 3:
		var hop := absf(sin(_t * (7.0 if hungry else 2.0) + i * 1.7)) * (5.0 if hungry else 1.5)
		var peck := 0.0 if hungry else maxf(0.0, sin(_t * 1.3 + i * 2.1)) * 4.0
		var p := Vector2(72 + i * 38, 345 - hop)
		_shadow(Vector2(p.x, 360), 12, 3)
		_oval(p, 12, 9, Color("faf6ee"))
		_oval(p + Vector2(-9, -4), 5, 7, Color("eee6d6"))
		draw_circle(p + Vector2(9, -9 + peck), 6, Color("faf6ee"))
		draw_circle(p + Vector2(9, -15 + peck), 3, Color("d8483c"))
		draw_circle(p + Vector2(11, -10 + peck), 1.1, Color("222222"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(14, -10 + peck), p + Vector2(20, -8 + peck), p + Vector2(14, -6 + peck)]), Color("eaa23a"))
		draw_line(p + Vector2(-2, 8), p + Vector2(-2, 15), Color("eaa23a"), 2)
		draw_line(p + Vector2(3, 8), p + Vector2(3, 15), Color("eaa23a"), 2)


func _pen() -> void:
	var broken := farm != null and farm.fence_broken
	var wool := 1.35 if farm != null and farm.sheep_woolly else 1.0
	var wood := Color("caa36b")
	_grad_rect(Rect2(575, 290, 135, 100), Color("6c9a48"), Color("628e42"))
	_sheep(Vector2(648, 345), wool)
	for x in [575.0, 620.0, 665.0, 710.0]:
		draw_rect(Rect2(x - 3, 288, 6, 104), wood.darkened(0.2))
		draw_rect(Rect2(x - 4, 286, 8, 4), wood.lightened(0.15))
	for y in [305.0, 345.0]:
		draw_line(Vector2(575, y), Vector2(710, y), wood, 5)
		draw_line(Vector2(575, y - 2), Vector2(710, y - 2), wood.lightened(0.2), 1)
	if broken:
		# The front rail hangs down, open.
		draw_line(Vector2(575, 385), Vector2(600, 410), wood, 5)
		draw_line(Vector2(625, 385), Vector2(710, 385), wood, 5)
		var wander := Vector2(530 - sin(_t * 0.6) * 20.0, 402)
		_sheep(wander, 0.8)
	else:
		draw_line(Vector2(575, 385), Vector2(710, 385), wood, 5)


func _sheep(p: Vector2, s: float) -> void:
	_shadow(p + Vector2(0, 22 * s), 24 * s, 5)
	var c := Color("f6f3ea")
	draw_line(p + Vector2(-10, 12) * s, p + Vector2(-10, 22) * s, Color("3b3633"), 3)
	draw_line(p + Vector2(10, 12) * s, p + Vector2(10, 22) * s, Color("3b3633"), 3)
	for o in [Vector2(-14, 0), Vector2(0, -8), Vector2(14, 0), Vector2(0, 6), Vector2(-7, -4), Vector2(8, -3)]:
		draw_circle(p + o * s + Vector2(0, 2), 11 * s, Color("d9d4c6"))
	for o in [Vector2(-14, 0), Vector2(0, -8), Vector2(14, 0), Vector2(0, 6), Vector2(-7, -4), Vector2(8, -3)]:
		draw_circle(p + o * s, 10.5 * s, c)
	_oval(p + Vector2(23, -4) * s, 7, 8, Color("3b3633"))
	draw_circle(p + Vector2(25, -6) * s, 1.3, Color("ffffff"))


# ------------------------------------------------------------------ the farmer

func _farmer_and_fx() -> void:
	for d in _travel:
		if d["t"] >= 0.0:
			draw_circle(_along(d["path"], d["t"]), d["r"], d["col"])
	_farmer()
	for p in _parts:
		var a: float = clampf(p["life"] / p["max"] * 1.5, 0.0, 1.0)
		draw_circle(p["p"], p["r"], Color(p["col"], a))
	for f in _flyers:
		_crow(f["p"], 1.3)
	for p in _pings:
		var k: float = p["t"] / 1.2
		draw_arc(p["p"] + Vector2(0, -26), 20 + k * 44, 0, TAU, 40, Color(p["col"], 1.0 - k), 4)


func _farmer() -> void:
	var walking: bool = not _job.is_empty() and _job["phase"] == "walk" or (_job.is_empty() and _me.distance_to(HOME) > 2.0 and _idle > 2.0)
	var acting: bool = not _job.is_empty() and _job["phase"] == "act"
	var kind: String = _job["need"]["kind"] if not _job.is_empty() else ""
	var step := sin(_t * 16.0) if walking else 0.0
	var f := _face
	var feet := _me
	var body := feet + Vector2(0, -24 - absf(step) * 2.0)
	_shadow(feet + Vector2(0, 2), 14, 4)
	# Legs and boots.
	draw_line(body + Vector2(-4, 8), feet + Vector2(-4 + step * 4, 0), Color("39527a"), 5)
	draw_line(body + Vector2(4, 8), feet + Vector2(4 - step * 4, 0), Color("39527a"), 5)
	draw_rect(Rect2(feet + Vector2(-8 + step * 4, -2), Vector2(8, 4)), Color("4a3020"))
	draw_rect(Rect2(feet + Vector2(1 - step * 4, -2), Vector2(8, 4)), Color("4a3020"))
	# Shirt and overalls.
	_oval(body, 10, 13, Color("d8564a"))
	draw_rect(Rect2(body + Vector2(-8, -2), Vector2(16, 14)), Color("4a6fa5"))
	draw_line(body + Vector2(-6, -10), body + Vector2(-6, 0), Color("4a6fa5"), 2.5)
	draw_line(body + Vector2(6, -10), body + Vector2(6, 0), Color("4a6fa5"), 2.5)
	# Head and straw hat.
	var head := body + Vector2(0, -19)
	draw_circle(head, 8, Color("f0c9a0"))
	draw_circle(head + Vector2(3 * f, -1), 1.2, Color("3a2a20"))
	_oval(head + Vector2(0, -5), 15, 4, Color("e8c66a"))
	draw_circle(head + Vector2(0, -8), 7, Color("e8c66a"))
	draw_line(head + Vector2(-7, -6), head + Vector2(7, -6), Color("b2452f"), 2)
	# Arm and tool: the job being done, so it's clear what's happening.
	var sw := sin(_job["t"] * 10.0) if acting else 0.0
	var hand := body + Vector2(10 * f, -2 + sw * 3)
	draw_line(body + Vector2(6 * f, -6), hand, Color("d8564a"), 4)
	if acting:
		_tool(kind, hand, f, sw)


func _tool(kind: String, h: Vector2, f: float, sw: float) -> void:
	var wood := Color("8a6338")
	var metal := Color("a9b3bb")
	match kind:
		"water":  # a watering can, tipped, with water pouring
			draw_rect(Rect2(h + Vector2(-4 + 4 * f, -6), Vector2(14, 12)), Color("5b9e4c"))
			draw_line(h + Vector2(8 * f + 3, -2), h + Vector2(20 * f, -8), Color("5b9e4c"), 3)
			for i in 4:
				draw_circle(h + Vector2(22 * f, -2 + i * 6 + fmod(_t * 40.0, 6.0)), 1.8, Color("8fd0f5"))
		"sow":  # a seed bag
			_oval(h + Vector2(4 * f, 2), 7, 9, Color("d9c08a"))
			draw_circle(h + Vector2(12 * f, 8 + fmod(_t * 50.0, 10.0)), 1.6, Color("f0d890"))
		"pick":  # a basket
			draw_colored_polygon(PackedVector2Array([h + Vector2(-8, 0), h + Vector2(8, 0), h + Vector2(6, 10), h + Vector2(-6, 10)]), Color("b7884a"))
			draw_arc(h, 8, PI, TAU, 10, Color("8a6338"), 2)
		"shoo":  # both arms waving, hat in hand
			draw_line(h, h + Vector2(4 * f, -14 + sw * 6), Color("d8564a"), 4)
			_oval(h + Vector2(4 * f, -18 + sw * 6), 9, 3, Color("e8c66a"))
		"feed":  # a scoop of grain
			draw_line(h, h + Vector2(12 * f, -4 + sw * 4), metal, 3)
			_oval(h + Vector2(14 * f, -4 + sw * 4), 6, 4, Color("f0d27a"))
		"milk":  # a pail
			draw_colored_polygon(PackedVector2Array([h + Vector2(-6, 2), h + Vector2(6, 2), h + Vector2(5, 14), h + Vector2(-5, 14)]), metal)
			_oval(h + Vector2(0, 3), 6, 2, Color("ffffff"))
		"weed", "dig":  # a hoe or a spade, swinging down
			var a := -0.6 + sw * 0.6
			var tip := h + Vector2(cos(a) * 26 * f, sin(a) * 26 + 18)
			draw_line(h + Vector2(-4 * f, -14), tip, wood, 3)
			if kind == "dig":
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-5, -2), tip + Vector2(5, -2), tip + Vector2(3, 8), tip + Vector2(-3, 8)]), metal)
			else:
				draw_line(tip, tip + Vector2(-8 * f, 4), metal, 3)
		"mend":  # a hammer, tapping
			var top := h + Vector2(10 * f, -10 + sw * 8)
			draw_line(h, top, wood, 3)
			draw_rect(Rect2(top + Vector2(-5, -4), Vector2(10, 6)), metal)
		"shear":  # shears, snipping
			draw_line(h, h + Vector2(14 * f, -4 + sw * 3), metal, 2.5)
			draw_line(h, h + Vector2(14 * f, 2 - sw * 3), metal, 2.5)


## A bubble over each spot that needs something, with a picture of what's wrong.
func _markers() -> void:
	if farm == null:
		return
	# Needs at the same spot (a thirsty bed with a crow on it) sit side by side.
	var shown: Array = farm.active.filter(func(n): return not n["busy"])
	for n in shown:
		var same: Array = shown.filter(func(o): return spot(o) == spot(n))
		var side := (same.find(n) - (same.size() - 1) / 2.0) * 44.0
		var id: int = n["id"]
		var lit := highlight.has(id)
		var p := spot(n) + Vector2(side, -28 + sin(_t * 3.0 + id) * 3.0)
		var col: Color = n["color"]
		var late: bool = n["late"]
		var r := (19.0 if lit else 16.0) + (sin(_t * 8.0) * 1.5 if late else 0.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-6, r - 3), p + Vector2(6, r - 3), p + Vector2(0, r + 9)]), col)
		draw_circle(p, r + 3, Color("fbfaf6") if not late else Color("ec6f5e"))
		draw_circle(p, r, col)
		Icons.draw(self, n["kind"], p, r * 1.15, Color("1b1d20"))
		if lit:
			draw_arc(p, r + 8 + sin(_t * 6.0) * 2.0, 0, TAU, 32, Color(col, 0.8), 3)


## While a job is done: the word used, and how good it was, over the spot.
func _action_label() -> void:
	if _job.is_empty() or _job["phase"] != "act":
		return
	var n: Dictionary = _job["need"]
	var a := clampf(_job["t"] / 0.15, 0.0, 1.0) * clampf((1.05 - _job["t"]) / 0.2, 0.0, 1.0)
	var word: String = n["word"]
	var tier: int = n["tier"]
	var at := spot(n) + Vector2(0, -50 - _job["t"] * 14.0)
	var fs := 34
	var w := _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var col: Color = Words.TIER_COLORS[tier]
	at.x = clampf(at.x, w / 2.0 + 10, W - w / 2.0 - 10)
	draw_string_outline(_font, at + Vector2(-w / 2.0, 0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.07, 0.07, 0.09, a))
	draw_string(_font, at + Vector2(-w / 2.0, 0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, a))
	var label: String = "+%d  %s" % [tier, Words.TIER_NAMES[tier]]
	var lw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var row := at + Vector2(-(lw + 54) / 2.0, 22)
	draw_string_outline(_font, row, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(0.07, 0.07, 0.09, a))
	draw_string(_font, row, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(col, a))
	Icons.leaves(self, tier, row + Vector2(lw + 8, -5), 12.0, Color(col, a), Color(0.25, 0.28, 0.25, a))
