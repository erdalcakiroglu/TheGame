extends PanelContainer
## Uçak önizlemesi (UI/UX v2.0 §19, §23.2): ayrı 3D dünyalı SubViewport içinde AircraftStage; sürükleme
## döndürür, tekerlek yakınlaştırır (olay oyun kontrollerine geçmez). Düşük kalitede 3D kurulmaz, tipin kart
## görseli (AircraftThumbnails) büyütülerek gösterilir. Üstte başlık, altta ipucu yazısı vardır.
## Hangar ve Görev Hazırlığı ekranları ortak kullanır.

const Texts := preload("res://scripts/core/texts.gd")
const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Quality := preload("res://scripts/view3d/quality.gd")
const AircraftStage := preload("res://scripts/view3d/aircraft_stage.gd")
const AircraftThumbnails := preload("res://scripts/view3d/aircraft_thumbnails.gd")
const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")

var stage: Node3D               # Düşük kalitede null
var fallback: TextureRect
var title_label: Label
var hint_label: Label
var model_scale := 1.0
var _store_scale: Dictionary = {}
var _store_shape: Dictionary = {}
var _rounds: Array = []   # son gösterilen mühimmat dizilişi (model yeniden kurulunca yeniden uygulanır)

var _key := ""                  # gösterilen uçağın kimliği (aynı tipte iki uçak ayrı adla gösterilir)
var _type_id := ""
var _dragging := false


func _init() -> void:
	theme_type_variation = "KitSurface"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true


## view: data/view3d.json (ViewSettings.read()). hint: önizleme açıkken altta yazan metin.
func build(view: Dictionary, hint: String) -> void:
	model_scale = float(view.get("model_scale", 1.0))
	_store_scale = view.get("store_scale", {})
	_store_shape = view.get("store_shape", {})
	var box := StyleBoxFlat.new()   # önizleme kenara kadar uzanır
	box.bg_color = UiTokens.BG_BASE
	box.set_corner_radius_all(UiTokens.px(UiTokens.RADIUS))
	add_theme_stylebox_override("panel", box)
	fallback = TextureRect.new()
	fallback.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fallback.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(fallback)
	var level := quality_level(view)
	if not level.is_empty():
		var container := SubViewportContainer.new()
		container.stretch = true
		container.mouse_filter = Control.MOUSE_FILTER_STOP
		container.gui_input.connect(handle_input)
		add_child(container)
		var viewport := SubViewport.new()
		viewport.own_world_3d = true
		viewport.scaling_3d_scale = 1.0   # tek uçaklık sahne: görev içi ölçek uygulanmaz
		viewport.msaa_3d = Viewport.MSAA_4X
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		container.add_child(viewport)
		stage = AircraftStage.new()
		stage.spinning = not OptionsService.load_reduced_motion()   # hareketi azalt: kendiliğinden dönmez
		viewport.add_child(stage)
		stage.build(bool(level["glow"]), bool(level["shadows"]))
	var overlay := MarginContainer.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		overlay.add_theme_constant_override("margin_" + side, UiTokens.px(UiTokens.SPACE_L))
	add_child(overlay)
	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(labels)
	title_label = Label.new()
	title_label.theme_type_variation = "KitScreenTitle"
	labels.add_child(title_label)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.add_child(filler)
	hint_label = Label.new()
	hint_label.theme_type_variation = "KitCaption"
	hint_label.text = hint if stage != null else Texts.t("hangar_v2.no_preview")
	labels.add_child(hint_label)


## Kayıtlı kalite kademesi; Düşük ise boş (3D önizleme kurulmaz).
static func quality_level(view: Dictionary) -> Dictionary:
	var quality: Dictionary = view.get("quality", {})
	if quality.is_empty():
		return {}
	var id := Quality.current_id(quality)
	for item in quality["levels"]:
		if item["id"] == id and id != "low":
			return item
	return {}


## Kanat altında gösterilecek mühimmatlar, istasyon sırasıyla (içten dışa). Model değişince de korunur.
func show_stores(rounds: Array) -> void:
	_rounds = rounds
	if stage != null:
		stage.show_stores(rounds, _store_scale, _store_shape)


## Yüklemeyi (mühimmat_id -> adet) görevdeki dizilişle gösterir: büyükler içte. order: mühimmatların katalog sırası.
func show_loadout(loadout: Dictionary, order: Array) -> void:
	show_stores(Kit.rounds_of(loadout, order, _store_scale))


## key: uçağın kimliği; boşsa önizleme boşalır. Aynı uçak yeniden istenirse model yeniden kurulmaz.
func show_aircraft(key: String, type_id: String, title: String, caption := "") -> void:
	title_label.text = caption
	if key == "":
		_key = ""
		_type_id = ""
		if stage != null:
			stage.show_aircraft("", "", model_scale)
		fallback.texture = null
		return
	if stage != null and (key != _key or stage.model == null):
		stage.show_aircraft(type_id, title, model_scale)
		stage.show_stores(_rounds, _store_scale, _store_shape)
	_key = key
	_type_id = type_id
	fallback.texture = AircraftThumbnails.cache.get(type_id) if stage == null else null


## Kart görseli sonradan gelirse (Düşük kalitede) önizlemeye konur.
func set_thumbnail(type_id: String, texture: Texture2D) -> void:
	if stage == null and type_id == _type_id:
		fallback.texture = texture


## Önizleme girişi: sürükleme döndürür, tekerlek yakınlaştırır; olay oyun kontrollerine geçmez.
func handle_input(event: InputEvent) -> void:
	if stage == null:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
			stage.spinning = not button.pressed and not OptionsService.load_reduced_motion()
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			stage.zoom_by(0.92)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			stage.zoom_by(1.08)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		stage.orbit((event as InputEventMouseMotion).relative)
		accept_event()
