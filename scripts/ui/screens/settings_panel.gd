extends "res://scripts/ui/kit/components/overlay_panel.gd"
## Merkezi Ayarlar katmanı (UI/UX v2.0 §25, UI-10): Ses, Görüntü, HUD, Kontroller ve Erişilebilirlik sekmeleri.
## - Ses ve görüntü kalitesi mevcut VolumeControl ve QualityControl ile (ayar kuralları ve kayıt yeri değişmez).
## - HUD modu, renk, ölçek ve mini harita görev HUD'unun okuduğu aynı seçeneklere yazılır (bir sonraki görevde geçerli;
##   görev sırasında Esc menüsü ve Tab / B / N ile de değişir).
## - Dil (L10N-2): Görüntü sekmesinde; seçim kaydedilir ve `language_changed` ile ekran yeni dilde yeniden kurulur.
## - Kontroller salt okunur (tuş ataması değiştirilemez). Hareketi azalt hemen uygulanır (`motion_changed`).
## Her seçim hemen kaydedilir: "kaydedilmemiş ayar" durumu yoktur.

signal quality_changed(id: String)
signal motion_changed(reduced: bool)
signal language_changed(id: String)

const Texts := preload("res://scripts/core/texts.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const VolumeControl := preload("res://scripts/ui/volume_control.gd")
const QualityControl := preload("res://scripts/ui/quality_control.gd")
const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")

const TABS := ["audio", "display", "hud", "controls", "access"]
const TAB_ICONS := {"audio": "info", "display": "overview", "hud": "mission", "controls": "menu", "access": "check"}
const PAGE_HEIGHT := 540.0   # 1080p referans: sekme değişince panel boyu zıplamaz

var volume_control: HBoxContainer
var quality_control: HBoxContainer
var hud_reset_button: Button
const HUD_PAIRS := ["scale", "minimap", "guides", "guides_alpha"]
var hud_buttons := {}     # "mode" | "color" | "scale" | "minimap" | "sensor" | "auto_munition" -> {değer: düğme}
var motion_buttons := {}  # "full" | "reduced" -> düğme
var tab_buttons := {}     # sekme -> düğme
var pages := {}           # sekme -> sayfa
var language_buttons := {}  # dil kimliği -> düğme
var languages: Array = []  # seçilebilir diller (game_settings › languages); build() öncesinde verilir
var tab_id := "audio"

## Dil değişince ekran yeniden kurulur; yeni ekranın ayar katmanı bu sekmede açık başlar (bir kez).
static var reopen_tab := ""


## Yeni arayüzün kontrol listesi (başlık satırları olmadan); Kontroller sekmesi ve ana menü aynı metni gösterir.
static func controls_text() -> String:
	var lines := Texts.t("help.text_modern").split("\n")
	return "\n".join(lines.slice(2)) if lines.size() > 2 else Texts.t("help.text_modern")   # ilk satır başlıktır


## SfxPlayer.setup() sonrasında çağrılır (ses seviyesi o anda okunur).
func build() -> void:
	setup(Texts.t("settings.title"), Texts.t("settings.back"), 860.0)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	body.add_child(tabs)
	var group := ButtonGroup.new()
	for id in TABS:
		var button := Button.new()
		button.text = Texts.t("settings.tab_" + id)
		button.icon = UiIcons.texture(TAB_ICONS[id], Color.WHITE, 16)
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_toggle(button)
		button.pressed.connect(set_tab.bind(id))
		tabs.add_child(button)
		tab_buttons[id] = button
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, UiTokens.px(PAGE_HEIGHT))
	body.add_child(holder)
	for id in TABS:
		var page := VBoxContainer.new()
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		page.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
		holder.add_child(page)
		pages[id] = page
	_build_audio(pages["audio"])
	_build_display(pages["display"])
	_build_hud(pages["hud"])
	_build_controls(pages["controls"])
	_build_access(pages["access"])
	set_tab("audio")
	if reopen_tab != "":
		set_tab(reopen_tab)
		reopen_tab = ""
		open()


## Açılınca son sekmede kalır; odak seçili sekmenin düğmesindedir (klavyeyle sekmeler arasında gezilir).
func open() -> void:
	visible = true
	tab_buttons[tab_id].grab_focus.call_deferred()


