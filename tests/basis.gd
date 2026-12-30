class_name Pruefung
extends Node
## Grundlage der Tests: hängt sich neben das Spiel und bedient es.
## Der Test bleibt unter root, main.tscn darf sich also neu laden.
##   godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/<name>.tscn -- ...

var main: Node
var p: Player
var bad := 0
var args := OS.get_cmdline_user_args()
var _t0 := Time.get_ticks_msec()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_parent() != get_tree().root or get_tree().current_scene == self:
		_move.call_deferred()


func _move() -> void:
	get_tree().current_scene = null
	GameState.reset()
	GameState.difficulty = "normal" if DifficultyData.LEVELS.has("normal") else DifficultyData.NORMAL
	setup()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await loaded()
	await run()
	print("%s  (%.0f s)" % ["ALLES GUT" if bad == 0 else "%d FEHLER" % bad, (Time.get_ticks_msec() - _t0) / 1000.0])
	get_tree().quit(1 if bad else 0)


func setup() -> void:
	pass


func run() -> void:
	pass


func loaded() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	while get_tree().current_scene == null or not get_tree().current_scene.is_processing() or get_tree().current_scene.director.groups == null:
		await get_tree().process_frame
	main = get_tree().current_scene
	p = main.player


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FEHLT", what])
	if not ok:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func tap(action: String, n := 3) -> void:
	Input.action_press(action)
	await frames(n)
	Input.action_release(action)
	await frames(2)


func shot(path: String) -> void:
	# Nur die Bilder zeichnen, die man sieht (braucht --fixed-fps).
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.85)
	print("[0 Bild ", path)
	RenderingServer.render_loop_enabled = false


## Startet eine Stage ohne Titel.
func stage(n: int) -> void:
	GameState.show_title = false
	GameState.prologue = PrologueData.SCENES.size()
	GameState.tutorial = TutorialData.ids()
	GameState.learn_all()
	GameState.best_stage = maxi(GameState.best_stage, n)
	main._restart(false, n)
	await get_tree().process_frame
	await loaded()
	get_tree().paused = false
