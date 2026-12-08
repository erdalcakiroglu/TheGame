extends SceneTree
## UI-11: yeni arayüz ekranlarının kare süresi (UI/UX v2.0 §26.4, §28.1 "3D önizleme performansı ölçüldü").
## Test takımına girmez (adı test_ ile başlamaz); gerçek çizimle (headless olmadan) elle çalıştırılır:
##   godot --path . --resolution 1920x1080 -s tests/bench_ui.gd -- [kare sayısı] [kalite: low|medium|high]
## Her ekran açılır, ısınmadan sonra kare süreleri toplanır. Dikey eşitleme kapalıdır. Ekranlar dolu bir örnek
## kayıtla (11 uçak, bakım, teslimat, 40 görev) açılır; gerçek kayıt ve ayarlara dokunmaz.

const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const Texts := preload("res://scripts/core/texts.gd")

const BENCH_SAVE := "user://bench_ui_save.json"
const BENCH_OPTIONS := "user://bench_ui_options.json"
const WARMUP_FRAMES := 90


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var frames := int(args[0]) if args.size() > 0 else 300
	SaveService.path = BENCH_SAVE
	OptionsService.path = BENCH_OPTIONS
	DirAccess.remove_absolute(BENCH_SAVE)
	DirAccess.remove_absolute(BENCH_OPTIONS)
	OptionsService.save_ui_style("modern")
	OptionsService.save_reduced_motion(true)   # geçiş örtüsü ölçüme girmesin
	if args.size() > 1:
		OptionsService.save_quality(args[1])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	var catalog: RefCounted = CatalogLoader.new()
	catalog.load_all()
	Texts.load_locale(str(catalog.settings["locale"]))
	SaveService.save(_state(catalog))
	var missions: Array = catalog.get_all_missions().map(func(m): return str(m["id"]))
	var result := {"success": true, "mission_id": missions[0], "difficulty_id": "", "reason": "objectives_done", "elapsed": 300,
		"aircraft_hp": 80, "aircraft_max_hp": 100, "energy_left": 30, "objective": "strike", "targets_down": 3, "targets_total": 3,
		"munitions_used": {}, "score": 300, "seed": 1, "aircraft_uid": "ac_1"}
	var screens := [
		["Ana menü", func(): SceneFlow.go_to_menu(self)],
		["Komuta Merkezi", func(): SceneFlow.go_to_base(self, catalog)],
		["Hangar", func(): SceneFlow.go_to_hangar(self, catalog)],
		["Görev Merkezi", func(): SceneFlow.go_to_mission_center(self, catalog)],
		["Görev Hazırlığı", func(): SceneFlow.go_to_preparation(self, catalog, missions[0])],
		["Görev Sonucu", func(): SceneFlow.go_to_results(self, result, catalog, {}, "clear")],
		["Kayıtlar", func(): SceneFlow.go_to_records(self, catalog)],
		["Tedarik", func(): SceneFlow.go_to_logistics(self, catalog, "market")],
		["Bakım", func(): SceneFlow.go_to_logistics(self, catalog, "maintenance")],
	]
	print("\nYeni arayüz kare süresi (ms; %d kare, %s, kalite %s, dikey eşitleme kapalı)" % [frames, str(root.size),
		OptionsService.load_quality("?")])
	print("%-16s %8s %8s %8s %10s" % ["Ekran", "medyan", "p95", "en kötü", "açılış ms"])
	for screen in screens:
		var measured := await _measure(screen[1], frames)
		print("%-16s %8.2f %8.2f %8.2f %10.0f" % [screen[0], measured["median"], measured["p95"], measured["worst"], measured["open"]])
	DirAccess.remove_absolute(BENCH_SAVE)
	DirAccess.remove_absolute(BENCH_OPTIONS)
	quit()


func _state(catalog: RefCounted) -> RefCounted:
	var state: RefCounted = FleetState.new_game(catalog)
	for type in catalog.get_all_aircraft():
		state.add_aircraft(catalog, str(type["id"]))
		state.add_aircraft(catalog, str(type["id"]))
	while state.aircraft.size() > 11:
		state.aircraft.pop_back()
	state.aircraft[1]["repair_days"] = 2
	state.deliveries.append({"days_left": 3, "type_id": str(catalog.get_all_aircraft()[2]["id"])})
	var missions: Array = catalog.get_all_missions()
	for i in 40:
		state.history.append({"day": 1 + i, "mission_id": str(missions[i % missions.size()]["id"]), "success": i % 2 == 0,
			"score": 200 + i, "aircraft_uid": "ac_1", "aircraft_name": "İHA-01"})
	return state


## Açılış süresi: çağrıdan yeni sahnenin hazır olduğu kareye kadar (sahne kurulumu ve ilk çizim).
func _measure(open: Callable, frames: int) -> Dictionary:
	var old := current_scene
	var start := Time.get_ticks_usec()
	open.call()
	while current_scene == old or current_scene == null or not current_scene.is_node_ready():
		await process_frame
	await process_frame
	var open_ms := (Time.get_ticks_usec() - start) / 1000.0
	for i in WARMUP_FRAMES:
		await process_frame
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	return {"median": times[times.size() / 2], "p95": times[int(times.size() * 0.95)], "worst": times[-1], "open": open_ms}
