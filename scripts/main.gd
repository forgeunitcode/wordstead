extends Control

## Wordstead: the farm on top, what it needs under it, then your word bank and the letters.
##
## Swipe farm words in the letters and they go into your word bank. Tap a bank word and the
## needs it fits light up; tap one to use it, and the farmer goes and does it. Some words are
## better than others (SOAK beats WATER): the points they earn fly up to the counter in red,
## yellow or green. The letters always hold a word for every waiting need, and also hide words
## for jobs that haven't come up yet, so it pays to keep looking and to save good words.

const COLS := 8
const ROWS := 8
const HUD_H := 68.0
const NEEDS_H := 220.0  ## room for two rows of need cards
const NEEDS_H_SMALL := 112.0  ## days with at most two needs at once
const BANK_H := 132.0
## Empty space beside and under the letters, so a swipe that runs to the edge stays in the
## game instead of setting off the phone's own edge gestures.
const GRID_EDGE := 52.0  ## about 26 screen pixels on a phone (the game is laid out 720 wide)

const BG := Color("111317")
const SURFACE := Color("181b21")
const RAISED := Color("20242b")
const LINE := Color("2b3038")
const INK := Color("e7eae6")
const MUTED := Color("8d958c")
const ACCENT := Color("8fc283")
const GREEN := Color("5b9e4c")

## The difficulties. How long the day and the cards last is in Farm.PACE.
const DIFFICULTY := {
	"easy": {"name": "Easy", "bank": 6,
		"about": "A long, gentle day. Cards show the words to find."},
	"normal": {"name": "Normal", "bank": 6,
		"about": "You'll notice the sun. Cards hint a first letter if you're slow."},
	"hard": {"name": "Hard", "bank": 4,
		"about": "A short day and impatient cards. No hints, a bank of four, words every way."},
}

var data := {}
var farm: Farm
var board: Board
var playing := false

var farm_view: FarmView
var needs_bar: NeedsBar
var bank: BankView
var grid: GridView
var score: ScoreView
var clock: SunClock
var levels: LevelSelect
var sfx: Sfx
var music: Music
var hud: Control
var day_label: Label
var count_label: Label
var toast: Label
var title: TitleScreen
var overlay: Control  ## whichever card is over the game, if any
var _toast_t := 0.0
var _stuck_t := 0.0  ## how long the bank has been full of words that fit nothing
const STUCK_HINT_AFTER := 4.0


func _ready() -> void:
	theme = _make_theme()
	data = Save.load_data()
	RenderingServer.set_default_clear_color(BG)

	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	farm_view = FarmView.new()
	farm_view.action_done.connect(_on_action_done)
	add_child(farm_view)
	needs_bar = NeedsBar.new()
	needs_bar.tapped.connect(_on_need_tapped)
	needs_bar.words_in_letters = _hidden_for
	add_child(needs_bar)
	bank = BankView.new()
	bank.tapped.connect(_on_bank_tapped)
	add_child(bank)
	grid = GridView.new()
	grid.picked.connect(_on_picked)
	grid.touched.connect(func(): sfx.play("tick"))
	add_child(grid)
	_build_hud()

	toast = Label.new()
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.add_theme_font_size_override("font_size", 22)
	toast.add_theme_color_override("font_color", INK)
	toast.add_theme_color_override("font_outline_color", BG)
	toast.add_theme_constant_override("outline_size", 8)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.modulate.a = 0.0
	add_child(toast)

	sfx = Sfx.new()
	sfx.enabled = bool(data["sound"])
	add_child(sfx)
	music = Music.new()
	add_child(music)
	music.level = float(data["music"])
	music.play_for("farm")
	grid.look = data["letters"]

	resized.connect(_layout)
	_new_day(int(data["day"]), false)
	_layout()
	_show_title()


func _process(delta: float) -> void:
	if playing and overlay == null and farm:
		farm.tick(delta)
		count_label.text = "%d of %d done" % [farm.done, farm.goal]
		_watch_for_stuck(delta)
	if _toast_t > 0.0:
		_toast_t -= delta
		toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)


