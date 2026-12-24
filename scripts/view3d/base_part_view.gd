extends "res://scripts/view3d/ground_target_view.gd"
## Üs parçası hedefi (KURALLAR §115): pist kesme noktası, sığınak, park halindeki uçak, hangar, tank, kule, gemi,
## iskele, vinç. Model üs görünümündedir (`air_base_view.gd`, `naval_base_view.gd`); bu görünüm ona yalnız bağlanır:
## ad/can yazısı, duman ve imha görüntüsü. Oyun durumunu değiştirmez.

const WRECK_SHADER := preload("res://scripts/view3d/wreck_piece.gdshader")
const BURNT := Color("2b2826")
const CRATER_RADIUS_M := 12.0
const LABEL_GAP_M := 6.0
const SPREAD_CLEARANCE := 1.1   # parçalar arasında kalan pay

var _kind := ""       # runways, shelters, buildings, aircraft, piers, ships, units
var _span := 1.0
var _wrecked := false
var _nodes: Array = []   # hedefin parçaları; tek parçalı hedefte yalnız `_model`
var _ruined := 0        # yıkılmış parça sayısı (parça kümesi hasar aldıkça tek tek yıkılır, §123)
var _enlarge := 1.0      # şu anki görsel büyütme (§124)
var _top := 0.0          # parçanın yerden yüksekliği; yazı ve nişan noktası buna göre (§132)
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
	if enlarge > 1.0 and _nodes.size() > 1 and _kind in ["buildings", "aircraft"]:
		_spread_apart(enlarge)
	for node: Node3D in _nodes:   # yalnız görüntü büyür, her parça kendi yerinde (§124)
		node.scale *= enlarge
	_enlarge = enlarge
	_span *= enlarge
	if part != null:   # boyut ve yükseklik çizilen modelden (§132)
		for node: Node3D in _nodes:
			_span = maxf(_span, _footprint(node))
			_top = maxf(_top, _local_box(node).end.y * node.scale.y)
	_make_label(_span)
	_place_label()
	visible = false
	show_damage(target.get_state_index(), target.hp)


## Tank sahası ve park halindeki uçaklar: büyüyen parçalar iç içe girmesin diye aralar, orta noktadan, yalnız
## gerektiği kadar açılır (§124). Gereğinden fazlası parçayı suya ya da arazi dışına taşır.
func _spread_apart(enlarge: float) -> void:
	var middle := Vector3.ZERO
	var widest := 0.0
	var gap := INF
	for i in _nodes.size():
		var node: Node3D = _nodes[i]
		middle += node.position / float(_nodes.size())
		widest = maxf(widest, _footprint(node))
		for j in range(i + 1, _nodes.size()):
			gap = minf(gap, node.position.distance_to(_nodes[j].position))
	var spread := maxf(widest * enlarge * SPREAD_CLEARANCE / maxf(gap, 0.01), 1.0)
	for node: Node3D in _nodes:
		node.position = Vector3(middle.x + (node.position.x - middle.x) * spread, node.position.y, middle.z + (node.position.z - middle.z) * spread)


