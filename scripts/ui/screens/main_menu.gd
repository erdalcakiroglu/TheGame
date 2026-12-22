extends Control
## Ana menü, oyunun ana sahnesi (UI/UX v2.0 §17, UI-02). Solda logo ve çerçevesiz menü, sağda 3D hangar arka planı,
## sağ altta gerçek kayıt özeti: üsse geçiş, onaylı yeni oyun, ayarlar, kontroller, çıkış.
## Katalog ve dil dosyası açılışta doğrulanır (bozuk veri burada görünür). Kayıt ve kurallar mevcut servislerle okunur/değişir.
## Görüntü kalitesi Düşük ise 3D arka plan kurulmaz (sabit zemin); menü her durumda çalışır.

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const SoundBank := preload("res://scripts/core/sound_bank.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const Quality := preload("res://scripts/view3d/quality.gd")
const MenuHangar := preload("res://scripts/view3d/menu_hangar.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const Toast := preload("res://scripts/ui/kit/components/toast.gd")
const ConfirmDialog := preload("res://scripts/ui/kit/components/confirm_dialog.gd")
const OverlayPanel := preload("res://scripts/ui/kit/components/overlay_panel.gd")
const MapPicker := preload("res://scripts/ui/screens/map_picker.gd")
const SettingsPanel := preload("res://scripts/ui/screens/settings_panel.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SuspendedMission := preload("res://scripts/core/suspended_mission.gd")
const MissionSaveService := preload("res://scripts/core/mission_save_service.gd")

const MENU_ITEMS := ["resume_mission", "continue", "explore", "new_career", "settings", "controls", "quit"]

var catalog: RefCounted
var state: RefCounted
var save_status := ""            # loaded | new | corrupt (SaveService.load_or_create)
var daily_credit := 0            # bu açılışta verilen günlük kredi (KURALLAR §72)
var suspended := {}              # askıdaki görev: SuspendedMission.check()
var menu_buttons := {}           # kimlik -> düğme
var summary_values := {}         # day / fleet / credits -> Label
var save_chip: PanelContainer
var backdrop: Node3D             # 3D hangar; Düşük kalitede veya kurulamazsa null
var background_holder: Control
var settings_panel: Control
var controls_panel: Control
var map_picker: Control          # serbest uçuş için harita seçimi; birden çok harita kuruluysa açılır
var new_career_dialog: ConfirmationDialog
var toast: PanelContainer

var _last_focus: Control


func _ready() -> void:
	WindowControls.ensure(get_tree())
	theme = UiThemeV2.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	catalog = CatalogLoader.new()
	if not catalog.load_all():
		_show_errors(catalog.errors)
		return
	var locale_error := Texts.load_locale(catalog.language)
	if locale_error != "":
		_show_errors(PackedStringArray([locale_error]))
		return
	var loaded := SaveService.load_or_create(catalog)
	state = loaded["state"]
	save_status = loaded["status"]
	# Günlük kredi (KURALLAR §72): oyun bu takvim gününde ilk kez açılıyorsa verilir ve kaydedilir.
	daily_credit = FleetRules.grant_daily_credit(state, catalog, Time.get_date_string_from_system())
	if daily_credit > 0:
		SaveService.save(state)
	suspended = SuspendedMission.check(catalog)
	background_holder = Control.new()
	background_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	background_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background_holder)
	build_background()
	_build_shade()
	_build_menu()
	_build_summary()
	_build_layers()
	_show_save(loaded["errors"])
	if daily_credit > 0 and toast.get_message() == "":
		toast.show_message(Texts.t("menu2.daily_credit", [daily_credit]), Toast.Kind.SUCCESS, 5.0, UiTokens.px(UiTokens.SCREEN_EDGE))
	SoundBank.warm_up(catalog)   # önbellekte olanlar yeniden üretilmez
	var sfx := SfxPlayer.new()
	sfx.setup(catalog)
	add_child(sfx)
	settings_panel.build()
	sfx.attach_buttons(self)
	_first_item().grab_focus.call_deferred()


# --- Arka plan ---------------------------------------------------------------------------------------------------

## 3D hangarı (yeniden) kurar. Düşük kalitede sabit, koyu bir zemin gösterilir.
func build_background() -> void:
	for child in background_holder.get_children():
		child.queue_free()
	backdrop = null
	var fallback := TextureRect.new()
	fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	fallback.texture = _gradient([UiTokens.SURFACE_2, UiTokens.BG_BASE], [0.0, 1.0], GradientTexture2D.FILL_RADIAL,
		Vector2(0.68, 0.45), Vector2(1.25, 1.1))
	background_holder.add_child(fallback)
	var view: Dictionary = ViewSettings.read()
	var quality: Dictionary = view.get("quality", {})
	if quality.is_empty():
		return
	var id := Quality.current_id(quality)
	var level: Dictionary = {}
	for item in quality["levels"]:
		if item["id"] == id:
			level = item
	if id == "low" or level.is_empty():
		return
	var container := SubViewportContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_holder.add_child(container)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	# Sahne küçük ve durağan: görev içi ölçek (render_scale) burada uygulanmaz, kenarlar tam çözünürlükte çizilir.
	viewport.scaling_3d_scale = 1.0
	viewport.msaa_3d = Viewport.MSAA_4X if id in ["high", "ultra"] else Viewport.MSAA_2X
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	container.add_child(viewport)
	backdrop = MenuHangar.new()
	viewport.add_child(backdrop)
	var shown := _showcase_aircraft()
	backdrop.build(str(shown.get("type_id", "")), str(shown.get("name", "")), float(view.get("model_scale", 1.0)), level)
	backdrop.moving = not OptionsService.load_reduced_motion()   # hareketi azalt: kamera salınımı yok


## Arka planda gösterilecek uçak: bakımda olmayan ilk uçak, yoksa ilk uçak; filo boşsa hangar boş kalır.
func _showcase_aircraft() -> Dictionary:
	for entry in state.aircraft:
		if int(entry["repair_days"]) <= 0:
			return entry
	return state.aircraft[0] if not state.aircraft.is_empty() else {}


## Sol taraf menü okunurluğu için koyulaşır, alt kenar özet için hafifçe koyulaşır.
func _build_shade() -> void:
	var left := TextureRect.new()
	left.set_anchors_preset(Control.PRESET_FULL_RECT)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.texture = _gradient([Color(UiTokens.BG_BASE, 0.96), Color(UiTokens.BG_BASE, 0.82), Color(UiTokens.BG_BASE, 0.0)],
		[0.0, 0.3, 0.62], GradientTexture2D.FILL_LINEAR, Vector2(0, 0.5), Vector2(1, 0.5))
	add_child(left)
	var bottom := TextureRect.new()
	bottom.set_anchors_preset(Control.PRESET_FULL_RECT)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.texture = _gradient([Color(UiTokens.BG_BASE, 0.0), Color(UiTokens.BG_BASE, 0.7)], [0.62, 1.0],
		GradientTexture2D.FILL_LINEAR, Vector2(0.5, 0), Vector2(0.5, 1))
	add_child(bottom)


func _gradient(colors: Array, offsets: Array, fill: int, from: Vector2, to: Vector2) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray(colors)
	gradient.offsets = PackedFloat32Array(offsets)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = fill
	texture.fill_from = from
	texture.fill_to = to
	texture.width = 256
	texture.height = 256
	return texture


# --- Menü ve özet ------------------------------------------------------------------------------------------------

func _build_menu() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	margin.add_theme_constant_override("margin_left", UiTokens.px(96))
	margin.add_theme_constant_override("margin_top", UiTokens.px(88))
	margin.add_theme_constant_override("margin_bottom", UiTokens.px(UiTokens.SCREEN_EDGE * 2))
	add_child(margin)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(UiTokens.px(500), 0)
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	margin.add_child(column)
	var tagline := HBoxContainer.new()
	tagline.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	var mark := TextureRect.new()
	mark.texture = UiIcons.texture("aircraft", UiTokens.ACCENT, 26)
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tagline.add_child(mark)
	var tag := Label.new()
	tag.theme_type_variation = "KitCaption"
	tag.text = Texts.t("menu2.tagline")
	tagline.add_child(tag)
	column.add_child(tagline)
	_spacer(column, UiTokens.SPACE_L)
	var logo_box := VBoxContainer.new()
	logo_box.add_theme_constant_override("separation", -UiTokens.px(14))   # iki satır sıkı durur
	column.add_child(logo_box)
	for item in [["menu2.logo_top", UiTokens.TEXT_PRIMARY], ["menu2.logo_bottom", UiTokens.ACCENT]]:
		var logo := Label.new()
		logo.theme_type_variation = "KitLogo"
		logo.add_theme_font_size_override("font_size", UiTokens.px(72))
		logo.add_theme_color_override("font_color", item[1])
		logo.text = Texts.t(item[0])
		logo_box.add_child(logo)
	var underline := ColorRect.new()
	underline.color = UiTokens.ACCENT
	underline.custom_minimum_size = Vector2(UiTokens.px(80), 3)
	underline.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(underline)
	_spacer(column, UiTokens.SPACE_XXL)
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
	column.add_child(items)
	for id in MENU_ITEMS:
		if id == "explore" and catalog.packages.maps.is_empty():   # serbest uçuş: kurulu paket haritası gerekir
			continue
		var button := Button.new()
		button.theme_type_variation = "KitMenuItem"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = UiIcons.texture("forward", Color.WHITE, 18)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.custom_minimum_size = Vector2(UiTokens.px(440), UiTokens.px(60))
		button.add_theme_font_size_override("font_size", UiTokens.px(22))
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.text = Texts.t("save.resume" if id == "resume_mission" else "menu2." + id)
		if id == "explore":
			# Tek harita varsa adı satırda yazar ve doğrudan açılır; birden çoksa seçim penceresi açılır (KURALLAR §119).
			button.text = Texts.t("menu2.explore", [catalog.get_map(catalog.packages.first_map_id()).get("display_name", "")]) \
				if catalog.packages.maps.size() == 1 else Texts.t("menu2.explore_many")
		button.mouse_entered.connect(button.grab_focus)   # fare ve klavye aynı satırı vurgular
		button.pressed.connect(_on_item.bind(id))
		items.add_child(button)
		menu_buttons[id] = button
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(filler)
	var version := Label.new()
	version.theme_type_variation = "KitCaption"
	version.text = Texts.t("menu2.version", [str(ProjectSettings.get_setting("application/config/version", ""))])
	column.add_child(version)


func _spacer(parent: Control, reference: int) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, UiTokens.px(reference))
	parent.add_child(gap)


## Sağ altta kayıt özeti: üs günü, filo (sahip olunan / sınır), kredi. Değerler kayıttan gelir; uydurma değer yoktur.
func _build_summary() -> void:
	var anchor := VBoxContainer.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	anchor.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor.offset_right = -UiTokens.px(UiTokens.SCREEN_EDGE * 2)
	anchor.offset_bottom = -UiTokens.px(UiTokens.SCREEN_EDGE * 2)
	anchor.alignment = BoxContainer.ALIGNMENT_END
	anchor.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	add_child(anchor)
	save_chip = StatusChip.make(StatusChip.Kind.INFO, "")
	save_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	save_chip.visible = false
	anchor.add_child(save_chip)
	var panel := PanelContainer.new()   # yarı saydam yüzey: arkadaki hangar hafifçe görünür
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiTokens.SURFACE_1, 0.82)
	box.border_color = UiTokens.SURFACE_BORDER
	box.set_border_width_all(1)
	box.set_corner_radius_all(UiTokens.px(UiTokens.RADIUS))
	box.content_margin_left = UiTokens.px(UiTokens.SPACE_XL)
	box.content_margin_right = UiTokens.px(UiTokens.SPACE_XL)
	box.content_margin_top = UiTokens.px(UiTokens.SPACE_M)
	box.content_margin_bottom = UiTokens.px(UiTokens.SPACE_M)
	panel.add_theme_stylebox_override("panel", box)
	anchor.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(56))
	panel.add_child(row)
	for item in [["day", "menu2.day"], ["fleet", "menu2.fleet"], ["credits", "menu2.credits"]]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		var caption := Label.new()
		caption.theme_type_variation = "KitCaption"
		caption.text = Texts.t(item[1])
		column.add_child(caption)
		var value := Label.new()
		value.theme_type_variation = "KitKPI"
		column.add_child(value)
		row.add_child(column)
		summary_values[item[0]] = value
	summary_values["credits"].add_theme_color_override("font_color", UiTokens.WARNING)


