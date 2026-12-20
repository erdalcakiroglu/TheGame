extends SceneTree
## UI-08 testleri (UI/UX v2.0 §24): Görev Sonucu (debriefing), Görev Kayıtları (geçmiş, en iyi puanlar, istatistik).
## Kabul: sonuç ve geçmiş kayıtla eşleşir; boş geçmiş düzgün görünür; sonuç ekranını tekrar açmak kaydı/ödülü
## çoğaltmaz. Gerçek kayda ve ayarlara dokunmaz. Çalıştırma:
##   godot --headless --path . --script tests/test_records.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const RecordsScreen := preload("res://scripts/ui/screens/records_screen.gd")

const SAVE := "user://test_records_save.json"
const OPTIONS := "user://test_records_options.json"

var _total := 0
var _failed := 0
var _catalog: RefCounted
var _missions: Array = []


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	_clean()
	OptionsService.forced_language = "tr"   # beklenen metinler Türkçe (varsayılan dil İngilizce)
	await process_frame
	root.size = Vector2i(1280, 720)
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	load("res://tests/fixed_balance.gd").pin_start(_catalog)
	Texts.load_locale(_catalog.language)
	_missions = _catalog.get_scored_missions().map(func(m): return str(m["id"]))
	await _debrief_success()
	await _harbor_completion()
	await _debrief_failure()
	await _debrief_without_fleet()
	await _no_duplicate_reward()
	_stats_math()
	await _history_screen()
	await _history_empty()
	await _stats_screen()
	await _layout()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


## 23 kayıt: görevler sırayla, çift sıradakiler başarılı; ilk görevin en iyi puanı 500.
func _sample_state(count := 23) -> RefCounted:
	var state: RefCounted = FleetState.new_game(_catalog)
	for i in count:
		var mission_id: String = _missions[i % 2]
		var success := i % 2 == 0
		state.history.append({"day": i + 1, "mission_id": mission_id, "success": success, "score": 100 + i * 10 if success else 0,
			"aircraft_uid": "ac_%d" % (1 + i % 3), "aircraft_name": "İHA-0%d" % (1 + i % 3)})
		if i == 22:
			state.history[-1].merge({"elapsed": 125, "credit_delta": -80})
		if success:
			state.best_scores[mission_id] = maxi(int(state.best_scores.get(mission_id, 0)), 100 + i * 10)
	return state


func _result(success: bool, fleet: Dictionary) -> Dictionary:
	var result := {"success": success, "mission_id": _missions[0], "difficulty_id": "", "reason": "objectives_done" if success
		else "aircraft_lost", "elapsed": 125, "aircraft_hp": 60, "aircraft_max_hp": 100, "energy_left": 40, "objective": "strike",
		"targets_down": 2, "targets_total": 3, "munitions_used": {}, "score": 313, "seed": 1234, "aircraft_uid": "ac_1"}
	if not fleet.is_empty():
		result["fleet"] = fleet
	return result


func _fleet(status: String, credits := 5000) -> Dictionary:
	return {"name": "İHA-01", "status": status, "repair_days": 2 if status == "damaged" else 0, "delivery_days": 0,
		"reward": 900, "ammo_cost": 0, "repair_cost": 300 if status == "damaged" else 0, "credits": credits, "others": [],
		"munitions": {"light": 16, "standard": 4, "heavy": 0}, "munitions_used": {"standard": 2}, "munitions_lost": {},
		"munitions_returned": {} if status == "lost" else {"light": 1}, "munition_delivery": {}}


func _open_results(result: Dictionary, loadout := {}) -> Node:
	var old := current_scene
	SceneFlow.go_to_results(self, result, _catalog, loadout, "clear")
	return await _wait_new(old)


func _open_records(tab_id := "history") -> Node:
	var old := current_scene
	SceneFlow.go_to_records(self, _catalog, tab_id)
	return await _wait_new(old)


func _wait_new(old: Node) -> Node:
	for i in 60:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready():
			break
	await process_frame
	return current_scene


