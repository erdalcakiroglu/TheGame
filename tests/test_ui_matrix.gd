extends SceneTree
## UI-11 bütünleşik testler (UI/UX v2.0 §28): yeni arayüzün bütün ekranları 5 çözünürlükte (UX-16) taşma, birincil
## eylem erişimi ve klavye odağı (UX-15) için; renk kontrastı (UX-18); uçtan uca ana akış (§28.1:
## ana menü → üs → görev seçimi → hazırlık → uçuş → sonuç → üs) ve ekran gezintisinin kaydı değiştirmemesi.
## Gerçek kayda ve ayarlara dokunmaz. Çalıştırma:
##   godot --headless --path . --script tests/test_ui_matrix.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

const SAVE := "user://test_ui_matrix_save.json"
const OPTIONS := "user://test_ui_matrix_options.json"
## UX-16: 720p, 1080p, 1440p, 21:9 ve 4K.
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]
## En küçük yazı (ekran pikseli): 720p'de bile okunur kalmalı.
const MIN_TEXT_PIXELS := 9.0

var _total := 0
var _failed := 0
var _catalog: RefCounted
var _missions: Array = []
var _walked := 0   # denetlenen görünür denetim sayısı (test boşuna geçmesin)


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	_clean()
	OptionsService.save_reduced_motion(true)   # geçiş örtüsü ölçümü etkilemesin
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	Texts.load_locale(_catalog.language)
	_missions = _catalog.get_all_missions().map(func(m): return str(m["id"]))
	_contrast()
	SaveService.save(_rich_state())
	var before := FileAccess.get_file_as_bytes(SAVE)
	await _screens()
	_check("ekran gezintisi kaydı değiştirmez (§28.1)", FileAccess.get_file_as_bytes(SAVE) == before, null)
	await _end_to_end()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


## Dolu kayıt: 12 uçaklık hangar sınırına yakın filo, bakım, teslimat, uzun geçmiş (uzun liste ve sayfalama).
func _rich_state() -> RefCounted:
	var state: RefCounted = FleetState.new_game(_catalog)
	state.credits = 48226
	state.day = 229
	for type in _catalog.get_all_aircraft():
		state.add_aircraft(_catalog, str(type["id"]))
		state.add_aircraft(_catalog, str(type["id"]))
	while state.aircraft.size() > 11:
		state.aircraft.pop_back()
	state.aircraft[1]["repair_days"] = 2
	state.aircraft[1]["hp"] = 40
	state.aircraft[4]["repair_days"] = 1
	state.aircraft[4]["hp"] = 70
	state.deliveries.append({"days_left": 3, "type_id": str(_catalog.get_all_aircraft()[2]["id"])})
	for i in 40:
		var success := i % 3 != 0
		var mission_id: String = _missions[i % _missions.size()]
		state.history.append({"day": 180 + i, "mission_id": mission_id, "success": success, "score": 150 + i * 7 if success else 0,
			"aircraft_uid": str(state.aircraft[i % state.aircraft.size()]["uid"]), "aircraft_name": str(state.aircraft[i % state.aircraft.size()]["name"])})
		if success:
			state.best_scores[mission_id] = maxi(int(state.best_scores.get(mission_id, 0)), 150 + i * 7)
	return state


## Ekran tanımları: ad, açma çağrısı, birincil eylem (varsa) ve ek hazırlık.
func _screen_list() -> Array:
	var result := {"success": false, "mission_id": _missions[0], "difficulty_id": "", "reason": "aircraft_lost", "elapsed": 417,
		"aircraft_hp": 0, "aircraft_max_hp": 100, "energy_left": 12, "objective": "strike", "targets_down": 1, "targets_total": 3,
		"munitions_used": {}, "score": 40, "seed": 77, "aircraft_uid": "ac_1",
		"fleet": {"name": "İHA-01", "status": "lost", "repair_days": 0, "delivery_days": 5, "reward": 0, "ammo_cost": 120,
			"repair_cost": 0, "credits": 48226, "others": [{"name": "İHA-02", "status": "damaged", "repair_days": 2}]}}
	return [
		["menu", func(): SceneFlow.go_to_menu(self), func(s): return s._first_item()],
		["command_center", func(): SceneFlow.go_to_base(self, _catalog), func(s): return s.next_day_button],
		["settings", func(): SceneFlow.go_to_base(self, _catalog), func(s): return s.settings_panel.back_button, "settings"],
		["hangar", func(): SceneFlow.go_to_hangar(self, _catalog), func(s): return s.prepare_button],
		["mission_center", func(): SceneFlow.go_to_mission_center(self, _catalog), func(s): return s.prepare_button],
		["briefing", func(): SceneFlow.go_to_preparation(self, _catalog, _missions[0]), func(s): return s.start_button],
		["debriefing", func(): SceneFlow.go_to_results(self, result, _catalog, {}, "clear"), func(s): return s.to_base_button],
		["history", func(): SceneFlow.go_to_records(self, _catalog, "history"), func(s): return s.next_button],
		["stats", func(): SceneFlow.go_to_records(self, _catalog, "stats"), func(s): return s.tab_buttons["history"]],
		["market", func(): SceneFlow.go_to_logistics(self, _catalog, "market"), func(s): return s.order_button],
		["munitions", func(): SceneFlow.go_to_logistics(self, _catalog, "munitions"), func(s): return s.munition_order_button],
		["maintenance", func(): SceneFlow.go_to_logistics(self, _catalog, "maintenance"), func(s): return s.next_day_button],
	]