func set_tab(id: String) -> void:
	if not pages.has(id):
		return
	var had_focus := tab_buttons.values().any(func(b: Button): return b.has_focus())
	tab_id = id
	tab_buttons[id].set_pressed_no_signal(true)
	if had_focus:
		tab_buttons[id].grab_focus()   # klavye odağı seçili sekmeyle birlikte gider
	for key in pages:
		pages[key].visible = key == id


# --- Sekmeler ----------------------------------------------------------------------------------------------------

func _build_audio(page: Control) -> void:
	volume_control = VolumeControl.new()
	(volume_control.get_child(0) as Label).visible = false   # bölüm başlığı yeterli
	_section(page, Texts.t("settings.audio"), volume_control)
	_hint(page, Texts.t("settings.audio_hint"))


func _build_display(page: Control) -> void:
	quality_control = QualityControl.new()
	if quality_control.get_child_count() > 0:
		(quality_control.get_child(0) as Label).visible = false
	for button: Button in quality_control.buttons.values():
		_style_toggle(button)
	quality_control.selected.connect(func(id: String): quality_changed.emit(id))
	_section(page, Texts.t("settings.display"), quality_control)
	if languages.size() > 1:
		var choice := _choices(languages, Texts.current(), func(id): return Texts.t("language." + id), _on_language_pressed)
		language_buttons = choice["buttons"]
		_section(page, Texts.t("settings.language"), choice["row"])
		_hint(page, Texts.t("settings.language_hint"))