## A full bank where nothing fits a waiting card can feel like a dead end, though the letters
## always hold a word for every card. So the bank says a new word will swap one out, and after
## a few seconds the letters show where to look: the whole word on Easy, its first letter on
## Normal, nothing on Hard (which promises no hints).
func _watch_for_stuck(delta: float) -> void:
	var waiting: Array = farm.active.filter(func(n): return not n["busy"])
	var stuck := not waiting.is_empty() and bank.words.size() >= bank.capacity \
		and bank.words.all(func(w): return farm.fits(w).is_empty())
	bank.stuck = stuck
	_stuck_t = _stuck_t + delta if stuck else 0.0
	var cells: Array = []
	if stuck and _stuck_t > STUCK_HINT_AFTER and data["difficulty"] != "hard":
		var hidden := _hidden_for(waiting[0]["kind"])
		if not hidden.is_empty() and board.placed.has(hidden[0]):
			var line: Array = board.placed[hidden[0]]
			cells = line.duplicate() if data["difficulty"] == "easy" else [line[0]]
	grid.hint_cells = cells


func _notification(what: int) -> void:
	# Switching away from the game pauses it, so needs don't go late while you're gone.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if playing and overlay == null and title == null and levels == null:
			_show_pause()


# ---------------------------------------------------------------- layout

func _layout() -> void:
	var w := size.x
	var h := size.y
	var top := 8.0
	var needs_h := NEEDS_H if farm == null or farm.max_active > 2 else NEEDS_H_SMALL
	hud.position = Vector2(16, top)
	hud.size = Vector2(w - 32, HUD_H)
	var avail := h - top - HUD_H - needs_h - BANK_H - 48.0
	var grid_h := minf(w - 2.0 * GRID_EDGE, avail * 0.6)
	var farm_h := clampf(avail - grid_h, 280.0, w * 0.62)
	farm_view.position = Vector2(0, top + HUD_H + 4)
	farm_view.size = Vector2(w, farm_h)
	needs_bar.position = Vector2(16, farm_view.position.y + farm_h + 10)
	needs_bar.size = Vector2(w - 32, needs_h)
	bank.position = Vector2(12, needs_bar.position.y + needs_h + 8)
	bank.size = Vector2(w - 24, BANK_H - 8)
	grid.position = Vector2(GRID_EDGE, bank.position.y + BANK_H + 4)
	grid.size = Vector2(w - 2.0 * GRID_EDGE, h - grid.position.y - GRID_EDGE)
	toast.position = Vector2(24, farm_view.position.y + farm_h - 56)
	toast.size = Vector2(w - 48, 40)
	score.position = Vector2(hud.position.x + 138, top)
	clock.position = Vector2(score.position.x + score.size.x + 10, top + 4)


func _build_hud() -> void:
	hud = Control.new()
	add_child(hud)
	day_label = Label.new()
	day_label.add_theme_font_size_override("font_size", 28)
	day_label.position = Vector2(0, 0)
	hud.add_child(day_label)
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 18)
	count_label.add_theme_color_override("font_color", MUTED)
	count_label.position = Vector2(0, 36)
	hud.add_child(count_label)
	var pause := _button("Pause", false)
	pause.custom_minimum_size = Vector2(96, 52)
	pause.add_theme_font_size_override("font_size", 20)
	pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause.position = Vector2(-96, 6)
	pause.pressed.connect(func(): if playing: _show_pause())
	hud.add_child(pause)
	# The points counter sits in the middle, outside the HUD box so points can fly onto it.
	score = ScoreView.new()
	score.size = Vector2(232, 66)
	add_child(score)
	clock = SunClock.new()
	clock.size = Vector2(150, 60)
	add_child(clock)


# ---------------------------------------------------------------- the day

func _diff() -> Dictionary:
	return DIFFICULTY[data["difficulty"]]