## UX-15 / UX-16: her ekran her çözünürlükte: taşma yok, birincil eylem görünür ve tıklanabilir boyda,
## en küçük yazı okunur; açılışta klavye odağı bir denetimde (fare gerekmeden gezinti başlar).
func _screens() -> void:
	for item in _screen_list():
		var name: String = item[0]
		var problems := {}
		var focus_ok := true
		var smallest := 1000.0
		_walked = 0
		for resolution in RESOLUTIONS:
			root.size = resolution
			var old := current_scene
			item[1].call()
			var screen: Node = await _wait_new(old)
			if item.size() > 3:
				screen.settings_panel.open()
				for tab in screen.settings_panel.TABS:
					screen.settings_panel.set_tab(tab)
					await process_frame
					_collect(screen.settings_panel, "%s/%s" % [resolution, tab], problems)
			for i in 3:
				await process_frame
			var label := "%dx%d" % [resolution.x, resolution.y]
			_collect(screen, label, problems)
			var primary: Control = item[2].call(screen)
			var area: Rect2 = screen.get_viewport().get_visible_rect()
			if primary == null or not primary.is_visible_in_tree() or not area.encloses(primary.get_global_rect()) \
					or primary.get_global_rect().size.y * _pixel_scale() < 28.0:
				problems[label + " birincil eylem"] = primary.get_global_rect() if primary != null else null
			if screen.get_viewport().gui_get_focus_owner() == null:
				focus_ok = false
			smallest = minf(smallest, _smallest_text(screen) * _pixel_scale())
		_check("%s: 5 çözünürlükte taşma yok, birincil eylem erişilebilir (UX-16; %d denetim)" % [name, _walked],
			problems.is_empty() and _walked >= 5 * 30, problems)
		_check("%s: açılışta klavye odağı var (UX-15)" % name, focus_ok, null)
		_check("%s: en küçük yazı ≥ %d px (%.1f)" % [name, int(MIN_TEXT_PIXELS), smallest], smallest >= MIN_TEXT_PIXELS, smallest)
	root.size = RESOLUTIONS[0]


## Ekran pikseli / kanvas birimi (aspect expand: kısa kenara göre).
func _pixel_scale() -> float:
	var area: Rect2 = root.get_visible_rect()
	return float(root.size.y) / area.size.y


## Görünür bütün denetimler görünür alanda mı? Kaydırma ve kırpma kaplarının içi (tasarım gereği kayar) hariç.
func _collect(node: Node, label: String, problems: Dictionary) -> void:
	var area: Rect2 = root.get_visible_rect().grow(1.0)
	_walk(node, area, label, problems)


func _walk(node: Node, area: Rect2, label: String, problems: Dictionary) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Control:
		var control := node as Control
		var rect := control.get_global_rect()
		_walked += 1
		if rect.size.x > 0.0 and rect.size.y > 0.0 and not area.encloses(rect) and problems.size() < 6:
			problems["%s %s" % [label, _path(control)]] = rect
		if control is ScrollContainer or control.clip_contents:
			return
	if node is SubViewport:
		return
	for child in node.get_children():
		_walk(child, area, label, problems)


func _path(control: Control) -> String:
	var text: String = control.get("text") if control.get("text") is String else ""
	return "%s(%s)" % [control.get_class(), text.left(24)]


func _smallest_text(node: Node) -> float:
	var smallest := 1000.0
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return smallest
	if (node is Label or node is Button) and str(node.get("text")) != "":
		smallest = float((node as Control).get_theme_font_size("font_size"))
	for child in node.get_children():
		smallest = minf(smallest, _smallest_text(child))
	return smallest