## Parçanın yerde kapladığı en uzun kenar (büyütmeden önce).
func _footprint(node: Node3D) -> float:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in _node_meshes(node):
		var part_box: AABB = (node.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		box = part_box if first else box.merge(part_box)
		first = false
	return maxf(box.size.x * node.scale.x, box.size.z * node.scale.z)


## Büyütülen hangar, sığınak ve binalar komşu yapıya giriyorsa yalnız onlar, sığana kadar (en az `smallest` kat)
## küçültülür (§124). `structures`: üslerdeki bütün yapı ve uçak düğümleri. Yeri olan yapı tam katsayıda kalır.
static func fit(views: Array, structures: Array, smallest: float, step: float) -> void:
	var movable: Array = views.filter(func(view): return view._kind in ["shelters", "buildings"] and view._nodes.size() == 1)
	var owners := {}
	for view in movable:
		owners[view._nodes[0]] = view
	var boxes := {}
	for node: Node3D in structures:
		boxes[node] = _local_box(node)
	var changed := step > 0.0
	while changed:
		changed = false
		for view in movable:
			if view._enlarge <= smallest:
				continue
			var node: Node3D = view._nodes[0]
			var mine := _outline(node, boxes[node])
			for other: Node3D in structures:
				if other == node or Geometry2D.intersect_polygons(mine, _outline(other, boxes[other])).is_empty():
					continue
				# İki hedef çakışıyorsa önce büyük olan küçülür.
				if owners.has(other) and owners[other]._enlarge > smallest and owners[other]._span > view._span:
					continue
				view.set_enlarge(maxf(view._enlarge - step, smallest))
				changed = true
				break


func set_enlarge(value: float) -> void:
	var ratio := value / _enlarge
	for node: Node3D in _nodes:
		node.scale *= ratio
	_enlarge = value
	_span *= ratio
	_top *= ratio
	_place_label()


## Yazı modelin hemen üstünde.
func _place_label() -> void:
	label.position = Vector3(0, (_top if _top > 0.0 else _span * 0.35) + LABEL_GAP_M * _metre, 0)


## Düğümün kendi ekseninde (ölçeksiz) kapladığı kutu.
static func _local_box(node: Node3D) -> AABB:
	var list: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		list.append(node)
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in list:
		var part_box: AABB = (node.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		box = part_box if first else box.merge(part_box)
		first = false
	return box


## Kutunun yerdeki (yönü korunan) dikdörtgeni.
static func _outline(node: Node3D, box: AABB) -> PackedVector2Array:
	var out := PackedVector2Array()
	for corner in [Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.position.z),
			Vector2(box.end.x, box.end.z), Vector2(box.position.x, box.end.z)]:
		var at: Vector3 = node.global_transform * Vector3(corner.x, 0, corner.y)
		out.append(Vector2(at.x, at.z))
	return out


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
		if not mesh.has_meta("wreck"):   # enkaz dilimi kesilerek çizilir; vurgu bütün ağı çizerdi (§182)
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
	# Her isabette önce alev, sonra duman (§189); hasar arttıkça büyür. Gemi kendi yangın noktalarını yönetir.
	if hp < int(target.max_hp) and is_inside_tree() and not _manages_fire():
		_effects.set_smoke(target.instance_id, get_aim_point() / _effects_scale, maxi(state_index - 1, 1), _effects.fire_scale_for(get_view_size()))


## Yangın noktalarını kendisi yöneten görünüm (dolaşan gemi) burada tek noktalı yangın açtırmaz.
func _manages_fire() -> bool:
	return false


## İmha görüntüsü: parçalar kararır; yapı çöker, uçak yana yatar, gemi batar, pistte krater açılır.
func _wreck() -> void:
	_wrecked = true
	_ruin(_nodes.size())


## İlk `count` parçayı yıkılmış gösterir.
func _ruin(count: int) -> void:
	while _ruined < mini(count, _nodes.size()):
		_ruin_node(_nodes[_ruined])
		_ruined += 1


## Vurulan uçak parçalanır (KURALLAR §182): gövde boyuna üç dilime ayrılır (burun, kanatlı orta gövde, kuyruk); iniş
## takımı çöker, dilimler birbirinden ayrılıp yana yatar. Model tek ağsa uygulanır; değilse false (eski görünüm).
## Diziliş sabittir (rastgelelik yok); uçaktan uçağa sırayla değişir.
func _break_aircraft(node: Node3D) -> bool:
	var model := node.get_node_or_null("Model") as MeshInstance3D
	if model == null or model.mesh == null:
		return false
	var box: AABB = model.get_aabb()
	var length := box.size.z
	var turn := 1.0 if _ruined % 2 == 0 else -1.0
	# [dilimin başı, sonu (boyun payı), kayma (boy payı: yana, yukarı, boyuna), dönüş (x, y, z radyan)]
	var pieces: Array = [
		[0.0, 0.34, Vector3(0.10 * turn, -0.05, -0.07), Vector3(0.10, 0.45 * turn, 0.30 * turn)],
		[0.34, 0.68, Vector3(0.0, -0.07, 0.0), Vector3(0.0, -0.12 * turn, -0.16 * turn)],
		[0.68, 1.0, Vector3(-0.08 * turn, -0.06, 0.08), Vector3(-0.16, -0.50 * turn, 0.38 * turn)]]
	for piece: Array in pieces:
		var look := ShaderMaterial.new()
		look.shader = WRECK_SHADER
		look.set_shader_parameter("lo", box.position.z + length * float(piece[0]))
		look.set_shader_parameter("hi", box.position.z + length * float(piece[1]))
		look.set_shader_parameter("tint", BURNT)
		var part := MeshInstance3D.new()
		part.mesh = model.mesh
		part.set_meta("wreck", true)
		part.material_override = look
		part.layers = model.layers
		part.visibility_range_end = model.visibility_range_end
		# Dilim kendi ortası çevresinde döner: kırık uçlar yerde kalır.
		var centre := Vector3(box.get_center().x, box.position.y, box.position.z + length * (float(piece[0]) + float(piece[1])) * 0.5)
		var shift: Vector3 = piece[2]
		part.transform = model.transform * Transform3D(Basis.from_euler(piece[3]), centre + shift * length) * Transform3D(Basis.IDENTITY, -centre)
		node.add_child(part)
	model.visible = false
	return true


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
			if not _break_aircraft(node):
				node.rotation.z = 0.3
				node.scale.y *= 0.6
		"ships":
			node.rotation.z = 0.4
			node.position.y = -7.0 * node.scale.y
		"piers":
			pass
		"units":
			if node.has_meta("ruin_tilt"):   # köprü açıklığı (§171): bir ucu ayakta kalır, öbür ucu vadiye iner
				var tilt := float(node.get_meta("ruin_tilt"))
				node.rotation.x = tilt
				node.position.y -= absf(sin(tilt)) * float(node.get_meta("ruin_half"))
			else:   # kara birliğinin aracı (§162): yanar, süspansiyonu çöker, yana yatar
				node.rotate_object_local(Vector3.FORWARD, 0.14)
				node.scale.y *= 0.85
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
	return global_position + Vector3(0, _top * 0.6 if _top > 0.0 else _span * 0.3, 0)
