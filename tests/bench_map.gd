extends SceneTree
## Harita başına kare süresi ve çizim yükü (KURALLAR §89). Test takımına girmez; gerçek çizimle elle çalıştırılır:
##   godot --path . --resolution 1920x1080 -s tests/bench_map.gd -- [kare sayısı] [görev,görev,...]
## Her görev iki yükseklikte (en alçak, en yüksek) ölçülür; uçak haritanın ortasına doğru uçar. Dikey eşitleme kapalı.
## Gerçek kayıt ve ayarlara dokunmaz (kalite varsayılan düzeydedir).

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")

const BENCH_SAVE := "user://bench_map_save.json"
const BENCH_OPTIONS := "user://bench_map_options.json"
const WARMUP_FRAMES := 240


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var frames := int(args[0]) if args.size() > 0 else 600
	var missions: Array = Array(args[1].split(",")) if args.size() > 1 else ["training_flight", "coast_recon", "border_watch"]
	SaveService.path = BENCH_SAVE
	OptionsService.path = BENCH_OPTIONS
	_clean()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	catalog.load_all()
	catalog.settings["save_settings"]["autosave_seconds"] = 36000.0
	Texts.load_locale(catalog.language)
	print("\nHarita ölçümü (%d kare, %s, dikey eşitleme kapalı)" % [frames, str(root.size)])
	print("%-18s %-10s %6s %8s %8s %8s %8s %10s %8s %8s" % ["görev", "harita", "yüks.", "medyan", "p95", "FPS", "işlem", "üçgen", "çizim", "nesne"])
	for mission_id in missions:
		SaveService.load_or_create(catalog)
		await _measure(catalog, str(mission_id), frames)
	_clean()
	quit()


func _clean() -> void:
	for path in [BENCH_SAVE, BENCH_SAVE + ".old", BENCH_SAVE + ".bak", BENCH_OPTIONS, "user://mission_bench_map_save.json"]:
		DirAccess.remove_absolute(path)


func _measure(catalog: RefCounted, mission_id: String, frames: int) -> void:
	var old_scene := current_scene
	SceneFlow.start_mission(self, catalog, {}, "clear", mission_id, "ac_1", "normal")
	while current_scene == old_scene or current_scene == null or not current_scene.is_node_ready() \
			or not str(current_scene.name).begins_with("MissionScene"):
		await process_frame
	var scene: Node = current_scene
	var map: Dictionary = catalog.get_map(str(catalog.get_mission(mission_id)["map_id"]))
	var center := Vector2(float(map["world_size"][0]), float(map["world_size"][1])) / 2.0
	scene._aircraft.command_move(center)
	var levels: int = scene.altitude.level_count()
	for level in [0, levels - 1]:
		scene.altitude.set_level(level)
		for i in WARMUP_FRAMES:
			await process_frame
		var times: Array[float] = []
		var process_times: Array[float] = []
		var primitives := 0.0
		var draws := 0.0
		var objects := 0.0
		var last := Time.get_ticks_usec()
		for i in frames:
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			process_times.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			primitives = maxf(primitives, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			draws = maxf(draws, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			objects = maxf(objects, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		times.sort()
		process_times.sort()
		var median: float = times[times.size() / 2]
		print("%-18s %-10s %6d %8.2f %8.2f %8.0f %8.2f %10d %8d %8d" % [mission_id, str(map["id"]), level, median,
			times[int(times.size() * 0.95)], 1000.0 / median, process_times[process_times.size() / 2], int(primitives), int(draws), int(objects)])
	print("   video belleği %d MB, statik bellek %d MB" % [int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		int(OS.get_static_memory_usage() / 1048576.0)])
	scene._controller.abandon()
	for i in 30:
		await process_frame