func _new_day(n: int, start: bool) -> void:
	farm = Farm.new(n, 0, data["difficulty"])
	farm.max_len = COLS
	board = Board.new(COLS, ROWS)
	farm.need_added.connect(func(_n): sfx.play("new"); _stock())
	farm.need_resolved.connect(_on_need_resolved)
	farm.need_late.connect(_on_need_late)
	farm.day_finished.connect(_on_day_finished)
	farm_view.set_farm(farm)
	needs_bar.farm = farm
	needs_bar.difficulty = data["difficulty"]
	bank.clear()
	bank.stuck = false
	grid.hint_cells = []
	_stuck_t = 0.0
	bank.capacity = int(_diff()["bank"])
	bank.day = n
	score.score = 0
	score.goal = farm.goal
	clock.farm = farm
	clock.calm = data["difficulty"] == "easy"
	_select("")
	grid.set_board(board)
	day_label.text = "Day %d" % n
	count_label.text = "%d of %d done" % [0, farm.goal]
	playing = start
	_layout()
	_stock()
	grid.flip(_all_cells(), 0.1)


func _dirs() -> Array[Vector2i]:
	if data["difficulty"] == "hard":
		return Board.ALL_DIRS
	return Board.dirs_for_day(farm.day)


func _all_cells() -> Array:
	var out: Array = []
	for y in ROWS:
		for x in COLS:
			out.append(Vector2i(x, y))
	return out


## The words hidden in the letters now that do `kind`, plainest first.
func _hidden_for(kind: String) -> Array:
	var out: Array = []
	if board == null:
		return out
	for w in board.placed:
		if Words.tier(w, kind) > 0:
			out.append(w)
	out.sort_custom(func(a, b): return Words.tier(a, kind) < Words.tier(b, kind))
	return out


## Keeps the letters stocked. Every waiting need always has a word hidden in the letters that
## does it (whatever is in the bank), so any word a card suggests can be found. On top of that,
## a few more: better words for today's needs, and words for jobs that haven't come up yet.
func _stock() -> void:
	var changed: Array = []
	var day_words := Words.for_day(farm.day, COLS)
	var must: Array = []
	for n in farm.active:
		if n["busy"]:
			continue
		var have := _hidden_for(n["kind"])
		if not have.is_empty():
			must.append(have[0])
			continue
		var options: Array = Words.for_kind(n["kind"], COLS).filter(func(w): return day_words.has(w))
		if options.is_empty():
			options = Words.for_kind(n["kind"], COLS)
		var fresh: Array = options.filter(func(w): return not bank.words.has(w))
		if not fresh.is_empty():
			options = fresh
		# Mostly a plain word: the better ones are for finding among the extras.
		var w: String = options[0] if randf() < 0.65 or options.size() == 1 else options[randi_range(1, options.size() - 1)]
		must.append(w)
		var c = board.place(w, _dirs())
		if c == null:
			c = _reshuffle(must)
		changed.append_array(c)
	# Extras, up to a few more hidden words than there are needs.
	var want := mini(farm.active.size() + (2 if farm.day == 1 else 3), 7)
	var tries := 0
	while board.placed.size() < want and tries < 12:
		tries += 1
		var pool: Array = []
		if randf() < 0.6:
			for n in farm.active:
				for w in Words.for_kind(n["kind"], COLS):
					if Words.tier(w, n["kind"]) >= 2:
						pool.append(w)
		if pool.is_empty():
			pool = day_words
		pool = pool.filter(func(w): return day_words.has(w) and not bank.words.has(w) and not board.placed.has(w))
		if pool.is_empty():
			break
		var c = board.place(pool[randi_range(0, pool.size() - 1)], _dirs())
		if c != null:
			changed.append_array(c)
	grid.flip(changed)


## New letters everywhere. Everything hidden is hidden again if it fits; if not, at least the
## words the cards need.
func _reshuffle(must: Array) -> Array:
	_show_toast("Fresh letters!")
	var keep: Array = board.placed.keys()
	for w in must:
		if not keep.has(w):
			keep.append(w)
	var cells := board.reshuffle(keep, _dirs())
	for w in must:
		if not board.placed.has(w):
			return board.reshuffle(must, _dirs())
	return cells


