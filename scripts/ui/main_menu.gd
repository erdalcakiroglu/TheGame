extends Control
## Ana menü: üsse geçer veya oyundan çıkar. Katalogları açılışta doğrular (bozuk veri burada görünür).

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const Texts := preload("res://scripts/core/texts.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CommandBackground := preload("res://scripts/ui/command_background.gd")
const ErrorOverlay := preload("res://scripts/ui/error_overlay.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const SfxPlayer := preload("res://scripts/systems/sfx_player.gd")
const SoundBank := preload("res://scripts/core/sound_bank.gd")
const VolumeControl := preload("res://scripts/ui/volume_control.gd")
const QualityControl := preload("res://scripts/ui/quality_control.gd")
const WindowControls := preload("res://scripts/core/window_controls.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

var volume_control: HBoxContainer
var quality_control: HBoxContainer

var _column: VBoxContainer
var _catalog: RefCounted
var _status_label: Label
var _new_game_button: Button
var _new_game_dialog: ConfirmationDialog


func _ready() -> void:
	# Yeni arayüz seçiliyse açılışta (oyunun ana sahnesi budur) yeni menüye geçilir.
	if SceneFlow.menu_path() != SceneFlow.MENU_PATH:
		SceneFlow.go_to_menu(get_tree())
		return
	UiTheme.apply()
	WindowControls.ensure(get_tree())
	_catalog = CatalogLoader.new()
	if not _catalog.load_all():
		_show_errors(_catalog.errors)
		return
	var locale_error := Texts.load_locale(str(_catalog.settings["locale"]))
	if locale_error != "":
		_show_errors(PackedStringArray([locale_error]))
		return
	_build_ui()
	_show_base_status()
	SoundBank.warm_up(_catalog)   # önbellekte olanlar yeniden üretilmez
	var sfx := SfxPlayer.new()
	sfx.setup(_catalog)
	add_child(sfx)
	sfx.attach_buttons(self)
	volume_control = VolumeControl.new()
	_column.add_child(volume_control)
	_column.move_child(volume_control, _status_label.get_index())
	quality_control = QualityControl.new()   # görevde uygulanır
	_column.add_child(quality_control)
	_column.move_child(quality_control, _status_label.get_index())


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(CommandBackground.new())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	_column = column
	column.add_theme_constant_override("separation", 16)
	column.custom_minimum_size = Vector2(360, 0)
	var frame := PanelContainer.new()
	var padding := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, 20)
	center.add_child(frame)
	frame.add_child(padding)
	padding.add_child(column)
	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = Texts.t("menu.title")
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var new_button := Button.new()
	new_button.text = Texts.t("menu.go_base")
	new_button.theme_type_variation = &"PrimaryButton"
	new_button.pressed.connect(_on_base_pressed)
	column.add_child(new_button)
	new_button.grab_focus.call_deferred()   # Enter / klavye ile hemen kullanılabilir
	_new_game_button = Button.new()
	_new_game_button.text = Texts.t("menu.new_game")
	_new_game_button.pressed.connect(_on_new_game_pressed)
	column.add_child(_new_game_button)
	var quit_button := Button.new()
	quit_button.text = Texts.t("menu.quit")
	quit_button.pressed.connect(_on_quit_pressed)
	column.add_child(quit_button)
	var modern_button := Button.new()   # 2.0: yeni arayüzü dener (Ayarlar'dan geri alınabilir)
	modern_button.text = Texts.t("menu.try_modern")
	modern_button.pressed.connect(_on_try_modern_pressed)
	column.add_child(modern_button)
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status_label)
	# Onay penceresi: kayıt yalnızca "Tamam" denirse sıfırlanır.
	_new_game_dialog = ConfirmationDialog.new()
	_new_game_dialog.title = Texts.t("menu.new_game")
	_new_game_dialog.dialog_text = Texts.t("menu.new_game_confirm")
	_new_game_dialog.ok_button_text = Texts.t("menu.new_game_ok")
	_new_game_dialog.cancel_button_text = Texts.t("menu.new_game_cancel")
	_new_game_dialog.confirmed.connect(_on_new_game_confirmed)
	add_child(_new_game_dialog)


## Kaydı okur (yoksa yeni oyun oluşturur) ve kısa durum gösterir.
func _show_base_status() -> void:
	var loaded := SaveService.load_or_create(_catalog)
	var state: RefCounted = loaded["state"]
	_status_label.text = Texts.t("menu.base_status", [state.day, state.aircraft.size(), state.credits])
	if loaded["status"] == "corrupt":
		for message in loaded["errors"]:
			push_warning("Kayıt: %s" % message)
		_status_label.text = Texts.t("menu.save_corrupt") + "\n" + _status_label.text


func _on_base_pressed() -> void:
	SceneFlow.go_to_base(get_tree(), _catalog)


func _on_new_game_pressed() -> void:
	_new_game_dialog.popup_centered()
	_new_game_dialog.get_cancel_button().grab_focus()   # Enter yanlışlıkla sıfırlamasın


func _on_new_game_confirmed() -> void:
	SaveService.reset(_catalog)
	_show_base_status()
	_status_label.text = Texts.t("menu.new_game_done") + "\n" + _status_label.text


func _on_try_modern_pressed() -> void:
	OptionsService.save_ui_style("modern")
	SceneFlow.go_to_menu(get_tree())


func _on_quit_pressed() -> void:
	get_tree().quit()


func _show_errors(messages: PackedStringArray) -> void:
	for message in messages:
		push_error(message)
	var overlay := ErrorOverlay.new()
	overlay.setup("VERİ HATASI — oyun başlatılamadı (data/ klasörünü kontrol et):", messages)
	add_child(overlay)
