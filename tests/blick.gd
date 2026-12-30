extends Node
## Bilder der Welt von festen Punkten: ... tests/blick.tscn -- <Ordner> [Nummer]

const VIEWS := [
	# Name, Auge (Haus-Meter), Ziel, Stunde
	["einfahrt", [-3.5, -4.2, 0.6], [3, 4, 1.6], 16.5],
	["kamin", [1.2, 7.6, 0.6], [4.0, 5.2, 0.9], 16.5],
	["wohnzimmer", [1.0, 8.9, 0.75], [3.6, 11.4, 0.7], 16.5],
	["stiege", [6.0, 1.0, 0.5], [8.4, 1.8, 1.4], 16.5],
	["kellertreppe", [5.9, 3.0, -1.6], [7.2, 1.0, -1.0], 16.5],
	["werkstatt", [3.0, 9.0, -1.4], [1.0, 11.9, -1.3], 16.5],
	["garten", [1.5, 15.5, 0.6], [4.5, 27, 0.5], 10.0],
	["huette", [5.6, 27.0, 0.5], [5.8, 32, 0.6], 18.0],
	["dachboden", [2.0, 5.5, 6.6], [7.0, 3.5, 6.5], 16.5],
	["kinderzimmer", [2.9, 3.9, 3.7], [0.9, 1.6, 3.5], 16.5],
	["nacht", [-3.5, 14.5, 0.6], [4, 9, 2.0], 22.0],
	["terrasse", [6.5, 16.0, -0.3], [6.8, 12, 0.6], 12.0],
]


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var args := OS.get_cmdline_user_args()
	var t := Time.get_ticks_msec()
	var h := Haus.new()
	add_child(h)
	print("Laden: ", Time.get_ticks_msec() - t, " ms")
	h.set_process(false)
	var cam := Camera3D.new()
	cam.fov = 65
	cam.near = 0.1
	cam.far = 900
	add_child(cam)
	cam.make_current()
	for i in VIEWS.size():
		if args.size() > 1 and not str(i) in args.slice(1):
			continue
		var v: Array = VIEWS[i]
		cam.look_at_from_position(Haus.p(v[1][0], v[1][1], v[1][2]), Haus.p(v[2][0], v[2][1], v[2][2]))
		h.hour = v[3]
		h.look_from(cam.global_position)
		h._daylight()
		RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_window().get_texture().get_image().save_jpg(args[0] + "/" + v[0] + ".jpg", 0.88)
		RenderingServer.render_loop_enabled = false
		print(v[0], "  Zeichenbefehle ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  Dreiecke ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