## A swipe in the letters.
func _on_picked(cells: Array) -> void:
	if not playing or overlay != null:
		return
	var word := board.read(cells)
	var back := ""
	for ch in word:
		back = ch + back
	var found := word if Words.known(word) else (back if Words.known(back) else "")
	if found == "":
		if cells.size() >= 3:
			sfx.play("no")
			grid.shake()
		return
	grid.glow(cells, Color("f2b84b"))
	get_tree().create_timer(0.5).timeout.connect(func():
		var changed := board.remove(found)
		changed.append_array(board.refill(cells))
		grid.flip(changed)
		_stock())
	if bank.words.has(found):
		_show_toast("%s is already in your bank" % found)
		sfx.play("tick")
		return
	sfx.play("found")
	# A full bank lets go of a word no card wants before one that a card does.
	var dropped := bank.add(found, func(w): return not farm.fits(w).is_empty())
	bank.arriving[found] = true
	var from: Vector2 = grid.position + (grid._center(cells[0]) + grid._center(cells[cells.size() - 1])) / 2.0
	_fly(found, Color("f4ead0"), from, bank.slot_center(found), 34, func():
		bank.arriving.erase(found)
		bank.landed(found))
	if dropped != "":
		_show_toast("Bank full: %s made room for %s" % [dropped, found])
	elif farm.fits(found).is_empty():
		_show_toast("%s saved for later" % found)


## Tap a bank word to pick it up (tap again to put it down).
func _on_bank_tapped(word: String) -> void:
	if not playing or overlay != null:
		return
	sfx.play("tick")
	if bank.selected == word:
		_select("")
		return
	_select(word)
	if farm.fits(word).is_empty():
		_show_toast("Nothing needs %s yet. Keep it for later." % word)


func _select(word: String) -> void:
	bank.selected = word
	bank.hint_kind = ""
	needs_bar.selected = word
	var lit := {}
	if word != "":
		for f in farm.fits(word):
			lit[f[0]["id"]] = f[1]
	farm_view.highlight = lit


## Tap a need card: with a word picked up, use it there; without, see which bank words fit.
func _on_need_tapped(n: Dictionary) -> void:
	if not playing or overlay != null or n["busy"]:
		return
	farm_view.ping(n)
	var word := bank.selected
	if word == "":
		bank.hint_kind = n["kind"]
		var fit := bank.words.filter(func(w): return Words.tier(w, n["kind"]) > 0)
		if fit.size() == 1:
			_show_toast("Tap %s, then this card" % fit[0])
		elif fit.size() > 1:
			_show_toast("Your bank words that fit are lit up")
		else:
			_show_toast("Find a word for this in the letters")
		sfx.play("tick")
		return
	var t := farm.start(n, word)
	if t == 0:
		_show_toast("%s won't help with that" % word)
		sfx.play("no")
		return
	bank.take(word)
	_select("")
	sfx.play("found")
	farm_view.play(n)


## The farmer has done the job.
func _on_action_done(n: Dictionary) -> void:
	if farm and farm.active.has(n):
		farm.finish(n)
		_select(bank.selected)  # what the picked-up word fits may have changed


## Points fly from the job to the counter, coloured by how good the word was.
func _on_need_resolved(n: Dictionary) -> void:
	var t: int = n["tier"]
	if t == 3:
		sfx.play("day")
	data["words"] = int(data["words"]) + 1
	var col: Color = Words.TIER_COLORS[t]
	_fly("+%d" % t, col, farm_view.screen_point(n), score.target(), 46, func():
		score.score = farm.points - farm.late
		score.bump(col))
	_stock()


func _on_need_late(n: Dictionary) -> void:
	sfx.play("late")
	var col: Color = Words.TIER_COLORS[1]
	_fly("-1", col, farm_view.screen_point(n), score.target(), 40, func():
		score.score = farm.points - farm.late
		score.bump(col))


