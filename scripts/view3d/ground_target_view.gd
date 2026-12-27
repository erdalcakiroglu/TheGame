extends Node3D
## Bir yer hedefinin 3D görüntüsü: model, hasar durumu, ad/can yazısı, duman. Nesneyi yalnızca okur.
## Atışın sonucu atış anında belirlendiği için görüntü, mühimmat varınca show_damage ile güncellenir.

const TargetModels := preload("res://scripts/view3d/target_models.gd")
const Texts := preload("res://scripts/core/texts.gd")
const SoldierGroup := preload("res://scripts/view3d/soldier_group.gd")
const CampLayout := preload("res://scripts/view3d/camp_layout.gd")
const Models := preload("res://scripts/view3d/models.gd")

const DISH_SPEED := 0.9   # rad / oyun saniyesi
const CONVOY_HALF_LENGTH := 15.0   # m: konvoy modelinde ilk ve son aracın orta noktaları arası yarı boy (yaklaşık)
const CONVOY_HALF_WIDTH := 1.0     # m: teker izi yarı genişliği

var target: Node2D        # GroundObject
var shown_state := 0
var real_scale := 0.0     # gerçek ölçekli savunma (§127): model katsayısı; 0: eski ölçek
var real_enlarge := 1.0   # görsel büyütme (§124)
var unit_scale := 1.0     # tek ölçek kuralı (§204): gerçek ölçekli haritada modelin ve sabit payların katsayısı
var effects_scale := 1.0  # efekt katmanının ölçeği: konumlar bu sayıya bölünerek verilir
var shown_hp := 0
var label: Label3D

var _model: Node3D
var _dish: Node3D
var _dish_rest: Basis      # dönen radarın dinlenme yönü (katlanınca buna döner)
var _effects: Node3D      # Effects3D
var soldiers: Node3D       # SoldierGroup; askersiz hedefte null
var response: Node3D
var buildings: Array[Node3D] = []   # kışla ve yatakhaneler
var _motion_terrain: RefCounted   # hareketli hedefte (gemi, konvoy) zemin yüksekliği; sabit hedefte null


func setup(ground_object: Node2D, ground_point: Vector3, size: float, effects: Node3D, hull: Node3D = null) -> void:
	target = ground_object
	_effects = effects
	position = ground_point
	_model = hull if hull != null else TargetModels.build(target.get_shape(), size, target.get_model())
	if target.get_shape() == "tunnel":   # modelin ağzı +Z yönündedir
		_model.rotation.y = atan2(target.facing.x, target.facing.y)
	if real_scale > 0.0:
		_model.scale = Vector3.ONE * real_scale
	elif hull == null and unit_scale != 1.0:
		_model.scale = Vector3.ONE * unit_scale
	add_child(_model)
	_dish = _model.find_child("Dish*", true, false)   # direğin içinde (HİSAR A+) ya da etiketli ("DishR", HİSAR O+)
	if _dish != null:
		_dish_rest = _dish.transform.basis
	label = _make_label(get_view_size())
	visible = false
	show_damage(target.get_state_index(), target.hp)


func _make_label(size: float) -> Label3D:
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true         # uzaktan da okunur
	label.no_depth_test = true
	label.pixel_size = 0.00085
	label.font_size = 20
	label.outline_size = 7
	label.position = Vector3(0, size * 1.05, 0)   # 1,45 iken yakından bakışta yazı hedeften kopuk duruyordu
	add_child(label)
	return label


## Modelin bütün parçalarına hedef vurgusu (KURALLAR §66): yalnızca görünüm, biçim değişmez.
## cold_surfaces: termal görüntüde soğuk kalan yüzey türleri (beton zemin, asfalt, toprak, moloz); vurgunun ikinci
## geçişi olan sıcaklık malzemesi bu parçalarda çizilmez.
func add_highlight(material: Material, cold_surfaces: Array = []) -> void:
	var cold: Array = cold_surfaces.map(func(value): return int(value))   # JSON sayıları ondalıklı gelir
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		part.material_overlay = material
		var skin := part.material_override as ShaderMaterial
		var kind: Variant = skin.get_shader_parameter("surface") if skin != null else null
		if kind != null and cold.has(int(kind)):
			part.set_instance_shader_parameter("heat", 0.0)


## Termal görüntüde askerler de sıcak görünür (KURALLAR §66): modelin sıcaklığı vurgu malzemesinin ikinci geçişidir.
func add_heat(material: Material) -> void:
	if soldiers == null:
		return
	for node in soldiers.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = material
	if response != null:
		for item in response.vehicles:
			if item.node is MeshInstance3D:
				item.node.material_overlay = material
			else:
				for part in item.node.find_children("*", "MeshInstance3D", true, false):
					part.material_overlay = material