func _harbor_completion() -> void:
	var outcome := _fleet("ok")
	var gift := str(_catalog.get_aircraft("uav_kizilelma")["display_name"])
	outcome["bonus"] = 250
	outcome["level_up"] = {"level": 3, "gifts": [gift]}
	var result := _result(true, outcome)
	result["mission_id"] = "harbor_final"
	var screen := await _open_results(result)
	_check("kıyı finali ilerlemeyi, seviyeyi ve hediyeyi ayrı gösterir",
		_find_text(screen.details, Texts.t("debrief.harbor_done"))
		and _find_text(screen.details, Texts.t("debrief.harbor_level"))
		and _find_text(screen.details, gift), null)
	_check("ek kredi ödüle dahil gösterilir", _find_text(screen.details, Texts.t("debrief.bonus_earned", [250])), null)
	outcome.erase("bonus")
	outcome.erase("level_up")
	screen = await _open_results(result)
	_check("tekrarda hediye duyurusu yok", _find_text(screen.details, Texts.t("debrief.harbor_done"))
		and not _find_text(screen.details, Texts.t("debrief.gift")) and not _find_text(screen.details, Texts.t("debrief.bonus")), null)
	result["mission_id"] = "basin_final"
	screen = await _open_results(result)
	_check("kariyer kapanışında 8/8 görünür ve hediye yok", _find_text(screen.details, Texts.t("route.complete"))
		and _find_text(screen.details, Texts.t("route.career")) and not _find_text(screen.details, Texts.t("debrief.gift")), null)


func _debrief_success() -> void:
	var state := _sample_state(1)
	SaveService.save(state)
	var screen: Node = await _open_results(_result(true, _fleet("ok")))
	_check("Görev Sonucu açılır", screen.scene_file_path == SceneFlow.DEBRIEFING_PATH, screen.scene_file_path)
	_check("başarı başlığı metinle", screen.title_label.text == Texts.t("result.success"), screen.title_label.text)
	_check("dört özet kartı (puan, süre, hedef, kredi)", screen.cards.keys() == ["score", "time", "targets", "credits"], screen.cards.keys())
	_check("puan kartı sonuçtaki puan", screen.cards["score"].get_value() == "313", screen.cards["score"].get_value())
	_check("puan kartında kayıttaki en iyi puan", screen.cards["score"].get_sub() == Texts.t("debrief.best", ["100"]),
		screen.cards["score"].get_sub())
	_check("süre kartı dd:ss", screen.cards["time"].get_value() == "02:05", screen.cards["time"].get_value())
	_check("hedef kartı", screen.cards["targets"].get_value() == "2/3", screen.cards["targets"].get_value())
	_check("net kredi = ödül − mühimmat (0) − tamir", screen.cards["credits"].get_value() == "+900", screen.cards["credits"].get_value())
	_check("bakiye sonuçtan", screen.cards["credits"].get_sub() == Texts.t("debrief.balance", ["5.000"]), screen.cards["credits"].get_sub())
	_check("depo satırları: dönen ve depo (§72)", _find_text(screen.details, Texts.t("debrief.returned"))
		and _find_text(screen.details, Texts.t("result.munition_row", ["MAM-C", 1]))
		and _find_text(screen.details, Texts.t("debrief.depot"))
		and _find_text(screen.details, "MAM-C ×16, MAM-L ×4, MAM-T ×0")
		and not _find_text(screen.details, Texts.t("debrief.lost_munitions")), null)
	_check("kredi dökümünde mühimmat yok", _find_text(screen.details, Texts.t("debrief.credits_row", ["+900", "0"])), null)
	_check("tekrar dene açık, neden yok", not screen.retry_button.disabled and not screen.block_label.visible, screen.block_label.text)
	_check("birincil eylem Üsse Dön", screen.to_base_button.text == Texts.t("result.to_base")
		and screen.to_base_button.theme_type_variation == &"KitPrimary", screen.to_base_button.theme_type_variation)
	_check("Üsse Dön odakta (Enter ile)", screen.to_base_button.has_focus(), null)
	screen.to_base_button.pressed.emit()
	var base: Node = await _wait_new(screen)
	_check("Üsse Dön → Komuta Merkezi", base.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, base.scene_file_path)