func _on_day_finished(r: Dictionary) -> void:
	playing = false
	_select("")
	r["new_best"] = Save.record(data, data["difficulty"], r)
	# A sprout or better opens the next day.
	r["opened"] = int(r["grade"]) >= 1 and int(data["day"]) <= int(r["day"])
	if int(r["grade"]) >= 1:
		data["day"] = maxi(int(data["day"]), int(r["day"]) + 1)
	Save.store(data)
	# Counts toward community goals when played from the Vapor launcher; silent otherwise.
	Vapor.track("level_completed", {"level": "farm", "result": "win" if int(r["grade"]) >= 1 else "lose"})
	Vapor.track("counter_add", {"counter": "words_found", "amount": clampi(int(r["met"]), 1, 1000)})
	if r["sunset"]:
		_show_toast("The sun has set")
	get_tree().create_timer(1.6).timeout.connect(func():
		sfx.play("day")
		_show_day_end(r))


func _show_toast(text: String) -> void:
	toast.text = text
	_toast_t = 2.4
	toast.modulate.a = 1.0


## A word or a score that pops up at `from` and flies to `to`, then calls `then`.
func _fly(text: String, col: Color, from: Vector2, to: Vector2, font_size: int, then: Callable) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", BG)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.reset_size()
	var half := l.size / 2.0
	l.pivot_offset = half
	l.position = from - half
	var tw := create_tween()
	tw.tween_property(l, "position", from - half + Vector2(0, -24), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position", to - half, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "scale", Vector2(0.7, 0.7), 0.45)
	tw.tween_callback(func():
		l.queue_free()
		then.call())


# ---------------------------------------------------------------- screens

func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null


## A dimmed screen with a centred card. Returns the card's column to fill.
func _overlay(dim := 0.78) -> VBoxContainer:
	_close_overlay()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(BG, dim)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(size.x - 48, 600), 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = SURFACE
	sb.border_color = LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(20)
	sb.set_content_margin_all(32)
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	return col


func _show_title() -> void:
	playing = false
	_close_overlay()
	_close_levels()
	if title:
		title.queue_free()
	title = TitleScreen.new()
	add_child(title)
	var m := title.menu

	var day: int = data["day"]
	# Continue, as a card: where you are, on what difficulty, and how complete the farm is.
	var diff: String = data["difficulty"]
	var play := ContinueCard.new()
	play.homestead = "The Farm"
	play.day = day
	play.difficulty = diff
	play.percent = ContinueCard.completion(data, diff)
	play.first_time = day == 1 and Save.grade(data, diff, 1) < 0
	play.pressed.connect(func(): _start(int(data["day"])))
	m.add_child(play)
	var choose := _button("Select level", false)
	choose.pressed.connect(_show_levels)
	m.add_child(choose)
	var help := _button("How to play", false)
	help.pressed.connect(func(): _show_help(false))
	m.add_child(help)
	var settings := _button("Settings", false)
	settings.pressed.connect(func(): _show_settings(_close_overlay))
	m.add_child(settings)
	var blooms := Save.blooms(data)
	var note := "Your progress stays on this device."
	if blooms > 0:
		note = "%d %s in full bloom. %s" % [blooms, "day" if blooms == 1 else "days", note]
	m.add_child(_label(note, 17, MUTED, true))


func _show_levels() -> void:
	playing = false
	_close_overlay()
	_close_levels()
	levels = LevelSelect.new()
	levels.main = self
	levels.day_chosen.connect(_start)
	levels.back.connect(_show_title)
	add_child(levels)


func _close_levels() -> void:
	if levels:
		levels.queue_free()
		levels = null


## Starts a day, showing how to play first if it's never been seen.
func _start(day: int) -> void:
	if not data["seen_help"]:
		_show_help(true, day)
		return
	_close_overlay()
	_close_levels()
	if title:
		title.queue_free()
		title = null
	_new_day(day, true)
	_show_toast("Day %d: %d jobs before sunset" % [farm.day, farm.goal])


## How to play: three steps, each with a picture of what it looks like in the game, then how
## words earn points and what points grow. Scrolls if the screen is short.
func _show_help(then_start: bool, day := 1) -> void:
	var col := _overlay(0.92)
	col.add_child(_label("How to play", 32, INK, true))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var steps := [
		["1", "Something happens on the farm, and a card says what it is.", "card"],
		["2", "Swipe farm words in the letters. They land in your word bank.", "swipe"],
		["3", "Tap a bank word, then the card it fits. The farmer does the job.", "use"],
	]
	for s in steps:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var n := _label(s[0], 22, BG)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.custom_minimum_size = Vector2(36, 36)
		var dot := StyleBoxFlat.new()
		dot.bg_color = ACCENT
		dot.set_corner_radius_all(18)
		n.add_theme_stylebox_override("normal", dot)
		n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(n)
		var t := _label(s[1], 21, INK, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		body.add_child(row)
		var art := HelpArt.new()
		art.scene = s[2]
		body.add_child(art)
		body.add_child(_gap(8))
	body.add_child(_small_heading("BETTER WORDS EARN MORE"))
	var tiers := HelpArt.new()
	tiers.scene = "tiers"
	body.add_child(tiers)
	body.add_child(_small_heading("POINTS GROW YOUR SUNFLOWER"))
	var grow := HelpArt.new()
	grow.scene = "grow"
	body.add_child(grow)
	body.add_child(_label("The letters always hold a word for every card. The day ends at sunset and you keep what you've grown; cards left too long go late and cost a point.", 18, MUTED, true))

	var ok := _button("Let’s farm" if then_start else "Got it", true)
	ok.pressed.connect(func():
		data["seen_help"] = true
		Save.store(data)
		if then_start:
			_start(day)
		else:
			_close_overlay())
	col.add_child(ok)
	# As tall as the steps need, but never taller than the screen leaves room for.
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, size.y - 300.0)


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _show_pause() -> void:
	var col := _overlay()
	col.add_child(_label("Paused", 32, INK, true))
	col.add_child(_label("The farm waits while you're away.", 20, MUTED, true))
	var resume := _button("Keep going", true)
	resume.pressed.connect(_close_overlay)
	col.add_child(resume)
	var help := _button("How to play", false)
	help.pressed.connect(func(): _show_help(false))
	col.add_child(help)
	var settings := _button("Settings", false)
	settings.pressed.connect(func(): _show_settings(_show_pause))
	col.add_child(settings)
	var menu := _button("Back to the title screen", false)
	menu.pressed.connect(func():
		_new_day(int(data["day"]), false)
		_show_title())
	col.add_child(menu)
	col.add_child(_label("Going back starts this day over.", 17, MUTED, true))


func _show_settings(back: Callable) -> void:
	var col := _overlay(0.88)
	col.add_child(_label("Settings", 32, INK, true))

	col.add_child(_small_heading("MUSIC"))
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 14)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(data["music"])
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(0, 48)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mrow.add_child(slider)
	var pct := _label("", 20, MUTED)
	pct.custom_minimum_size = Vector2(56, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mrow.add_child(pct)
	var show_pct := func(v: float): pct.text = "Off" if v <= 0.0 else "%d%%" % roundi(v * 100.0)
	show_pct.call(slider.value)
	slider.value_changed.connect(func(v):
		data["music"] = v
		music.level = v
		show_pct.call(v))
	slider.drag_ended.connect(func(_changed): Save.store(data))
	col.add_child(mrow)

	var sound := CheckButton.new()
	sound.text = "Sound effects"
	sound.focus_mode = Control.FOCUS_NONE
	sound.button_pressed = bool(data["sound"])
	sound.toggled.connect(func(on):
		data["sound"] = on
		sfx.enabled = on
		if on:
			sfx.play("tick")
		Save.store(data))
	col.add_child(sound)

	col.add_child(_small_heading("LETTERS"))
	var preview := LettersPreview.new()
	preview.look = data["letters"]
	var looks := HBoxContainer.new()
	looks.add_theme_constant_override("separation", 10)
	var picks := {}
	for look in ["dark", "light"]:
		var b := _button("Dark" if look == "dark" else "Light", look == data["letters"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 56)
		picks[look] = b
		looks.add_child(b)
	for look in picks:
		picks[look].pressed.connect(func():
			data["letters"] = look
			grid.look = look
			preview.look = look
			for other in picks:
				_style(picks[other], other == look)
			Save.store(data))
	col.add_child(looks)
	col.add_child(preview)

	var done := _button("Done", true)
	done.pressed.connect(func():
		Save.store(data)
		back.call())
	col.add_child(done)


## Four letter tiles in the chosen look, under the Dark / Light buttons.
class LettersPreview extends Control:
	var look := "dark":
		set(v):
			look = v
			queue_redraw()

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 84)

	func _draw() -> void:
		var lk: Dictionary = GridView.LOOKS[look]
		var font := ThemeDB.fallback_font
		var t := 72.0
		var word := "FARM"
		var x0 := (size.x - word.length() * (t + 6) + 6) / 2.0
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(int(t * 0.18))
		box.border_color = lk["edge"]
		box.set_border_width_all(1)
		box.bg_color = lk["tile"]
		for i in word.length():
			var r := Rect2(x0 + i * (t + 6), (size.y - t) / 2.0, t, t)
			draw_style_box(box, r)
			var fs := int(t * 0.52)
			var w := font.get_string_size(word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, r.get_center() + Vector2(-w / 2.0, fs * 0.36), word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, lk["ink"])


## The end of a day, read at a glance: the sunflower beside the points, then a picture for
## each kind of job done, the best words as tiles, and what to do next.
func _show_day_end(r: Dictionary) -> void:
	var col := _overlay(0.6)
	col.add_theme_constant_override("separation", 14)
	var g := int(r["grade"])
	var score_now := int(r["points"]) - int(r["late"])
	col.add_child(_label("The sun has set" if r["sunset"] else "Day %d done before sunset!" % r["day"], 30, INK, true))

	# The sunflower, and beside it what it grew from.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	var flower := GrowingFlower.new()
	flower.target = g
	flower.custom_minimum_size = Vector2(118, 150)
	flower.flower_size = 132.0
	top.add_child(flower)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 0)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_col: Color = Color("f6c33b") if g == 3 else (INK if g > 0 else MUTED)
	stats.add_child(_label(Sunflower.NAMES[g], 24, name_col))
	var pts := _label(str(score_now), 56, Words.TIER_COLORS[3] if score_now > 0 else MUTED)
	stats.add_child(pts)
	stats.add_child(_label("points", 17, MUTED))
	stats.add_child(_label("%d of %d jobs" % [r["met"], r["goal"]], 19, INK))
	if int(r["late"]) > 0:
		stats.add_child(_label("%d late  −%d" % [r["late"], r["late"]], 17, Words.TIER_COLORS[1]))
	if r["new_best"] and g > 0:
		stats.add_child(_label("New best!", 17, ACCENT))
	top.add_child(stats)
	col.add_child(top)

	# A picture for each kind of job done today, with how many.
	var jobs: Dictionary = r.get("jobs", {})
	if not jobs.is_empty():
		col.add_child(_small_heading("JOBS DONE"))
		var chips := HFlowContainer.new()
		chips.alignment = FlowContainer.ALIGNMENT_CENTER
		chips.add_theme_constant_override("h_separation", 8)
		chips.add_theme_constant_override("v_separation", 6)
		for kind in Farm.KINDS:
			if jobs.has(kind):
				var chip := JobChip.new()
				chip.kind = kind
				chip.count = int(jobs[kind])
				chips.add_child(chip)
		col.add_child(chips)
	var extras: Array = []
	if int(r["harvested"]) > 0:
		extras.append("%d %s harvested" % [r["harvested"], "basket" if int(r["harvested"]) == 1 else "baskets"])
	if int(r["eggs"]) > 0:
		extras.append("%d %s collected" % [r["eggs"], "egg" if int(r["eggs"]) == 1 else "eggs"])
	if not extras.is_empty():
		col.add_child(_label("  ·  ".join(extras), 17, MUTED, true))

	var best: Array = r["best"]
	if not best.is_empty():
		col.add_child(_small_heading("BEST WORDS"))
		var tiles := HFlowContainer.new()
		tiles.alignment = FlowContainer.ALIGNMENT_CENTER
		tiles.add_theme_constant_override("h_separation", 8)
		tiles.add_theme_constant_override("v_separation", 6)
		for w in best:
			tiles.add_child(_word_tile(w))
		col.add_child(tiles)

	# What to do next.
	var next_day := int(r["day"]) + 1
	if g == 0:
		col.add_child(_label("Grow at least a sprout to open Day %d. Any word helps, even a red one." % next_day, 17, Words.TIER_COLORS[2], true))
	elif r["opened"]:
		col.add_child(_label("Day %d is open." % next_day, 18, ACCENT, true))
	elif g < 3:
		col.add_child(_label("Green words grow the sunflower fastest.", 17, Words.TIER_COLORS[3], true))
	if next_day <= int(data["day"]):
		var next := _button("Day %d" % next_day, true)
		next.pressed.connect(func(): _start(next_day))
		col.add_child(next)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var again := _button("Play again", g == 0)
	again.pressed.connect(func():
		_close_overlay()
		_new_day(int(r["day"]), true))
	var choose := _button("Select level", false)
	choose.pressed.connect(func():
		_new_day(int(data["day"]), false)
		_show_levels())
	for b in [again, choose]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 56)
		b.add_theme_font_size_override("font_size", 20)
		row.add_child(b)
	col.add_child(row)