## Haritadaki keşif durumunu ve anten dönüşünü yansıtır.
func update(game_delta: float) -> void:
	visible = target.visible
	if target.ship_class != "" and shown_state >= 2:
		_effects.set_smoke(target.instance_id, get_aim_point(), shown_state - 1)
	if _motion_terrain != null:
		_follow_target()
	# Kapalı (uyuyan) savunmanın radarı yayın yapmaz, dönmez; paneli katlanan radar (SİPER) dinlenme yönüne döner.
	if _dish != null and shown_state < 4 and not TargetModels.is_fallen(_dish, shown_state) and game_delta > 0.0:
		var turn := minf(game_delta, 0.1) * DISH_SPEED
		if TargetModels.is_folded(_dish):
			var off := (_dish_rest.inverse() * _dish.transform.basis).get_euler().y
			_dish.rotate_y(-clampf(off, -turn, turn))
		elif target.get("is_dormant") != true:
			_dish.rotate_y(turn)
	if soldiers != null and visible:
		soldiers.update(game_delta)
		if response != null:
			response.update(game_delta)


## Hedefin çevresine askerleri yerleştirir (yalnız görüntü). obstacles: askerlerin girmediği binalar.
func setup_soldiers(terrain: RefCounted, count: int, settings: Dictionary, scale_factor: float, obstacles: Array = []) -> void:
	if count <= 0:
		return
	soldiers = SoldierGroup.new()
	add_child(soldiers)
	soldiers.setup(terrain, target.get_visual_size(), count, settings, scale_factor, obstacles)
	if target.get_shape() in ["depot", "command", "radar", "airfield"] and not target.is_moving():
		response = preload("res://scripts/view3d/camp_response.gd").new()
		add_child(response)
		response.setup(terrain, soldiers, target.get_visual_size())
	if shown_state >= 1:
		raise_alarm(shown_state)


func raise_alarm(level := 0) -> void:
	if soldiers != null:
		soldiers.alarm()
	if response != null:
		response.damaged(level)


## Kışla ve yatakhaneler (CampLayout yerleşimi; yalnız görüntü). Temel, eğimli zeminde en alçak noktaya iner.
func setup_buildings(spots: Array, scale_factor: float) -> void:
	for spot in spots:
		var at: Vector2 = spot["position"]
		var building: Node3D = TargetModels.camp_building(str(spot["kind"]), scale_factor)
		building.position = Vector3(at.x, float(spot["floor"]), at.y) - position
		building.rotation.y = float(spot["yaw"])
		var depth := float(spot["floor"]) - float(spot["bottom"]) + 0.6 * scale_factor
		var foot: Vector2 = CampLayout.FOOTPRINT[str(spot["kind"])] * scale_factor
		Models.part(building, Models.box(Vector3(foot.x + scale_factor, depth, foot.y + scale_factor)),
			Vector3(0, -depth / 2.0 + 0.1, 0), Models.material(Color(0.36, 0.35, 0.31), 0.95))
		TargetModels.skin(building, scale_factor)   # temel de ortak beton malzemesini alır
		add_child(building)
		buildings.append(building)


func show_damage(state_index: int, hp: int) -> void:
	shown_state = state_index
	shown_hp = hp
	if soldiers != null and state_index >= 1:
		raise_alarm(state_index)
	TargetModels.apply_state(_model, state_index)
	if hp <= 0:
		label.text = "✕ %s · %s" % [target.display_name, Texts.t("damage." + target.state_id)]
		label.modulate = Color(1.0, 0.55, 0.45)
	else:
		label.text = "%s %d/%d" % [target.display_name, hp, target.max_hp]
		label.modulate = Color.WHITE
	# Her isabette önce alev, sonra duman (§189); yıkılınca yoğun kara duman ve alev.
	if hp < int(target.max_hp):
		_effects.set_smoke(target.instance_id, get_aim_point() / effects_scale if real_scale > 0.0 else global_position + Vector3(0, 8 * unit_scale, 0), maxi(state_index - 1, 1),
			_effects.fire_scale_for(get_view_size()))



