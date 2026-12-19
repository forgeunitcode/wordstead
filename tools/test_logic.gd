extends SceneTree

## Headless checks for the board and the farm: godot --headless -s res://tools/test_logic.gd

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)

func _init() -> void:
	# Board: placed words can always be read where they were put, and stay readable as
	# other words come and go.
	for seed_value in range(1, 60):
		var b := Board.new(8, 8, seed_value)
		var dirs := Board.dirs_for_day(1 + seed_value % 5)
		var words := ["WATER", "SHOO", "HARVEST", "FEED", "MEND"]
		for w in words:
			var r = b.place(w, dirs)
			if r == null:
				b.reshuffle(b.placed.keys() + [w], dirs)
		for w in words:
			check(b.placed.has(w), "seed %d: %s placed" % [seed_value, w])
			if b.placed.has(w):
				check(b.read(b.placed[w]) == w, "seed %d: %s reads back" % [seed_value, w])
		b.remove("WATER")
		for w in ["SHOO", "HARVEST", "FEED", "MEND"]:
			check(b.read(b.placed[w]) == w, "seed %d: %s survives removal of WATER" % [seed_value, w])
	# Swipes snap to straight lines and stay inside the grid.
	var g := Board.new(8, 8, 7)
	check(g.line(Vector2i(0, 0), Vector2i(3, 0)).size() == 4, "line right")
	check(g.line(Vector2i(0, 0), Vector2i(3, 2)) == [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3)], "line snaps to diagonal")
	check(g.line(Vector2i(6, 6), Vector2i(9, 9)).size() == 2, "line clipped at edge")

	# Words: every word fits the grid, and every kind of need has a plain and a best word.
	for w in Words.VOCAB:
		check(w.length() <= 8, "%s fits the grid" % w)
	for kind in Farm.KINDS:
		var ws := Words.for_kind(kind, 8)
		check(not ws.is_empty() and Words.tier(ws[0], kind) == 1, "%s has a plain word" % kind)
		check(Words.tier(ws[ws.size() - 1], kind) == 3, "%s has a best word" % kind)
	check(Words.tier("SOAK", "water") > Words.tier("WATER", "water"), "SOAK beats WATER")
	check(Words.tier("SOAK", "feed") == 0, "SOAK does not feed hens")

	# Farm: a whole day plays through when needs are answered, with plain or best words.
	for d in range(1, 8):
		for best in [false, true]:
			var f := Farm.new(d, 100 + d, "normal")
			var finished := [false]
			f.day_finished.connect(func(_r): finished[0] = true)
			var t := 0.0
			while not finished[0] and t < 600.0:
				f.tick(0.25)
				t += 0.25
				var kinds := {}
				for n in f.active:
					check(not kinds.has(n["kind"]), "day %d: two %s needs at once" % [d, n["kind"]])
					kinds[n["kind"]] = true
				if not f.active.is_empty() and fmod(t, 3.0) < 0.25:
					var n: Dictionary = f.active[0]
					var ws := Words.for_kind(n["kind"], 8)
					var w: String = ws[ws.size() - 1] if best else ws[0]
					check(f.start(n, w) > 0, "day %d: %s answers %s" % [d, w, n["kind"]])
					check(f.start(n, w) == 0, "a need can only be started once")
					f.tick(1.0)  # the farmer walks over
					f.finish(n)
			check(finished[0], "day %d finishes (t=%.0f, met %d/%d)" % [d, t, f.done, f.goal])
			check(f.done == f.goal, "day %d meets exactly its goal" % d)
			if best:
				check(f.grade() == 3, "day %d: best words on time grow a full bloom (got %d)" % [d, f.grade()])
			check(not f.sunset, "day %d: done before sunset" % d)
	# Ignoring needs makes them late; they still wait, until the sun sets and the day ends.
	var slow := Farm.new(1, 5, "normal")
	var ended := [false]
	slow.day_finished.connect(func(_r): ended[0] = true)
	for i in 300:
		slow.tick(0.25)
	check(slow.late > 0 and not slow.finished, "late needs wait")
	for i in 400:
		slow.tick(0.25)
	check(slow.finished and slow.sunset and ended[0], "the day ends at sunset")
	check(slow.grade() == 0, "nothing done grows nothing")
	# A job the farmer is already doing at sunset still counts.
	var late_job := Farm.new(1, 9, "normal")
	while late_job.active.is_empty():
		late_job.tick(0.25)
	var job: Dictionary = late_job.active[0]
	late_job.start(job, Words.for_kind(job["kind"], 8)[0])
	late_job.tick(late_job.time_left + 1.0)
	check(late_job.done == 1, "a job under way at sunset counts")
	# The end-of-day card counts each kind of job done, and the counts add up to the jobs done.
	var counted := late_job.result()["jobs"] as Dictionary
	check(counted.get(job["kind"], 0) == 1, "the day's result counts the job by its kind")
	var total := 0
	for k in counted:
		total += int(counted[k])
	check(total == late_job.done, "job counts add up to the jobs done")
	# A full bank lets go of a word no card wants before one a card does; if every word is
	# wanted, the oldest goes.
	var bank := BankView.new()
	bank.capacity = 3
	for w in ["SOAK", "MEND", "SHEAR"]:
		bank.add(w)
	check(bank.add("FEED", func(w): return w == "SOAK") == "MEND", "a full bank drops a word nothing wants")
	check(bank.add("GRAIN", func(_w): return true) == "SOAK", "a full bank of wanted words drops the oldest")
	check(bank.words.size() == 3, "the bank stays at its size")
	bank.free()
	# Completion on the Continue card: three steps a day, over the days open.
	var prog := {"day": 2, "best": {"normal": {"1": {"grade": 3, "points": 9}}, "easy": {}, "hard": {}}}
	check(ContinueCard.completion(prog, "normal") == 50, "one full bloom of two open days is 50%")
	check(ContinueCard.completion(prog, "easy") == 0, "nothing played is 0%")
	# Settings missing from an older save get their defaults.
	var fresh := Save.load_data()
	check(fresh["letters"] in ["dark", "light"] and float(fresh["music"]) >= 0.0 and float(fresh["music"]) <= 1.0, "settings have defaults")
	# The music loops, so it never stops partway through a day.
	var tune := load(Music.TRACKS["farm"]) as AudioStreamWAV
	check(tune != null and tune.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the farm music loops")
	# Easier days wait longer.
	check(Farm.new(3, 1, "easy").day_length > Farm.new(3, 1, "normal").day_length and Farm.new(3, 1, "normal").day_length > Farm.new(3, 1, "hard").day_length, "easy days are longest")

	print("logic tests: ", "all passed" if fails == 0 else "%d failed" % fails)
	quit(1 if fails else 0)
