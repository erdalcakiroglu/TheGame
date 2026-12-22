extends PanelContainer
## Kısa kontrol yardımı; H tuşu veya "Kontroller" düğmesi ile açılıp kapanır.

const Texts := preload("res://scripts/core/texts.gd")


const WIDTH := 760.0         # metin genişliği (piksel); uzun satır sarılır
const HEIGHT_SHARE := 0.82   # pencere ekran yüksekliğinin en çok bu kadarını kaplar; fazlası kaydırılır
const FONT_SIZE := 14

var _label: Label
var _scroll: ScrollContainer


func set_text_key(key: String) -> void:
	_label.text = Texts.t(key)
	_fit.call_deferred()


## Metin ekrana sığmazsa pencere büyümez, içerik kaydırılır (720p'de başlık ve son satırlar kesiliyordu).
func _fit() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame   # sarmalı metnin yüksekliği yerleşimden sonra bilinir
	if is_instance_valid(_scroll):
		_scroll.custom_minimum_size = Vector2(WIDTH + 16.0, minf(_label.get_minimum_size().y, get_viewport_rect().size.y * HEIGHT_SHARE))


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = WIDTH
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_scroll.add_child(_label)
	set_text_key("help.text")
	visible = false


func toggle() -> void:
	visible = not visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"help_toggle"):
		toggle()