func _build_layers() -> void:
	settings_panel = SettingsPanel.new()
	settings_panel.quality_changed.connect(func(_id: String): build_background())
	settings_panel.motion_changed.connect(func(reduced: bool):
		if backdrop != null:
			backdrop.moving = not reduced)
	settings_panel.languages = catalog.settings["languages"]
	settings_panel.language_changed.connect(func(_id: String): SceneFlow.go_to_menu(get_tree()))   # katalog yeni dilde yeniden yüklenir
	settings_panel.closed.connect(_restore_focus)
	add_child(settings_panel)
	controls_panel = OverlayPanel.new()
	controls_panel.setup(Texts.t("controls.title"), Texts.t("settings.back"), 820.0)
	var help := Label.new()
	help.theme_type_variation = "KitBody"
	help.text = SettingsPanel.controls_text()   # yeni arayüzün kontrolleri (Esc menüsü, Tab, B, N dahil)
	controls_panel.body.add_child(help)
	controls_panel.closed.connect(_restore_focus)
	add_child(controls_panel)
	map_picker = MapPicker.new()
	map_picker.chosen.connect(func(id: String): SceneFlow.explore_map(get_tree(), catalog, "", true, id))
	map_picker.closed.connect(_restore_focus)
	add_child(map_picker)
	new_career_dialog = ConfirmDialog.new()
	new_career_dialog.confirmed.connect(_on_new_career_confirmed)
	new_career_dialog.canceled.connect(_restore_focus)
	add_child(new_career_dialog)
	toast = Toast.new()
	add_child(toast)


