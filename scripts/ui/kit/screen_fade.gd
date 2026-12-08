extends CanvasLayer
## Ekran geçişi (UI/UX v2.0 §25, UI-10): yeni arayüzde sahne değişince yeni ekran kısa sürede (PANEL_SECONDS)
## koyu zeminden açılır. Girdiyi engellemez (geçiş sırasında yeni ekran kullanılabilir), komut tetiklemez,
## sahne geçişini geciktirmez. Klasik arayüzde ve "Hareketi azalt" açıkken SceneFlow geçişi oynatmaz.

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")

const NODE_NAME := "ScreenFade"
const LAYER := 120   # bütün ekran katmanlarının üstünde

var shade: ColorRect
var _tween: Tween


## Kökteki tek örneği bulur (yoksa kurar) ve solmayı baştan oynatır.
static func play(tree: SceneTree) -> void:
	var fade: CanvasLayer = tree.root.get_node_or_null(NODE_NAME)
	if fade == null:
		fade = new()
		fade.name = NODE_NAME
		tree.root.add_child.call_deferred(fade)
	fade.start(tree)


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS   # duraklatılmış oyundan çıkarken de çalışır
	shade = ColorRect.new()
	shade.color = UiTokens.BG_BASE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	add_child(shade)


func start(tree: SceneTree) -> void:
	if _tween != null:
		_tween.kill()
	shade.visible = true
	shade.modulate.a = 1.0
	_tween = tree.create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(shade, "modulate:a", 0.0, UiTokens.PANEL_SECONDS)
	_tween.tween_callback(func(): shade.visible = false)


func is_playing() -> bool:
	return shade.visible