func _small_heading(text: String) -> Label:
	var l := _label(text, 15, MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A best word as a cream tile, like the ones in the word bank.
func _word_tile(word: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f4ead0")
	sb.border_color = Words.TIER_COLORS[3]
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(_label(word, 20, Color("1b1d20")))
	return p


## One kind of job on the end-of-day card: its picture in its colour, and how many were done.
class JobChip extends Control:
	var kind := "water"
	var count := 1

	func _ready() -> void:
		custom_minimum_size = Vector2(56, 70)

	func _draw() -> void:
		var c := Vector2(size.x / 2.0, 24)
		draw_circle(c, 23, Farm.KIND_COLORS[kind])
		Icons.draw(self, kind, c, 30, Color("1b1d20"))
		var font := ThemeDB.fallback_font
		var t := "×%d" % count
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2((size.x - w) / 2.0, 66), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("e7eae6"))


## The sunflower on the end-of-day card, growing up to what you earned.
class GrowingFlower extends Control:
	var target := 0
	var flower_size := 170.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var g := minf(float(target), _t * 1.4)
		Sunflower.draw(self, Vector2(size.x / 2.0, size.y - 10), flower_size, g, sin(_t * 1.5) * 0.25)


# ---------------------------------------------------------------- small UI pieces

func _label(text: String, font_size: int, color: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24)
	_style(b, primary)
	return b


func _style(b: Button, primary: bool) -> void:
	var base := GREEN if primary else RAISED
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = base.lightened(0.08) if state == "hover" else (base.darkened(0.12) if state == "pressed" else base)
		sb.border_color = Color("3f7d3a") if primary else LINE
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(14)
		sb.set_content_margin_all(12)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Color.WHITE if primary else INK)
	b.add_theme_color_override("font_hover_color", Color.WHITE if primary else INK)
	b.add_theme_color_override("font_pressed_color", Color.WHITE if primary else INK)


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "CheckButton", INK)
	t.set_color("font_hover_color", "CheckButton", INK)
	t.set_color("font_pressed_color", "CheckButton", INK)
	t.set_color("font_hover_pressed_color", "CheckButton", INK)
	t.set_font_size("font_size", "CheckButton", 22)
	# The music slider: a thick track, green up to a round knob big enough for a thumb.
	var track := StyleBoxFlat.new()
	track.bg_color = RAISED
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", track)
	var filled := track.duplicate()
	filled.bg_color = GREEN
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var knob := _circle_texture(34, INK)
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", knob)
	return t


func _circle_texture(d: int, col: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var r := d / 2.0
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(col, clampf(r - dist, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