## UX-18: metin/zemin kontrastı (WCAG): gövde metni ≥ 4,5:1; vurgu ve durum renkleri (büyük/kalın) ≥ 3:1.
func _contrast() -> void:
	var surfaces := {"zemin": UiTokens.BG_BASE, "yüzey": UiTokens.SURFACE_1, "yüzey 2": UiTokens.SURFACE_2}
	for surface in surfaces:
		for item in [["ana metin", UiTokens.TEXT_PRIMARY, 4.5], ["soluk metin", UiTokens.TEXT_MUTED, 4.5],
				["vurgu", UiTokens.ACCENT, 3.0], ["uyarı", UiTokens.WARNING, 3.0], ["tehlike", UiTokens.DANGER, 3.0], ["bilgi", UiTokens.INFO, 3.0]]:
			var ratio := _ratio(item[1], surfaces[surface])
			_check("kontrast %s / %s: %.1f:1 ≥ %.1f" % [item[0], surface, ratio, item[2]], ratio >= item[2], ratio)
	var primary_text := _ratio(UiTokens.TEXT_PRIMARY, UiTokens.ACTION_FILL)
	_check("kontrast birincil düğme yazısı: %.1f:1 ≥ 4.5" % primary_text, primary_text >= 4.5, primary_text)


func _ratio(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _luminance(c: Color) -> float:
	var channels: Array[float] = []
	for v in [c.r, c.g, c.b]:
		channels.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


## §28.1 ana akış, yalnız UI komutlarıyla: ana menü → Komuta Merkezi → Görev Merkezi → Görev Hazırlığı → görev →
## Görev Sonucu → Komuta Merkezi. Kayıt yalnız görev bitince bir kez değişir.
func _end_to_end() -> void:
	SaveService.save(_rich_state())
	root.size = RESOLUTIONS[0]
	var old := current_scene
	SceneFlow.go_to_menu(self)
	var menu: Node = await _wait_new(old)
	_check("akış: ana menü", menu.scene_file_path == SceneFlow.MENU_PATH, menu.scene_file_path)
	menu.menu_buttons["continue"].pressed.emit()
	var cc: Node = await _wait_new(menu)
	_check("akış: Devam → Komuta Merkezi", cc.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, cc.scene_file_path)
	cc.shell.get_nav_button("missions").pressed.emit()
	var center: Node = await _wait_new(cc)
	_check("akış: Görev Merkezi", center.scene_file_path == SceneFlow.MISSION_CENTER_PATH, center.scene_file_path)
	var chosen: String = center.mission_id
	center.prepare_button.pressed.emit()
	var briefing: Node = await _wait_new(center)
	_check("akış: Görev Hazırlığı görev seçili", briefing.scene_file_path == SceneFlow.BRIEFING_PATH
		and briefing.mission_id == chosen, briefing.scene_file_path)
	var fill: Button = _find_button(briefing, Texts.t("prep.fill"))
	if fill != null:
		fill.pressed.emit()
	var credits_before: int = SaveService.load_or_create(_catalog)["state"].credits
	briefing.start_button.pressed.emit()
	var mission: Node = await _wait_new(briefing)
	_check("akış: görev başlar (tek görev sahnesi)", mission.name == "MissionScene"
		and root.get_children().filter(func(n): return n.name == "MissionScene").size() == 1, mission.name)
	_check("akış: görev sahnesi kaydı değiştirmez", SaveService.load_or_create(_catalog)["state"].credits == credits_before, null)
	mission._controller.abandon()
	var debrief: Node = await _wait_new(mission)
	_check("akış: Görev Sonucu", debrief.scene_file_path == SceneFlow.DEBRIEFING_PATH, debrief.scene_file_path)
	var saved: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("akış: sonuç kayda bir kez işlenir", saved.history.size() == 41, saved.history.size())
	debrief.to_base_button.pressed.emit()
	var back: Node = await _wait_new(debrief)
	_check("akış: Üsse Dön → Komuta Merkezi, son görev listede", back.scene_file_path == SceneFlow.COMMAND_CENTER_PATH
		and _has_text(back.history_list, Texts.t("cc.history_row", [int(saved.history[-1]["day"]), str(saved.history[-1]["aircraft_name"])])),
		[Texts.t("cc.history_row", [int(saved.history[-1]["day"]), str(saved.history[-1]["aircraft_name"])]), _texts(back.history_list.get_child(0))])


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text and (node as Button).is_visible_in_tree():
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _texts(node: Node) -> Array:
	var found := []
	if node is Label:
		found.append(node.text)
	for child in node.get_children():
		found.append_array(_texts(child))
	return found


func _has_text(node: Node, text: String) -> bool:
	if node is Label and node.text == text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _wait_new(old: Node) -> Node:
	for i in 90:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready():
			break
	await process_frame
	return current_scene


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
