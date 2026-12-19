extends Node

## A robot plays days fast and checks, all the time, that every waiting card can still be done:
## either a word in the bank fits it, or a word that fits it is hidden (and readable) in the
## letters. It fills the bank with words that fit nothing first, the way a player can.
## Run: godot --path . --audio-driver Dummy --resolution 360x780 res://tools/stuck_check.tscn
## It uses its own save file (user://tools_scratch.json), never the real one.

var problems := 0
var checks := 0


func _ready() -> void:
	Engine.time_scale = 8.0
	# A save file of its own, started fresh, so real progress is never touched.
	Save.path = "user://tools_scratch.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path))
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.data["seen_help"] = true
	for diff in ["easy", "normal", "hard"]:
		for day in [1, 2, 3, 4, 6]:
			main.data["difficulty"] = diff
			main._start(day)
			await _play(main, "%s day %d" % [diff, day])
	print("stuck check: %d checks, %s" % [checks, "no problems" if problems == 0 else "%d PROBLEMS" % problems])
	get_tree().quit(1 if problems else 0)


func _play(main: Control, label: String) -> void:
	var frames := 0
	while main.playing and frames < 4000:
		frames += 1
		await get_tree().process_frame
		if main.overlay != null:
			main._close_overlay()
		_check(main, label)
		if frames % 20 != 0:
			continue
		# Mostly hunt for words; first keep the bank full of words no card wants.
		var hidden: Array = main.board.placed.keys()
		if hidden.is_empty():
			continue
		var useless := hidden.filter(func(w): return main.farm.fits(w).is_empty() and not main.bank.words.has(w))
		var w: String
		if main.bank.words.size() < main.bank.capacity and not useless.is_empty():
			w = useless[0]
		else:
			w = hidden[randi() % hidden.size()]
		main._on_picked(main.board.placed[w])
		# Use a bank word on a card it fits, now and then.
		if frames % 60 == 0:
			for bw in main.bank.words.duplicate():
				var f: Array = main.farm.fits(bw)
				if not f.is_empty():
					main._on_bank_tapped(bw)
					main._on_need_tapped(f[0][0])
					break


func _check(main: Control, label: String) -> void:
	for n in main.farm.active:
		if n["busy"]:
			continue
		checks += 1
		var ok := false
		for w in main.bank.words:
			if Words.tier(w, n["kind"]) > 0:
				ok = true
		for w in main.board.placed:
			if Words.tier(w, n["kind"]) > 0 and main.board.read(main.board.placed[w]) == w:
				ok = true
		if not ok:
			problems += 1
			if problems <= 10:
				print("STUCK %s: card %s, bank %s, hidden %s" % [label, n["kind"], main.bank.words, main.board.placed.keys()])