func _debrief_failure() -> void:
	var screen: Node = await _open_results(_result(false, _fleet("lost")))
	_check("başarısızlık başlığı", screen.title_label.text == Texts.t("result.failed"), screen.title_label.text)
	var reason := Texts.t("result.retry_blocked_lost", ["İHA-01"])
	_check("kaybedilen uçakla tekrar deneme kapalı, neden yazılı", screen.retry_button.disabled
		and screen.retry_button.tooltip_text == reason and screen.block_label.visible and screen.block_label.text == reason,
		screen.block_label.text)
	_check("hazırlığa dönüş de kapalı", screen.prep_button.disabled, null)
	var chip_text := _find_text(screen.details, Texts.t("debrief.status_lost"))
	_check("uçak durumu: KAYBEDİLDİ etiketi", chip_text, null)
	_check("kayıp sonrası sipariş ipucu", _find_text(screen.details, Texts.t("result.fleet_order_hint")), null)
	_check("düşen uçak: depoya dönen —", _find_text(screen.details, Texts.t("result.none_returned")), null)
	var pack := _fleet("lost")
	pack["munitions_lost"] = {"light": 2}
	pack["munition_delivery"] = {"munition_id": "light", "count": 4, "days": 1}
	screen = await _open_results(_result(false, pack))
	_check("yitirilen satırı ve ücretsiz paket", _find_text(screen.details, Texts.t("debrief.lost_munitions"))
		and _find_text(screen.details, Texts.t("result.munition_row", ["MAM-C", 2]))
		and _find_text(screen.details, Texts.t("result.pack_delivery", ["MAM-C", 4, 1])), null)
	# Aynı tipte hazır yedek varsa tekrar deneme onunla açılır (KURALLAR §29).
	var type_id := str(_catalog.settings["fleet_settings"]["aircraft_id"])
	var lost := _fleet("lost")
	lost["type_id"] = type_id
	screen = await _open_results(_result(false, lost))
	var spare_name := str(screen.state.get_aircraft("ac_2")["name"])
	_check("kayıpta hazır yedekle tekrar deneme açık, yedek yazılı", not screen.retry_button.disabled
		and not screen.prep_button.disabled and screen.retry_uid == "ac_2"
		and screen.block_label.text == Texts.t("result.retry_spare_lost", ["İHA-01", spare_name]),
		[screen.retry_uid, screen.block_label.text])
	var fleet_state: RefCounted = screen.state
	fleet_state.get_aircraft("ac_2")["repair_days"] = 1
	_check("tamirdeki uçak yedek sayılmaz", FleetRules.spare_aircraft(fleet_state, type_id, "ac_1").get("uid", "") == "ac_3", null)
	_check("başka tipte yedek yok", FleetRules.spare_aircraft(fleet_state, "no_such_type", "ac_1").is_empty(), null)
	fleet_state.get_aircraft("ac_3")["repair_days"] = 2
	SaveService.save(fleet_state)
	screen = await _open_results(_result(false, lost))
	_check("hazır yedek yoksa tekrar deneme kapalı", screen.retry_button.disabled and screen.prep_button.disabled
		and screen.block_label.text == Texts.t("result.retry_blocked_lost", ["İHA-01"]), screen.block_label.text)
	fleet_state.get_aircraft("ac_2")["repair_days"] = 0
	fleet_state.get_aircraft("ac_3")["repair_days"] = 0
	SaveService.save(fleet_state)
	screen = await _open_results(_result(true, _fleet("ok", 10)), {"standard": 5})
	_check("depo yetmezse tekrar deneme kapalı (§72)", screen.retry_button.disabled
		and screen.block_label.text == Texts.t("result.retry_blocked_stock"), screen.block_label.text)
	_check("depo yetmezse hazırlık açık", not screen.prep_button.disabled, null)


## Hangarda olmayan uçakla oynanan görev: kredi kartı ve uçak satırı gösterilmez (veri uydurulmaz).
func _debrief_without_fleet() -> void:
	var screen: Node = await _open_results(_result(true, {}))
	_check("filo sonucu yoksa kredi kartı yok", screen.cards.keys() == ["score", "time", "targets"], screen.cards.keys())
	_check("filo sonucu yoksa uçak satırı yok", not _find_text(screen.details, Texts.t("debrief.aircraft")), null)


