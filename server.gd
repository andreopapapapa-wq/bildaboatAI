extends SceneTree
## Запуск сервера: godot --headless --path . -s server.gd
func _initialize() -> void:
	var n: Node = load("res://net.gd").new()
	n.name = "Net"
	root.add_child(n)
	await process_frame
	var port: int = 9080
	var env: String = OS.get_environment("PORT")
	if env != "":
		port = int(env)
	n.start_server(port)