## Deniz üssü: iskele en derin yöne döner, iskele ve gemiler deniz yüzeyine iner (deniz yüzeyi 0).
func face_sea(terrain: RefCounted, size: float) -> void:
	var afloat := _model.get_node_or_null("Afloat")
	if afloat == null:
		return
	var at := Vector2(position.x, position.z)
	var best := Vector2.RIGHT
	var lowest := INF
	for i in 24:
		var direction := Vector2.from_angle(TAU * i / 24.0)
		var depth: float = terrain.get_height(at + direction * size * 1.8) + terrain.get_height(at + direction * size * 2.6)
		if depth < lowest:
			lowest = depth
			best = direction
	_model.rotation.y = -best.angle()
	afloat.position.y = -position.y


## Hareketli hedef (KURALLAR §65): konum ve yön nesneden okunur; gemi deniz yüzeyinde, konvoy zeminde gider.
func setup_motion(terrain: RefCounted) -> void:
	_motion_terrain = terrain
	_follow_target()


func _follow_target() -> void:
	var at: Vector2 = target.position
	position = Vector3(at.x, _motion_terrain.get_surface(at), at.y)
	var heading: Vector2 = target.get_heading()
	if heading != Vector2.ZERO:
		_model.rotation.y = atan2(-heading.y, heading.x)
	if target.get_shape() == "ship":
		_model.position.y = -3.0 if shown_state >= 4 else 0.0   # batan gemi
	elif target.get_shape() == "convoy":
		_lie_on_ground(at)
	var wake := _model.get_node_or_null("Wake")   # dümen suyu yalnız giden gemide
	if wake != null:
		wake.visible = target.is_moving() and shown_state < 4


## Konvoy eğimli yolda öne-arkaya ve yana yatar: araç dizisinin uçlarındaki ve yanlarındaki zemin yüksekliğine göre.
## Kök ortadaki zemindedir; model ortalama yüksekliğe oturur. Yalnız görüntü.
func _lie_on_ground(at: Vector2) -> void:
	var yaw := _model.rotation.y
	var forward := Vector2(cos(yaw), -sin(yaw))
	var side := Vector2(sin(yaw), cos(yaw))   # modelin +z yönü
	var half_length := CONVOY_HALF_LENGTH * float(_model.get_meta("unit", TargetModels.UNIT))
	var half_width := CONVOY_HALF_WIDTH * float(_model.get_meta("unit", TargetModels.UNIT))
	var front: float = _motion_terrain.get_surface(at + forward * half_length)
	var back: float = _motion_terrain.get_surface(at - forward * half_length)
	var right: float = _motion_terrain.get_surface(at + side * half_width)
	var left: float = _motion_terrain.get_surface(at - side * half_width)
	_model.rotation = Vector3(-atan2(right - left, half_width * 2.0), yaw, atan2(front - back, half_length * 2.0))
	_model.position.y = (front + back) * 0.5 - position.y
	if shown_state >= 2:
		_effects.set_smoke(target.instance_id, global_position + Vector3(0, 8 * unit_scale, 0), shown_state - 1)


## Köprü (KURALLAR §65): iki ucu en yüksek kıyıya denk gelen yöne döner, tabliye kıyı yüksekliğine çıkar.
func span_gap(terrain: RefCounted, size: float) -> void:
	if target.get_shape() != "bridge":
		return
	var span := bridge_span(terrain, Vector2(position.x, position.z), size)
	_model.rotation.y = -(span["direction"] as Vector2).angle()
	position.y = span["top"]


## Köprünün doğrultusu ve tabliyenin oturduğu kıyı yüksekliği: {direction, top}. Yol planlayıcı da bunu okur.
static func bridge_span(terrain: RefCounted, at: Vector2, size: float) -> Dictionary:
	var reach := size * 1.5
	var best := Vector2.RIGHT
	var best_low := -INF
	var top: float = terrain.get_surface(at)
	for i in 36:
		var direction := Vector2.from_angle(PI * i / 36.0)
		var a: float = terrain.get_surface(at + direction * reach)
		var b: float = terrain.get_surface(at - direction * reach)
		if minf(a, b) > best_low:
			best_low = minf(a, b)
			best = direction
			top = maxf(a, b)
	return {"direction": best, "top": top}


## Kameranın hedefi seçerken baktığı nokta.
## Ekrandaki boy (kamera çerçevesi ve işaretler için); üs parçasında görsel büyütme dahildir (§124).
func get_view_size() -> float:
	return target.get_visual_size() * real_enlarge * unit_scale


func get_aim_point() -> Vector3:
	if real_scale > 0.0:
		return global_position + Vector3(0, get_view_size() * 0.3, 0)
	if target.get_shape() == "tunnel":   # kapı: modelin ortası kayanın içindedir
		return global_position + Vector3(target.facing.x * 6.0, 8.0, target.facing.y * 6.0) * unit_scale
	return global_position + Vector3(0, 8 * unit_scale, 0)