## Kayıt durumuna göre birincil eylem ve özet. Yeni veya yenilenmiş kayıtta sıfırlanacak bir şey yoktur.
func _show_save(errors: PackedStringArray = PackedStringArray()) -> void:
	var fresh := save_status != "loaded"
	var resumable: bool = suspended.get("status", "none") == "ok"
	menu_buttons["resume_mission"].visible = resumable
	menu_buttons["resume_mission"].tooltip_text = ""
	if resumable:
		var card: Dictionary = SuspendedMission.describe(suspended["data"], catalog)
		menu_buttons["resume_mission"].tooltip_text = "%s\n%s" % [card["title"], card["detail"]]
	if str(suspended.get("notice", "")) != "":
		toast.show_message(suspended["notice"], Toast.Kind.WARNING, 8.0, UiTokens.px(UiTokens.SCREEN_EDGE))
		suspended["notice"] = ""
	menu_buttons["continue"].text = Texts.t("menu2.start" if fresh else "menu2.continue")
	menu_buttons["new_career"].visible = not fresh
	summary_values["day"].text = str(state.day)
	summary_values["fleet"].text = "%d/%d" % [state.aircraft.size(), int(catalog.settings["fleet_settings"]["max_aircraft"])]
	summary_values["credits"].text = UiFormat.group_digits(state.credits)
	save_chip.visible = fresh
	if save_status == "new":
		save_chip.setup(StatusChip.Kind.INFO, Texts.t("menu2.new_save"))
	elif save_status == "corrupt":
		save_chip.setup(StatusChip.Kind.WARNING, Texts.t("menu2.corrupt_chip"))
		save_chip.tooltip_text = "\n".join(errors)
		for message in errors:
			push_warning("Save: %s" % message)
		toast.show_message(Texts.t("menu.save_corrupt"), Toast.Kind.WARNING, 8.0, UiTokens.px(UiTokens.SCREEN_EDGE))


