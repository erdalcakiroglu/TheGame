extends PanelContainer
## Seçilebilir kart (UI/UX v2.0 §15.3): uçak ve görev kartlarının ortak temeli.
## Görsel (yoksa nötr yer tutucu), başlık, alt başlık ve alt satır (durum etiketi, bilgi) içerir.
## Fare tıklaması veya klavyede Enter/Boşluk `chosen` sinyalini verir; seçim durumunu ekran belirler.
## Durumlar: normal, üzerine gelme, odak (vurgu çerçevesi), seçili, devre dışı (nedeniyle).

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")

signal chosen

var selected := false
var _hovered := false
var _reason := ""
var _thumb_holder: PanelContainer
var _thumb: TextureRect
var _placeholder: TextureRect
var _title: Label
var _subtitle: Label
var footer: HBoxContainer


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	theme_type_variation = "KitCard"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	add_child(column)
	_thumb_holder = PanelContainer.new()
	_thumb_holder.theme_type_variation = "KitSurface2"
	_thumb_holder.clip_contents = true
	column.add_child(_thumb_holder)
	_thumb = TextureRect.new()
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_thumb_holder.add_child(_thumb)
	_placeholder = TextureRect.new()
	_placeholder.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_thumb_holder.add_child(_placeholder)
	_title = Label.new()
	_title.theme_type_variation = "KitPanelTitle"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	_subtitle = Label.new()
	_subtitle.theme_type_variation = "KitMuted"
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_subtitle)
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_S))
	column.add_child(footer)
	mouse_entered.connect(func(): _hovered = true; _refresh())
	mouse_exited.connect(func(): _hovered = false; _refresh())
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)


## thumbnail null ise yer tutucu ikon gösterilir; thumb_height 0 ise görsel alanı gizlenir (1080p referans).
func setup(title: String, subtitle := "", thumbnail: Texture2D = null, placeholder_icon := "aircraft",
		thumb_height := 150.0) -> void:
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	_thumb.texture = thumbnail
	_placeholder.texture = null if thumbnail != null else UiIcons.texture(placeholder_icon, UiTokens.SURFACE_BORDER.lightened(0.2), 48)
	_thumb_holder.visible = thumb_height > 0.0
	_thumb_holder.custom_minimum_size = Vector2(0, UiTokens.px(thumb_height))
	_refresh_mouse_filters(self)


## Görseli sonradan verir (ör. arka planda çizilen kart görseli); null ise yer tutucu ikon.
func set_thumbnail(thumbnail: Texture2D, placeholder_icon := "aircraft") -> void:
	_thumb.texture = thumbnail
	_placeholder.texture = null if thumbnail != null else UiIcons.texture(placeholder_icon, UiTokens.SURFACE_BORDER.lightened(0.2), 48)


## Alt satıra öğe ekler (durum etiketi, kısa bilgi); tıklama kartta kalır.
func add_footer(control: Control) -> void:
	footer.add_child(control)
	_refresh_mouse_filters(self)


func set_selected(value: bool) -> void:
	selected = value
	_refresh()


## Boş neden: seçilebilir. Dolu neden: devre dışı, ipucu ve alt başlıkta neden yazılır.
func set_blocked(reason: String) -> void:
	_reason = reason
	tooltip_text = reason
	mouse_default_cursor_shape = Control.CURSOR_ARROW if reason != "" else Control.CURSOR_POINTING_HAND
	_refresh()


func get_block_reason() -> String:
	return _reason


func get_title() -> String:
	return _title.text


func has_thumbnail() -> bool:
	return _thumb.texture != null


func _gui_input(event: InputEvent) -> void:
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed(&"ui_accept"):
		accept_event()
		if _reason == "":
			grab_focus()
			chosen.emit()


func _draw() -> void:
	if has_focus() and not selected:
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = UiTokens.ACCENT.lightened(0.25)
		box.set_border_width_all(2)
		box.set_corner_radius_all(UiTokens.px(UiTokens.RADIUS))
		draw_style_box(box, Rect2(Vector2.ZERO, size))


func _refresh() -> void:
	if _reason != "":
		theme_type_variation = "KitCardDisabled"
	elif selected:
		theme_type_variation = "KitCardSelected"
	elif _hovered or has_focus():
		theme_type_variation = "KitCardHover"
	else:
		theme_type_variation = "KitCard"
	modulate.a = 0.7 if _reason != "" else 1.0
	queue_redraw()


## İç öğeler tıklamayı yutmasın: kartın tamamı tek tıklama alanıdır.
func _refresh_mouse_filters(node: Node) -> void:
	for child in node.get_children():
		if child is Control and child != self:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_refresh_mouse_filters(child)
