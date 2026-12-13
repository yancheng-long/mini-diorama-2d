extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var failed := false
	for mode in ["idle","walk","turn","wide","night","inside","bag","search","trade","drive","crowd","sustain"]:
		var a := Image.load_from_file("res://audit/%s_%s.png" % [args[0],mode])
		var b := Image.load_from_file("res://audit/%s_%s.png" % [args[1],mode])
		if a == null or b == null or a.get_size() != b.get_size():
			failed = true
			continue
		var diff := a.compute_image_metrics(b,false)
		# Keep full-image metrics above, then isolate the live FPS label.
		var hud := Rect2i(1110,96,170,56)
		a.fill_rect(hud, Color.BLACK)
		b.fill_rect(hud, Color.BLACK)
		print(mode," ",diff," outside_fps_mean ",a.compute_image_metrics(b,false).mean)
	quit(1 if failed else 0)
