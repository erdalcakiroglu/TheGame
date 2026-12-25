extends SceneTree
## UI-04 yeni Hangar ekranı testleri (UI/UX v2.0 §19, UX-05/06/15/16). Gerçek kayda ve ayarlara dokunmaz. Çalıştırma:
##   godot --headless --path . --script tests/test_hangar_v2.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const ViewSettingsForStores := preload("res://scripts/view3d/view_settings.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const AircraftStage := preload("res://scripts/view3d/aircraft_stage.gd")
const AircraftCatalog := preload("res://scripts/view3d/aircraft/catalog.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")

const SAVE := "user://test_hangar2_save.json"
const OPTIONS := "user://test_hangar2_options.json"

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	_clean()
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	load("res://tests/fixed_balance.gd").pin_start(_catalog)
	Texts.load_locale(_catalog.language)
	_stage()
	await _selection()
	await _filters()
	await _prepare()
	await _preview_input()
	await _low_quality()
	await _layout()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


## 12 uçak (filo sınırı): ac_2 bakımda; beş tipin hepsi var.
func _full_state() -> RefCounted:
	var state: RefCounted = FleetState.new_game(_catalog)
	var types := ["uav_anka", "uav_akinci", "uav_anka3", "uav_kizilelma"]
	while state.aircraft.size() < int(_catalog.settings["fleet_settings"]["max_aircraft"]):
		state.add_aircraft(_catalog, types[state.aircraft.size() % types.size()])
	var repairing: Dictionary = state.get_aircraft("ac_2")
	repairing["hp"] = 50
	repairing["repair_days"] = 2
	return state


func _open(uid := "", filter_id := "all") -> Node:
	SceneFlow.go_to_hangar(self, _catalog, uid, filter_id)
	for i in 3:
		await process_frame
	return current_scene


## Önizleme sahnesi: her tip kurulur, zemine oturur; bilinmeyen tip akışı durdurmaz.
func _stage() -> void:
	var stage: Node3D = AircraftStage.new()
	root.add_child(stage)
	stage.build(false, false)
	var scale := float(ViewSettings.read().get("model_scale", 1.0))
	var wrong: Array = []
	for type_id in AircraftCatalog.BUILDERS:
		stage.show_aircraft(type_id, "TEST", scale)
		var bounds: AABB = AircraftStage.body_bounds(stage.model)
		var bottom: float = stage.model.position.y + bounds.position.y * scale
		if absf(bottom) > 0.01 or bounds.size.x <= 0.0:
			wrong.append([type_id, bottom])
	_check("her tip önizlemede kurulur ve zemine oturur", wrong.is_empty(), wrong)
	_check("bilinmeyen tipte önizleme boş kalır", not stage.show_aircraft("yok", "", scale) and stage.model == null, null)
	stage.show_aircraft("uav_valkyrie", "TEST", scale)
	var on_ramp: bool = stage.model.get_node_or_null("Launcher") != null
	stage.show_aircraft("uav_valkyrie", "TEST", scale, false)
	_check("Valkyrie önizlemede römorkun üstünde, kart görselinde tek başına", on_ramp
		and stage.model.get_node_or_null("Launcher") == null and stage.model.get_node_or_null("Booster") != null, on_ramp)
	stage.queue_free()


