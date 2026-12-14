extends SceneTree
## Rota boyunca kare süresi (KURALLAR §89): uçak verilen noktalara sırayla uçar; her 300 karede bir satır yazar.
##   godot --path . --resolution 1920x1080 -s tests/bench_route.gd -- <görev> <hız> <yükseklik kademesi> <x,y;x,y;...> [kalite]
## Test takımına girmez. Dikey eşitleme kapalı. Gerçek kayıt ve ayarlara dokunmaz.

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")

const BENCH_SAVE := "user://bench_route_save.json"
const BENCH_OPTIONS := "user://bench_route_options.json"
const WINDOW := 300


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	SaveService.path = BENCH_SAVE
	OptionsService.path = BENCH_OPTIONS
	_clean()
	if args.size() > 4:
		OptionsService.save_quality(args[4])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	catalog.load_all()
	catalog.settings["save_settings"]["autosave_seconds"] = 36000.0
	Texts.load_locale(catalog.language)
	SaveService.load_or_create(catalog)
	SceneFlow.start_mission(self, catalog, {}, "clear", args[0], "ac_1", "normal")
	while current_scene == null or not current_scene.is_node_ready() or not str(current_scene.name).begins_with("MissionScene"):
		await process_frame
	var scene: Node = current_scene
	var route: Array = []
	for item in args[3].split(";"):
		route.append(Vector2(float(item.split(",")[0]), float(item.split(",")[1])))
	print("\nRota ölçümü: %s, hız %sx, kademe %s, kalite %s, %s" % [args[0], args[1], args[2], args[4] if args.size() > 4 else "varsayılan", str(root.size)])
	print("%-14s %8s %8s %8s %8s %8s %10s %8s" % ["konum", "medyan", "p95", "en kötü", "FPS", "işlem", "üçgen", "çizim"])
	scene._aircraft.command_move(route[0])
	for i in 120:
		await process_frame
	scene.altitude.set_level(int(args[2]))
	scene._clock.set_speed(float(args[1]))
	var next := 0
	var times: Array[float] = []
	var process_times: Array[float] = []
	var primitives := 0.0
	var draws := 0.0
	var last := Time.get_ticks_usec()
	var guard := 0
	while next < route.size() and guard < 40000:
		guard += 1
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		process_times.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		primitives = maxf(primitives, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		draws = maxf(draws, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		if scene._aircraft.position.distance_to(route[next]) < 120.0:
			next += 1
			if next < route.size():
				scene._aircraft.command_move(route[next])
		if times.size() >= WINDOW:
			times.sort()
			process_times.sort()
			var median: float = times[times.size() / 2]
			print("%-14s %8.2f %8.2f %8.2f %8.0f %8.2f %10d %8d" % ["%d,%d" % [scene._aircraft.position.x, scene._aircraft.position.y],
				median, times[int(times.size() * 0.95)], times[-1], 1000.0 / median, process_times[process_times.size() / 2], int(primitives), int(draws)])
			times.clear()
			process_times.clear()
			primitives = 0.0
			draws = 0.0
	_clean()
	quit()


func _clean() -> void:
	for path in [BENCH_SAVE, BENCH_SAVE + ".old", BENCH_SAVE + ".bak", BENCH_OPTIONS, "user://mission_bench_route_save.json"]:
		DirAccess.remove_absolute(path)
