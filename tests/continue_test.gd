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
	var menu: Variant = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	check_condition(menu.continue_button != null and not menu.continue_button.disabled, "continue button is enabled with a save")
	main.queue_free()
	menu.queue_free()
	await process_frame
	print("CONTINUE_RESULT failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