## Uçtan uca: görev biter → kayıt bir kez işlenir → sonuç ekranını tekrar açmak kaydı değiştirmez.
func _no_duplicate_reward() -> void:
	_clean()
	var fresh: RefCounted = SaveService.load_or_create(_catalog)["state"]
	var credits_before: int = fresh.credits
	var old := current_scene
	SceneFlow.start_mission(self, _catalog, {"standard": 1}, "clear", _missions[0], "ac_2", "")
	var mission: Node = await _wait_new(old)
	_check("görev sahnesi açılır", mission.name == "MissionScene", mission.name)
	mission._controller.abandon()
	var screen: Node = await _wait_new(mission)
	_check("görev bitince Görev Sonucu açılır", screen.scene_file_path == SceneFlow.DEBRIEFING_PATH, screen.scene_file_path)
	var saved: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("geçmişe bir kayıt eklendi", saved.history.size() == 1 and saved.history[0]["aircraft_uid"] == "ac_2", saved.history)
	_check("süre ve bakiye farkı kayıttan geri okunur", saved.history[0].get("elapsed", -1) == int(screen.result["elapsed"])
		and saved.history[0].get("credit_delta") == saved.credits - credits_before, saved.history[0])
	var fleet: Dictionary = screen.result.get("fleet", {})
	_check("bakiye kayıtla eşleşir", int(fleet.get("credits", -1)) == saved.credits
		and screen.shell.get_status("credits").replace(".", "") == str(saved.credits), [fleet.get("credits"), saved.credits])
	_check("mühimmat ödenmez: gider 0, bakiye önceki + ödül", int(fleet["ammo_cost"]) == 0 and saved.credits == credits_before + int(fleet["reward"]), saved.credits)
	var bytes := FileAccess.get_file_as_bytes(SAVE)
	for i in 2:
		screen = await _open_results(screen.result, screen.loadout)
	var again: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("tekrar açma geçmişi çoğaltmaz", again.history.size() == 1, again.history.size())
	_check("tekrar açma krediyi değiştirmez", again.credits == saved.credits, again.credits)
	_check("tekrar açma kayıt dosyasını yazmaz", FileAccess.get_file_as_bytes(SAVE) == bytes, null)
	var records: Node = await _open_records()
	_check("geçmiş ekranı yeni kaydı gösterir", records.table_rows.get_child_count() == 1
		and _same(records.table_rows.get_child(0).get_meta("item"), saved.history[0]), records.table_rows.get_child_count())


func _stats_math() -> void:
	var state := _sample_state()
	var stats: Dictionary = RecordsScreen.compute_stats(state.history, state.best_scores, _catalog)
	_check("istatistik: toplam, başarı, başarısız", stats["total"] == 23 and stats["successes"] == 12 and stats["failures"] == 11,
		[stats["total"], stats["successes"], stats["failures"]])
	_check("istatistik: başarı oranı yuvarlanır", stats["rate"] == 52, stats["rate"])
	var sum := 0
	for item in state.history:
		sum += int(item["score"])
	_check("istatistik: ortalama ve en yüksek puan", stats["average"] == roundi(sum / 23.0) and stats["top"] == 320,
		[stats["average"], stats["top"]])
	_check("istatistik: tamamlanan görev best_scores'tan", stats["completed"] == 1 and stats["mission_total"] == _missions.size(),
		[stats["completed"], stats["mission_total"]])
	_check("istatistik: görev başına", stats["missions"][_missions[0]] == {"flights": 12, "successes": 12}
		and stats["missions"][_missions[1]] == {"flights": 11, "successes": 0}, stats["missions"])
	_check("istatistik: uçak başına", stats["aircraft"]["ac_1"]["flights"] == 8 and stats["aircraft"]["ac_1"]["name"] == "İHA-01",
		stats["aircraft"])
	_check("istatistik: en çok uçan uçak üstte", stats["aircraft_order"] == ["ac_1", "ac_2", "ac_3"], stats["aircraft_order"])
	var empty: Dictionary = RecordsScreen.compute_stats([], {}, _catalog)
	_check("boş geçmiş: sıfırlar, bölme hatası yok", empty["total"] == 0 and empty["rate"] == 0 and empty["average"] == 0, empty)