func _build_hud(page: Control) -> void:
	var rows := [
		["mode", HudStyle.MODES, OptionsService.load_hud_mode(HudStyle.MODES, HudStyle.DEFAULT_MODE_ID),
			func(id): return Texts.t("hud2.mode_" + id), func(id): OptionsService.save_hud_mode(id)],
		["color", HudStyle.COLOR_IDS, OptionsService.load_hud_color(HudStyle.COLOR_IDS, HudStyle.DEFAULT_COLOR_ID),
			func(id): return Texts.t("hud2.color_" + id), func(id): OptionsService.save_hud_color(id)],
		["scale", HudStyle.SCALES, OptionsService.load_hud_scale(HudStyle.SCALES, HudStyle.DEFAULT_SCALE),
			func(value): return Texts.t("hud2.scale", [value]), func(value): OptionsService.save_hud_scale(value)],
		["minimap", HudStyle.MINIMAP_IDS, OptionsService.load_hud_minimap(HudStyle.MINIMAP_IDS, HudStyle.DEFAULT_MINIMAP_ID),
			func(id): return Texts.t("hud2.minimap_" + id), func(id): OptionsService.save_hud_minimap(id)],
		["sensor", HudStyle.SENSOR_IDS, OptionsService.load_hud_sensor(HudStyle.SENSOR_IDS, HudStyle.DEFAULT_SENSOR_ID),
			func(id): return Texts.t("hud2.sensor_" + id), func(id): OptionsService.save_hud_sensor(id)],
		["guides", HudStyle.GUIDE_IDS, "on" if OptionsService.load_hud_guides(HudStyle.DEFAULT_GUIDES_ID == "on") else "off",
			func(id): return Texts.t("hud2.guides_" + id), func(id): OptionsService.save_hud_guides(id == "on")],
		["guides_alpha", HudStyle.GUIDE_ALPHAS, OptionsService.load_hud_guides_alpha(HudStyle.GUIDE_ALPHAS, HudStyle.DEFAULT_GUIDE_ALPHA),
			func(value): return Texts.t("hud2.scale", [value]), func(value): OptionsService.save_hud_guides_alpha(value)],
		["auto_munition", ["on", "off"], "on" if OptionsService.load_auto_munition() else "off",
			func(id): return Texts.t("settings.auto_" + id), func(id): OptionsService.save_auto_munition(id == "on")],
	]
	var pair: HBoxContainer = null   # kısa bölümler yan yana: sayfa 720p'ye sığar
	for row in rows:
		var choice := _choices(row[1], row[2], row[3], row[4])
		hud_buttons[row[0]] = choice["buttons"]
		if not HUD_PAIRS.has(row[0]):
			_section(page, Texts.t("settings.hud_" + row[0]), choice["row"])
			continue
		if pair == null:
			pair = HBoxContainer.new()
			pair.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
			page.add_child(pair)
		_section(pair, Texts.t("settings.hud_" + row[0]), choice["row"])
		(pair.get_child(-1) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if pair.get_child_count() == 2:
			pair = null
	for id in HudStyle.COLOR_IDS:   # renk düğmesi kendi renginde yazılır (renk adı da yazılıdır)
		hud_buttons["color"][id].add_theme_color_override("font_color", HudStyle.COLORS[id])
	hud_reset_button = Button.new()
	hud_reset_button.text = Texts.t("hud2.reset")
	hud_reset_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_style_toggle(hud_reset_button)
	hud_reset_button.pressed.connect(reset_hud)
	page.add_child(hud_reset_button)
	_hint(page, Texts.t("settings.hud_hint"))


## Varsayılana dön: HUD modu, rengi, ölçeği, mini harita, sensör ekranı ve yardımcı çizgiler (KURALLAR §186).
func reset_hud() -> void:
	var defaults := {"mode": HudStyle.DEFAULT_MODE_ID, "color": HudStyle.DEFAULT_COLOR_ID, "scale": HudStyle.DEFAULT_SCALE,
		"minimap": HudStyle.DEFAULT_MINIMAP_ID, "sensor": HudStyle.DEFAULT_SENSOR_ID, "guides": HudStyle.DEFAULT_GUIDES_ID,
		"guides_alpha": HudStyle.DEFAULT_GUIDE_ALPHA}
	for key in defaults:
		hud_buttons[key][defaults[key]].button_pressed = true
		hud_buttons[key][defaults[key]].pressed.emit()


func _build_controls(page: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var help := Label.new()
	help.theme_type_variation = "KitBody"
	help.text = controls_text()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(help)
	_hint(page, Texts.t("settings.controls_hint"))


func _build_access(page: Control) -> void:
	var current := "reduced" if OptionsService.load_reduced_motion() else "full"
	var choice := _choices(["full", "reduced"], current, func(id): return Texts.t("settings.motion_" + id), _on_motion_pressed)
	motion_buttons = choice["buttons"]
	_section(page, Texts.t("settings.motion"), choice["row"])
	_hint(page, Texts.t("settings.motion_hint"))


# --- Yardımcılar -------------------------------------------------------------------------------------------------

## Tek seçimli düğme grubu: {"row": HBoxContainer, "buttons": {değer: Button}}. Seçim on_pick(değer) ile hemen uygulanır.
func _choices(values: Array, current: Variant, label_of: Callable, on_pick: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	var group := ButtonGroup.new()
	var buttons := {}
	for value in values:
		var button := Button.new()
		button.text = label_of.call(value)
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_toggle(button)
		button.set_pressed_no_signal(value == current)
		button.pressed.connect(func(): on_pick.call(value))
		row.add_child(button)
		buttons[value] = button
	return {"row": row, "buttons": buttons}


func _section(page: Control, caption: String, content: Control) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	var label := Label.new()
	label.theme_type_variation = "KitCaption"
	label.text = caption
	box.add_child(label)
	box.add_child(content)
	page.add_child(box)


func _hint(page: Control, text: String) -> void:
	var hint := Label.new()
	hint.theme_type_variation = "KitMuted"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = text
	page.add_child(hint)


func _style_toggle(button: Button) -> void:
	button.theme_type_variation = "KitSecondary"
	button.custom_minimum_size.y = UiTokens.px(UiTokens.BUTTON_HEIGHT)
	button.focus_mode = Control.FOCUS_ALL   # ayar ekranında klavyeyle gezilebilir


func _on_language_pressed(id: String) -> void:
	if Texts.current() == id:
		return
	OptionsService.save_language(id)
	reopen_tab = tab_id
	language_changed.emit(id)


func _on_motion_pressed(id: String) -> void:
	var reduced := id == "reduced"
	if OptionsService.load_reduced_motion() == reduced:
		return
	OptionsService.save_reduced_motion(reduced)
	motion_changed.emit(reduced)