## UX-05: seçili kart, model ve ayrıntılar aynı uçağı gösterir; seçim kaydı değiştirmez.
func _selection() -> void:
	SaveService.save(_full_state())
	var before := FileAccess.get_file_as_string(SAVE)
	var hangar: Node = await _open()
	_check("12 uçak kartı", hangar.cards.size() == 12, hangar.cards.size())
	_check("başta ilk hazır uçak seçili", hangar.aircraft_uid == "ac_1" and hangar.cards["ac_1"].selected, hangar.aircraft_uid)
	var last_uid := "ac_12"
	hangar.cards[last_uid]._gui_input(_click())
	await process_frame
	var entry: Dictionary = SaveService.load_or_create(_catalog)["state"].get_aircraft(last_uid)
	var type: Dictionary = _catalog.get_aircraft(entry["type_id"])
	_check("tıklanan kart seçilir; ad, tip ve model eşleşir", hangar.aircraft_uid == last_uid and hangar.name_label.text == entry["name"]
		and hangar.type_label.text == type["display_name"] and hangar.stage != null and hangar.stage.model != null
		and hangar.cards[last_uid].selected and not hangar.cards["ac_1"].selected, [hangar.aircraft_uid, hangar.name_label.text])
	# Önizlemede kanat altı uçağın taşıyabildiği mühimmatları gösterir (KURALLAR §42).
	var store_shapes: Dictionary = ViewSettingsForStores.read().get("store_shape", {})
	var allowed: Array = (type["equipment_ids"] as Array).map(func(id): return str(store_shapes.get(id, "missile")))
	var shown_shapes: Array = hangar.stage.get_shown_shapes()
	_check("hangar önizlemesinde mühimmat biçimleri uçağın mühimmat listesinden", shown_shapes.all(func(s): return allowed.has(s))
		and (shown_shapes.is_empty() == ((type["equipment_ids"] as Array).is_empty() or hangar.stage.model.find_children("Station*", "Node3D", false, false).is_empty())),
		[shown_shapes, allowed])
	# Özellikler birimli yazılır (hız HUD ile aynı km/s çevrimi), çubuk katalogdaki en iyi uçağa göredir.
	var kmh := roundi(float(type["game_stats"]["move_speed"]) * float(type["instrument_display"]["speed_scale"]))
	var type_slots := int(type["game_stats"]["equipment_slots"])
	_check("özellikler katalogla aynı ve birimli", hangar.get_stat(Texts.t("hangar_v2.speed")) == Texts.t("hangar_v2.speed_value", [UiFormat.group_digits(kmh)])
		and hangar.get_stat(Texts.t("hangar_v2.slots")) == (Texts.t("hangar_v2.slots_value", [type_slots]) if type_slots > 0 else Texts.t("hangar_v2.slots_none")),
		[hangar.get_stat(Texts.t("hangar_v2.speed")), hangar.get_stat(Texts.t("hangar_v2.slots"))])
	var most_slots := 0
	for other in _catalog.get_all_aircraft():
		most_slots = maxi(most_slots, int(other["game_stats"]["equipment_slots"]))
	_check("özellik çubuğu en iyi uçağa oranlanır", is_equal_approx(hangar.get_stat_ratio(Texts.t("hangar_v2.slots")), float(type_slots) / float(most_slots))
		and hangar.stats_grid.get_child(0).tooltip_text == Texts.t("hangar_v2.speed_tip"), hangar.get_stat_ratio(Texts.t("hangar_v2.slots")))
	var carried_first: Dictionary = _catalog.get_munition(str(type["equipment_ids"][0])) if not (type["equipment_ids"] as Array).is_empty() else {}
	_check("taşıyabildiği mühimmat adet sınırıyla listelenir", (carried_first.is_empty() and hangar.loadout_label.text == Texts.t("hangar_v2.loadout_none"))
		or (not carried_first.is_empty() and hangar.loadout_label.text.contains(Texts.t("hangar_v2.loadout_item",
			[carried_first["display_name"], type_slots / int(carried_first["game_stats"]["capacity_cost"])]))), hangar.loadout_label.text)
	hangar.cards["ac_3"].grab_focus()
	await process_frame
	_check("klavye odağı kartı seçer (12 kartta gezinti)", hangar.aircraft_uid == "ac_3", hangar.aircraft_uid)
	hangar.cards["ac_2"]._gui_input(_click())
	await process_frame
	_check("bakımdaki uçak: gövde, durum ve gerekçe", hangar.hull_bar.get_value_text() == "50/100"
		and hangar.status_chip.get_text() == Texts.t("hangar_v2.repair", [2])
		and hangar.prepare_button.disabled and hangar.reason_label.text == Texts.t("hangar_v2.blocked_repair", [2]),
		[hangar.hull_bar.get_value_text(), hangar.reason_label.text])
	hangar.prepare_button.pressed.emit()
	hangar._on_prepare()
	for i in 3:
		await process_frame
	_check("bakımdaki uçak göreve gönderilemez", current_scene == hangar, current_scene.scene_file_path)
	_check("seçim ve gezinti kaydı değiştirmez", FileAccess.get_file_as_string(SAVE) == before, null)
	var preset: Node = await _open("ac_5")
	_check("gelen uçak kimliği seçili açılır", preset.aircraft_uid == "ac_5" and preset.cards["ac_5"].selected, preset.aircraft_uid)


## Filtreler: sayılar, filtre dışı seçimde ilk uygun uçak, boş filtrede geri dönüş.
func _filters() -> void:
	SaveService.save(_full_state())
	var hangar: Node = await _open("", "maintenance")
	_check("bakım filtresi: yalnız bakımdaki uçak", hangar.cards.keys() == ["ac_2"] and hangar.aircraft_uid == "ac_2", hangar.cards.keys())
	_check("filtre sayıları", hangar.filter_buttons["all"].text == Texts.t("hangar_v2.filter_all", [12])
		and hangar.filter_buttons["ready"].text == Texts.t("hangar_v2.filter_ready", [11])
		and hangar.filter_buttons["maintenance"].text == Texts.t("hangar_v2.filter_maintenance", [1]), null)
	hangar.filter_buttons["ready"].pressed.emit()
	await process_frame
	_check("hazır filtresinde bakımdaki seçim bırakılır", hangar.cards.size() == 11 and not hangar.cards.has("ac_2")
		and hangar.aircraft_uid == "ac_1" and not hangar.prepare_button.disabled, hangar.aircraft_uid)
	SaveService.save(FleetState.new_game(_catalog))
	hangar = await _open("", "maintenance")
	var empty: Node = hangar.card_row.get_child(0)
	_check("boş filtrede boş durum ve geri dönüş", hangar.cards.is_empty() and empty.has_method("get_action_button")
		and empty.get_action_button().visible and not hangar.prepare_button.visible, null)
	empty.get_action_button().pressed.emit()
	await process_frame
	_check("Tümünü göster filtreyi açar", hangar.filter_id == "all" and hangar.cards.size() == 3 and hangar.aircraft_uid == "ac_1", null)