func _history_screen() -> void:
	var state := _sample_state()
	SaveService.save(state)
	var screen: Node = await _open_records()
	_check("Kayıtlar açılır, geçmiş sekmesi", screen.scene_file_path == SceneFlow.RECORDS_PATH and screen.pages["history"].visible
		and not screen.pages["stats"].visible, screen.tab_id)
	_check("ilk sayfa 10 satır", screen.table_rows.get_child_count() == RecordsScreen.PAGE_SIZE, screen.table_rows.get_child_count())
	var first: Dictionary = screen.table_rows.get_child(0).get_meta("item")
	_check("en yeni üstte", _same(first, state.history[-1]), first)
	var cells: Array = screen.table_rows.get_child(0).get_children()
	_check("geçmişte görev süresi ve net kredi", cells[2].tooltip_text == Texts.t("records.flight_details", [2, 5, -80])
		and cells[2].tooltip_text.contains("02:05") and cells[2].tooltip_text.contains("-80"), cells[2].tooltip_text)
	_check("sütunlar: gün, uçak, görev, sonuç, puan", cells.size() == 5 and cells[0].text == Texts.t("records.day", [23])
		and cells[1].text == "İHA-02" and cells[2].text == str(_catalog.get_mission(_missions[0])["display_name"])
		and cells[4].text == "320", cells.map(func(c): return c.get("text")))
	_check("sayfa göstergesi 1/3", screen.pager.visible and screen.page_label.text == Texts.t("records.page", [1, 3]), screen.page_label.text)
	_check("ilk sayfada geri kapalı", screen.prev_button.disabled and not screen.next_button.disabled, null)
	screen.next_button.pressed.emit()
	screen.set_page(2)
	_check("son sayfa 3 satır, ileri kapalı", screen.table_rows.get_child_count() == 3 and screen.next_button.disabled,
		screen.table_rows.get_child_count())
	_check("son sayfanın son satırı en eski kayıt", _same(screen.table_rows.get_child(2).get_meta("item"), state.history[0]), null)
	screen.filter_buttons["success"].pressed.emit()
	_check("başarılı filtresi: 12 kayıt, sayfa başa döner", screen.filtered_history().size() == 12 and screen.page == 0
		and screen.filtered_history().all(func(i): return i["success"]), screen.filtered_history().size())
	_check("filtre düğmesinde sayı", screen.filter_buttons["failed"].text == Texts.t("records.filter_failed", [11]),
		screen.filter_buttons["failed"].text)
	_check("kayıt sayısı metni", screen.count_label.text == Texts.t("records.count", [12, 23]), screen.count_label.text)
	screen.set_mission_filter(_missions[1])
	_check("başarılı + ikinci görev: kayıt yok, boş durum", screen.filtered_history().is_empty()
		and screen.table_rows.get_child(0).has_method("get_title")
		and screen.table_rows.get_child(0).get_title() == Texts.t("records.filter_empty_title"), null)
	screen.table_rows.get_child(0).get_action_button().pressed.emit()
	_check("Filtreyi Temizle: bütün kayıtlar", screen.filtered_history().size() == 23 and screen.result_filter == "all"
		and screen.mission_picker.selected == 0, screen.filtered_history().size())
	screen.set_mission_filter(_missions[1])
	_check("görev filtresi", screen.filtered_history().size() == 11
		and screen.filtered_history().all(func(i): return i["mission_id"] == _missions[1]), screen.filtered_history().size())
	_check("görev seçicide yalnız uçulan görevler", screen.mission_picker.item_count == 3, screen.mission_picker.item_count)
	var best_rows: Array = screen.best_list.get_children()
	var scored: Array = best_rows.filter(func(r): return r.has_meta("mission_id"))
	_check("en iyi puan listesinde yalnız puanlı görevler", scored.size() < _missions.size() and best_rows.size() == scored.size() + 1
		and best_rows[-1].text == Texts.t("records.best_untried", [_missions.size() - scored.size()]), [scored.size(), best_rows.size()])
	_check("en iyi puan kayıttan", scored[0].get_child(1).text == "320", scored[0].get_child(1).text)
	_check("geçmiş ekranı kaydı değiştirmez", SaveService.load_or_create(_catalog)["state"].history.size() == 23, null)
	screen._unhandled_input(_escape())
	var base: Node = await _wait_new(screen)
	_check("Esc → Komuta Merkezi", base.scene_file_path == SceneFlow.COMMAND_CENTER_PATH, base.scene_file_path)


func _history_empty() -> void:
	SaveService.save(FleetState.new_game(_catalog))
	var screen: Node = await _open_records()
	var empty: Node = screen.table_rows.get_child(0)
	_check("boş geçmiş: boş durum", screen.table_rows.get_child_count() == 1 and empty.has_method("get_title")
		and empty.get_title() == Texts.t("cc.history_empty_title"), null)
	_check("boş geçmiş: sayfalama ve sayaç gizli", not screen.pager.visible and not screen.count_label.visible, null)
	_check("boş geçmiş: en iyi puan listesinde yalnız sayaç", screen.best_list.get_child_count() == 1
		and screen.best_list.get_child(0).text == Texts.t("records.best_untried", [_missions.size()]), screen.best_list.get_child_count())
	screen.set_tab("stats")
	var stats_empty: Node = screen.pages["stats"].get_child(0)
	_check("boş istatistik: boş durum", stats_empty.has_method("get_title")
		and stats_empty.get_title() == Texts.t("records.stats_empty_title"), null)
	empty.get_action_button().pressed.emit()
	var center: Node = await _wait_new(screen)
	_check("boş durum eylemi Görev Merkezi'ni açar", center.scene_file_path == SceneFlow.MISSION_CENTER_PATH, center.scene_file_path)