# --- Eylemler ----------------------------------------------------------------------------------------------------

func _on_item(id: String) -> void:
	_last_focus = menu_buttons[id]
	match id:
		"explore":
			var ids: Array = catalog.packages.maps.keys()
			ids.sort()
			if ids.size() > 1:
				map_picker.fill(ids.map(func(map_id): return catalog.get_map(map_id)))
				map_picker.open()
			else:
				SceneFlow.explore_map(get_tree(), catalog, "", true)
		"resume_mission":
			SceneFlow.resume_mission(get_tree(), catalog, suspended["data"])
		"continue":
			SceneFlow.go_to_base(get_tree(), catalog)
		"new_career":
			new_career_dialog.ask(Texts.t("menu2.new_career"), Texts.t("menu2.new_career_body")
				+ (" " + Texts.t("save.new_career_note") if MissionSaveService.exists() else ""), Texts.t("menu.new_game_ok"),
				Texts.t("menu.new_game_cancel"))
		"settings":
			settings_panel.open()
		"controls":
			controls_panel.open()
		"quit":
			get_tree().quit()


func _on_new_career_confirmed() -> void:
	SaveService.reset(catalog)
	MissionSaveService.delete()   # yeni kariyer askıdaki görevi de siler
	suspended = SuspendedMission.check(catalog)
	var loaded := SaveService.load_or_create(catalog)
	state = loaded["state"]
	save_status = loaded["status"]
	_show_save(loaded["errors"])
	build_background()   # yeni filonun uçağı
	toast.show_message(Texts.t("menu.new_game_done"), Toast.Kind.SUCCESS, 3.0, UiTokens.px(UiTokens.SCREEN_EDGE))
	_restore_focus()


func _restore_focus() -> void:
	var target: Control = _last_focus if _last_focus != null and _last_focus.visible else _first_item()
	target.grab_focus.call_deferred()


func _first_item() -> Button:
	return menu_buttons["resume_mission"] if menu_buttons["resume_mission"].visible else menu_buttons["continue"]


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup(ErrorOverlay.data_title(), messages)
	add_child(overlay)
