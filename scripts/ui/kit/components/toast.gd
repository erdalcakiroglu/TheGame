extends PanelContainer
## Kısa bildirim (UI/UX v2.0 §15.3, Toast): üst şeridin ortasında ikon + metin. Yeni mesaj eskisinin yerini alır
## (aynı olay üst üste panel açmaz). Bilgi mesajı varsayılan 3 sn sonra solar; seconds ≤ 0 kalıcıdır.
## Gerçek süreyle çalışır (menüler oyun saatine bağlı değildir).

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

enum Kind { INFO, SUCCESS, WARNING, DANGER }

var COLORS := {Kind.INFO: UiTokens.INFO, Kind.SUCCESS: UiTokens.ACCENT, Kind.WARNING: UiTokens.WARNING, Kind.DANGER: UiTokens.DANGER}
const ICONS := {Kind.INFO: "info", Kind.SUCCESS: "check", Kind.WARNING: "warning", Kind.DANGER: "danger"}

var _icon: TextureRect
var _label: Label
var _serial := 0
var _tween: Tween


func _init() -> void:
	theme_type_variation = "KitToast"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	add_child(row)
	_icon = TextureRect.new()
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(_icon)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(_label)


## top: üst kenardan uzaklık (taban piksel; ör. üst şeridin altı).
func show_message(text: String, kind := Kind.INFO, seconds := 3.0, top := -1.0) -> void:
	_serial += 1
	var serial := _serial
	var color: Color = COLORS[kind]
	_label.text = text
	_icon.texture = UiIcons.texture(ICONS[kind], color, UiTokens.FONT_BODY)
	var box := (get_theme_stylebox("panel", "KitToast") as StyleBoxFlat)
	if box != null:
		box = box.duplicate()
		box.border_color = Color(color, 0.7)
		add_theme_stylebox_override("panel", box)
	visible = true
	reset_size()
	# Varsayılan yer üst şeridin içi (dikeyde ortalı): şeridin altındaki sekmeleri ve düğmeleri örtmez.
	offset_top = top if top >= 0.0 else maxf(float(UiTokens.px(UiTokens.SPACE_XS)), (float(UiTokens.px(UiTokens.TOP_BAR)) - size.y) / 2.0)
	offset_left = -size.x / 2.0
	offset_right = size.x / 2.0
	if _tween != null:
		_tween.kill()
	modulate.a = 0.0 if not OptionsService.load_reduced_motion() else 1.0   # hareketi azalt: solma yok
	if modulate.a < 1.0:
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0, UiTokens.PANEL_SECONDS)
	if seconds > 0.0:
		get_tree().create_timer(seconds).timeout.connect(func():
			if serial == _serial:
				hide_message())


func hide_message() -> void:
	if not visible:
		return
	if _tween != null:
		_tween.kill()
	if OptionsService.load_reduced_motion():
		visible = false
		return
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, UiTokens.PANEL_SECONDS)
	_tween.tween_callback(func(): visible = false)


func get_message() -> String:
	return _label.text if visible else ""
