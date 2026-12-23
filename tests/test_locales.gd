extends SceneTree
## L10N-2 testleri: dil dosyalarının eşliği (aynı anahtarlar, aynı biçim argümanları, aynı satır yapısı), varsayılan
## dil, dil seçiminin kalıcılığı ve Ayarlar › Görüntü'den dil değiştirince ekranın yeni dilde yeniden kurulması.
## Gerçek kayda ve ayarlara dokunmaz.
##   godot --headless --path . --script tests/test_locales.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const FleetState := preload("res://scripts/core/fleet_state.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SettingsPanel := preload("res://scripts/ui/screens/settings_panel.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")

const SAVE := "user://test_locales_save.json"
const OPTIONS := "user://test_locales_options.json"

var _total := 0
var _failed := 0


func _init() -> void:
	SaveService.path = SAVE
	OptionsService.path = OPTIONS
	_clean()
	await process_frame
	root.size = Vector2i(1280, 720)
	_parity()
	_default_and_choice()
	await _menu_switch()
	await _command_center_switch()
	_clean()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _clean() -> void:
	for path in [SAVE, SAVE + ".old", SAVE + ".bak", SAVE + ".tmp", OPTIONS]:
		DirAccess.remove_absolute(path)


func _table(id: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/locales/%s.json" % id))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## Metindeki biçim belirteçleri sırasıyla (ör. ["d", "s"]); "%%" belirteç değildir. Bayrak ve genişlik atılır:
## iki dilde tür ve sıra aynı olmalı, yoksa Texts.t() argümanları yanlış yere koyar veya hata verir.
func _specs(text: String) -> Array:
	var regex := RegEx.new()
	regex.compile("%([+\\-0-9.]*)([a-zA-Z%])")
	var specs: Array = []
	for found in regex.search_all(text):
		if found.get_string(2) != "%":
			specs.append(found.get_string(2))
	return specs


func _parity() -> void:
	var en := _table("en")
	var tr := _table("tr")
	_check("iki dil dosyası da okunur", not en.is_empty() and not tr.is_empty(), [en.size(), tr.size()])
	var only_en: Array = en.keys().filter(func(key): return not tr.has(key))
	var only_tr: Array = tr.keys().filter(func(key): return not en.has(key))
	_check("anahtarlar iki dilde aynı", only_en.is_empty() and only_tr.is_empty(), [only_en, only_tr])
	var bad_types: Array = []
	var bad_specs: Array = []
	var bad_rows: Array = []
	var empty: Array = []
	for key in en:
		if not tr.has(key):
			continue
		if typeof(en[key]) != typeof(tr[key]):
			bad_types.append(key)
		elif typeof(en[key]) == TYPE_STRING:
			if _specs(en[key]) != _specs(tr[key]):
				bad_specs.append(key)
			if str(en[key]).strip_edges() == "" or str(tr[key]).strip_edges() == "":
				empty.append(key)
		elif typeof(en[key]) == TYPE_ARRAY and not key.begins_with("format."):   # format.* listeleri dile özgüdür (ör. tekil sözcükler)
			var same: bool = (en[key] as Array).size() == (tr[key] as Array).size()
			if key.ends_with(".steps") or key.ends_with(".tasks"):   # eğitim adımları: boş olmayan metin listesi (KURALLAR §78)
				for steps in [en[key], tr[key]]:
					for step in steps:
						if typeof(step) != TYPE_STRING or str(step).strip_edges() == "":
							same = false
				if not same:
					bad_rows.append(key)
				continue
			for rows in [en[key], tr[key]]:
				for row in rows:
					if typeof(row) != TYPE_ARRAY or (row as Array).size() != 2 or str(row[0]) == "" or str(row[1]) == "":
						same = false
			if not same:
				bad_rows.append(key)
	# İngilizcede "1 slots" yazılmaz (format.singular_words); Türkçede liste boştur, metin değişmez.
	Texts.load_locale("en")
	_check("İngilizcede tekil: 1 slot, 11 slots, 1,001 credits", Texts.t("hangar_v2.slots_value", [1]) == "1 slot"
		and Texts.t("hangar_v2.slots_value", [11]) == "11 slots" and Texts.t("logistics.credits_value", ["1,001"]) == "1,001 credits"
		and Texts.t("logistics.munition_pack", [1, "150", 1]) == "Pack of 1 · 150 credits · 1 day", Texts.t("hangar_v2.slots_value", [1]))
	Texts.load_locale("tr")
	_check("Türkçede sayı ekleri değişmez", Texts.t("hangar_v2.slots_value", [1]) == "1 yuva", Texts.t("hangar_v2.slots_value", [1]))
	_check("değer türleri iki dilde aynı", bad_types.is_empty(), bad_types)
	_check("biçim argümanları iki dilde aynı tür ve sırada", bad_specs.is_empty(), bad_specs)
	_check("boş metin yok", empty.is_empty(), empty)
	_check("bilgi kartı satırları iki dilde aynı yapıda", bad_rows.is_empty(), bad_rows)
	# Özel adlar çevrilmez; diğer metinler gerçekten çevrilmiştir.
	_check("özel adlar korunur", en["data.aircraft.uav_tb2.name"] == tr["data.aircraft.uav_tb2.name"]
		and en["data.munition.light.name"] == tr["data.munition.light.name"], en["data.aircraft.uav_tb2.name"])
	_check("metinler çevrilmiş", en["menu2.settings"] == "Settings" and tr["menu2.settings"] == "Ayarlar"
		and en["data.weather.clear.name"] == "Clear" and tr["data.weather.clear.name"] == "Açık", en["menu2.settings"])
	_check("pusula: iki dilde sekiz yön", str(en["compass.points"]).split(" ").size() == 8 and str(tr["compass.points"]).split(" ").size() == 8, en["compass.points"])
	_check("dil adları kendi dillerinde", en["language.tr"] == "Türkçe" and tr["language.en"] == "English", en["language.tr"])


func _default_and_choice() -> void:
	var catalog: RefCounted = CatalogLoader.new()
	_check("katalog yüklenir", catalog.load_all(), catalog.errors)
	_check("varsayılan dil İngilizce", catalog.settings["locale"] == "en" and catalog.language == "en"
		and Texts.current() == "en", catalog.language)
	_check("seçilebilir diller: en, tr", catalog.settings["languages"] == ["en", "tr"], catalog.settings["languages"])
	_check("katalog adları İngilizce", catalog.get_weather("clear")["display_name"] == "Clear"
		and str(catalog.get_mission("training_flight")["display_name"]) == "Training 1: First Flight",
		catalog.get_weather("clear")["display_name"])
	_check("pusula yönleri seçili dilde", Texts.compass(0.0) == "N" and Texts.compass(315.0) == "NW" and Texts.compass(359.0) == "N", Texts.compass(315.0))
	_check("hata başlığı seçili dilde", ErrorOverlay.data_title().begins_with("DATA ERROR"), ErrorOverlay.data_title())
	_check("yeni kayıtta uçak adı seçili dilde", str(FleetState.new_game(catalog).aircraft[0]["name"]).begins_with("UAV-"),
		FleetState.new_game(catalog).aircraft[0]["name"])
	_check("dil değişir: katalog adları Türkçe", catalog.localize("tr") and catalog.language == "tr"
		and catalog.get_weather("clear")["display_name"] == "Açık" and Texts.t("menu2.settings") == "Ayarlar",
		catalog.get_weather("clear")["display_name"])
	_check("pusula yönleri Türkçe", Texts.compass(0.0) == "K" and Texts.compass(315.0) == "KB", Texts.compass(315.0))
	_check("hata başlığı Türkçe", ErrorOverlay.data_title().begins_with("VERİ HATASI"), ErrorOverlay.data_title())
	# Kayıttaki otomatik uçak adları seçili dile çevrilir; oyuncuya ait olmayan kalıp dışı adlar aynen kalır.
	var fleet: RefCounted = FleetState.new_game(catalog)
	_check("Türkçede yeni uçak adı İHA", fleet.aircraft[0]["name"] == "İHA-01", fleet.aircraft[0]["name"])
	fleet.history.append({"day": 1, "mission_id": "training_flight", "success": true, "score": 10, "aircraft_uid": fleet.aircraft[0]["uid"], "aircraft_name": "İHA-01"})
	var saved: Dictionary = fleet.to_dict()
	saved["aircraft"][1]["name"] = "Kartal"
	catalog.localize("en")
	var load_errors := PackedStringArray()
	var english: RefCounted = FleetState.from_dict(saved, catalog, load_errors)
	_check("kayıttaki uçak adı İngilizcede UAV olur", english != null and english.aircraft[0]["name"] == "UAV-01"
		and english.history[0]["aircraft_name"] == "UAV-01", load_errors)
	_check("kalıp dışı ad aynen kalır", english != null and english.aircraft[1]["name"] == "Kartal", load_errors)
	catalog.localize("tr")
	var back: RefCounted = FleetState.from_dict(english.to_dict(), catalog, load_errors)
	_check("Türkçeye dönünce yine İHA", back != null and back.aircraft[0]["name"] == "İHA-01" and back.next_number == fleet.next_number, load_errors)
	OptionsService.save_language("tr")
	var second: RefCounted = CatalogLoader.new()
	_check("seçilen dil saklanır", second.load_all() and second.language == "tr", second.language)
	OptionsService.save_language("xx")
	var third: RefCounted = CatalogLoader.new()
	_check("bilinmeyen dil varsayılana döner", third.load_all() and third.language == "en", third.language)
	_clean()


## Ana menü › Ayarlar › Görüntü: Türkçe seçilince menü Türkçe yeniden kurulur ve ayarlar aynı sekmede açık kalır.
func _menu_switch() -> void:
	SceneFlow.go_to_menu(self)
	var menu: Node = await _wait_scene("main_menu", null)
	_check("menü İngilizce açılır", menu.menu_buttons["settings"].text == "Settings", menu.menu_buttons["settings"].text)
	var panel: Control = menu.settings_panel
	panel.open()
	panel.set_tab("display")
	_check("dil seçimi Görüntü sekmesinde", panel.language_buttons.size() == 2 and panel.language_buttons["en"].button_pressed
		and panel.language_buttons["tr"].text == "Türkçe" and panel.language_buttons["tr"].is_visible_in_tree(),
		panel.language_buttons.keys())
	panel.language_buttons["en"].pressed.emit()
	await process_frame
	_check("aynı dil seçilince ekran yeniden kurulmaz", current_scene == menu and is_instance_valid(menu), current_scene)
	panel.language_buttons["tr"].pressed.emit()
	var turkish: Node = await _wait_scene("main_menu", menu)
	_check("menü Türkçe yeniden kurulur", turkish != null and turkish.menu_buttons["settings"].text == "Ayarlar",
		turkish.menu_buttons["settings"].text if turkish != null else "yok")
	_check("seçim kaydedilir", OptionsService.load_language(["en", "tr"], "en") == "tr",
		OptionsService.load_language(["en", "tr"], "en"))
	_check("ayarlar aynı sekmede açık kalır", turkish.settings_panel.visible and turkish.settings_panel.tab_id == "display"
		and turkish.settings_panel.language_buttons["tr"].button_pressed, turkish.settings_panel.tab_id)
	_check("yeniden açılma bir kezliktir", SettingsPanel.reopen_tab == "", SettingsPanel.reopen_tab)
	turkish.settings_panel.language_buttons["en"].pressed.emit()
	var english: Node = await _wait_scene("main_menu", turkish)
	_check("İngilizceye geri dönülür", english != null and english.menu_buttons["settings"].text == "Settings"
		and Texts.current() == "en", Texts.current())
	english.settings_panel.visible = false


## Komuta Merkezi › Ayarlar: aynı katalog yeni dile çevrilir, ekran yeniden kurulur.
func _command_center_switch() -> void:
	var catalog: RefCounted = CatalogLoader.new()
	catalog.load_all()
	SaveService.save(FleetState.new_game(catalog))
	var before := current_scene
	SceneFlow.go_to_base(self, catalog)
	var center: Node = await _wait_scene("command_center", before)
	_check("Komuta Merkezi İngilizce açılır", center.next_day_button.text == "Next Day", center.next_day_button.text)
	center.settings_panel.open()
	center.settings_panel.set_tab("display")
	center.settings_panel.language_buttons["tr"].pressed.emit()
	var turkish: Node = await _wait_scene("command_center", center)
	_check("Komuta Merkezi Türkçe yeniden kurulur", turkish != null and turkish.next_day_button.text == "Sonraki Gün",
		turkish.next_day_button.text if turkish != null else "yok")
	_check("aynı katalog yeni dilde", turkish.catalog == catalog and catalog.language == "tr"
		and catalog.get_weather("clear")["display_name"] == "Açık", catalog.language)
	_check("ayarlar Görüntü sekmesinde açık", turkish.settings_panel.visible and turkish.settings_panel.tab_id == "display",
		turkish.settings_panel.tab_id)
	turkish.queue_free()
	await process_frame


## Geçerli sahne `previous` dışında, verilen sahne dosyası (uzantısız ad) açılana kadar bekler (en çok 120 kare).
func _wait_scene(scene_name: String, previous: Node) -> Node:
	for i in 120:
		await process_frame
		if current_scene != null and current_scene != previous and current_scene.scene_file_path.get_file().get_basename() == scene_name and current_scene.is_node_ready():
			await process_frame
			return current_scene
	return null


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
