extends PanelContainer
## Hedef görüntüsü penceresi (KURALLAR §66): atakta burun altındaki sensör kamerasının hedefe yakınlaştırılmış
## görüntüsü, HUD'da küçük bir ekranda. Ayrı bir SubViewport aynı 3D dünyayı ikinci bir kamerayla çizer.
## Yalnızca görünümdür; keşif ve kurallar değişmez. Menzil halkaları, sensör yelpazesi ve görüş örtüsü
## OVERLAY_LAYER katmanındadır: ana kamerada çizilir, bu kamerada çizilmez.

const HudStyle := preload("res://scripts/ui/hud/hud_style.gd")
const OVERLAY_LAYER := 2   # görsel örtülerin görünürlük katmanı (1 = dünya)
const HEAT_LAYER := 3      # termal görüntüde sıcak cisimlerin çizildiği katman (yalnız bu kamera, termal açıkken)
const LABEL_LAYER := 4     # hedef ad/can yazıları: sensör kamerasında çizilmez (dar açıda dev görünür; başlık adı verir, §121)
const ThermalScreen := preload("res://scripts/view3d/thermal_screen.gdshader")

var camera: Camera3D
var viewport: SubViewport
var caption: Label
var _rect: TextureRect
var _settings: Dictionary
var _frame := 0
var thermal := false
var _thermal_material: ShaderMaterial


## settings: data/view3d.json › target_window
func setup(settings: Dictionary) -> void:
	_settings = settings
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", HudStyle.panel_box())
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", HudStyle.px(4))
	add_child(column)
	caption = HudStyle.label("", HudStyle.SMALL_SIZE + 2, HudStyle.SECONDARY)
	column.add_child(caption)
	var size_px := Vector2(HudStyle.px(float(settings["size"][0])), HudStyle.px(float(settings["size"][1])))
	viewport = SubViewport.new()
	viewport.size = Vector2i(size_px)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.own_world_3d = false   # ana görünümün dünyası
	add_child(viewport)
	camera = Camera3D.new()
	camera.near = float(settings["near"])
	camera.far = float(settings["far"])
	camera.set_cull_mask_value(OVERLAY_LAYER, false)
	camera.set_cull_mask_value(HEAT_LAYER, false)
	camera.set_cull_mask_value(LABEL_LAYER, false)
	viewport.add_child(camera)
	camera.current = true
	_rect = TextureRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.texture = viewport.get_texture()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.custom_minimum_size = size_px
	column.add_child(_rect)
	_thermal_material = ShaderMaterial.new()
	_thermal_material.shader = ThermalScreen
	var look: Dictionary = settings["thermal"]
	for key in ["lift", "terrain_max", "hot_min", "flare_from", "grain", "scanline"]:
		_thermal_material.set_shader_parameter(key, float(look[key]))
	visible = false


## Sıcak cisimlerin üstüne eklenen malzeme (yalnız termal katmanı gören kamerada çizilir).
static func make_heat_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view3d/thermal_heat.gdshader")
	material.set_shader_parameter("heat_bit", 1 << (HEAT_LAYER - 1))
	return material


## Termal görüntü (beyaz = sıcak) açılır ya da kapanır. gain: arazinin gri tonu için parlaklık çarpanı (gün saatine göre).
func set_thermal(on: bool, gain: float = 1.0) -> void:
	thermal = on
	camera.set_cull_mask_value(HEAT_LAYER, on)
	_rect.material = _thermal_material if on else null
	_thermal_material.set_shader_parameter("gain", gain)


## Her kare çağrılır: kamera sensör noktasının biraz önünden (sensör topunun içinde kalmasın) hedefe bakar;
## görüş açısı hedefi `frame_scale` payıyla kadraja alır. Çizim `update_every` karede bir yenilenir.
func show_target(eye: Vector3, aim: Vector3, span: float, text: String) -> void:
	visible = true
	caption.text = text
	var direction := eye.direction_to(aim)
	camera.global_position = eye + direction * float(_settings["eye_ahead"])
	camera.look_at(aim, Vector3.UP if absf(direction.y) < 0.99 else Vector3.FORWARD)
	var distance := maxf(camera.global_position.distance_to(aim), 1.0)
	var wanted := rad_to_deg(2.0 * atan(span * float(_settings["frame_scale"]) * 0.5 / distance))
	camera.fov = clampf(wanted, float(_settings["min_fov"]), float(_settings["max_fov"]))
	viewport.msaa_3d = get_viewport().msaa_3d
	_frame += 1
	if thermal:
		_thermal_material.set_shader_parameter("frame", float(_frame % 64))
	if _frame % maxi(int(_settings["update_every"]), 1) == 0:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func hide_target() -> void:
	visible = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