func _stats_screen() -> void:
	SaveService.save(_sample_state())
	var screen: Node = await _open_records("stats")
	_check("istatistik sekmesi açılır", screen.pages["stats"].visible and not screen.pages["history"].visible
		and screen.tab_buttons["stats"].button_pressed, null)
	_check("kartlar geçmişle eşleşir", screen.stat_cards["total"].get_value() == "23" and screen.stat_cards["rate"].get_value() == "%52"
		and screen.stat_cards["completed"].get_value() == "1/%d" % _missions.size(),
		[screen.stat_cards["total"].get_value(), screen.stat_cards["rate"].get_value()])
	_check("en yüksek puan alt satırda", screen.stat_cards["score"].get_sub() == Texts.t("records.stat_top", ["320"]),
		screen.stat_cards["score"].get_sub())
	screen.tab_buttons["history"].pressed.emit()
	_check("sekme değişir", screen.pages["history"].visible and screen.tab_id == "history", null)


## 1280x720 ve 21:9: birincil eylem ekranda, içerik taşmaz, tablo sütunları sığar.
func _layout() -> void:
	SaveService.save(_sample_state())
	for path in [SceneFlow.DEBRIEFING_PATH, SceneFlow.RECORDS_PATH]:
		var host := Control.new()
		root.add_child(host)
		var screen: Control = load(path).instantiate()
		if path == SceneFlow.DEBRIEFING_PATH:
			screen.result = _result(false, _fleet("damaged"))
		screen.catalog = _catalog
		host.add_child(screen)
		for width in [1280.0, 2240.0]:
			host.size = Vector2(width, 720)
			for i in 3:
				await process_frame
			var label := "%s %dx720" % [path.get_file().get_basename(), int(width)]
			var area := Rect2(Vector2.ZERO, host.size)
			if path == SceneFlow.DEBRIEFING_PATH:
				var button: Rect2 = screen.to_base_button.get_global_rect()
				_check(label + ": Üsse Dön ekranda", area.encloses(button) and button.size.y >= 30.0, button)
				var row: Control = screen.cards["score"].get_parent()
				_check(label + ": kartlar içerik genişliğinde", screen.shell.content.get_global_rect().encloses(row.get_global_rect()),
					[row.get_global_rect(), screen.shell.content.get_global_rect()])
				_check(label + ": blok nedeni ekranda", area.encloses(screen.block_label.get_global_rect()), screen.block_label.get_global_rect())
			else:
				var table: Rect2 = screen.table_rows.get_parent().get_global_rect()
				var best: Rect2 = screen.best_list.get_parent().get_parent().get_parent().get_global_rect()
				_check(label + ": tablo ve en iyi puanlar çakışmaz", not table.intersects(best) and area.encloses(best), [table, best])
				_check(label + ": sayfalama ekranda", area.encloses(screen.next_button.get_global_rect()), screen.next_button.get_global_rect())
				var cells: Array = screen.table_rows.get_child(0).get_children()
				_check(label + ": puan sütunu tablo içinde", table.encloses(cells[4].get_global_rect()), cells[4].get_global_rect())
		host.queue_free()
		await process_frame


## Kayıttan okunan sayılar kesirli gelir: alanlar değerce karşılaştırılır.
func _same(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("day", -1)) == int(b.get("day", -2)) and int(a.get("score", -1)) == int(b.get("score", -2)) 		and str(a.get("mission_id")) == str(b.get("mission_id")) and str(a.get("aircraft_uid")) == str(b.get("aircraft_uid")) 		and bool(a.get("success")) == bool(b.get("success"))


func _find_text(node: Node, text: String) -> bool:
	if node is Label and node.text == text:
		return true
	for child in node.get_children():
		if _find_text(child, text):
			return true
	return false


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
