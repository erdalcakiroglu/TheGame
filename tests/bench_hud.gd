extends SceneTree
## UI-07 / HUD-07: eski ve yeni görev HUD'unun kare süresi karşılaştırması (UI/UX v2.0 §11). Test takımına
## girmez (adı test_ ile başlamaz); gerçek çizimle (headless olmadan) elle çalıştırılır:
##   godot --path . --resolution 1920x1080 -s tests/bench_hud.gd -- [kare sayısı]
## Aynı görev aynı komutlarla sırayla eski HUD, yeni HUD ve yine eski HUD ile oynatılır (A-B-A: iki eski
## ölçümün farkı ölçüm gürültüsünü gösterir). Dikey eşitleme kapatılır. Gerçek kayıt ve ayarlara dokunmaz.

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")

const BENCH_SAVE := "user://bench_hud_save.json"
const BENCH_OPTIONS := "user://bench_hud_options.json"
const WARMUP_FRAMES := 240


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var frames := int(args[0]) if args.size() > 0 else 900
	SaveService.path = BENCH_SAVE
	OptionsService.path = BENCH_OPTIONS
	DirAccess.remove_absolute(BENCH_SAVE)
	DirAccess.remove_absolute(BENCH_OPTIONS)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	catalog.load_all()
	Texts.load_locale(str(catalog.settings["locale"]))
	var results := []
	for style in ["classic", "modern", "classic"]:
		SaveService.load_or_create(catalog)
		OptionsService.save_ui_style(style)
		results.append(await _measure(catalog, style, frames))
	print("\nHUD kare süresi (ms; %d kare, %s, dikey eşitleme kapalı)" % [frames, str(root.size)])
	print("%-8s %10s %10s %10s %12s" % ["HUD", "medyan", "p95", "ortalama", "işlem medyan"])
	for result in results:
		print("%-8s %10.3f %10.3f %10.3f %12.3f" % [result["style"], result["median"], result["p95"], result["mean"], result["process"]])
	var classic: float = (results[0]["median"] + results[2]["median"]) / 2.0
	var noise: float = absf(results[0]["median"] - results[2]["median"]) / classic * 100.0
	print("yeni HUD medyan farkı: %+.1f%% (iki eski ölçüm arası fark: %.1f%%)" % [
		(results[1]["median"] - classic) / classic * 100.0, noise])
	DirAccess.remove_absolute(BENCH_SAVE)
	DirAccess.remove_absolute(BENCH_OPTIONS)
	quit()


## Görevi açar, uçağı pist yönünde uçurur, ısınmadan sonra kare sürelerini toplar.
func _measure(catalog: RefCounted, style: String, frames: int) -> Dictionary:
	var old_scene := current_scene
	SceneFlow.start_mission(self, catalog, {"light": 2}, "clear", "first_sortie", "ac_1", "normal")
	while current_scene == old_scene or current_scene == null or not current_scene.is_node_ready():
		await process_frame
	var scene: Node = current_scene
	var aircraft: Node2D = scene._aircraft
	aircraft.command_move(aircraft.position + Vector2.UP.rotated(aircraft._runway_angle) * 3000.0)
	for i in WARMUP_FRAMES:
		await process_frame
	var times: Array[float] = []
	var process_times: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		process_times.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		last = now
	times.sort()
	process_times.sort()
	var total := 0.0
	for value in times:
		total += value
	return {"style": style, "median": times[times.size() / 2], "p95": times[int(times.size() * 0.95)],
		"mean": total / times.size(), "process": process_times[process_times.size() / 2]}
