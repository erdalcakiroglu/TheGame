extends Node
## Uçak tipi kart görselleri (UI-04): oyunun kendi modelinden, tip başına bir kez saydam zeminde çizilir ve oyun
## açık kaldıkça önbellekte tutulur. Her kart için ayrı 3D görüntü açılmaz. Çizim yapılamazsa (ör. ekransız test)
## görsel üretilmez; kart yer tutucu ikonla çalışmaya devam eder.

signal rendered(type_id: String, texture: Texture2D)

const AircraftStage := preload("res://scripts/view3d/aircraft_stage.gd")

const SIZE := Vector2i(384, 224)
const THUMB_ZOOM := 1.0     # 1 = uçak bu açıda kart görseline tam sığar (AircraftStage.FIT_MARGIN payıyla)
const THUMB_PITCH := 24.0
const CARD_ASPECT := 2.7     # en geniş kart görsel alanı (tedarik kartı ~288×108); kırpılınca da uçak görünür

static var cache := {}   # tip -> Texture2D


## Önbellekte yoksa sırayla çizer; her biri hazır olunca `rendered` yayar (önbellektekiler hemen).
func render(type_ids: Array, model_scale: float) -> void:
	for type_id in type_ids:
		if cache.has(type_id):
			rendered.emit(type_id, cache[type_id])
	if DisplayServer.get_name() == "headless":
		return
	for type_id in type_ids:
		if cache.has(type_id) or not is_inside_tree():
			continue
		var viewport := SubViewport.new()
		viewport.size = SIZE
		viewport.own_world_3d = true
		viewport.transparent_bg = true
		viewport.msaa_3d = Viewport.MSAA_4X
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(viewport)
		var stage := AircraftStage.new()
		stage.spinning = false
		stage.fit_any_yaw = false   # kart dönmez: yalnız bu bakış açısında sığdırılır
		stage.zoom = THUMB_ZOOM
		stage.pitch = THUMB_PITCH
		stage.fit_aspect = CARD_ASPECT
		viewport.add_child(stage)
		stage.build(false, false, true)
		if not stage.show_aircraft(str(type_id), "", model_scale, false):   # kartta uçak tek başına (rampasız)
			viewport.queue_free()
			continue
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var image := viewport.get_texture().get_image()
		viewport.queue_free()
		if image == null or image.is_empty():
			continue
		var texture := ImageTexture.create_from_image(image)
		cache[type_id] = texture
		rendered.emit(type_id, texture)