## Göreve Hazırla mevcut hazırlık akışını seçili uçakla açar; geri ve Esc üsse döner.
func _prepare() -> void:
	SaveService.save(_full_state())
	var hangar: Node = await _open("ac_4")
	hangar.prepare_button.pressed.emit()
	for i in 3:
		await process_frame
	_check("Göreve Hazırla seçili uçakla hazırlığı açar", current_scene.scene_file_path == SceneFlow.BRIEFING_PATH
		and current_scene.aircraft_uid == "ac_4", current_scene.scene_file_path)
	hangar = await _open()
	hangar.shell.back_requested.emit()
	for i in 3:
		await process_frame
	_check("geri üs ekranına döner", current_scene.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, current_scene.scene_file_path)
	hangar = await _open()
	hangar._unhandled_input(_escape())
	for i in 3:
		await process_frame
	_check("Esc üs ekranına döner", current_scene.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, current_scene.scene_file_path)


## Önizleme: sürükleme döndürür (dönüş durur), tekerlek sınırlı yakınlaştırır.
func _preview_input() -> void:
	var hangar: Node = await _open()
	var stage: Node3D = hangar.stage
	var yaw: float = stage.yaw
	var press := _click()
	hangar._on_preview_input(press)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(60, 20)
	hangar._on_preview_input(motion)
	_check("sürükleme döndürür, otomatik dönüş durur", not is_equal_approx(stage.yaw, yaw) and not stage.spinning, stage.yaw)
	var release := _click()
	release.pressed = false
	hangar._on_preview_input(release)
	_check("bırakınca otomatik dönüş sürer", stage.spinning, null)
	for i in 40:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		hangar._on_preview_input(wheel)
	_check("yakınlaştırma sınırlı", is_equal_approx(stage.zoom, AircraftStage.MIN_ZOOM), stage.zoom)
	_check("önizleme her dönüş açısında her uçağı kadraja sığdırır", _fits_all(stage).is_empty(), _fits_all(stage))


## Varsayılan yakınlıkta on tip, 15°'lik adımlarla döndürülür; kadrajdan taşan (tip, açı) listesi döner.
func _fits_all(stage: Node3D) -> Array:
	var outside := []
	stage.zoom = AircraftStage.DEFAULT_ZOOM
	var rect: Rect2 = stage.get_viewport().get_visible_rect()
	for type_id in ["uav_tb2", "uav_anka", "uav_akinci", "uav_anka3", "uav_kizilelma", "uav_aksungur", "uav_mq9b", "uav_wing_loong2", "uav_global_hawk", "uav_valkyrie"]:
		stage.show_aircraft(type_id, "TEST", 2.5)
		for step in 24:
			stage.yaw = step * 15.0
			stage.place_camera()
			for q: Vector3 in stage._points:
				if not rect.has_point(stage.camera.unproject_position(q + stage._target)):
					outside.append([type_id, step * 15])
					break
	return outside


## UX-06: Düşük kalitede 3D yok; seçim ve eylem çalışır.
func _low_quality() -> void:
	SaveService.save(_full_state())
	OptionsService.save_quality("low")
	var hangar: Node = await _open()
	_check("Düşük kalitede 3D önizleme kurulmaz", hangar.stage == null, null)
	hangar.cards["ac_3"]._gui_input(_click())
	await process_frame
	_check("Düşük kalitede seçim ve eylem çalışır", hangar.aircraft_uid == "ac_3" and not hangar.prepare_button.disabled, null)
	OptionsService.save_quality("medium")


## UX-16: 1280×720 ve 21:9'da önizleme, ayrıntı ve birincil eylem ekranda; bölgeler çakışmaz.
func _layout() -> void:
	SaveService.save(_full_state())
	var host := Control.new()
	root.add_child(host)
	var hangar: Control = load(SceneFlow.HANGAR_PATH).instantiate()
	host.add_child(hangar)
	for width in [1280.0, 2240.0]:
		host.size = Vector2(width, 720)
		for i in 3:
			await process_frame
		var label := "%dx720" % int(width)
		var screen := Rect2(Vector2.ZERO, host.size)
		var preview: Rect2 = hangar._preview_holder.get_global_rect()
		var details: Rect2 = hangar.name_label.get_parent().get_parent().get_global_rect()
		var button: Rect2 = hangar.prepare_button.get_global_rect()
		var strip: Rect2 = hangar.card_row.get_parent().get_global_rect()
		_check(label + ": birincil eylem ekranda", screen.encloses(button) and button.size.y >= 30.0, button)
		_check(label + ": önizleme, ayrıntı ve kartlar çakışmaz", not preview.intersects(details) and preview.end.y <= strip.position.y
			and details.end.y <= strip.position.y and screen.encloses(strip), [preview, details, strip])
		_check(label + ": önizleme ekranın yarısından geniş", preview.size.x > width * 0.5, preview.size)
	host.queue_free()
	await process_frame


func _click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


func _escape() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	return event


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
