extends "res://scripts/ui/kit/components/overlay_panel.gd"
## Serbest uçuş için harita seçimi (KURALLAR §119): kurulu her paket haritası bir kart; önizleme, ad ve gerçek boy.
## Yalnız seçimi bildirir (`chosen`); sahneyi çağıran ekran açar.

signal chosen(map_id: String)

const Texts := preload("res://scripts/core/texts.gd")
const PREVIEW := Vector2(300, 170)   # 1080 referans

var cards := {}   # harita kimliği -> düğme
var _row: HBoxContainer


## maps: katalogdaki harita sözlükleri (kimlik sırasıyla).
func fill(maps: Array) -> void:
	setup(Texts.t("explore.pick"), Texts.t("settings.back"), 420.0)
	if _row == null:
		var scroll := ScrollContainer.new()
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(UiTokens.px(minf(maps.size(), 4.0) * (PREVIEW.x + 40.0)), UiTokens.px(PREVIEW.y + 110.0))
		body.add_child(scroll)
		_row = HBoxContainer.new()
		_row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_L))
		scroll.add_child(_row)
	for child in _row.get_children():
		child.queue_free()
	cards.clear()
	for map: Dictionary in maps:
		var card := Button.new()
		card.theme_type_variation = "KitMenuItem"
		card.custom_minimum_size = Vector2(UiTokens.px(PREVIEW.x + 24.0), UiTokens.px(PREVIEW.y + 96.0))
		card.mouse_entered.connect(card.grab_focus)
		card.pressed.connect(_choose.bind(str(map.id)))
		var column := VBoxContainer.new()
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, UiTokens.px(12))
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XS))
		card.add_child(column)
		var picture := TextureRect.new()
		picture.texture = map.get("preview")
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.custom_minimum_size = Vector2(UiTokens.px(PREVIEW.x), UiTokens.px(PREVIEW.y))
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(picture)
		var title := Label.new()
		title.theme_type_variation = "KitPanelTitle"
		title.text = str(map.get("display_name", map.id))
		column.add_child(title)
		var detail := Label.new()
		detail.theme_type_variation = "KitCaption"
		detail.text = size_text(map)
		column.add_child(detail)
		_row.add_child(card)
		cards[str(map.id)] = card


## Haritanın gerçek boyu: birim × ölçek (KURALLAR §117); ölçek yoksa 10 m/birim sayılır.
static func size_text(map: Dictionary) -> String:
	var unit := float(map.get("unit_m", 10.0)) / 1000.0
	return Texts.t("explore.size", [float(map.world_size[0]) * unit, float(map.world_size[1]) * unit])


func open() -> void:
	super.open()
	if not cards.is_empty():
		cards.values()[0].grab_focus.call_deferred()


func _choose(map_id: String) -> void:
	visible = false
	chosen.emit(map_id)
