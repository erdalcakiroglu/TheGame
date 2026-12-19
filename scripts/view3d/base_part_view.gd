extends "res://scripts/view3d/ground_target_view.gd"
## Üs parçası hedefi (KURALLAR §115): pist kesme noktası, sığınak, park halindeki uçak, hangar, tank, kule, gemi,
## iskele, vinç. Model üs görünümündedir (`air_base_view.gd`, `naval_base_view.gd`); bu görünüm ona yalnız bağlanır:
## ad/can yazısı, duman ve imha görüntüsü. Oyun durumunu değiştirmez.

const BURNT := Color("2b2826")
const CRATER_RADIUS_M := 12.0
const LABEL_GAP_M := 6.0

var _kind := ""       # runways, shelters, buildings, aircraft, piers, ships
var _span := 1.0
var _wrecked := false
var _nodes: Array = []   # hedefin parçaları; tek parçalı hedefte yalnız `_model`
var _ruined := 0        # yıkılmış parça sayısı (parça kümesi hasar aldıkça tek tek yıkılır, §123)
var _metre := 0.1          # oyun birimi / metre (haritanın ölçeği, KURALLAR §117)
var _effects_scale := 1.0   # efekt katmanının ölçeği: konumlar bu sayıya bölünerek verilir


## part: üs görünümündeki düğüm; pist kesme noktasında yoktur (null), krater bu görünümün altına kurulur.
func setup_part(ground_object: Node2D, part: Node3D, ground_point: Vector3, size: float, effects: Node3D,
		effects_scale := 1.0, metre := 0.1, others: Array = [], enlarge := 1.0) -> void:
	target = ground_object
	_effects = effects
	_effects_scale = effects_scale
	_metre = metre
	_span = size
	_kind = str(ground_object.part).get_slice("/", 1)
	position = ground_point
	_model = part
	if _model == null:
		_model = Node3D.new()
		add_child(_model)
	_nodes = [_model] + others
	if _kind == "buildings" and _nodes.size() > 1:   # tank sahası: büyüyen tanklar iç içe girmesin, aralar da açılır
		var middle := Vector3.ZERO
		for node: Node3D in _nodes:
			middle += node.position / float(_nodes.size())
		for node: Node3D in _nodes:
			node.position = Vector3(middle.x + (node.position.x - middle.x) * enlarge, node.position.y, middle.z + (node.position.z - middle.z) * enlarge)
	for node: Node3D in _nodes:   # yalnız görüntü büyür, her parça kendi yerinde (§124)
		node.scale *= enlarge
	_span *= enlarge
	_make_label(_span)
	label.position = Vector3(0, _span * 0.35 + LABEL_GAP_M * _metre, 0)   # yazı modelin hemen üstünde
	visible = false
	show_damage(target.get_state_index(), target.hp)


func _meshes() -> Array:
	var list: Array = []
	for node: Node3D in _nodes:
		list.append_array(_node_meshes(node))
	return list


func _node_meshes(node: Node3D) -> Array:
	var list: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		list.append(node)
	return list


func add_highlight(material: Material, _cold_surfaces: Array = []) -> void:
	for mesh: MeshInstance3D in _meshes():
		mesh.material_overlay = material


func show_damage(state_index: int, hp: int) -> void:
	shown_state = state_index
	shown_hp = hp
	if hp <= 0:
		label.text = "✕ %s · %s" % [target.display_name, Texts.t("damage." + target.state_id)]
		label.modulate = Color(1.0, 0.55, 0.45)
		if not _wrecked:
			_wreck()
	else:
		label.text = "%s %d/%d" % [target.display_name, hp, target.max_hp]
		label.modulate = Color.WHITE
		_ruin(_nodes.size() * (target.max_hp - hp) / target.max_hp)
	if state_index >= 2 and is_inside_tree():
		_effects.set_smoke(target.instance_id, get_aim_point() / _effects_scale, state_index - 1)


## İmha görüntüsü: parçalar kararır; yapı çöker, uçak yana yatar, gemi batar, pistte krater açılır.
func _wreck() -> void:
	_wrecked = true
	_ruin(_nodes.size())


## İlk `count` parçayı yıkılmış gösterir.
func _ruin(count: int) -> void:
	while _ruined < mini(count, _nodes.size()):
		_ruin_node(_nodes[_ruined])
		_ruined += 1


func _ruin_node(node: Node3D) -> void:
	var burnt := Models.material(BURNT, 1.0)
	for mesh: MeshInstance3D in _node_meshes(node):
		mesh.material_override = burnt
	match _kind:
		"runways":
			var radius := CRATER_RADIUS_M * _metre
			Models.part(node, Models.cylinder(radius, radius * 1.15, 0.4 * _metre, 14), Vector3(0, 0.3 * _metre, 0), burnt)
			for i in 9:   # saçılan beton parçaları: sabit açılarla, rastgelelik yok
				var angle := i * 2.4
				var reach := radius * (1.1 + 0.12 * (i % 4))
				Models.part(node, Models.box(Vector3(2.2, 1.0, 1.6) * _metre), Vector3(cos(angle) * reach, 0.6 * _metre, sin(angle) * reach),
					burnt, Vector3(0, angle, 0.3))
		"aircraft":
			node.rotation.z = 0.3
			node.scale.y *= 0.6
		"ships":
			node.rotation.z = 0.4
			node.position.y = -7.0 * node.scale.y
		"piers":
			pass
		_:
			node.scale.y *= 0.4


## Koyu deniz üstünde seçilsin diye gövde renklerini beyaza yaklaştırır (§124). Malzemeler ortak olduğundan kopyalanır.
func lighten(share: float) -> void:
	if share <= 0.0 or _wrecked:
		return
	var copies := {}
	for mesh: MeshInstance3D in _meshes():
		var source := mesh.material_override as StandardMaterial3D
		if source == null:
			continue
		if not copies.has(source):
			var copy := source.duplicate() as StandardMaterial3D
			copy.albedo_color = source.albedo_color.lerp(Color.WHITE, share)
			copies[source] = copy
		mesh.material_override = copies[source]


func get_view_size() -> float:
	return _span


func get_aim_point() -> Vector3:
	return global_position + Vector3(0, _span * 0.3, 0)
