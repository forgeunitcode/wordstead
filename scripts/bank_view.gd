class_name BankView
extends Control

## The word bank: words you've found wait here until you use them. Tap one to pick it up;
## the needs it fits light up. Each word shows little pictures of the jobs it can do. Empty
## slots show how much room is left.

signal tapped(word: String)

var capacity := 6
var words: Array = []  ## oldest first
var selected := ""
var hint_kind := ""  ## a need was tapped: words that fit it glow
var stuck := false:  ## the bank is full and nothing in it fits a waiting card
	set(v):
		if v != stuck:
			stuck = v
			queue_redraw()
var day := 1
var _font: Font
var _rects: Array = []  ## [Rect2, word]
var _box := StyleBoxFlat.new()
var arriving := {}  ## words still flying in from the letters: their slot waits empty
var _pop := {}  ## word -> 0..1, a new word bounces in
var _t := 0.0

const TILE := Color("f4ead0")
const TILE_EDGE := Color("c9b98f")
const INK := Color("1b1d20")
const MUTED := Color("8d958c")


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP


func add(word: String, useful := Callable()) -> String:
	## Returns the word that had to go to make room, if any. When the bank is full, the oldest
	## word that `useful` says no card wants goes first; only if every word is wanted does the
	## oldest go.
	var dropped := ""
	if words.size() >= capacity:
		dropped = words[0]
		if useful.is_valid():
			for w in words:
				if not useful.call(w):
					dropped = w
					break
		words.erase(dropped)
		if selected == dropped:
			selected = ""
	words.append(word)
	return dropped


## A found word has flown in: it bounces into its slot.
func landed(word: String) -> void:
	_pop[word] = 1.0


func take(word: String) -> void:
	words.erase(word)
	if selected == word:
		selected = ""


func clear() -> void:
	words.clear()
	selected = ""
	hint_kind = ""


## Where the slot for the next word (or `word`) is, for the found-word animation.
func slot_center(word := "") -> Vector2:
	var i := words.find(word) if word != "" else words.size()
	if i < 0:
		i = mini(words.size(), capacity - 1)
	var r := _slot(i)
	return position + r.get_center()


func _slot(i: int) -> Rect2:
	var top := 34.0
	var gap := 8.0
	var pad := 10.0
	var w := (size.x - pad * 2 - gap * (capacity - 1)) / capacity
	return Rect2(pad + i * (w + gap), top, w, size.y - top - pad)


func _process(delta: float) -> void:
	_t += delta
	for k in _pop.keys():
		_pop[k] -= delta * 2.5
		if _pop[k] <= 0.0:
			_pop.erase(k)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for r in _rects:
			if r[0].grow(4).has_point(event.position):
				tapped.emit(r[1])
				accept_event()
				return


func _draw() -> void:
	_rects.clear()
	# The bank's own panel, so it reads as a place where words are kept.
	_box.bg_color = Color("1f241c")
	_box.border_color = Color("3c4a33")
	_box.set_border_width_all(2)
	_box.set_corner_radius_all(16)
	_box.shadow_size = 0
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	draw_string(_font, Vector2(14, 25), "YOUR WORD BANK", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("b9c9a8"))
	var help := "Tap a word, then a card" if not words.is_empty() else "Words you find land here"
	var help_col := MUTED
	if selected != "":
		help = "Now tap a lit card"
	elif stuck:
		help = "None fit yet: a new word swaps one out"
		help_col = Color("f2c14b")
	var hw := _font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(_font, Vector2(size.x - hw - 14, 24), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, help_col)

	for i in capacity:
		var r := _slot(i)
		if i >= words.size() or arriving.has(words[i]):
			# Empty slot: a faint outline.
			_box.bg_color = Color(0, 0, 0, 0.18)
			_box.border_color = Color("3c4a33")
			_box.set_border_width_all(1)
			_box.set_corner_radius_all(12)
			draw_style_box(_box, r)
			if i < words.size():
				_rects.append([r, words[i]])
			continue
		var word: String = words[i]
		var pop: float = clampf(_pop.get(word, 0.0), 0.0, 1.0)
		var sel := word == selected
		var wanted := hint_kind != "" and Words.tier(word, hint_kind) > 0
		var lift := sin(pop * PI) * 10.0 + (8.0 if sel else 0.0)
		r.position.y -= lift
		_rects.append([r, word])
		# Tile, with a darker lip underneath like the letter tiles.
		_box.set_corner_radius_all(12)
		_box.border_color = TILE_EDGE
		_box.set_border_width_all(0)
		_box.bg_color = TILE_EDGE.darkened(0.25)
		draw_style_box(_box, Rect2(r.position + Vector2(0, 4), r.size))
		_box.bg_color = TILE.lerp(Color.WHITE, pop * 0.6)
		if sel or wanted:
			var glow: Color = Color("7fd067") if sel else Color("f2c14b")
			_box.border_color = glow
			_box.set_border_width_all(4)
		draw_style_box(_box, r)
		if sel:
			draw_arc(r.get_center(), r.size.x * 0.62 + sin(_t * 6.0) * 2.0, 0, TAU, 40, Color(Color("7fd067"), 0.35), 3)
		var fs := 24 if word.length() <= 4 else (21 if word.length() <= 5 else (18 if word.length() <= 6 else 15))
		var tw := _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, Vector2(r.position.x + (r.size.x - tw) / 2.0, r.position.y + r.size.y * 0.45), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
		# Little pictures of the jobs this word does (only ones that happen by today).
		var kinds: Array = []
		for k in Words.VOCAB[word]:
			if Words.KIND_FROM.get(k, 99) <= day:
				kinds.append(k)
		var iw := minf(22.0, (r.size.x - 8) / maxf(1, kinds.size()) - 3)
		var x0 := r.position.x + (r.size.x - kinds.size() * (iw + 3)) / 2.0 + iw / 2.0
		for j in kinds.size():
			var c := Vector2(x0 + j * (iw + 3), r.position.y + r.size.y * 0.74)
			draw_circle(c, iw / 2.0 + 1, Color("1b1d20", 0.25))
			draw_circle(c, iw / 2.0, Farm.KIND_COLORS[kinds[j]])
			Icons.draw(self, kinds[j], c, iw * 0.78, Color("1b1d20"))
