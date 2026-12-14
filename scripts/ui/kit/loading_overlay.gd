extends CanvasLayer
## Yükleme ekranı (KURALLAR §81): görev sahnesi kurulurken (arazi üretimi birkaç saniye sürer) ekran donmuş
## görünmesin diye, geçişten önce çizilir ve yeni sahne hazır olunca kaldırılır. Girdiyi engeller: yükleme
## sırasında eski ekrana tıklanmaz. Yalnızca görünümdür; oyun durumuna dokunmaz.

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")

const NODE_NAME := "LoadingOverlay"
const LAYER := 110   # ekranların üstünde, ekran geçişi solmasının (120) altında

var title_label: Label
var detail_label: Label


static func make(title: String, detail := "") -> CanvasLayer:
	var overlay: CanvasLayer = new()
	overlay.name = NODE_NAME
	overlay.title_label.text = title
	overlay.detail_label.text = detail
	overlay.detail_label.visible = detail != ""
	return overlay


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = UiTokens.BG_BASE
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.theme = UiThemeV2.get_theme()
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(center)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	center.add_child(column)
	title_label = Label.new()
	title_label.theme_type_variation = "KitScreenTitle"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title_label)
	detail_label = Label.new()
	detail_label.theme_type_variation = "KitBody"
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(detail_label)
