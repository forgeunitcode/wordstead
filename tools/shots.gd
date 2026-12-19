extends Node

## Saves pictures of the main screens, for checking layout without a browser. Run as a scene,
## so the Vapor add-on loads as it does in the game:
## godot --path . --resolution 360x780 --audio-driver Dummy res://tools/shots.tscn -- <folder>
## It uses its own save file (user://tools_scratch.json), never the real one.

func _snap(name: String) -> void:
	for i in 90:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")


func _ready() -> void:
	# A save file of its own, started fresh, so real progress is never touched.
	Save.path = "user://tools_scratch.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path))
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.data["day"] = 4
	main.data["seen_help"] = true
	main.data["difficulty"] = "normal"
	main.data["best"]["normal"] = {"1": {"grade": 3, "points": 16}, "2": {"grade": 2, "points": 12}, "3": {"grade": 1, "points": 8}}
	main.data["best"]["easy"] = {"1": {"grade": 3, "points": 18}}
	await _snap("title")
	main._show_title()  # again, now with some progress on the Continue card
	await _snap("title_progress")
	# Every stage of the sunflower, large, on its own.
	var stages := Control.new()
	stages.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("181b21")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stages.add_child(bg)
	var art := Control.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.draw.connect(func():
		var w := art.size.x
		for i in 4:
			var col := i % 2
			var row := i / 2
			Sunflower.draw(art, Vector2(w * (0.25 + 0.5 * col), 560 + row * 640), 460, float(i)))
	stages.add_child(art)
	add_child(stages)
	await _snap("sunflowers")
	stages.queue_free()
	main._show_levels()
	await _snap("levels")
	# A real tap on Hard, as a phone would send it, then back to Normal.
	var sw: Control = main.levels._switch
	var at := sw.get_global_rect().position + Vector2(sw.size.x * 0.85, sw.size.y / 2.0)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at * get_viewport().get_final_transform().get_scale()
		ev.global_position = ev.position
		get_viewport().push_input(ev)
		await get_tree().process_frame
	await _snap("levels_hard")
	main.data["difficulty"] = "normal"
	# A day under way, with a word picked up.
	main._start(4)
	while main.farm.active.size() < 2:
		main.farm.tick(0.1)
		await get_tree().process_frame
	for n in main.farm.active:
		var ws := Words.for_kind(n["kind"], 8)
		main.bank.add(ws[ws.size() - 1])
		main.bank.landed(ws[ws.size() - 1])
	main.bank.add("TEND")
	main.bank.landed("TEND")
	main._select(main.bank.words[0])
	await _snap("game")
	# A bank full of words no card wants: the bank says so and the letters show where to look.
	main._select("")
	main.bank.clear()
	for w in Words.VOCAB:
		if main.bank.words.size() < main.bank.capacity and main.farm.fits(w).is_empty():
			main.bank.add(w)
	main._stuck_t = 10.0
	await _snap("game_stuck")
	main.grid.look = "light"
	await _snap("game_light")
	main.grid.look = main.data["letters"]
	# Settings, opened from the pause card. Nothing here touches the saved file unless pressed.
	main._show_settings(main._show_pause)
	await _snap("settings")
	main._show_help(false)
	await _snap("help")
	# The end of a day that ran out of sun.
	main._show_day_end({"day": 4, "met": 7, "goal": 12, "late": 2, "points": 16, "best": ["SOAK", "SCARE"],
		"grade": 1, "sunset": true, "time_left": 0, "harvested": 2, "eggs": 1, "new_best": true, "opened": true,
		"jobs": {"water": 2, "sow": 1, "pick": 1, "feed": 1, "shoo": 1, "milk": 1}})
	await _snap("day_end")
	get_tree().quit()
