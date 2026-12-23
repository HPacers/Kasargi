extends SceneTree

var failures: Array[String] = []
var state: Variant

func _init() -> void:
	call_deferred("run")

func check_condition(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)
	else:
		print("PASS: " + message)

func run() -> void:
	state = root.get_node("GameState")
	state.save_game(Vector3(4.0, 0.2, 5.0), 2)
	state.continue_requested = true
	var main: Variant = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	check_condition(main.quest_manager.current_index == 2, "continue restores quest index")
	check_condition(Vector2(main.player.position.x, main.player.position.z).distance_to(Vector2(4.0, 5.0)) < 0.1, "continue restores player position")
	state.set_setting("volume", 0.4)
	var menu: Variant = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	check_condition(menu.continue_button != null and not menu.continue_button.disabled, "continue button is enabled with a save")
	check_condition(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.4)), "main menu applies saved master volume")
	menu.show_settings()
	check_condition(menu.settings_overlay != null and menu.settings_overlay.visible, "main menu settings open")
	menu.menu_option_selected(1, "quality", ["low", "medium", "high"])
	check_condition(str(state.settings.get("quality")) == "medium", "main menu graphics setting works")
	menu.menu_slider_changed(1.4, "camera_sensitivity")
	check_condition(is_equal_approx(float(state.settings.get("camera_sensitivity")), 1.4), "main menu camera setting works")
	menu.menu_check_changed(true, "invert_camera_y")
	check_condition(bool(state.settings.get("invert_camera_y")), "main menu inversion setting works")
	state.reset_settings()
	main.queue_free()
	menu.queue_free()
	await process_frame
	print("CONTINUE_RESULT failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
