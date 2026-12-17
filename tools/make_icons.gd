extends SceneTree

## Draws the icons into web/: godot --path . -s res://tools/make_icons.gd (needs a window, not --headless).

func _init() -> void:
	await process_frame
	for job in [["icon-512.png", 512, 0.0], ["icon-192.png", 192, 0.0], ["icon-180.png", 180, 0.0], ["icon-maskable-512.png", 512, 0.12]]:
		var vp := SubViewport.new()
		vp.size = Vector2i(1024, 1024)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var art: Control = load("res://tools/icon_art.gd").new()
		art.inset = job[2]
		art.size = Vector2(1024, 1024)
		vp.add_child(art)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(job[1], job[1], Image.INTERPOLATE_LANCZOS)
		img.save_png("res://web/" + job[0])
		print("made ", job[0])
		vp.queue_free()
	quit()
