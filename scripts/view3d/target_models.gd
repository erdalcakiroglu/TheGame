extends RefCounted
## Yer hedeflerinin kodla üretilen 3D modelleri (depo, komuta tesisi, radar, deniz üssü, köprü, havaalanı, gemi, konvoy)
## ve hasar görünümü.
## Hasar renk dışında biçimle de anlaşılır: parçalar yıkılır, moloz ve yanık izi çıkar (KURALLAR §42).

const Models := preload("res://scripts/view3d/models.gd")
const KIT := preload("res://scripts/view3d/ground_kit.gdshader")

const CHAR := Color(0.09, 0.07, 0.055)
const PADDED := ["depot", "command", "radar", "airfield"]   # beton zemine oturan, yıkılınca moloz bırakan yapılar
const PAD_TOP := 0.8   # beton zeminin üst yüzü (kök yüksekliğinin üstünde)
const VEHICLES := ["air_defense", "convoy", "ship", "thaad"]
const WEAR := [0.0, 0.12, 0.24, 0.38, 0.52]   # hasar sırasına göre yanık payı
const UNIT := 2.5   # model birimi / metre (view3d.json › model_scale); yalnız desen ölçeği
const NO_CUT := 1000000.0

# Yüzey türleri (ground_kit.gdshader ile aynı sıra).
const PAINT := 0
const CONCRETE := 1
const SHEET := 2
const CANVAS := 3
const WINDOW := 4
const RUBBER := 5
const ASPHALT := 6
const RUBBLE := 7
const CAMO := 8
const EARTH := 9

static var _apron_texture: ImageTexture
static var _scorch_texture: ImageTexture
const UNITS_PATH := "res://data/units.json"
static var _launchers := {}   # data/units.json (fırlatma tanımları, hasar sıraları)
static var _merged := {}   # Blender modelli araç: "yol|araç|grup|malzeme|düz" → birleşik ağ


## size: katalogdaki görsel boyut (yarı genişlik). Yıkılacak parçalar "fall" etiketi taşır (hasar sırası 1–4).
## model: hava savunmasının araç tipi (KURALLAR §55); boşsa genel savunma aracı.
static func build(shape: String, size: float, model := "") -> Node3D:
	var root := Node3D.new()
	var s := size / 36.0
	var concrete := Models.material(Color(0.27, 0.26, 0.22), 0.95)
	if shape in ["depot", "command"]:
		concrete.set_meta("yard", 1 if shape == "depot" else 2)
		concrete.set_meta("pad_size", size)
	# Temel zemine gömülür: eğimli arazide havada kalmaz.
	if shape == "naval":   # rıhtım: kıyıda deniz dibine kadar inen beton blok
		Models.part(root, Models.box(Vector3(size * 2.0, 44, size * 1.7)), Vector3(0, -21.2, 0), concrete)
	elif PADDED.has(shape):   # savunma, gemi ve konvoy araçtır; köprü nehrin üstündedir: beton zemin yok
		Models.part(root, Models.box(Vector3(size * 2.0, 16, size * 1.7)), Vector3(0, -7.2, 0), concrete)
	match shape:
		"air_defense":
			match model:
				"gun":
					_korkut(root, s)
				"manpads":
					_sungur(root, s)
				"tracked":
					_hisar_a(root, s)
				"vls":
					_hisar_o(root, s)
				"long_range":
					_siper(root, s)
				"samp_t":
					_samp_t(root, s)
				"tor_m1":
					_tor_m1(root, s)
				"s300":
					_s300(root, s)
				"patriot":
					_patriot(root, s)
				_:
					_air_defense(root, s)
			_apply_launcher(root, model)
		"command":
			_command(root, s)
		"radar":
			_radar(root, s)
		"naval":
			_naval(root, s)
		"bridge":
			_bridge(root, s)
		"airfield":
			_airfield(root, s)
		"ship":
			_patrol(root, s)
		"convoy":
			_convoy(root, s)
		"thaad":
			_thaad(root, s)
		"tunnel":
			_tunnel(root)
		_:
			_depot(root, s)
	if PADDED.has(shape) or shape == "naval":
		_add_apron(root, size, s)
		_add_wreckage(root, size, s)
	_finish(root, shape, s)
	var turret := root.get_node_or_null("Turret")
	if turret != null and not turret.has_meta("aim"):   # kod çizimi kuleler de aynı hızla döner
		set_aim(turret, "yaw", TURRET_RATE, 0.0)
	return root


## Malzemeye yüzey türü yazar (kendiliğinden çıkarılan türün yerine).
static func surface(mat: StandardMaterial3D, kind: int) -> StandardMaterial3D:
	mat.set_meta("surface", kind)
	return mat


## Beton zeminin çevresinde çakıl ve toz: zeminin keskin kenarı araziye karışır (Decal, arazinin üstüne yansır).
static func _add_apron(root: Node3D, size: float, s: float) -> void:
	var apron := Decal.new()
	apron.name = "Apron"
	apron.texture_albedo = _apron()
	apron.size = Vector3(size * 2.5, 14.0 * s, size * 2.2)
	apron.normal_fade = 0.55   # duvarlara bulaşmaz
	apron.upper_fade = 0.2
	apron.lower_fade = 0.2
	root.add_child(apron)


## Yanık izi ve moloz: yalnız zemine oturan yapılarda.
static func _add_wreckage(root: Node3D, size: float, s: float) -> void:
	var scorch := Node3D.new()
	scorch.name = "Scorch"
	for spot in [[Vector3(size * 0.25, 0, size * 0.2), size * 1.1, 0.4], [Vector3(-size * 0.55, 0, -size * 0.35), size * 0.7, 2.1]]:
		var mark := Decal.new()
		mark.texture_albedo = _scorch()
		mark.size = Vector3(spot[1], 24.0 * s, spot[1])
		mark.position = spot[0]
		mark.rotation.y = spot[2]
		mark.upper_fade = 0.6   # kurum duvarın dibinde koyu, yukarı doğru açılır
		scorch.add_child(mark)
	root.add_child(scorch)
	var rubble := Node3D.new()
	rubble.name = "Rubble"
	var black := surface(Models.material(Color(0.2, 0.18, 0.16), 1.0), RUBBLE)
	for i in 18:   # savrulan parçalar
		var angle := i * 2.4
		var reach := size * (0.25 + 0.04 * (i % 11) * 2.0)
		var chunk := Models.part(rubble, Models.box(Vector3(3.0 + i % 4, 1.5 + i % 3, 2.5 + i % 5) * s * 0.7),
			Vector3(cos(angle) * reach, 1.1 * s, sin(angle) * reach * 0.7), black, Vector3(i * 0.7, i * 1.3, i * 0.4))
		chunk.set_meta("from_state", 2 if i < 6 else 3 if i < 11 else 4)
	root.add_child(rubble)


static func _finish(root: Node3D, shape: String, s: float) -> void:
	var fallers: Array[Node3D] = []
	for node in root.find_children("*", "Node3D", true, false):
		node.set_meta("rest", node.transform)
		if node.has_meta("fall"):
			fallers.append(node)
	for i in fallers.size():
		_plan_collapse(root, fallers[i], shape, s, i)
	_find_supports(root, fallers, s)
	if not VEHICLES.has(shape) and shape != "bridge" and shape != "tunnel":
		var piles := Node3D.new()
		piles.name = "Piles"
		root.add_child(piles)
		piles.set_meta("rest", piles.transform)
		for i in fallers.size():
			if str(fallers[i].get_meta("collapse")) == "cut":
				_add_pile(piles, fallers[i], s, i)
	skin(root, float(root.get_meta("unit", UNIT * s)))   # Blender modelli araçlar gerçek ölçüdedir
	apply_state(root, 0)


## Bütün düz malzemeleri ortak yer malzemesine çevirir (ground_kit.gdshader). unit: model birimi / metre.
## Çevrilmiş parçalar yeniden çevrilmez; sonradan eklenen parça için yeniden çağrılabilir.
static func skin(root: Node3D, unit: float) -> void:
	var index := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		index += 1
		var source := (node as MeshInstance3D).material_override as StandardMaterial3D
		if source == null:
			continue
		var to_root := _rest_to_root(root, node)
		var mat := ShaderMaterial.new()
		mat.shader = KIT
		mat.set_shader_parameter("base", source.albedo_color)
		if source.has_meta("yard"):
			mat.set_shader_parameter("yard", source.get_meta("yard"))
		if source.has_meta("pad_size"):
			mat.set_shader_parameter("pad_half", float(source.get_meta("pad_size")) / unit)
		mat.set_shader_parameter("surface", _surface_of(source))
		mat.set_shader_parameter("roughness", source.roughness)
		mat.set_shader_parameter("metallic", source.metallic)
		mat.set_shader_parameter("unit", unit)
		mat.set_shader_parameter("to_root", to_root)
		mat.set_shader_parameter("seed", _hash(index, 7) * 37.0)
		if source.has_meta("camo"):   # aracın kendi kamuflaj renkleri (leke: yeşil, koyu)
			var camo: Array = source.get_meta("camo")
			mat.set_shader_parameter("camo_green", camo[0])
			mat.set_shader_parameter("camo_dark", camo[1])
		if source.has_meta("rib"):   # Blender modelinde oluklu sacın yönü (ağ metre olduğundan birimle çarpılır)
			mat.set_shader_parameter("rib_axis", (source.get_meta("rib") as Vector3) * unit)
		node.material_override = mat
		node.set_meta("color", source.albedo_color)
		node.set_meta("to_root", to_root)


static func _surface_of(mat: StandardMaterial3D) -> int:
	if mat.has_meta("surface"):
		return int(mat.get_meta("surface"))
	var shade := mat.albedo_color.get_luminance()
	if mat.metallic >= 0.55 and mat.roughness <= 0.25:
		return WINDOW
	if shade < 0.07 and mat.roughness >= 0.85:
		return RUBBER
	if shade < 0.2 and mat.roughness >= 0.9 and mat.metallic < 0.1:
		return ASPHALT
	if mat.metallic < 0.1 and mat.roughness >= 0.85:
		return CONCRETE
	return PAINT


## Parçanın dinlenme durumundaki dönüşümü, kök uzayında.
static func _rest_to_root(root: Node3D, node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var walk: Node = node
	while walk != root and walk is Node3D:
		var rest: Transform3D = walk.get_meta("rest") if walk.has_meta("rest") else (walk as Node3D).transform
		result = rest * result
		walk = walk.get_parent()
	return result


## Parçanın ve altındaki her şeyin dinlenme kutusu (kök uzayı).
static func _rest_box(root: Node3D, node: Node3D) -> AABB:
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	var box := AABB()
	var first := true
	for mesh in meshes:
		var part_box: AABB = _rest_to_root(root, mesh) * (mesh as MeshInstance3D).mesh.get_aabb()
		box = part_box if first else box.merge(part_box)
		first = false
	return box


## Parçanın yalnız kendi ağlarının dinlenme kutusu (alt gruplar, ör. kuledeki namlu, hariç).
static func _body_box(root: Node3D, node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in node.get_children():
		if child is MeshInstance3D:
			var part_box: AABB = _rest_to_root(root, child) * (child as MeshInstance3D).mesh.get_aabb()
			box = part_box if first else box.merge(part_box)
			first = false
	return box if not first else _rest_box(root, node)


## Sabit sözde rastlantı (0–1): görev tohumu gerekmez, aynı model hep aynı yıkılır.
static func _hash(index: int, salt: int) -> float:
	return fposmod(sin(float(index) * 12.9898 + float(salt) * 78.233) * 43758.5453, 1.0)


## Yıkılan parçanın biçimi (KURALLAR §42). "collapse" etiketi yoksa nesne türünden çıkarılır:
## cut: üstü düzensiz kırılır, yerinde kalır; drop: kopup yere düşer; bend: dibinden eğilir;
## wreck: araç yerinde çöker; list: gemi yan yatıp batar; sag: köprü açıklığı bir ucundan nehre iner;
## stop: yerinde kalır (dönen parça durur, taşıyıcısı yıkılınca onunla gider).
## list için isteğe bağlı: "tilt" (yatma açısı), "sink" (oturma derinliği).
## İsteğe bağlı: "fall_axis" (kök uzayında devrilme ekseni), "bend_origin" (bend parçanın kendi dönme noktasından).
static func _plan_collapse(root: Node3D, node: Node3D, shape: String, s: float, i: int) -> void:
	var box := _rest_box(root, node)
	var mode := str(node.get_meta("collapse", ""))
	if mode == "":
		var top_level := node.get_parent() == root
		if str(node.name).begins_with("Turret") or str(node.name).begins_with("Dish"):
			mode = "drop"
		elif VEHICLES.has(shape):
			mode = "bend" if box.position.y > 3.5 * s or not top_level else "wreck"
		elif top_level and box.position.y > 2.5 * s and box.size.y < 0.25 * maxf(box.size.x, box.size.z) \
				and not node.has_meta("cut_share"):
			mode = "drop"   # yüksekteki ince levha (çatı) dayanağı yıkılınca düşer
		else:
			mode = "cut" if top_level else "bend"
		node.set_meta("collapse", mode)
	var parent_root := _rest_to_root(root, node.get_parent()) if node.get_parent() != root else Transform3D.IDENTITY
	var rest_root := parent_root * (node.get_meta("rest") as Transform3D)
	var heading := TAU * _hash(i, 2)
	var axis: Vector3 = node.get_meta("fall_axis", Vector3(cos(heading), 0, sin(heading)))   # isteğe bağlı sabit eksen
	var center := box.get_center()
	var low := Vector3(center.x, box.position.y, center.z)
	if node.get_meta("bend_origin", false):   # kendi dönme noktasından eğilir (menteşeli blok, piston)
		low = rest_root * (node.get_meta("bend_offset", Vector3.ZERO) as Vector3)
	var moved := Transform3D.IDENTITY
	var cut := NO_CUT
	match mode:
		"cut":
			var share := float(node.get_meta("cut_share", 0.22 + 0.3 * _hash(i, 1)))
			cut = box.position.y + box.size.y * share
		"drop":
			var tossed := VEHICLES.has(shape) and str(node.name).begins_with("Turret")
			# Kopan kule kendi gövdesiyle yere oturur: içindeki namlu hesaba girmez (namlunun ucunda havada durmaz,
			# namlu toprağa gömülebilir).
			var body := _body_box(root, node) if tossed else box
			var turn := _about(body.get_center(), Basis(axis, float(node.get_meta("tilt", 0.35 + 0.5 * _hash(i, 3)))))
			var lowest := INF
			for k in 8:
				lowest = minf(lowest, (turn * body.get_endpoint(k)).y)
			var slide := axis.cross(Vector3.UP) * box.size.y * 0.5
			if tossed:   # araç kulesi patlamayla aracın yanına savrulur
				slide = axis.cross(Vector3.UP).normalized() * maxf(body.size.x, body.size.z) * 0.9
			moved = Transform3D(Basis(), Vector3(slide.x, -lowest - box.size.y * 0.06, slide.z)) * turn
			if node.has_meta("cut_share"):
				cut = box.position.y + box.size.y * float(node.get_meta("cut_share"))
		"bend":
			moved = _about(low, Basis(axis, float(node.get_meta("tilt", 0.3 + 0.3 * _hash(i, 3)))))
		"wreck":
			moved = Transform3D(Basis(), Vector3(0, -box.size.y * 0.12, 0)) \
				* _about(low, Basis(Vector3.UP, (_hash(i, 4) - 0.5) * 0.4) * Basis(axis, 0.05 + 0.06 * _hash(i, 3)))
		"list":
			var side := 1.0 if _hash(i, 5) > 0.5 else -1.0
			var sink := float(node.get_meta("sink", box.size.y * 0.35))   # isteğe bağlı: oturma derinliği (kök birimi)
			moved = Transform3D(Basis(), Vector3(0, -sink, 0)) * _about(center, Basis(Vector3.RIGHT, float(node.get_meta("tilt", 0.32)) * side))
		"sag":
			var end := box.end.x if _hash(i, 5) > 0.5 else box.position.x
			var drop := 18.0 * s
			var tilt := atan2(drop, box.size.x) * (1.0 if end > center.x else -1.0)
			moved = Transform3D(Basis(), Vector3(0, -3.0 * s, 0)) * _about(Vector3(end, box.end.y, center.z), Basis(Vector3.BACK, tilt))
	node.set_meta("down", parent_root.affine_inverse() * moved * rest_root)
	node.set_meta("cut_at", cut)
	node.set_meta("cut_ragged", maxf(box.size.y * 0.14, 0.8 * s))


## Kırılan yapının üstündeki parça (çatı, üst kat) havada kalmaz: dayandığı parça yıkılınca onun kırık
## çizgisinde o da kırılır. Dayanak: parçanın taban ortası, başka bir kırılan parçanın kutusundadır.
static func _find_supports(root: Node3D, fallers: Array[Node3D], s: float) -> void:
	for upper in fallers:
		if str(upper.get_meta("collapse")) != "cut" or upper.get_parent() != root:
			continue
		var box := _rest_box(root, upper)
		var foot := Vector3(box.get_center().x, box.position.y + 0.5 * s, box.get_center().z)
		for lower in fallers:
			if lower == upper or str(lower.get_meta("collapse")) != "cut" or lower.get_parent() != root:
				continue
			var under := _rest_box(root, lower)
			if under.position.y < box.position.y and under.grow(1.0 * s).has_point(foot):
				upper.set_meta("support", lower)
				break


## Bir nokta çevresinde dönüş (kök uzayı).
static func _about(pivot: Vector3, turn: Basis) -> Transform3D:
	return Transform3D(turn, pivot - turn * pivot)


## Kırılan yapının dibinde moloz yığını: yarı gömülü tümsek ve üstünde düzensiz beton parçaları (tek ağ).
static func _add_pile(piles: Node3D, node: Node3D, s: float, i: int) -> void:
	var box: AABB = _rest_box(piles.get_parent(), node)
	var half := Vector2(box.size.x, box.size.z) * 0.5
	if half.x * half.y < 16.0 * s * s or box.position.y > 2.5 * s:   # yerdeki yapılar: üst kat alttakinin yığınına karışır
		return
	var tall := minf(box.size.y * 0.3, minf(half.x, half.y) * 0.6)
	var mesh := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mound := SphereMesh.new()
	mound.radial_segments = 10
	mound.rings = 5
	var spread := half * 0.85
	tool.append_from(mound, 0, Transform3D(Basis.from_scale(Vector3(spread.x * 2.0, tall * 2.0, spread.y * 2.0)), Vector3.ZERO))
	var count := clampi(int(half.x * half.y / (9.0 * s * s)), 8, 26)
	for k in count:
		var a := TAU * _hash(i * 31 + k, 11)
		var r := sqrt(_hash(i * 31 + k, 12))
		var at := Vector3(cos(a) * spread.x * r, 0, sin(a) * spread.y * r)
		at.y = tall * (1.0 - r * r) * 0.8
		var piece := Vector3(1.0 + 2.5 * _hash(k, i), 0.6 + 1.2 * _hash(k, i + 3), 1.0 + 2.0 * _hash(k + 5, i)) * s * 1.6
		var turn := Basis.from_euler(Vector3(_hash(k, 21) - 0.5, _hash(k, 22) * TAU, _hash(k, 23) - 0.5))
		tool.append_from(Models.box(piece), 0, Transform3D(turn, at))
	tool.generate_normals()
	tool.commit(mesh)
	var color: Color = (node.get_meta("pile_color") if node.has_meta("pile_color") else _first_color(node)) as Color
	var pile := Models.part(piles, mesh, Vector3(box.get_center().x, box.position.y, box.get_center().z),
		surface(Models.material(color.lerp(Color(0.3, 0.29, 0.26), 0.5), 1.0), RUBBLE))
	pile.set_meta("rest", pile.transform)
	pile.set_meta("from_state", int(node.get_meta("fall")))


static func _first_color(node: Node) -> Color:
	var mesh := node as MeshInstance3D
	if mesh != null and mesh.material_override is StandardMaterial3D:
		return (mesh.material_override as StandardMaterial3D).albedo_color
	return Color(0.4, 0.38, 0.34)


## index: 0 sağlam … 4 devre dışı.
static func apply_state(root: Node3D, index: int) -> void:
	var wear: float = WEAR[index]
	for node in root.find_children("*", "Node3D", true, false):
		if node.has_meta("fall"):
			var fallen := index >= int(node.get_meta("fall"))
			node.transform = node.get_meta("down") if fallen else node.get_meta("rest")
		if node.has_meta("from_state"):
			node.visible = index >= int(node.get_meta("from_state"))
		if node.has_meta("aim") and not is_fallen(node, index):   # nişan açısı hasarla sıfırlanmaz
			_turn(node, float(node.get_meta("aim_angle")))
		if node.has_meta("deploy") and not is_fallen(node, index):   # açılma durumu da
			_unfold(node, float(node.get_meta("deploy_t")))
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mat := (node as MeshInstance3D).material_override as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("wear", wear)
		_apply_cut(root, node, index)
	var scorch := root.get_node_or_null("Scorch")
	if scorch != null:
		scorch.visible = index >= 1


## Parça ya da kırılan bir üst parçası yıkıldıysa en alçak kırık çizgisi uygulanır.
static func _apply_cut(root: Node3D, mesh: MeshInstance3D, index: int) -> void:
	var cut := NO_CUT
	var ragged := 1.0
	var walk: Node = mesh
	while walk != root and walk != null:
		var holder: Node = walk
		while holder != null:   # parçanın kendisi ve dayandığı parçalar
			if holder.has_meta("fall") and index >= int(holder.get_meta("fall")) and float(holder.get_meta("cut_at")) < cut:
				cut = float(holder.get_meta("cut_at"))
				ragged = float(holder.get_meta("cut_ragged"))
			holder = holder.get_meta("support") if holder.has_meta("support") else null
		walk = walk.get_parent()
	if not mesh.has_meta("to_root"):
		return
	var to_root: Transform3D = mesh.get_meta("to_root")
	var up := Vector3(to_root.basis.x.y, to_root.basis.y.y, to_root.basis.z.y)
	var w := cut - to_root.origin.y if cut < NO_CUT else NO_CUT
	mesh.set_instance_shader_parameter("cut_plane", Vector4(up.x, up.y, up.z, w))
	var unit := float(((mesh.material_override as ShaderMaterial).get_shader_parameter("unit"))) if mesh.material_override is ShaderMaterial else UNIT
	mesh.set_instance_shader_parameter("cut_shape", Vector2(ragged, 1.0 / (3.0 * unit)))


## Parça yıkılmış mı (dönen anten, araca dönen kule durur).
static func is_fallen(node: Node3D, index: int) -> bool:
	return node != null and node.has_meta("fall") and index >= int(node.get_meta("fall"))


## Fırlatma tanımları (KURALLAR §208): `data/units.json` › `launchers`, savunmanın model türüne göre.
static func launchers() -> Dictionary:
	return _unit_data().get("launchers", {})


static func _unit_data() -> Dictionary:
	if _launchers.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(UNITS_PATH))
		if data is Dictionary:
			_launchers = data
	return _launchers


## Modele fırlatma tanımını uygular: adı `parts` içindeki bir adla başlayan parçalar füzenin çıktığı yer olur (aynı
## araçtan birkaç tane varsa hepsi; sırayla atarlar). Kurucunun elle ölçüp yazdığı ağız noktası korunur.
static func _apply_launcher(root: Node3D, model: String) -> void:
	var stages: Dictionary = _unit_data().get("damage_stages", {}).get(model, {})
	for part: String in stages:   # parçanın hangi hasar durumunda yıkılacağı (§209); nasıl yıkılacağı modelde kalır
		var falling := root.find_child(part, true, false)
		if falling != null:
			falling.set_meta("fall", int(stages[part]))
	var spec: Dictionary = launchers().get(model, {})
	if spec.is_empty():
		return
	for node in root.find_children("*", "Node3D", true, false):
		if node is MeshInstance3D or node.has_meta("muzzle"):
			continue
		for part: String in spec.get("parts", []):
			if str(node.name).begins_with(part):
				var mouth: Variant = str(spec.get("mouth", "up"))
				if spec.has("mouth_m"):   # elle ölçülmüş ağız: parçanın ekseninden metre; parçanın kendi ölçeğine çevrilir
					var size := 1.0
					var walk: Node = node
					while walk != root and walk is Node3D:
						size *= (walk as Node3D).scale.x
						walk = walk.get_parent()
					mouth = Vector3(spec["mouth_m"][0], spec["mouth_m"][1], spec["mouth_m"][2]) * UNIT / size
				node.set_meta("muzzle", mouth)
	root.set_meta("vertical_launch", bool(spec.get("vertical", false)))
	root.set_meta("launch_blast", bool(spec.get("blast", false)))
	root.set_meta("missile", str(spec.get("missile", "")))


## Fırlatıcının ağzı (dünya koordinatı). `muzzle` meta verisi sabit bir nokta (parçanın kendi uzayında) ya da yöndür:
## "up" parçanın o an en çok yukarı bakan yüzünün ortası (dikilen ya da eğik kalkan kanister bloğu: açıldıkça ağız da
## yükselir), "forward" öne (-z) bakan yüzünün ortası (namlu). Yön verilince ölçü modelin ağlarından çıkar; yeni bir
## fırlatıcı için elle nokta ölçmek gerekmez.
static func mouth_point(node: Node3D) -> Vector3:
	var mouth: Variant = node.get_meta("muzzle")
	if mouth is Vector3:
		return node.to_global(mouth)
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	if meshes.is_empty():
		return node.global_position
	var inverse := node.global_transform.affine_inverse()
	var box := AABB()
	for i in meshes.size():
		var part: AABB = (inverse * (meshes[i] as MeshInstance3D).global_transform) * (meshes[i] as MeshInstance3D).get_aabb()
		box = part if i == 0 else box.merge(part)
	var axis := Vector3.FORWARD
	if str(mouth) == "up":
		var best := -INF
		for candidate in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var lift: float = (node.global_basis * candidate).normalized().y
			if lift > best:
				best = lift
				axis = candidate
	return node.to_global(box.get_center() + axis * (box.size * 0.5).dot(axis.abs()))


# --- Nişan alan parçalar (2.0 YER-2 KORKUT-3) ---------------------------------------------------------------------
# "yaw": dikey eksende döner (kule; hedef yoksa olduğu yerde kalır), "pitch": yatay eksende yükselir (namlu, takip
# radarı; hedef yoksa bekleme açısına iner). Açılar ve hızlar yalnız görüntüdür, oyun kuralını etkilemez.

const TURRET_RATE := 1.6       # rad/sn, kule dönüşü (~90°/sn)
const ELEVATION_RATE := 1.0    # rad/sn, namlu ve takip radarı yükselişi


## rate: rad/sn; rest: başlangıç ve bekleme açısı; low/high: açı sınırı (yalnız "pitch").
static func set_aim(node: Node3D, mode: String, rate: float, rest: float, low := -PI, high := PI) -> void:
	node.set_meta("aim", mode)
	node.set_meta("aim_rate", rate)
	node.set_meta("aim_rest", rest)
	node.set_meta("aim_low", low)
	node.set_meta("aim_high", high)
	_turn(node, rest)


## Nişan alan parçaları modelin kendi uzayındaki bir noktaya döndürür (tracking false ise bekleme açısına). Dönüş
## hızla sınırlıdır; yıkılan parça ve yıkılan parçanın üstündekiler durur. Kule önce döner, namlu onun içinde yükselir.
static func aim(root: Node3D, point: Vector3, index: int, step: float, tracking: bool) -> void:
	for node in root.find_children("*", "Node3D", true, false):
		if not node.has_meta("aim") or _fallen_chain(root, node, index):
			continue
		var yaw: bool = node.get_meta("aim") == "yaw"
		var angle := float(node.get_meta("aim_angle"))
		var folded := _folded_chain(root, node)   # taşıyıcısı toplu (katlı direk): bekleme açısına döner, izlemez
		var goal := angle if yaw and not folded else float(node.get_meta("aim_rest"))
		if tracking and not folded:
			var local: Vector3 = _model_transform(root, node.get_parent()).affine_inverse() * point - node.position
			if (Vector2(local.x, local.z).length_squared() if yaw else local.length_squared()) < 0.0001:
				continue
			goal = atan2(-local.x, -local.z) + float(node.get_meta("yaw_offset", 0.0)) if yaw else atan2(local.y, Vector2(local.x, local.z).length())
		if not yaw:
			goal = clampf(goal, float(node.get_meta("aim_low")), float(node.get_meta("aim_high")))
		var limit := float(node.get_meta("aim_rate")) * maxf(step, 0.0)
		_turn(node, angle + clampf(wrapf(goal - angle, -PI, PI), -limit, limit))


# --- Açılan parçalar (2.0 YER-2 HİSAR O+) ----------------------------------------------------------------------
# Model açık (atış) düzenindedir; t = 1 açık, 0 toplu. "pitch": kendi x ekseninde döner (stowed: toplu açı, radyan),
# "lift": üst düğüm uzayında yukarı kayar (stowed: toplu konum farkı). Yalnız görüntüdür.

## stowed: toplu düzendeki açı ya da kayma; rate: saniyede t değişimi.
static func set_deploy(node: Node3D, kind: String, stowed: float, rate: float) -> void:
	node.set_meta("deploy", kind)
	node.set_meta("deploy_stowed", stowed)
	node.set_meta("deploy_rate", rate)
	node.set_meta("deploy_rest", node.transform)
	node.set_meta("deploy_t", 1.0)


## Açılan parçaları açık (deployed) ya da toplu düzene doğru götürür; snap: beklemeden (görev başı).
static func deploy(root: Node3D, deployed: bool, index: int, step: float, snap := false) -> void:
	for node in root.find_children("*", "Node3D", true, false):
		if not node.has_meta("deploy") or _fallen_chain(root, node, index):
			continue
		var goal := 1.0 if deployed else 0.0
		var t := float(node.get_meta("deploy_t"))
		var limit := 1.0 if snap else float(node.get_meta("deploy_rate")) * maxf(step, 0.0)
		_unfold(node, t + clampf(goal - t, -limit, limit))


static func _unfold(node: Node3D, t: float) -> void:
	node.set_meta("deploy_t", t)
	var rest: Transform3D = node.get_meta("deploy_rest")
	var away := (1.0 - t) * float(node.get_meta("deploy_stowed"))
	if node.get_meta("deploy") == "pitch":
		node.transform = rest * Transform3D(Basis(Vector3.RIGHT, away), Vector3.ZERO)
	else:
		node.transform = Transform3D(rest.basis, rest.origin + Vector3(0.0, away, 0.0))


static func _turn(node: Node3D, angle: float) -> void:
	node.set_meta("aim_angle", angle)
	if node.get_meta("aim") == "yaw":
		node.rotation.y = angle
	else:
		node.rotation.x = angle


## Düğümün kendisi ya da taşıyıcılarından biri tam açık değilse doğru.
static func _folded_chain(root: Node3D, node: Node) -> bool:
	while node != root and node != null:
		if node.has_meta("deploy") and float(node.get_meta("deploy_t")) < 0.999:
			return true
		node = node.get_parent()
	return false


static func _fallen_chain(root: Node3D, node: Node, index: int) -> bool:
	while node != root and node != null:
		if is_fallen(node as Node3D, index):
			return true
		node = node.get_parent()
	return false


## Düğümün modelin kökü içindeki dönüşümü (sahne ağacında olmasa da hesaplanır).
static func _model_transform(root: Node3D, node: Node) -> Transform3D:
	var result := Transform3D()
	while node != root and node != null:
		result = (node as Node3D).transform * result
		node = node.get_parent()
	return result


## Kodla üretilen gürültülü dokular (bir kez kurulur, bütün hedefler paylaşır).
static func _apron() -> ImageTexture:
	if _apron_texture == null:
		_apron_texture = _ring_texture(Vector2(0.8, 0.773), Color(0.44, 0.4, 0.32))
	return _apron_texture


static func _scorch() -> ImageTexture:
	if _scorch_texture == null:
		_scorch_texture = _ring_texture(Vector2.ZERO, Color(0.035, 0.03, 0.025))
	return _scorch_texture


## inner: dokunun içindeki boş dikdörtgen (oran); sıfırsa ortası dolu yuvarlak leke. Kenar gürültüyle kırılır.
static func _ring_texture(inner: Vector2, color: Color) -> ImageTexture:
	var side := 128
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var p := Vector2(x + 0.5, y + 0.5) / side * 2.0 - Vector2.ONE   # -1..1
			var n := _value_noise(p * 5.0) * 0.6 + _value_noise(p * 13.0 + Vector2(7, 3)) * 0.4
			var alpha: float
			if inner == Vector2.ZERO:
				var r := p.length() + (n - 0.5) * 0.45
				alpha = 1.0 - smoothstep(0.3, 0.95, r)
				alpha *= 0.85 + n * 0.15
			else:
				var out := maxf((absf(p.x) - inner.x) / (1.0 - inner.x), (absf(p.y) - inner.y) / (1.0 - inner.y))
				var band := 1.0 - smoothstep(0.0, 0.85, out + (n - 0.5) * 0.5)
				alpha = band * smoothstep(-0.06, 0.0, out) * (0.55 + n * 0.45) * 0.8   # zeminin içi boş, kenarı tozlu
			var tint := color * (0.85 + n * 0.3)
			image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


static func _value_noise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var a := _hash(int(i.x) * 57 + int(i.y) * 131, 3)
	var b := _hash(int(i.x + 1) * 57 + int(i.y) * 131, 3)
	var c := _hash(int(i.x) * 57 + int(i.y + 1) * 131, 3)
	var d := _hash(int(i.x + 1) * 57 + int(i.y + 1) * 131, 3)
	return lerpf(lerpf(a, b, f.x), lerpf(c, d, f.x), f.y)


static func _piece(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material, fall := 0, rotation := Vector3.ZERO) -> MeshInstance3D:
	var instance := Models.part(parent, mesh, at, mat, rotation)
	if fall > 0:
		instance.set_meta("fall", fall)
	return instance


## Parçaya yapışık ayrıntı (pencere, kapı...): parça yıkılınca onunla birlikte devrilir.
static func _trim(piece: Node3D, size: Vector3, at: Vector3, color: Color, roughness := 0.8, metallic := 0.0) -> void:
	Models.part(piece, Models.box(size), at, Models.material(color, roughness, metallic))


const DEPOT_PATH := "res://assets/models/ground/depot.glb"
## Sabit yapıların malzemeleri (modeldeki ad → renk, pürüz, metallik, yüzey, [oluk ekseni]).
const STRUCTURE_PAINT := {
	"paint": [Color(0.32, 0.34, 0.33), 0.55, 0.5, PAINT],
	"concrete": [Color(0.56, 0.55, 0.52), 0.92, 0.0, CONCRETE],
	"sheet_x": [Color(0.58, 0.6, 0.56), 0.5, 0.4, SHEET, Vector3.RIGHT],    # duvar sacı: oluklar dik, x boyunca
	"sheet_z": [Color(0.58, 0.6, 0.56), 0.5, 0.4, SHEET, Vector3.BACK],
	"roof": [Color(0.42, 0.45, 0.43), 0.5, 0.4, SHEET, Vector3.RIGHT],      # çatı: oluklar eğim boyunca
	"shutter": [Color(0.62, 0.63, 0.6), 0.5, 0.4, SHEET, Vector3.UP],       # sarmal kepenk: yatay oluk
	"steel": [Color(0.32, 0.34, 0.33), 0.55, 0.5, PAINT],
	"door": [Color(0.27, 0.31, 0.2), 0.7, 0.2, PAINT],
	"glass": [Color(0.1, 0.13, 0.15), 0.1, 0.7, WINDOW],
	"tank": [Color(0.7, 0.71, 0.66), 0.5, 0.3, PAINT],
	"cont_olive": [Color(0.29, 0.33, 0.21), 0.65, 0.3, SHEET, Vector3.RIGHT],
	"cont_sand": [Color(0.6, 0.52, 0.36), 0.65, 0.3, SHEET, Vector3.RIGHT],
	"crate": [Color(0.24, 0.27, 0.15), 0.85, 0.0, PAINT],
	"wood": [Color(0.5, 0.4, 0.27), 0.9, 0.0, PAINT],
	"tarp": [Color(0.36, 0.37, 0.27), 0.95, 0.0, CANVAS],
	"earth": [Color(0.33, 0.37, 0.2), 1.0, 0.0, EARTH],   # toprak örtü (otlu)
	"plaster": [Color(0.6, 0.57, 0.5), 0.9, 0.0, CONCRETE],   # sıvalı duvar
	"white": [Color(0.8, 0.8, 0.78), 0.45, 0.1, PAINT],       # anten, çanak, klima
	"olive": [Color(0.29, 0.33, 0.21), 0.65, 0.2, PAINT],     # kabin, jeneratör
	"hesco": [Color(0.6, 0.54, 0.4), 0.95, 0.0, CANVAS],      # tel kafes duvarın kumaşı
	"reflector": [Color(0.66, 0.68, 0.66), 0.45, 0.45, PAINT], # radar yansıtıcısı
	"asphalt": [Color(0.14, 0.14, 0.15), 0.95, 0.0, ASPHALT],  # pist
	"apron": [Color(0.5, 0.49, 0.46), 0.92, 0.0, CONCRETE],    # apron betonu
	"marking": [Color(0.85, 0.85, 0.8), 0.8, 0.0, PAINT],      # pist çizgisi
	"yellow": [Color(0.8, 0.62, 0.12), 0.8, 0.0, PAINT],       # taksi çizgisi
	"jet": [Color(0.45, 0.48, 0.5), 0.5, 0.3, PAINT],          # uçak boyası (açık gri)
	"rubber": [Color(0.04, 0.04, 0.04), 0.95, 0.0, RUBBER],
	"ash": [Color(0.09, 0.085, 0.08), 1.0, 0.0, PAINT],        # krater yanığı
	"soil": [Color(0.27, 0.23, 0.17), 1.0, 0.0, EARTH],        # krater sırtı (kalkık toprak)
	"pit": [Color(0.025, 0.024, 0.022), 1.0, 0.0, PAINT],      # krater çukuru (gölgede, yanık)
	"hull": [Color(0.5, 0.53, 0.55), 0.55, 0.3, PAINT],        # savaş gemisi grisi
	"deck": [Color(0.27, 0.28, 0.29), 0.9, 0.1, PAINT],        # kaymaz güverte
	"boot": [Color(0.07, 0.07, 0.07), 0.7, 0.1, PAINT],        # su hattı şeridi
	"crane": [Color(0.78, 0.6, 0.12), 0.6, 0.3, PAINT],        # liman vinci sarısı
	"cont_grey": [Color(0.45, 0.47, 0.46), 0.65, 0.3, SHEET, Vector3.RIGHT],
	"green": [Color(0.1, 0.5, 0.2), 0.5, 0.1, PAINT],          # iskele feneri
	"truss": [Color(0.33, 0.38, 0.36), 0.55, 0.4, PAINT],      # köprü kafesi (boyalı çelik)
	"rail": [Color(0.62, 0.63, 0.6), 0.45, 0.6, PAINT],        # galvaniz korkuluk
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"lamp": [Color(0.85, 0.85, 0.8), 0.3, 0.1, PAINT],
	"red": [Color(0.6, 0.1, 0.08), 0.6, 0.1, PAINT],
	"anti": [Color(0.42, 0.12, 0.09), 0.8, 0.0, PAINT],         # su altı zehirli boya
	"tube": [Color(0.18, 0.19, 0.2), 0.8, 0.0, PAINT],          # botun şişme yakası
	"foam": [Color(0.86, 0.9, 0.92), 0.9, 0.0, PAINT],          # dümen suyu köpüğü
	"stucco": [Color(0.66, 0.62, 0.53), 0.9, 0.0, CONCRETE],   # yatakhane sıvası
	"rock": [Color(0.23, 0.205, 0.17), 1.0, 0.0, EARTH],        # kaya yüzü
	"net": [Color(0.27, 0.31, 0.17), 1.0, 0.0, CANVAS],        # kamuflaj ağı
	"frame": [Color(0.2, 0.21, 0.22), 0.6, 0.3, PAINT],         # pencere ve kapı çerçevesi
}
## Depo grupları: ad (= parça öneki), hasar sırası, yıkılış biçimi, [kırılma payı ya da devrilme açısı], [devrilme ekseni].
## Önek sırası önemlidir: ilk uyan grup alır ("ContTop", "Cont"dan önce). Sığınak kapısı öne, yere yatar.
const DEPOT_PARTS := [["Crate", 1, "cut", 0.3], ["ContTop", 2, "drop", 0.5], ["Cont", 3, "wreck"], ["TankA", 2, "cut", 0.35],
	["TankB", 3, "cut", 0.5], ["Roof", 2, "cut", 0.3], ["Hall", 4, "cut", 0.3], ["IglooDoor", 2, "drop", 1.45, Vector3.FORWARD],
	["Headwall", 4, "cut", 0.35], ["Pump", 4, "cut", 0.4], ["Mast", 3, "bend", 0.5]]


## Askeri lojistik deposu (Blender modeli, 2.0 YER-3): oluklu sac ambar, toprak örtülü mühimmat sığınağı, set duvarlı
## yakıt tankları ve pompa odası, konteynerler, paletli sandıklar, aydınlatma direği. Hasarda sırayla sandıklar (1);
## bir tank yırtılır, ambar çatısı çöker, sığınak kapısı fırlar, üstteki konteyner düşer (2); ikinci tank,
## konteynerler ve direk (3); ambar, sığınak ön duvarı ve pompa odası yıkılır (4). Model yoksa eski kod çizimi.
static func _depot(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(DEPOT_PATH):
		_depot_code(root, s)
		return
	root.set_meta("unit", UNIT)
	_model_structure(root, DEPOT_PATH, "Depot", DEPOT_PARTS)


## Blender modelli sabit yapı: her grup (önek = ad, işaretçi "<ad>Axis") hasar sırası ve yıkılış biçimi alır.
## parts: [ad, hasar sırası, biçim, (isteğe bağlı) cut: kırılma payı, drop/bend: devrilme açısı, (isteğe bağlı) devrilme
## ekseni (kök uzayında)]. Biçim "appear": parça yıkılmaz, o hasar sırasından itibaren görünür (pistteki krater).
## holders: yıkılmayan taşıyıcı gruplar [ad, üst grup]; parents: parça adı → üst grup adı (üst grup önce gelmelidir).
static func _model_structure(root: Node3D, path: String, structure: String, parts: Array, holders: Array = [],
		parents: Dictionary = {}, paint_table: Dictionary = STRUCTURE_PAINT) -> Dictionary:
	var groups := []
	for holder in holders:   # yıkılmayan taşıyıcı gruplar: [ad, üst grup] (deniz üssünde "Afloat")
		groups.append([holder[0], holder[0], holder[0] + "Axis", holder[1]])
	for part in parts:
		groups.append([part[0], part[0], part[0] + "Axis", parents.get(part[0], "")])
	var nodes := _model_vehicle(root, path, structure, Vector3.ZERO, 0.0, groups, "", paint_table)
	for part in parts:
		var node: Node3D = nodes[part[0]]
		if part[2] == "appear":   # yıkılmaz, hasar sırası gelince görünür (krater)
			node.set_meta("from_state", part[1])
			continue
		node.set_meta("fall", part[1])
		node.set_meta("collapse", part[2])
		if part.size() > 3:
			node.set_meta("cut_share" if part[2] == "cut" else "tilt", part[3])
		if part.size() > 4:
			node.set_meta("fall_axis", part[4])
		if part[2] == "bend":
			node.set_meta("bend_origin", true)
	return nodes


## İki kemer çatılı ambar, yakıt tankları ve sandıklar (eski kod çizimi).
static func _depot_code(root: Node3D, s: float) -> void:
	var wall := Color(0.45, 0.37, 0.24)
	for side in [-1.0, 1.0]:
		var z: float = side * 14.0 * s
		var first: bool = side < 0.0
		var hall := _piece(root, Models.box(Vector3(40, 9, 18) * s), Vector3(-8, 4.5, 0) * s + Vector3(0, 0, z), Models.material(wall, 0.85), 4)
		for i in 5:   # yan pencereler
			_trim(hall, Vector3(4, 1.8, 18.4) * s, Vector3(-14.0 + i * 7.0, 1.6, 0) * s, Color(0.1, 0.14, 0.17), 0.2, 0.6)
		_trim(hall, Vector3(0.5, 6.5, 8) * s, Vector3(-20.2, -1.1, 0) * s, Color(0.16, 0.17, 0.18), 0.6, 0.4)
		_trim(hall, Vector3(40.6, 1.2, 18.6) * s, Vector3(0, -4.0, 0) * s, wall.darkened(0.35), 0.9)
		var roof := Models.cylinder(9.4 * s, 9.4 * s, 41.0 * s, 20)
		var shell := _piece(root, roof, Vector3(-8 * s, 9.0 * s, z), surface(Models.material(Color(0.33, 0.35, 0.34), 0.55, 0.35), SHEET),
			2 if first else 3, Vector3(0, 0, PI / 2.0))
		shell.scale = Vector3(0.55, 1.0, 1.0)   # basık kemer
		shell.set_meta("cut_share", 0.68 + 0.12 * z / absf(z))   # kemerin bir kısmı ayakta kalır
		_piece(root, Models.box(Vector3(0.6, 6.5, 8) * s), Vector3(12.2 * s, 3.4 * s, z), Models.material(Color(0.16, 0.17, 0.18), 0.6, 0.4), 3)
	for i in 3:
		var tank := _piece(root, Models.cylinder(5.2 * s, 5.2 * s, 11.0 * s, 20), Vector3(25, 6.0, -17.0 + i * 15.0) * s,
			Models.material(Color(0.62, 0.62, 0.57), 0.45, 0.45), 2 + i % 3)
		Models.part(tank, Models.cylinder(5.4 * s, 5.4 * s, 0.9 * s, 20), Vector3(0, 3.0, 0) * s, Models.material(Color(0.55, 0.13, 0.08), 0.6))
		Models.part(tank, Models.cylinder(1.6 * s, 3.8 * s, 1.4 * s, 16), Vector3(0, 6.1, 0) * s, Models.material(Color(0.45, 0.46, 0.43), 0.5, 0.4))
		_trim(tank, Vector3(7, 0.8, 0.8) * s, Vector3(-7.0, -4.2, 0) * s, Color(0.3, 0.32, 0.34), 0.4, 0.6)
	for i in 5:
		_piece(root, Models.box(Vector3(4, 3.5, 4) * s), Vector3(15, 2.2, -20.0 + i * 6.5) * s,
			surface(Models.material(Color(0.24, 0.28, 0.16), 0.9), PAINT), 1 + i % 3, Vector3(0, i * 0.3, 0))


const COMMAND_PATH := "res://assets/models/ground/command.glb"
## Komuta tesisi grupları (DEPOT_PARTS gibi). Kule dibinden tesisin içine (-x, sığınağın üstüne) eğilir.
const COMMAND_PARTS := [["Tower", 1, "bend", 0.45, Vector3.BACK], ["Roof", 2, "cut", 0.06], ["Satcom", 2, "drop", 0.9],
	["Upper", 3, "cut", 0.35], ["Shelter", 3, "wreck"], ["Gen", 3, "wreck"], ["HescoE", 3, "cut", 0.5],
	["Bunker", 4, "cut", 0.4], ["Blast", 4, "cut", 0.45]]


## Komuta tesisi (Blender modeli, 2.0 YER-3): toprak setli betonarme sığınak, üstünde harekât katı, kafes haberleşme
## kulesi, uydu çanağı, haberleşme kabini, jeneratör, HESCO duvar. Hasarda sırayla kule eğilir (1); harekât katının
## çatısı (anten, klima) kırılır, uydu çanağı düşer (2); harekât katı kırılır, kabin ve jeneratör çöker, doğu duvarı
## yıkılır (3); sığınak ve T-duvarlar kırılır (4). Model yoksa eski kod çizimi.
static func _command(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(COMMAND_PATH):
		_command_code(root, s)
		return
	root.set_meta("unit", UNIT)
	_model_structure(root, COMMAND_PATH, "Command", COMMAND_PARTS)


## Beton sığınak, üst kat, anten direği, çanak ve koruma duvarları (eski kod çizimi).
static func _command_code(root: Node3D, s: float) -> void:
	var body := Color(0.4, 0.43, 0.46)
	var dark := Color(0.12, 0.15, 0.19)
	var block := _piece(root, Models.box(Vector3(38, 11, 28) * s), Vector3(0, 5.5, 0) * s, Models.material(body, 0.85), 4)
	for i in 6:
		_trim(block, Vector3(3.2, 2.2, 28.4) * s, Vector3(-14.5 + i * 5.8, 1.2, 0) * s, dark, 0.2, 0.7)
	for z in [-8.0, 0.0, 8.0]:
		_trim(block, Vector3(38.4, 2.2, 3.2) * s, Vector3(0, 1.2, z) * s, dark, 0.2, 0.7)
	_trim(block, Vector3(5, 6, 0.6) * s, Vector3(14, -2.5, 14.2) * s, Color(0.2, 0.14, 0.09))
	_trim(block, Vector3(38.8, 0.9, 28.8) * s, Vector3(0, 5.6, 0) * s, body.darkened(0.25))
	var upper := _piece(root, Models.box(Vector3(22, 8, 18) * s), Vector3(-5, 15, 0) * s, Models.material(body.lightened(0.12), 0.85), 3)
	for z in [-5.0, 0.0, 5.0]:
		_trim(upper, Vector3(22.4, 2.4, 3.4) * s, Vector3(0, 0.5, z) * s, dark, 0.2, 0.7)
	var cover := _piece(root, Models.box(Vector3(24, 1.2, 20) * s), Vector3(-5, 19.6, 0) * s, Models.material(Color(0.2, 0.22, 0.24), 0.5, 0.4), 2)
	for x in [-7.0, 0.0, 6.0]:   # çatı üniteleri
		_trim(cover, Vector3(4, 2, 3.4) * s, Vector3(x, 1.5, -4.0 + absf(x) * 0.6) * s, Color(0.5, 0.52, 0.5), 0.5, 0.4)
	for i in 4:
		_piece(root, Models.box(Vector3(3.5, 2.4, 0.4) * s), Vector3(-13.0 + i * 5.6, 15.5, 9.2) * s,
			Models.material(dark, 0.2, 0.7), 3)
	_piece(root, Models.cylinder(0.35 * s, 0.7 * s, 24.0 * s, 8), Vector3(10, 23, -7) * s, Models.material(Color(0.55, 0.14, 0.1), 0.6), 1)
	_piece(root, Models.cylinder(5.0 * s, 1.0 * s, 1.6 * s, 20), Vector3(10, 13.5, 6) * s, Models.material(Color(0.7, 0.71, 0.68), 0.4, 0.3),
		2, Vector3(0.6, 0.3, 0))
	for i in 8:
		var along := -33.0 + i * 9.4
		for side in [-1.0, 1.0]:
			_piece(root, Models.box(Vector3(8, 4, 2.4) * s), Vector3(along, 2.5, side * 30.0) * s,
				surface(Models.material(Color(0.36, 0.33, 0.24), 1.0), CANVAS), 3 if i % 3 == 0 else 0)   # kum torbası


## Hava savunması: tekerlekli taşıyıcı, araca dönen fırlatıcı ("Turret") ve dönen radar ("Dish").
static func _air_defense(root: Node3D, s: float) -> void:
	var olive := Color(0.23, 0.27, 0.15)
	_piece(root, Models.box(Vector3(14, 4, 30) * s), Vector3(0, 4.5, 0) * s, Models.material(olive, 0.75, 0.15), 4)
	_piece(root, Models.box(Vector3(13, 5, 7) * s), Vector3(0, 8.5, -11) * s, Models.material(olive.lightened(0.08), 0.7, 0.2), 3)
	for x in [-7.5, 7.5]:
		for z in [-11.0, 0.0, 9.0]:
			_piece(root, Models.cylinder(3.0 * s, 3.0 * s, 2.4 * s, 14), Vector3(x, 3.0, z) * s,
				Models.material(Color(0.05, 0.05, 0.05), 0.95), 0, Vector3(0, 0, PI / 2.0))
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 8.5, 6) * s
	turret.set_meta("fall", 3)
	root.add_child(turret)
	_piece(turret, Models.cylinder(5.0 * s, 5.6 * s, 3.0 * s, 16), Vector3.ZERO, Models.material(olive, 0.7, 0.2))
	for x in [-4.2, 0.0, 4.2]:
		_piece(turret, Models.cylinder(1.6 * s, 1.6 * s, 17.0 * s, 12), Vector3(x, 5.0, -1.0) * s,
			Models.material(Color(0.56, 0.58, 0.5), 0.55, 0.25), 2 if x < 0.0 else 4, Vector3(-PI / 2.0 + 0.6, 0, 0))
	_piece(root, Models.cylinder(0.6 * s, 0.8 * s, 9.0 * s, 8), Vector3(0, 13, -9) * s, Models.material(olive, 0.6, 0.3), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 18.5, -9) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.box(Vector3(10, 5, 0.9) * s), Vector3.ZERO, Models.material(Color(0.6, 0.62, 0.56), 0.4, 0.45))


# --- Hava savunma araçları (KURALLAR §55). Araç burnu -z yönündedir; "Turret" -z ekseniyle uçağa döner,
# "Dish" kendi ekseninde döner. Ölçüler 36 boyutlu araca göredir, s ile ölçeklenir.

const OLIVE := Color(0.23, 0.27, 0.15)
const SAND := Color(0.42, 0.4, 0.3)
const TYRE := Color(0.05, 0.05, 0.05)
const GLASS := Color(0.1, 0.14, 0.17)
const STEEL := Color(0.3, 0.32, 0.3)


## Yerden `elevation` radyan yükselen, -z yönüne bakan boru: `base` dip ucudur.
static func _tube(parent: Node3D, base: Vector3, length: float, radius: float, elevation: float, color: Color,
		s: float, fall := 0) -> MeshInstance3D:
	var direction := Vector3(0, sin(elevation), -cos(elevation))
	return _piece(parent, Models.cylinder(radius * s, radius * s, length * s, 12), (base + direction * length / 2.0) * s,
		Models.material(color, 0.5, 0.3), fall, Vector3(-PI / 2.0 + elevation, 0, 0))


static func _wheels(root: Node3D, s: float, half_width: float, zs: Array, radius: float) -> void:
	for x in [-half_width, half_width]:
		for z in zs:
			_piece(root, Models.cylinder(radius * s, radius * s, 2.2 * s, 14), Vector3(x, radius, z) * s,
				Models.material(TYRE, 0.95), 0, Vector3(0, 0, PI / 2.0))


## Paletli şasi (ACV-30 benzeri): gövde, iki palet ve yol tekerlekleri.
static func _tracked_hull(root: Node3D, s: float, color: Color) -> void:
	var hull := _piece(root, Models.box(Vector3(12, 4.5, 28) * s), Vector3(0, 5.2, 0) * s, Models.material(color, 0.75, 0.15), 4)
	_trim(hull, Vector3(12.4, 1.0, 6) * s, Vector3(0, 1.4, -12) * s, color.darkened(0.25))   # eğik burun plakası
	_trim(hull, Vector3(3, 1.4, 2.4) * s, Vector3(-3.5, 2.6, -10) * s, GLASS, 0.2, 0.6)   # sürücü kapağı
	for side in [-1.0, 1.0]:
		_piece(root, Models.box(Vector3(3.2, 4.2, 30) * s), Vector3(side * 7.4, 2.4, 0) * s, surface(Models.material(Color(0.12, 0.12, 0.1), 0.95), RUBBER))
		for z in [-10.5, -5.0, 0.5, 6.0, 11.5]:
			_piece(root, Models.cylinder(1.9 * s, 1.9 * s, 3.6 * s, 12), Vector3(side * 7.4, 2.0, z) * s,
				Models.material(TYRE, 0.9), 0, Vector3(0, 0, PI / 2.0))


## Kamyon şasisi: uzun şasi, kabin ve `axles` aks dizisi.
static func _truck(root: Node3D, s: float, width: float, length: float, axles: Array, color: Color) -> void:
	_piece(root, Models.box(Vector3(width, 2.6, length) * s), Vector3(0, 4.3, 0) * s, Models.material(STEEL, 0.8, 0.3), 4)
	var cab_z := -length / 2.0 + 4.6
	var cab := _piece(root, Models.box(Vector3(width, 7, 8.6) * s), Vector3(0, 9.0, cab_z) * s, Models.material(color, 0.7, 0.2), 3)
	_trim(cab, Vector3(width - 1.6, 2.4, 0.4) * s, Vector3(0, 1.4, -4.4) * s, GLASS, 0.2, 0.6)
	for side in [-1.0, 1.0]:
		_trim(cab, Vector3(0.4, 2.2, 3.6) * s, Vector3(side * width / 2.0, 1.4, -1.6) * s, GLASS, 0.2, 0.6)
	_wheels(root, s, width / 2.0 + 0.3, axles, 2.8)


# --- Blender modelli araçlar (2.0 YER-2). Model metre cinsindendir; UNIT ile oyun birimine büyütülür (uçaklarla aynı
# ölçek). Parçalar ad önekiyle ayrılır, dönme noktaları modeldeki işaretçilerdir (tools/blender/korkut_model.py).

const KORKUT_PATH := "res://assets/models/ground/korkut.glb"
const HISAR_A_PATH := "res://assets/models/ground/hisar_a.glb"
const HISAR_O_PATH := "res://assets/models/ground/hisar_o.glb"
const SIPER_PATH := "res://assets/models/ground/siper.glb"
const KORKUT_ELEVATION := 0.35   # beklerken namlu yükselişi (radyan)
const KORKUT_GUN_LOW := -0.26     # namlu −15° … +85°
const KORKUT_GUN_HIGH := 1.48
## Batarya düzeni: araç, düğüm etiketi, yer (model birimi; kök görsel boyut 28 içinde), yön, namlunun yıkıldığı hasar sırası.
const KORKUT_BATTERY := [["Weapon", "A", Vector3(-12.0, 0.0, -8.0), 0.25, 2], ["Weapon", "B", Vector3(12.0, 0.0, -6.0), -0.2, 3],
	["Command", "", Vector3(1.0, 0.0, 14.0), 0.1, 0]]
## Modeldeki malzeme adı → renk, pürüz, metallik, yüzey.
const VEHICLE_PAINT := {
	"paint": [Color(0.66, 0.5, 0.25), 0.72, 0.1, CAMO],   # kum sarısı taban, kamuflaj lekeleri gölgelendiricide
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.3, 0.3, 0.28), 0.55, 0.5, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.24, 0.21, 0.16), 0.8, 0.1, PAINT],   # panel ek yeri
}
## HİSAR A+: zeytin yeşili taban, koyu yeşil ve kara lekeler (5. alan: kamuflaj leke renkleri).
const HISAR_PAINT := {
	"paint": [Color(0.27, 0.3, 0.19), 0.72, 0.1, CAMO, [Color(0.19, 0.22, 0.13), Color(0.06, 0.065, 0.055)]],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.3, 0.3, 0.28), 0.55, 0.5, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.13, 0.14, 0.09), 0.8, 0.1, PAINT],
}
## HİSAR O+: kum taban, zeytin ve kahverengi lekeler; kanister bloğu düz yeşil, kasadaki yük brandalı.
const HISAR_O_PAINT := {
	"paint": [Color(0.62, 0.49, 0.27), 0.72, 0.1, CAMO, [Color(0.33, 0.33, 0.2), Color(0.3, 0.21, 0.12)]],
	"canister": [Color(0.25, 0.28, 0.18), 0.7, 0.1, PAINT],
	"tarp": [Color(0.36, 0.36, 0.27), 0.95, 0.0, CANVAS],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.3, 0.3, 0.28), 0.55, 0.5, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.3, 0.24, 0.15), 0.8, 0.1, PAINT],
}
## HİSAR O+ bataryası: fırlatma aracı ve radar (römork + çekici) yerleri ve yönleri (model birimi; görsel boyut 38 içinde).
const HISAR_A_MAST_STOWED := -PI / 2.0   # direk öne katlanır (radyan)
## SİPER: düz kum rengi (kamuflajsız).
const SIPER_PAINT := {
	"paint": [Color(0.7, 0.62, 0.48), 0.7, 0.1, PAINT],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.32, 0.32, 0.3), 0.5, 0.55, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.42, 0.37, 0.28), 0.8, 0.1, PAINT],
}
## SİPER bataryası: fırlatma aracı ve ateş kontrol radarı yerleri, yönleri (model birimi; görsel boyut 44 içinde).
const SIPER_LAUNCHER_AT := Vector3(-9.0, 0.0, 0.0)
const SIPER_RADAR_AT := Vector3(10.0, 0.0, -2.0)
const SIPER_RADAR_YAW := 0.1
const SIPER_ELEVATION := 0.96        # bloğun atış yükselişi (55°); toplu düzende kasaya yatar
const SIPER_PANEL_STOWED := 1.31     # radar paneli yürüyüşte geriye yatar (75°)
## SAMP/T (2.0 SAMPT-1): Fransız üç tonlu kamuflaj (zeytin taban, kahverengi ve kara lekeler); kanister bloğu düz zeytin,
## Arabel anten kutusu koyu.
const SAMPT_PATH := "res://assets/models/ground/sampt.glb"
const SAMPT_PAINT := {
	"paint": [Color(0.27, 0.3, 0.19), 0.72, 0.1, CAMO, [Color(0.3, 0.22, 0.13), Color(0.06, 0.065, 0.055)]],
	"canister": [Color(0.26, 0.29, 0.19), 0.7, 0.1, PAINT],
	"antenna": [Color(0.1, 0.11, 0.11), 0.6, 0.3, PAINT],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.32, 0.32, 0.3), 0.5, 0.55, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.15, 0.16, 0.11), 0.8, 0.1, PAINT],
}
const SAMPT_LAUNCHER_AT := Vector3(-9.0, 0.0, 0.0)
const SAMPT_RADAR_AT := Vector3(10.0, 0.0, -2.0)
const SAMPT_RADAR_YAW := 0.1
const SAMPT_ELEVATION := PI / 2.0    # blok atışta dik; toplu düzende kasaya yatar
const SAMPT_RAM_STOWED := 0.26       # pistonlar yürüyüşte bloğun altına yatar
## THAAD (2.0 THAAD-1): fırlatıcılar ve güç ünitesi çöl kumu, radar orman kamuflajı (zeytin, kahverengi, kara).
const THAAD_PATH := "res://assets/models/ground/thaad.glb"
const THAAD_PAINT := {
	"paint": [Color(0.66, 0.57, 0.4), 0.72, 0.1, PAINT],
	"canister": [Color(0.7, 0.62, 0.45), 0.65, 0.1, PAINT],
	"aperture": [Color(0.72, 0.68, 0.58), 0.85, 0.0, PAINT],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.32, 0.32, 0.3), 0.5, 0.55, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.45, 0.39, 0.27), 0.8, 0.1, PAINT],
}
const THAAD_RADAR_PAINT := {
	"paint": [Color(0.27, 0.3, 0.19), 0.72, 0.1, CAMO, [Color(0.3, 0.22, 0.13), Color(0.06, 0.065, 0.055)]],
	"aperture": [Color(0.72, 0.68, 0.58), 0.85, 0.0, PAINT],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.32, 0.32, 0.3), 0.5, 0.55, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.13, 0.14, 0.09), 0.8, 0.1, PAINT],
}
## Batarya düzeni (model birimi; görsel boyut 46 içinde): fırlatıcı etiketi, yer, yön, paketin yıkıldığı hasar sırası.
const THAAD_LAUNCHERS := [["A", Vector3(-12.0, 0.0, -6.0), 0.15, 2], ["B", Vector3(12.0, 0.0, -8.0), -0.1, 3]]
const THAAD_RADAR_AT := Vector3(0.0, 0.0, 25.0)
const THAAD_RADAR_YAW := PI / 2.0
const THAAD_POWER_AT := Vector3(29.0, 0.0, 14.0)
const THAAD_PACK_TILT := -1.35      # hasarda paket menteşesinden öne döner
const THAAD_RAM_TILT := -2.33       # piston kovanı dibinden öne, kasaya ~12° eğik yatar
const HISAR_O_LAUNCHER_AT := Vector3(-7.0, 0.0, 1.0)
const HISAR_O_RADAR_AT := Vector3(9.5, 0.0, -1.0)
const HISAR_O_RADAR_YAW := 0.15


## Blender modelinden bir aracı kurar: gövde ("Hull", palet ve tekerlerle) ve dönen gruplar (önek → işaretçi).
## at, yaw: aracın kök içindeki yeri ve yönü (model birimi, radyan). tag: bataryada düğüm adlarının sonuna eklenir
## ("HullA", "TurretA"). Dönüş: grubun etiketsiz adı → düğüm.
static func _model_vehicle(root: Node3D, path: String, vehicle_name: String, at: Vector3, yaw: float,
		groups: Array, tag := "", paint_table: Dictionary = VEHICLE_PAINT) -> Dictionary:
	var source: Node3D = (load(path) as PackedScene).instantiate()
	var vehicle: Node3D = source.get_node(vehicle_name)
	var origin: Vector3 = (vehicle.get_node(vehicle_name + "Origin") as Node3D).position
	var placed := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * UNIT), at) * Transform3D(Basis(), -origin)
	var markers := {}
	for child in vehicle.get_children():
		if not child is MeshInstance3D:
			markers[str(child.name)] = (child as Node3D).position
	var hull := Node3D.new()
	hull.name = "Hull" + tag
	hull.transform = placed
	root.add_child(hull)
	var nodes := {"Hull": hull}
	# groups: [ad, parça öneki, işaretçi, üst grup adı, (isteğe bağlı) "plain": kamuflajsız düz boya (algılayıcılar)].
	# Üst grup boşsa kökün çocuğudur.
	for group in groups:
		var holder := Node3D.new()
		holder.name = group[0] + tag
		var parent: Node3D = root if group[3] == "" else nodes[group[3]]
		var at_marker: Vector3 = markers[group[2]]
		var parent_at: Vector3 = Vector3.ZERO if group[3] == "" else markers[_group_marker(groups, group[3])]
		holder.transform = (placed * Transform3D(Basis(), at_marker)) if group[3] == "" else Transform3D(Basis(), at_marker - parent_at)
		parent.add_child(holder)
		nodes[group[0]] = holder
	# Aynı gruptaki aynı malzemeli parçalar tek ağda birleşir (çizim çağrısı az olur); birleşik ağ görevler arasında
	# paylaşılır (_merged).
	var buckets := {}
	for child in vehicle.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh.get_surface_count() == 0:
			continue
		var group_name := "Hull"
		var at_marker := Vector3.ZERO
		var plain := false
		for group in groups:
			if str(mesh.name).begins_with(group[1]):
				group_name = group[0]
				at_marker = markers[group[2]]
				plain = group.size() > 4 and group[4] == "plain"
				break
		var source_mat := mesh.mesh.surface_get_material(0)
		var mat_name := source_mat.resource_name if source_mat != null else ""
		var key := "%s|%s|%s|%s|%s" % [path, vehicle_name, group_name, mat_name, plain]
		if not buckets.has(key):
			buckets[key] = {"group": group_name, "material": mat_name, "plain": plain,
				"tool": null if _merged.has(key) else SurfaceTool.new()}
		var tool: SurfaceTool = buckets[key]["tool"]
		if tool != null:
			tool.append_from(mesh.mesh, 0, Transform3D(Basis(), -at_marker))
	for key in buckets:
		var bucket: Dictionary = buckets[key]
		if bucket["tool"] != null:
			_merged[key] = _with_lods((bucket["tool"] as SurfaceTool).commit())
		var paint: Array = paint_table.get(bucket["material"], paint_table["paint"])
		var part := MeshInstance3D.new()
		part.name = "%s_%s" % [bucket["group"], bucket["material"]]
		part.mesh = _merged[key]
		var mat := surface(Models.material(paint[0], paint[1], paint[2]), PAINT if bucket["plain"] else paint[3])
		if path == AIRFIELD_PATH and bucket["material"] == "apron":
			mat.set_meta("yard", 3)
		elif path == COMMAND_PATH and bucket["material"] == "concrete" and bucket["group"] == "Roof":
			mat.set_meta("yard", 4)
		if paint.size() > 4:   # 5. alan: oluklu sacta olukların sıralandığı eksen, boyada kamuflaj leke renkleri
			mat.set_meta("rib" if paint[3] == SHEET else "camo", paint[4])
		part.material_override = mat
		(nodes[bucket["group"]] as Node3D).add_child(part)
	source.free()
	return nodes


## Birleşik ağa uzaklık sadeleştirmesi (LOD) ekler: Godot ekranda küçülen ağı otomatik olarak az üçgenli sürümüyle
## (gölgede de) çizer (2.0 YER-6).
static func _with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0), [], {}, null, "", mesh.surface_get_format(0))
	importer.generate_lods(25.0, 60.0, [])
	var result := importer.get_mesh()
	result.set_meta("lods", importer.get_surface_lod_count(0))   # test için: üretilen sadeleştirme düzeyi sayısı
	return result


static func _group_marker(groups: Array, name: String) -> String:
	for group in groups:
		if group[0] == name:
			return group[2]
	return ""


## KORKUT bataryası (Blender modeli, 2.0 YER-2): bir Komuta Kontrol Aracı (arkada; direkte dönen arama radarı "Dish")
## ve iki Silah Sistemi Aracı (önde). Silah aracında paletli şasi, çok yüzlü kule ("Turret", uçağa döner), silah kolu
## ve iki 35 mm namlu ("Gun", kulenin içinde yükselir), takip radarı ve elektro-optik ("Tracker"). Hasarda sırayla
## birinci namlu ve arama radarı (2), kuleler ve ikinci namlu (3), araçlar (4). Model yoksa eski kod çizimi.
static func _korkut(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(KORKUT_PATH):
		_korkut_code(root, s)
		return
	root.set_meta("unit", UNIT)
	for spot in KORKUT_BATTERY:
		if spot[0] == "Command":
			var command := _model_vehicle(root, KORKUT_PATH, "Command", spot[2], spot[3], [["Dish", "Radar", "RadarAxis", ""]], spot[1])
			command["Hull"].set_meta("fall", 4)
			command["Dish"].set_meta("fall", 2)
			continue
		var nodes := _model_vehicle(root, KORKUT_PATH, "Weapon", spot[2], spot[3],
			[["Turret", "Turret", "TurretRing", ""], ["Gun", "Gun", "GunTrunnion", "Turret"], ["Tracker", "Tracker", "TrackerAxis", "Turret", "plain"]],
			spot[1])
		nodes["Hull"].set_meta("fall", 4)
		nodes["Turret"].set_meta("fall", 3)
		nodes["Gun"].set_meta("fall", spot[4])
		nodes["Tracker"].set_meta("fall", spot[4])
		set_aim(nodes["Turret"], "yaw", TURRET_RATE, 0.0)
		set_aim(nodes["Gun"], "pitch", ELEVATION_RATE, KORKUT_ELEVATION, KORKUT_GUN_LOW, KORKUT_GUN_HIGH)
		set_aim(nodes["Tracker"], "pitch", ELEVATION_RATE, 0.0, KORKUT_GUN_LOW, KORKUT_GUN_HIGH)


## KORKUT (eski kod çizimi): paletli araç, iki 35 mm namlulu kule ve kule arkasında dönen arama radarı.
static func _korkut_code(root: Node3D, s: float) -> void:
	_tracked_hull(root, s, SAND)
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 7.5, 1) * s
	turret.set_meta("fall", 3)
	root.add_child(turret)
	var body := _piece(turret, Models.box(Vector3(10, 5, 11) * s), Vector3(0, 2.5, 0) * s, Models.material(SAND.lightened(0.06), 0.7, 0.2))
	_trim(body, Vector3(10.4, 0.6, 11.4) * s, Vector3(0, 2.6, 0) * s, SAND.darkened(0.3))
	_trim(body, Vector3(2, 2, 1) * s, Vector3(0, 1.2, -5.8) * s, GLASS, 0.2, 0.7)   # nişangah
	for x in [-3.4, 3.4]:
		_piece(turret, Models.box(Vector3(2.2, 2.6, 4) * s), Vector3(x, 2.2, -6.5) * s, Models.material(SAND.darkened(0.15), 0.7, 0.2))
		_tube(turret, Vector3(x, 2.4, -8), 17, 0.5, 0.35, Color(0.18, 0.18, 0.17), s, 2)
	_piece(root, Models.cylinder(0.5 * s, 0.6 * s, 4.0 * s, 8), Vector3(0, 14.5, 6) * s, Models.material(SAND, 0.6, 0.3), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 17.2, 6) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.box(Vector3(6.5, 2.4, 0.6) * s), Vector3.ZERO, Models.material(Color(0.58, 0.6, 0.55), 0.4, 0.45))


## SUNGUR: hafif 4x4 araç, arkada dört atımlı kızılötesi füze kulesi ve ortasında nişangah.
static func _sungur(root: Node3D, s: float) -> void:
	var color := OLIVE.lightened(0.05)
	var body := _piece(root, Models.box(Vector3(11, 5, 24) * s), Vector3(0, 5.5, 1) * s, Models.material(color, 0.75, 0.15), 4)
	_trim(body, Vector3(11.4, 0.8, 24.4) * s, Vector3(0, -1.6, 0) * s, color.darkened(0.3))
	var cab := _piece(root, Models.box(Vector3(10, 4.5, 9) * s), Vector3(0, 10.2, -6) * s, Models.material(color.lightened(0.05), 0.7, 0.2), 3)
	_trim(cab, Vector3(8.6, 2.2, 0.4) * s, Vector3(0, 0.6, -4.6) * s, GLASS, 0.2, 0.6)
	for side in [-1.0, 1.0]:
		_trim(cab, Vector3(0.4, 2.0, 5) * s, Vector3(side * 5.0, 0.6, 0) * s, GLASS, 0.2, 0.6)
	_wheels(root, s, 6.0, [-8.0, 8.5], 2.9)
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 8, 7) * s
	turret.set_meta("fall", 2)
	root.add_child(turret)
	_piece(turret, Models.cylinder(1.4 * s, 2.2 * s, 3.4 * s, 12), Vector3(0, 1.7, 0) * s, Models.material(STEEL, 0.6, 0.4))
	_piece(turret, Models.box(Vector3(2.8, 3.2, 3.2) * s), Vector3(0, 4.6, 0) * s, Models.material(color.darkened(0.1), 0.6, 0.3))
	_trim(turret.get_child(1), Vector3(1.6, 1.6, 0.4) * s, Vector3(0, 0.4, -1.7) * s, GLASS, 0.2, 0.8)
	for x in [-3.0, 3.0]:
		for y in [3.8, 5.6]:
			_tube(turret, Vector3(x, y, 3.5), 9, 0.7, 0.3, Color(0.62, 0.64, 0.58), s, 1 if y > 5.0 else 0)


## HİSAR A+ (Blender modeli, 2.0 YER-2): KORKUT ile aynı paletli şasi, arkası yükseltilmiş elektronik bölmesi; arka
## köşelerde ikişer kanisterli iki dik fırlatıcı ("LauncherL/R"), ortada A-çerçeve direk ("Mast"): tepesinde dönen
## arama radarı ("Dish"), altında uçağa dönen elektro-optik kutu ("Sensor"); önde uzaktan komutalı silah. Hasarda
## sırayla radar durur ve E/O eğilir (2), direk radarla birlikte ve sol fırlatıcı eğilir (3), araç yanar ve sağ
## fırlatıcı devrilir (4).
static func _hisar_a(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(HISAR_A_PATH):
		_hisar_a_code(root, s)
		return
	root.set_meta("unit", UNIT)
	var nodes := _model_vehicle(root, HISAR_A_PATH, "Hisar", Vector3.ZERO, 0.0,
		[["LauncherL", "LauncherL", "LauncherAxisL", ""], ["LauncherR", "LauncherR", "LauncherAxisR", ""],
		["Mast", "Mast", "MastFoot", ""], ["Dish", "Radar", "RadarAxis", "Mast"], ["Sensor", "Sensor", "SensorAxis", "Mast"]],
		"", HISAR_PAINT)
	nodes["Hull"].set_meta("fall", 4)
	for item in [["LauncherL", 3, 0.45], ["LauncherR", 4, 0.6], ["Mast", 3, 0.5], ["Sensor", 2, 0.5]]:
		nodes[item[0]].set_meta("fall", item[1])
		nodes[item[0]].set_meta("collapse", "bend")
		nodes[item[0]].set_meta("tilt", item[2])
	nodes["Dish"].set_meta("fall", 2)
	nodes["Dish"].set_meta("collapse", "stop")   # yerinde durur, direkle birlikte eğilir
	set_aim(nodes["Sensor"], "yaw", TURRET_RATE, 0.0)
	# Yürürken ve kapalıyken fırlatıcılar öne, bölme tavanına yatar; direk öne katlanır (HİSAR O+ ile aynı düzen).
	set_deploy(nodes["LauncherL"], "pitch", -PI / 2.0, 0.12)
	set_deploy(nodes["LauncherR"], "pitch", -PI / 2.0, 0.12)
	set_deploy(nodes["Mast"], "pitch", HISAR_A_MAST_STOWED, 0.15)


## HİSAR A+ (eski kod çizimi): paletli araç, dört kanisterli kule ve dönen radar.
static func _hisar_a_code(root: Node3D, s: float) -> void:
	_tracked_hull(root, s, OLIVE)
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 7.5, 4) * s
	turret.set_meta("fall", 3)
	root.add_child(turret)
	_piece(turret, Models.cylinder(4.4 * s, 5.0 * s, 2.4 * s, 16), Vector3(0, 1.2, 0) * s, Models.material(OLIVE, 0.7, 0.2))
	_piece(turret, Models.box(Vector3(2.6, 3.4, 3.4) * s), Vector3(0, 4.2, 0) * s, Models.material(OLIVE.darkened(0.1), 0.6, 0.3))
	for x in [-3.3, 3.3]:
		for y in [3.0, 5.8]:
			_tube(turret, Vector3(x, y, 6), 15, 1.3, 0.5, Color(0.55, 0.58, 0.48), s, 2 if x < 0.0 else 4)
	_piece(root, Models.cylinder(0.6 * s, 0.8 * s, 7.0 * s, 8), Vector3(0, 11, -8) * s, Models.material(OLIVE, 0.6, 0.3), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 15.2, -8) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.box(Vector3(7, 3.4, 0.7) * s), Vector3.ZERO, Models.material(Color(0.6, 0.62, 0.56), 0.4, 0.45))


## HİSAR O+ bataryası (Blender modeli, 2.0 YER-2). Fırlatma aracı: 6x6 kamyon, kabin arkasında ekipman bölmesi ve
## uçağa dönen E/O kafa ("Sensor"), kasanın arkasında dikilen 2x3 kanister bloğu ("Launcher"), yere inen taban levhası
## ("Ramp"), teleskopik direk ("MastStage1/2"), dengeleme ayakları ("Jack*"). Kapalıyken ya da yürürken blok kasaya
## yatar, direk iner, ayaklar ve levha kalkar (açılma). Radar: 4x4 çekici ve römorkta dönen arama radarı ("Dish",
## düğümler "R" etiketli). Hasarda direk ve E/O eğilir, radar fırlar (2), blok devrilir (3), araçlar yanar (4).
static func _hisar_o(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(HISAR_O_PATH):
		_hisar_o_code(root, s)
		return
	root.set_meta("unit", UNIT)
	var groups := [["Launcher", "Launcher", "LauncherAxis", ""], ["Ramp", "Ramp", "RampAxis", ""],
		["MastStage1", "MastTube1", "MastStage1", ""], ["MastStage2", "MastTube2", "MastStage2", "MastStage1"],
		["Sensor", "Sensor", "SensorAxis", ""]]
	for jack in ["FL", "FR", "RL", "RR"]:
		groups.append(["Jack" + jack, "Jack" + jack, "Jack" + jack, ""])
	var nodes := _model_vehicle(root, HISAR_O_PATH, "HisarO", HISAR_O_LAUNCHER_AT, 0.0, groups, "", HISAR_O_PAINT)
	nodes["Hull"].set_meta("fall", 4)
	var radar := _model_vehicle(root, HISAR_O_PATH, "HisarORadar", HISAR_O_RADAR_AT, HISAR_O_RADAR_YAW,
		[["Dish", "Radar", "RadarAxis", ""]], "R", HISAR_O_PAINT)
	radar["Hull"].set_meta("fall", 4)
	radar["Dish"].set_meta("fall", 2)
	for item in [["MastStage1", 2, 0.9], ["Sensor", 2, 0.5], ["Launcher", 3, 0.55]]:
		nodes[item[0]].set_meta("fall", item[1])
		nodes[item[0]].set_meta("collapse", "bend")
		nodes[item[0]].set_meta("tilt", item[2])
	set_aim(nodes["Sensor"], "yaw", TURRET_RATE, 0.0)
	set_deploy(nodes["Launcher"], "pitch", -PI / 2.0, 0.12)   # ~8 sn'de dikilir
	set_deploy(nodes["Ramp"], "pitch", -2.2, 0.25)
	set_deploy(nodes["MastStage1"], "lift", -2.4 * UNIT, 0.15)   # kök uzayında (oyun birimi)
	set_deploy(nodes["MastStage2"], "lift", -2.4, 0.15)          # alt kademenin içinde (metre)
	for jack in ["FL", "FR", "RL", "RR"]:
		set_deploy(nodes["Jack" + jack], "lift", 0.6 * UNIT, 0.5)


## HİSAR O+ (eski kod çizimi): 6x6 kamyon, dikey atış kanisterleri (2x3) ve kabin arkasında dönen radar.
static func _hisar_o_code(root: Node3D, s: float) -> void:
	_truck(root, s, 11.0, 36.0, [-12.0, 6.0, 12.0], OLIVE)
	_piece(root, Models.box(Vector3(10, 1.6, 20) * s), Vector3(0, 6.4, 6) * s, Models.material(OLIVE.darkened(0.15), 0.7, 0.2), 4)
	var index := 0
	for x in [-2.4, 2.4]:
		for z in [0.0, 5.2, 10.4]:
			_piece(root, Models.cylinder(2.0 * s, 2.0 * s, 15.0 * s, 12), Vector3(x, 14.6, z) * s,
				Models.material(Color(0.5, 0.53, 0.44), 0.55, 0.25), 1 + index % 3)
			index += 1
	for z in [-2.6, 13.0]:   # kanister çerçevesi
		_piece(root, Models.box(Vector3(10, 0.8, 0.8) * s), Vector3(0, 21.5, z) * s, Models.material(STEEL, 0.6, 0.4), 2)
	_piece(root, Models.cylinder(0.6 * s, 0.8 * s, 7.0 * s, 8), Vector3(0, 12.5, -7.2) * s, Models.material(OLIVE, 0.6, 0.3), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 17.2, -7.2) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.box(Vector3(7.5, 4.2, 0.7) * s), Vector3.ZERO, Models.material(Color(0.6, 0.62, 0.56), 0.4, 0.45))


## SİPER bataryası (Blender modeli, 2.0 YER-2). Fırlatma aracı: 8x8 kamyon, kabin arkasında güç ünitesi, arkadan
## menteşeli, iki pistonla ("RamL/R") eğik kalkan 6 kutu kanisterli blok ("Launcher"), arkada yere inen levha ("Ramp"),
## dört ayak. Ateş kontrol radarı ("R" etiketli): 6x6 kamyonda dönen kaide ("DishR") ve geriye yatık uzun panel
## ("Antenna"). Kapalıyken ya da yürürken blok kasaya yatar, panel geriye yatar, ayaklar ve levha kalkar. Hasarda radar
## kopar (2), blok ve pistonlar eğilir (3), araçlar yanar (4). Model yoksa eski kod çizimi.
static func _siper(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(SIPER_PATH):
		_siper_code(root, s)
		return
	root.set_meta("unit", UNIT)
	var groups := [["Launcher", "Launcher", "LauncherAxis", ""], ["RamL", "RamL", "RamAxisL", ""], ["RamR", "RamR", "RamAxisR", ""],
		["Ramp", "Ramp", "RampAxis", ""]]
	for jack in ["FL", "FR", "RL", "RR"]:
		groups.append(["Jack" + jack, "Jack" + jack, "Jack" + jack, ""])
	var nodes := _model_vehicle(root, SIPER_PATH, "Siper", SIPER_LAUNCHER_AT, 0.0, groups, "", SIPER_PAINT)
	nodes["Hull"].set_meta("fall", 4)
	# Ağır hasarda pistonlar çöker, blok menteşesinden kasaya yığılır (hafif yana burkularak).
	for item in [["Launcher", Vector3(1.0, 0.0, 0.15).normalized(), -0.8], ["RamL", Vector3.RIGHT, 0.9], ["RamR", Vector3.RIGHT, 0.9]]:
		nodes[item[0]].set_meta("fall", 3)
		nodes[item[0]].set_meta("collapse", "bend")
		nodes[item[0]].set_meta("bend_origin", true)
		nodes[item[0]].set_meta("fall_axis", item[1])
		nodes[item[0]].set_meta("tilt", item[2])
	set_deploy(nodes["Launcher"], "pitch", -SIPER_ELEVATION, 0.12)   # ~8 sn'de kalkar
	set_deploy(nodes["RamL"], "pitch", SIPER_ELEVATION, 0.12)        # pistonlar arkaya, kasaya yatar
	set_deploy(nodes["RamR"], "pitch", SIPER_ELEVATION, 0.12)
	set_deploy(nodes["Ramp"], "pitch", -2.2, 0.25)
	var radar_groups := [["Dish", "Radar", "RadarAxis", ""], ["Antenna", "Antenna", "AntennaHinge", "Dish"]]
	for jack in ["FL", "FR", "RL", "RR"]:
		radar_groups.append(["Jack" + jack, "Leg" + jack, "Leg" + jack, ""])
	var radar := _model_vehicle(root, SIPER_PATH, "SiperRadar", SIPER_RADAR_AT, SIPER_RADAR_YAW, radar_groups, "R", SIPER_PAINT)
	radar["Hull"].set_meta("fall", 4)
	radar["Dish"].set_meta("fall", 2)
	set_deploy(radar["Antenna"], "pitch", SIPER_PANEL_STOWED, 0.15)
	for jack in ["FL", "FR", "RL", "RR"]:
		set_deploy(nodes["Jack" + jack], "lift", 0.6 * UNIT, 0.5)
		set_deploy(radar["Jack" + jack], "lift", 0.6 * UNIT, 0.5)


## Taşıdığı açılan parçalardan biri tam açık değilse doğru (katlı radar paneli dönmez).
static func is_folded(node: Node3D) -> bool:
	for child in node.find_children("*", "Node3D", true, false):
		if child.has_meta("deploy") and float(child.get_meta("deploy_t")) < 0.999:
			return true
	return false


## SİPER (eski kod çizimi): 8x8 kamyon, dikilmiş dört büyük kanister ve yanında römorkta dönen büyük radar paneli.
static func _siper_code(root: Node3D, s: float) -> void:
	var color := SAND.darkened(0.1)
	_truck(root, s, 12.0, 44.0, [-16.0, -9.5, 9.0, 15.5], color)
	_piece(root, Models.box(Vector3(11, 2, 6) * s), Vector3(0, 6.6, 17) * s, Models.material(STEEL, 0.6, 0.4), 4)   # mafsal
	for x in [-2.6, 2.6]:
		for z in [16.0, 21.0]:
			_tube(root, Vector3(x, 7.5, z), 24, 2.3, 1.42, Color(0.66, 0.66, 0.6), s, 1 if z > 18.0 else 3)
	# Römork radar: aracın sağında
	_piece(root, Models.box(Vector3(9, 3, 12) * s), Vector3(17, 4.5, -2) * s, Models.material(color, 0.75, 0.2), 4)
	for z in [-6.0, 2.0]:
		for x in [12.2, 21.8]:
			_piece(root, Models.cylinder(2.4 * s, 2.4 * s, 2.0 * s, 14), Vector3(x, 2.4, z) * s,
				Models.material(TYRE, 0.95), 0, Vector3(0, 0, PI / 2.0))
	_piece(root, Models.cylinder(0.9 * s, 1.2 * s, 6.0 * s, 10), Vector3(17, 9, -2) * s, Models.material(STEEL, 0.6, 0.4), 2)
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(17, 15, -2) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	var panel := _piece(dish, Models.box(Vector3(12, 7.5, 1.0) * s), Vector3.ZERO, Models.material(Color(0.52, 0.55, 0.5), 0.4, 0.45))
	_trim(panel, Vector3(11, 6.5, 0.3) * s, Vector3(0, 0, -0.6) * s, Color(0.24, 0.26, 0.24), 0.5, 0.4)

const OLIVE_GREEN := Color(0.27, 0.31, 0.2)


## SAMP/T bataryası (Blender modeli, 2.0 SAMPT-1; KURALLAR §71): fırlatma aracı 8x8 kamyon, arkadan menteşeli, iki
## pistonla dik kalkan sekiz kanisterli blok ("Launcher": yan yana dört, iki sıra), kabin arkasında üç ayaklı anten direği,
## arkada A-çerçeveli ayaklar. Yanında Arabel radarı: 8x8 kamyonda büyük cihaz kabini, tavanda dönen koyu kutu anten
## ("DishR"). Kapalıyken ya da yürürken blok kasaya yatar, pistonlar iner, ayaklar kalkar. Hasarda anten kopar (2),
## pistonlar çöker ve blok öne yığılır (3), araçlar yanar (4).
static func _samp_t(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(SAMPT_PATH):
		_samp_t_code(root, s)
		return
	root.set_meta("unit", UNIT)
	var groups := [["Launcher", "Launcher", "LauncherAxis", ""], ["RamL", "RamL", "RamAxisL", ""], ["RamR", "RamR", "RamAxisR", ""]]
	for jack in ["FL", "FR", "RL", "RR"]:
		groups.append(["Jack" + jack, "Jack" + jack, "Jack" + jack, ""])
	var nodes := _model_vehicle(root, SAMPT_PATH, "Sampt", SAMPT_LAUNCHER_AT, 0.0, groups, "", SAMPT_PAINT)
	nodes["Hull"].set_meta("fall", 4)
	# Ağır hasarda pistonlar çöker, dik blok menteşesinden öne, kasaya yığılır (hafif yana burkularak).
	for item in [["Launcher", Vector3(1.0, 0.0, 0.12).normalized(), -1.2], ["RamL", Vector3.RIGHT, 0.5], ["RamR", Vector3.RIGHT, 0.5]]:
		nodes[item[0]].set_meta("fall", 3)
		nodes[item[0]].set_meta("collapse", "bend")
		nodes[item[0]].set_meta("bend_origin", true)
		nodes[item[0]].set_meta("fall_axis", item[1])
		nodes[item[0]].set_meta("tilt", item[2])
	set_deploy(nodes["Launcher"], "pitch", -SAMPT_ELEVATION, 0.18)   # ~8 sn'de dikilir
	set_deploy(nodes["RamL"], "pitch", SAMPT_RAM_STOWED, 0.18)
	set_deploy(nodes["RamR"], "pitch", SAMPT_RAM_STOWED, 0.18)
	var radar_groups := [["Dish", "Radar", "RadarAxis", ""]]
	for jack in ["FL", "FR", "RL", "RR"]:
		radar_groups.append(["Jack" + jack, "Leg" + jack, "Leg" + jack, ""])
	var radar := _model_vehicle(root, SAMPT_PATH, "SamptRadar", SAMPT_RADAR_AT, SAMPT_RADAR_YAW, radar_groups, "R", SAMPT_PAINT)
	radar["Hull"].set_meta("fall", 4)
	radar["Dish"].set_meta("fall", 2)
	for jack in ["FL", "FR", "RL", "RR"]:
		set_deploy(nodes["Jack" + jack], "lift", 0.6 * UNIT, 0.5)
		set_deploy(radar["Jack" + jack], "lift", 0.6 * UNIT, 0.5)


## Model dosyası yoksa eski kod çizimi.
static func _samp_t_code(root: Node3D, s: float) -> void:
	_truck(root, s, 12.0, 44.0, [-16.0, -9.5, 9.0, 15.5], OLIVE_GREEN)
	var block := Node3D.new()
	block.name = "Launcher"
	block.position = Vector3(0, 6.0, 15.0) * s
	block.set_meta("fall", 3)
	root.add_child(block)
	_piece(block, Models.box(Vector3(11, 1.6, 9) * s), Vector3(0, 0.2, 0) * s, Models.material(STEEL, 0.6, 0.4))   # taban
	for x in [-3.9, -1.3, 1.3, 3.9]:
		for z in [-2.2, 2.2]:
			_piece(block, Models.box(Vector3(2.4, 22, 4.0) * s), Vector3(x, 12.0, z) * s, Models.material(OLIVE_GREEN.lightened(0.08), 0.7, 0.15))
	_piece(block, Models.box(Vector3(11, 1.0, 9.4) * s), Vector3(0, 23.4, 0) * s, Models.material(OLIVE_GREEN.darkened(0.2), 0.7, 0.2))   # kapaklar
	# Arabel radarı: aracın sağında 6x6 kamyon, kasada kabin, üstünde dönen kare panel
	var radar := Node3D.new()
	radar.position = Vector3(22, 0, -4) * s
	radar.set_meta("fall", 4)
	root.add_child(radar)
	_truck(radar, s, 11.0, 34.0, [-11.0, 6.0, 11.5], OLIVE_GREEN)
	_piece(radar, Models.box(Vector3(10, 7, 14) * s), Vector3(0, 9.0, 6) * s, Models.material(OLIVE_GREEN, 0.75, 0.15))
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(22, 15.0, 2) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.cylinder(1.6 * s, 2.0 * s, 3.0 * s, 12), Vector3(0, -2.0, 0) * s, Models.material(STEEL, 0.6, 0.4))
	var panel := _piece(dish, Models.box(Vector3(8, 8, 1.2) * s), Vector3(0, 3.0, 0) * s, Models.material(Color(0.42, 0.45, 0.38), 0.5, 0.3),
		0, Vector3(-0.35, 0, 0))
	_trim(panel, Vector3(7, 7, 0.3) * s, Vector3(0, 0, -0.7) * s, Color(0.2, 0.22, 0.2), 0.5, 0.3)


const RUSSIAN_GREEN := Color(0.25, 0.3, 0.19)
const DESERT_TAN := Color(0.5, 0.46, 0.33)
# Bu üç sistemin Blender modeli henüz yoktur; kod çizimi gerçek ölçektedir (görsel `size` yalnız seçim halkası içindir).


## Tor-M1 muharebe aracı (9A331, KURALLAR §120; kod çizimi): paletli şaside tek kule ("Turret", uçağa döner). Kulenin
## önünde izleme radarının yuvarlak yüzü, tavanda sekiz füzelik dikey fırlatma kapakları, arkada dönen arama radarı
## ("Dish"). Hasarda arama radarı kopar (2), kule yıkılır (3), araç yanar (4).
static func _tor_m1(root: Node3D, _size: float) -> void:
	var s := UNIT * 7.5 / 28.0   # gerçek ölçek (Blender modelleri gibi): gövde 7,5 m
	_tracked_hull(root, s, RUSSIAN_GREEN)
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 7.5, 2) * s
	turret.set_meta("fall", 3)
	root.add_child(turret)
	var body := _piece(turret, Models.box(Vector3(10.5, 5.6, 15) * s), Vector3(0, 2.8, 0) * s, Models.material(RUSSIAN_GREEN.lightened(0.05), 0.7, 0.2))
	for x in [-2.0, 2.0]:   # dikey fırlatma kapakları: iki sıra dörder
		for z in [-2.4, -0.8, 0.8, 2.4]:
			_trim(body, Vector3(3.2, 0.3, 1.3) * s, Vector3(x, 2.9, z) * s, RUSSIAN_GREEN.darkened(0.3), 0.6, 0.3)
	# İzleme radarı: kulenin önünde, hafif yukarı bakan yuvarlak faz dizili yüz.
	_piece(turret, Models.box(Vector3(7.5, 6.4, 2.4) * s), Vector3(0, 4.2, -8.4) * s, Models.material(RUSSIAN_GREEN, 0.7, 0.2), 0, Vector3(0.2, 0, 0))
	_piece(turret, Models.cylinder(3.0 * s, 3.0 * s, 0.6 * s, 18), Vector3(0, 4.4, -9.8) * s,
		Models.material(Color(0.62, 0.64, 0.58), 0.4, 0.4), 0, Vector3(PI / 2.0 + 0.2, 0, 0))
	_piece(turret, Models.cylinder(0.7 * s, 0.9 * s, 4.0 * s, 8), Vector3(0, 7.6, 5.5) * s, Models.material(STEEL, 0.6, 0.4), 2)   # arama radarı direği
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(0, 17.6, 7.5) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	var grid := _piece(dish, Models.box(Vector3(9, 3.6, 0.6) * s), Vector3.ZERO, Models.material(Color(0.36, 0.4, 0.3), 0.5, 0.4), 0, Vector3(-0.25, 0, 0))
	_trim(grid, Vector3(8.2, 0.9, 0.5) * s, Vector3(0, 2.6, 0) * s, Color(0.3, 0.33, 0.26), 0.5, 0.4)   # üstteki IFF anteni


## S-300 PMU1 bataryası (KURALLAR §120; kod çizimi): 5P85 fırlatma aracı (dört akslı kamyon; arkada dikilmiş dört
## büyük füze kanisteri "Launcher") ve yanında 30N6E1 angajman radarı aracı (kabin üstünde geriye yatık düz panel,
## kendi ekseninde dönen "Dish"). Hasarda panel kopar (2), kanisterler devrilir (3), araçlar yanar (4).
## S-300 PMU1 bataryası (Blender modeli, KURALLAR §158): dört 5P85SE fırlatma aracı (MAZ-543M; arkada dik duran dört
## kanister "Tube"), 30N6E1 angajman radarı (dönen kabin ve yatık düz dizi "Antenna"; uçağa döner), 64N6E arama radarı
## (yarı römorkta iki yüzlü büyük dizi "Dish"; sürekli döner), 54K6E komuta aracı ve 24 m kafes direkte 76N6 alçak
## irtifa radarı ("Mast"). Hasarda arama radarı durur ve düşer, kafes direk devrilir (1), angajman anteni öne yatar (2), kanisterler araçların üstüne devrilir (2, 3), araçlar yanar (4).
const S300_PATH := "res://assets/models/ground/s300.glb"
const S300_PAINT := {
	"paint": [Color(0.2, 0.25, 0.15), 0.72, 0.1, PAINT],
	"canister": [Color(0.27, 0.32, 0.2), 0.62, 0.12, PAINT],
	"aperture": [Color(0.42, 0.45, 0.36), 0.8, 0.0, PAINT],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.32, 0.32, 0.3), 0.5, 0.55, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.11, 0.14, 0.08), 0.8, 0.1, PAINT],
}
# Dağınık mevzi (model birimi): radarlar ve komuta ortada, fırlatma araçları dört köşede; hepsi düzlenmiş sahanın içinde.
# Fırlatıcı: etiket, yer, yön, kanisterlerin devrildiği hasar sırası.
const S300_LAUNCHERS := [["A", Vector3(-52.0, 0.0, -44.0), 0.9, 2], ["B", Vector3(50.0, 0.0, -46.0), -0.8, 3],
	["C", Vector3(-50.0, 0.0, 46.0), 2.3, 3], ["D", Vector3(53.0, 0.0, 43.0), -2.4, 2]]
const S300_RADAR := [Vector3(0.0, 0.0, -20.0), PI / 2.0]
const S300_SEARCH := [Vector3(20.0, 0.0, 14.0), 0.12]
const S300_COMMAND := [Vector3(-18.0, 0.0, 12.0), -0.1]
const S300_LOW := [Vector3(27.0, 0.0, -22.0), 0.3]
const S300_TUBE_TILT := -1.2          # dik kanisterler menteşeden öne, aracın üstüne yatar
# Kanister kapakları: [ad eki, ağzın menteşeye göre yeri (metre)]; atış sırasıyla.
const S300_CAPS := [["00", Vector3(-0.56, 6.9, 0.65)], ["11", Vector3(0.56, 6.9, 1.73)], ["10", Vector3(0.56, 6.9, 0.65)], ["01", Vector3(-0.56, 6.9, 1.73)]]   # TubeAxis'e göre dört kanisterin tepe ortası (m)


static func _s300(root: Node3D, size: float) -> void:
	if not ResourceLoader.exists(S300_PATH):
		_s300_code(root, size)
		return
	root.set_meta("unit", UNIT)
	for spot in S300_LAUNCHERS:
		var groups: Array = [["Tube", "Tube", "TubeAxis", ""]]
		for cap in S300_CAPS:
			groups.append(["Cap" + cap[0], "Cap" + cap[0], "TubeAxis", "Tube"])
		var nodes := _model_vehicle(root, S300_PATH, "S300", spot[1], spot[2], groups, spot[0], S300_PAINT)
		nodes["Hull"].set_meta("fall", 4)
		_bend(nodes["Tube"], spot[3], spot[2], S300_TUBE_TILT)
		# Kanister kapakları: atışta sırayla fırlar, füze o kanisterin ağzından çıkar (defense_view.gd).
		nodes["Tube"].set_meta("caps", S300_CAPS.map(func(cap): return [nodes["Cap" + cap[0]], cap[1]]))
	var radar := _model_vehicle(root, S300_PATH, "S300Radar", S300_RADAR[0], S300_RADAR[1], [["Antenna", "Antenna", "AntennaAxis", ""]],
		"R", S300_PAINT)
	radar["Hull"].set_meta("fall", 4)
	set_aim(radar["Antenna"], "yaw", TURRET_RATE, 0.0)
	_bend(radar["Antenna"], 2, S300_RADAR[1], -1.1)
	var search := _model_vehicle(root, S300_PATH, "S300Search", S300_SEARCH[0], S300_SEARCH[1], [["Dish", "Search", "SearchAxis", ""]],
		"S", S300_PAINT)
	search["Hull"].set_meta("fall", 4)
	search["Dish"].set_meta("fall", 1)
	var command := _model_vehicle(root, S300_PATH, "S300Command", S300_COMMAND[0], S300_COMMAND[1], [], "K", S300_PAINT)
	command["Hull"].set_meta("fall", 3)
	var low := _model_vehicle(root, S300_PATH, "S300Low", S300_LOW[0], S300_LOW[1], [["Mast", "Mast", "MastFoot", ""]], "L", S300_PAINT)
	low["Hull"].set_meta("fall", 4)
	_bend(low["Mast"], 1, S300_LOW[1], 1.45)   # kafes direk arkaya devrilir


## Model dosyası yoksa eski kod çizimi.
static func _s300_code(root: Node3D, _size: float) -> void:
	var s := UNIT * 13.0 / 46.0   # gerçek ölçek: MAZ-543 fırlatma aracı 13 m
	_truck(root, s, 12.0, 46.0, [-17.0, -10.5, 8.5, 15.0], RUSSIAN_GREEN)
	_piece(root, Models.box(Vector3(11, 5, 9) * s), Vector3(0, 8.2, -9.5) * s, Models.material(RUSSIAN_GREEN.darkened(0.08), 0.7, 0.2), 3)   # ekipman kabini
	var block := Node3D.new()
	block.name = "Launcher"
	block.position = Vector3(0, 5.6, 19.0) * s
	block.set_meta("fall", 3)
	root.add_child(block)
	_piece(block, Models.box(Vector3(11.5, 1.6, 7.5) * s), Vector3(0, 0.2, 0) * s, Models.material(STEEL, 0.6, 0.4))
	for x in [-2.9, 2.9]:
		for z in [-1.9, 1.9]:
			var can := _piece(block, Models.cylinder(2.3 * s, 2.3 * s, 28.0 * s, 14), Vector3(x, 15.0, z) * s, Models.material(RUSSIAN_GREEN.lightened(0.06), 0.6, 0.25))
			for y in [-9.0, 0.0, 9.0]:   # kanister kuşakları
				Models.part(can, Models.cylinder(2.45 * s, 2.45 * s, 0.7 * s, 14), Vector3(0, y, 0) * s, Models.material(RUSSIAN_GREEN.darkened(0.25), 0.6, 0.3))
	# 30N6E1 angajman radarı: fırlatıcının sağında ayrı araç.
	var radar := Node3D.new()
	radar.name = "RadarVehicle"
	radar.position = Vector3(23, 0, -2) * s
	radar.set_meta("fall", 4)
	root.add_child(radar)
	_truck(radar, s, 11.0, 38.0, [-13.0, -7.0, 7.5, 13.5], RUSSIAN_GREEN)
	_piece(radar, Models.box(Vector3(10.5, 7.5, 16) * s), Vector3(0, 9.4, 7) * s, Models.material(RUSSIAN_GREEN, 0.75, 0.15))
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(23, 18.5, 5) * s
	dish.set_meta("fall", 2)
	root.add_child(dish)
	_piece(dish, Models.cylinder(1.8 * s, 2.2 * s, 2.6 * s, 12), Vector3(0, -4.2, 0) * s, Models.material(STEEL, 0.6, 0.4))
	var panel := _piece(dish, Models.box(Vector3(9.5, 9.5, 1.4) * s), Vector3(0, 1.6, 0) * s, Models.material(Color(0.4, 0.44, 0.34), 0.5, 0.3),
		0, Vector3(-0.5, 0, 0))
	_trim(panel, Vector3(8.4, 8.4, 0.3) * s, Vector3(0, 0, -0.8) * s, Color(0.22, 0.25, 0.2), 0.5, 0.3)


## Patriot PAC-3 bataryası (Blender modeli, KURALLAR §156): birkaç birimden oluşur. İki fırlatma istasyonu (M901 yarı
## römork; 38° kalkık 2x2 kanister paketi "PackA/B": solda tekli PAC-2, sağda dörder füzeli bej PAC-3 kutuları),
## AN/MPQ-65 radar seti (römorkta geriye yatık faz dizili anten "AntennaR"; uçak yönüne döner), angajman kontrol istasyonu
## (kamyonda kapalı kabin), güç ünitesi (kamyonda iki jeneratör) ve anten direği kamyonu ("MastM"). Hasarda direkler
## devrilir (1), anten yüzüstü düşer (2), paketler römorka çöker (2, 3), güç ünitesi (3) ve araçlar yanar (4).
const PATRIOT_PATH := "res://assets/models/ground/patriot.glb"
const PATRIOT_PAINT := {
	"paint": [Color(0.24, 0.28, 0.17), 0.72, 0.1, PAINT],
	"canister": [Color(0.72, 0.63, 0.44), 0.65, 0.1, PAINT],
	"aperture": [Color(0.74, 0.72, 0.64), 0.85, 0.0, PAINT],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.32, 0.32, 0.3), 0.5, 0.55, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"seam": [Color(0.13, 0.15, 0.1), 0.8, 0.1, PAINT],
}
## Batarya düzeni (model birimi; 1 m = UNIT): fırlatıcı etiketi, yer, yön (kanister ağızları ileri, −z), paketin
## çöktüğü hasar sırası. Radar önde ortada, komuta ve destek araçları arkada.
# Dağınık mevzi: radar ve kontrol istasyonu ortada, güç ve direk hemen yanlarında; rampalar ayrı köşelerde (A sol önde,
# B sağ yanda). Hepsi düzlenmiş sahanın (yarı kenar = görsel boyut 44) içindedir.
const PATRIOT_LAUNCHERS := [["A", Vector3(-35.0, 0.0, -29.0), PI + 0.45, 2], ["B", Vector3(38.0, 0.0, 4.0), PI - 0.6, 3]]
const PATRIOT_RADAR_AT := Vector3(0.0, 0.0, -6.0)
const PATRIOT_ECS := [Vector3(-8.0, 0.0, 22.0), 0.1]
const PATRIOT_POWER := [Vector3(7.0, 0.0, 25.0), -0.08]
const PATRIOT_MAST := [Vector3(-27.0, 0.0, 30.0), 0.35]
const PATRIOT_PACK_TILT := 0.66      # paket 38° kalkıktır; menteşesinden römorka yatar
# PackAxis tablanın merkezinde, menteşe 1,75 m gerisinde. Ağızlar yerel +Z yönünde.
const PATRIOT_HINGE := Vector3(0, 0, -1.75)


static func _patriot(root: Node3D, size: float) -> void:
	if not ResourceLoader.exists(PATRIOT_PATH):
		_patriot_code(root, size)
		return
	root.set_meta("unit", UNIT)
	for spot in PATRIOT_LAUNCHERS:
		var nodes := _model_vehicle(root, PATRIOT_PATH, "Patriot", spot[1], spot[2], [["Pack", "Pack", "PackAxis", ""]], spot[0], PATRIOT_PAINT)
		nodes["Hull"].set_meta("fall", 4)
		_bend(nodes["Pack"], spot[3], spot[2], PATRIOT_PACK_TILT)
		nodes["Pack"].set_meta("bend_offset", PATRIOT_HINGE)
		nodes["Pack"].set_meta("yaw_offset", PI)
		set_aim(nodes["Pack"], "yaw", 0.75, spot[2])
	var radar := _model_vehicle(root, PATRIOT_PATH, "PatriotRadar", PATRIOT_RADAR_AT, 0.0, [["Antenna", "Antenna", "AntennaHinge", ""]],
		"R", PATRIOT_PAINT)
	radar["Hull"].set_meta("fall", 4)
	set_aim(radar["Antenna"], "yaw", TURRET_RATE, 0.0)
	_bend(radar["Antenna"], 2, 0.0, -1.4)   # öne, yüzüstü
	var ecs := _model_vehicle(root, PATRIOT_PATH, "PatriotEcs", PATRIOT_ECS[0], PATRIOT_ECS[1], [], "E", PATRIOT_PAINT)
	ecs["Hull"].set_meta("fall", 4)
	var power := _model_vehicle(root, PATRIOT_PATH, "PatriotPower", PATRIOT_POWER[0], PATRIOT_POWER[1], [], "P", PATRIOT_PAINT)
	power["Hull"].set_meta("fall", 3)
	var mast := _model_vehicle(root, PATRIOT_PATH, "PatriotMast", PATRIOT_MAST[0], PATRIOT_MAST[1], [["Mast", "Mast", "MastAxis", ""]],
		"M", PATRIOT_PAINT)
	mast["Hull"].set_meta("fall", 4)
	_bend(mast["Mast"], 1, PATRIOT_MAST[1], 1.45)   # direkler arkaya devrilir


## Menteşesinden devrilen parça: hasar sırası, aracın yönü ve devrilme açısı (aracın sağ ekseni çevresinde).
static func _bend(node: Node3D, stage: int, yaw: float, tilt: float) -> void:
	node.set_meta("fall", stage)
	node.set_meta("collapse", "bend")
	node.set_meta("bend_origin", true)
	node.set_meta("fall_axis", Basis(Vector3.UP, yaw) * Vector3.RIGHT)
	node.set_meta("tilt", tilt)


## Model dosyası yoksa eski kod çizimi: M901 fırlatma istasyonu (çekici ve yarı römork; römorkta yukarı kalkık dört
## kutu kanister "Launcher") ve yanında radar seti (geriye yatık sabit panel "Antenna").
static func _patriot_code(root: Node3D, _size: float) -> void:
	var s := UNIT * 17.0 / 46.0   # gerçek ölçek: çekici ve M901 yarı römork birlikte 17 m
	_truck(root, s, 11.0, 46.0, [-17.5, -9.0, 10.0, 16.0], DESERT_TAN)
	_piece(root, Models.box(Vector3(11.5, 1.8, 26) * s), Vector3(0, 6.4, 9) * s, Models.material(DESERT_TAN.darkened(0.15), 0.75, 0.2), 4)   # römork tablası
	for x in [-6.6, 6.6]:   # açılmış dengeleme ayakları
		for z in [2.0, 18.0]:
			_piece(root, Models.box(Vector3(1.4, 6.0, 1.4) * s), Vector3(x, 3.2, z) * s, Models.material(STEEL, 0.6, 0.4))
	var block := Node3D.new()
	block.name = "Launcher"
	block.position = Vector3(0, 8.2, 14.0) * s
	set_aim(block, "yaw", 0.75, 0.0)
	block.rotation.x = 0.66   # ~38° yükseliş
	block.set_meta("fall", 3)
	root.add_child(block)
	_piece(block, Models.box(Vector3(10.6, 1.2, 20) * s), Vector3(0, 0.2, -6) * s, Models.material(STEEL, 0.6, 0.4))
	for x in [-2.6, 2.6]:
		for y in [2.6, 7.4]:
			var can := _piece(block, Models.box(Vector3(4.8, 4.4, 21) * s), Vector3(x, y, -6) * s, Models.material(DESERT_TAN.lightened(0.05), 0.65, 0.2))
			_trim(can, Vector3(4.2, 3.8, 0.4) * s, Vector3(0, 0, -10.6) * s, DESERT_TAN.darkened(0.3), 0.6, 0.3)   # ön kapak
	# AN/MPQ-65 radar seti: fırlatıcının sağında römork.
	var radar := Node3D.new()
	radar.name = "RadarVehicle"
	radar.position = Vector3(22, 0, 0) * s
	radar.set_meta("fall", 4)
	root.add_child(radar)
	_piece(radar, Models.box(Vector3(11, 2.4, 26) * s), Vector3(0, 4.4, 0) * s, Models.material(STEEL, 0.8, 0.3))
	_wheels(radar, s, 5.8, [6.0, 11.5], 2.8)
	_piece(radar, Models.box(Vector3(10.5, 7.0, 13) * s), Vector3(0, 9.0, 6) * s, Models.material(DESERT_TAN, 0.75, 0.15))   # cihaz kabini
	var antenna := Node3D.new()
	antenna.name = "Antenna"
	antenna.position = Vector3(22, 6.0, -4) * s
	antenna.set_meta("fall", 2)
	root.add_child(antenna)
	set_aim(antenna, "yaw", TURRET_RATE, 0.0)
	var face := _piece(antenna, Models.box(Vector3(10.5, 13, 1.6) * s), Vector3(0, 6.6, 0) * s, Models.material(DESERT_TAN.lightened(0.04), 0.5, 0.3),
		0, Vector3(-0.42, 0, 0))
	_trim(face, Vector3(8.6, 8.6, 0.3) * s, Vector3(0, 1.0, -0.9) * s, Color(0.3, 0.29, 0.22), 0.5, 0.3)   # ana dizi
	_trim(face, Vector3(2.2, 2.2, 0.3) * s, Vector3(-3.6, -4.6, -0.9) * s, Color(0.3, 0.29, 0.22), 0.5, 0.3)   # yardımcı diziler
	_trim(face, Vector3(2.2, 2.2, 0.3) * s, Vector3(3.6, -4.6, -0.9) * s, Color(0.3, 0.29, 0.22), 0.5, 0.3)


## THAAD bataryası (Blender modeli, 2.0 THAAD-1; KURALLAR §71): ateş etmeyen kara hedefi. İki fırlatma aracı (HEMTT
## tipi 8x8 kamyon; arkadan menteşeli, dikeyi geçip hafif arkaya yatan sekiz yuvarlak kanisterli paket "PackA/B"),
## AN/TPY-2 radarı (römorkta geriye yatık büyük sabit anten "AntennaR", arkasında cihaz kabini) ve güç ünitesi römorku.
## Hasarda anten öne devrilir (1), paketler kasaya devrilir ve piston kovanları yatar (2, 3), güç ünitesi (3) ve
## araçlar yanar (4).
static func _thaad(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(THAAD_PATH):
		_thaad_code(root, s)
		return
	root.set_meta("unit", UNIT)
	for spot in THAAD_LAUNCHERS:
		var nodes := _model_vehicle(root, THAAD_PATH, "Thaad", spot[1], spot[2],
			[["Pack", "Pack", "PackAxis", ""], ["RamL", "RamL", "RamAxisL", ""], ["RamR", "RamR", "RamAxisR", ""]], spot[0], THAAD_PAINT)
		nodes["Hull"].set_meta("fall", 4)
		# Paket menteşesinden öne, kasaya devrilir; piston mili paketle kopar, kovanlar kasaya öne yatar.
		for item in [["Pack", THAAD_PACK_TILT], ["RamL", THAAD_RAM_TILT], ["RamR", THAAD_RAM_TILT]]:
			nodes[item[0]].set_meta("fall", spot[3])
			nodes[item[0]].set_meta("collapse", "bend")
			nodes[item[0]].set_meta("bend_origin", true)
			nodes[item[0]].set_meta("fall_axis", Basis(Vector3.UP, spot[2]) * Vector3.RIGHT)
			nodes[item[0]].set_meta("tilt", item[1])
	var radar := _model_vehicle(root, THAAD_PATH, "ThaadRadar", THAAD_RADAR_AT, THAAD_RADAR_YAW, [["Antenna", "Antenna", "AntennaHinge", ""]],
		"R", THAAD_RADAR_PAINT)
	radar["Hull"].set_meta("fall", 4)
	# Anten hafif hasarda menteşesinden öne, yüzüstü yere doğru devrilir (arkasındaki kabin geriye yatmasına engel).
	radar["Antenna"].set_meta("fall", 1)
	radar["Antenna"].set_meta("collapse", "bend")
	radar["Antenna"].set_meta("bend_origin", true)
	radar["Antenna"].set_meta("fall_axis", Basis(Vector3.UP, THAAD_RADAR_YAW) * Vector3.RIGHT)
	radar["Antenna"].set_meta("tilt", -1.45)
	var power := _model_vehicle(root, THAAD_PATH, "ThaadPower", THAAD_POWER_AT, 0.0, [], "P", THAAD_PAINT)
	power["Hull"].set_meta("fall", 3)


## Model dosyası yoksa eski kod çizimi.
static func _thaad_code(root: Node3D, s: float) -> void:
	for spot in [[Vector3(-14, 0, -6), 0.15, 2], [Vector3(14, 0, -10), -0.1, 3]]:
		var launcher := Node3D.new()
		launcher.position = (spot[0] as Vector3) * s
		launcher.rotation.y = spot[1]
		launcher.set_meta("fall", 4)
		root.add_child(launcher)
		_truck(launcher, s, 11.0, 40.0, [-14.0, -8.0, 8.0, 14.0], OLIVE_GREEN)
		var pack := Node3D.new()
		pack.name = "Pack"
		pack.position = Vector3(0, 6.5, 17.0) * s
		pack.rotation.x = 1.92   # arkadan menteşeli, dikeyi geçip hafif arkaya yatar (110°)
		pack.set_meta("fall", spot[2])
		launcher.add_child(pack)
		var canisters := _piece(pack, Models.box(Vector3(9, 6, 26) * s), Vector3(0, 3.0, -13.0) * s, Models.material(OLIVE_GREEN.lightened(0.06), 0.7, 0.15))
		_trim(canisters, Vector3(8.4, 5.4, 0.4) * s, Vector3(0, 0, -13.1) * s, Color(0.16, 0.17, 0.14))   # kanister ağızları
	# AN/TPY-2: römorkta geriye yatık büyük panel, arkada soğutma ve güç römorku
	var antenna := Node3D.new()
	antenna.position = Vector3(0, 0, 22) * s
	root.add_child(antenna)
	_piece(antenna, Models.box(Vector3(12, 3, 16) * s), Vector3(0, 4.0, 0) * s, Models.material(OLIVE_GREEN, 0.75, 0.15), 4)
	_wheels(antenna, s, 6.3, [-4.0, 4.0], 2.3)
	var array := _piece(antenna, Models.box(Vector3(13, 9, 1.4) * s), Vector3(0, 10.5, -3.0) * s, Models.material(Color(0.36, 0.4, 0.3), 0.55, 0.25),
		1, Vector3(0.3, 0, 0))
	_trim(array, Vector3(12, 8, 0.3) * s, Vector3(0, 0, -0.75) * s, Color(0.18, 0.2, 0.17), 0.5, 0.3)
	for x in [-16.0, 16.0]:   # soğutma ve güç römorkları
		var trailer := Node3D.new()
		trailer.position = Vector3(x, 0, 26) * s
		trailer.set_meta("fall", 3)
		root.add_child(trailer)
		_piece(trailer, Models.box(Vector3(8, 6, 11) * s), Vector3(0, 4.5, 0) * s, Models.material(OLIVE_GREEN.darkened(0.1), 0.8, 0.15))
		_wheels(trailer, s, 4.3, [-3.0], 1.8)


const RADAR_PATH := "res://assets/models/ground/radar.glb"
## Radar istasyonu grupları (DEPOT_PARTS gibi). Anten öne devrilip kulenin dibine düşer; kule tesisin içine (-x) eğilir.
const RADAR_PARTS := [["Gen", 1, "wreck"], ["Fuel", 1, "cut", 0.4], ["Radome", 2, "cut", 0.45], ["Shelter", 2, "wreck"],
	["Dish", 3, "drop", 1.2, Vector3.RIGHT], ["Ops", 3, "cut", 0.35], ["Tower", 4, "bend", 0.55, Vector3.BACK]]


## Radar istasyonu (Blender modeli, 2.0 YER-3): kafes kule üstünde dönen arama anteni ("Dish": eğri yansıtıcı,
## besleme boynuzu, IFF dizisi), çatısında radom olan harekât binası, verici kabini, jeneratör, yakıt tankı, kablo
## kanalı, tel örgü çit. Hasarda sırayla jeneratör çöker, yakıt tankı yırtılır (1); radom kırılır, kabin çöker (2);
## anten kopup düşer (dönmez), bina kırılır (3); kule eğilir (4). Model yoksa eski kod çizimi.
static func _radar(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(RADAR_PATH):
		_radar_code(root, s)
		return
	root.set_meta("unit", UNIT)
	_model_structure(root, RADAR_PATH, "Radar", RADAR_PARTS)


## Radar: kabin, kafes kule ve dönen büyük anten ("Dish") (eski kod çizimi).
static func _radar_code(root: Node3D, s: float) -> void:
	var steel := Color(0.44, 0.48, 0.42)
	var cabin := _piece(root, Models.box(Vector3(18, 8, 14) * s), Vector3(-19, 4, 8) * s, Models.material(steel, 0.75, 0.15), 3)
	for x in [-5.0, 0.0, 5.0]:
		_trim(cabin, Vector3(3, 2, 14.4) * s, Vector3(x, 1.0, 0) * s, Color(0.1, 0.14, 0.17), 0.2, 0.6)
	_trim(cabin, Vector3(0.5, 5, 3.6) * s, Vector3(9.2, -1.4, 0) * s, Color(0.14, 0.15, 0.12))
	_trim(cabin, Vector3(19, 0.9, 15) * s, Vector3(0, 4.4, 0) * s, steel.darkened(0.35), 0.6, 0.3)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_piece(root, Models.cylinder(0.6 * s, 0.9 * s, 25.0 * s, 8), Vector3(6.0 + x * 5.5, 12.5, z * 5.5) * s,
				Models.material(steel, 0.6, 0.35), 4, Vector3(z * 0.14, 0, -x * 0.14))
	var deck := _piece(root, Models.box(Vector3(11, 2, 11) * s), Vector3(6, 25.5, 0) * s, Models.material(steel.darkened(0.3), 0.6, 0.35), 4)
	deck.set_meta("collapse", "drop")   # ayakları kırılınca yere düşer
	for side in [-5.2, 5.2]:   # korkuluk
		_trim(deck, Vector3(11, 0.35, 0.35) * s, Vector3(0, 3.0, side) * s, Color(0.7, 0.55, 0.1))
		_trim(deck, Vector3(0.35, 0.35, 11) * s, Vector3(side, 3.0, 0) * s, Color(0.7, 0.55, 0.1))
		for x in [-5.2, 0.0, 5.2]:
			_trim(deck, Vector3(0.35, 2.2, 0.35) * s, Vector3(x, 2.0, side) * s, Color(0.7, 0.55, 0.1))
	var dish := Node3D.new()
	dish.name = "Dish"
	dish.position = Vector3(6, 33, 0) * s
	dish.set_meta("fall", 3)
	root.add_child(dish)
	var panel := Color(0.74, 0.75, 0.72)
	for i in 5:
		var offset := float(i - 2)
		_piece(dish, Models.box(Vector3(5.6, 12, 0.7) * s), Vector3(offset * 5.4, 0, offset * offset * 0.8) * s,
			Models.material(panel, 0.4, 0.45), 2 if i == 4 else 0, Vector3(0, -offset * 0.22, 0))
	_piece(dish, Models.cylinder(0.45 * s, 0.45 * s, 11.0 * s, 6), Vector3(0, 0, 5.5) * s, Models.material(steel, 0.6, 0.35), 1,
		Vector3(PI / 2.0, 0, 0))
	for i in 3:
		_piece(root, Models.box(Vector3(4.5, 4, 4.5) * s), Vector3(-24.0 + i * 8.0, 2.5, -17.0) * s,
			Models.material(Color(0.2, 0.25, 0.17), 0.9), 1 + i)


const NAVAL_PATH := "res://assets/models/ground/naval.glb"
## Deniz üssü grupları (DEPOT_PARTS gibi). Gemiler "Afloat" içinde, dönen arama radarı ("Dish") ShipA içindedir;
## "ShedRoof" "Shed"den önce gelir (ilk uyan önek). Vinç denize (+x) devrilir.
const NAVAL_PARTS := [["ContA", 1, "wreck"], ["ContB", 2, "wreck"], ["Office", 2, "cut", 0.35], ["ShipA", 3, "list"],
	["Dish", 3, "stop"], ["ShedRoof", 3, "cut", 0.3], ["Crane", 3, "bend", 1.15, Vector3.FORWARD], ["ShipB", 4, "list"],
	["Shed", 4, "cut", 0.3]]
const NAVAL_PARENTS := {"ShipA": "Afloat", "ShipB": "Afloat", "Dish": "ShipA"}


## Deniz üssü (Blender modeli, 2.0 YER-3): karada sac ambar, liman ofisi, raylı liman vinci, konteynerler; denize uzanan
## kazıklı iskele ve iki yanında bağlı iki savaş gemisi. ShipA hava savunmalıdır (dikey atış hücreleri, yakın savunma
## topu, ateş kontrol radarı, direkte dönen 3B arama radarı "Dish"); ShipB'de gemisavar füzeleri ve sabit seyir radarı
## vardır (yalnız görünüm; gemiler ateş etmez). İskele ve gemiler "Afloat" altındadır; görüntü bu düğümü deniz yüzeyine
## indirir ve +X denize döner. Hasarda sırayla konteynerler (1); konteynerler ve liman ofisi (2); hava savunmalı gemi
## yan yatar (radarı durur), ambar çatısı kırılır, vinç denize devrilir (3); ikinci gemi yan yatar, ambar yıkılır (4).
## Model yoksa eski kod çizimi.
static func _naval(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(NAVAL_PATH):
		_naval_code(root, s)
		return
	root.set_meta("unit", UNIT)
	_model_structure(root, NAVAL_PATH, "Naval", NAVAL_PARTS, [["Afloat", ""]], NAVAL_PARENTS)


## Deniz üssü: karada ambar ve vinç, denize uzanan iskele, iskelenin iki yanında bağlı iki savaş gemisi (eski kod çizimi).
## İskele ve gemiler "Afloat" altındadır; görüntü bu düğümü deniz yüzeyine indirir ve +X denize döner.
static func _naval_code(root: Node3D, s: float) -> void:
	var wall := Color(0.5, 0.5, 0.46)
	var shed := _piece(root, Models.box(Vector3(26, 10, 22) * s), Vector3(-20, 5, -6) * s, Models.material(wall, 0.85), 4)
	for i in 4:
		_trim(shed, Vector3(4, 7, 22.4) * s, Vector3(-9.0 + i * 6.0, -1.5, 0) * s, Color(0.22, 0.25, 0.27), 0.5, 0.4)
	_trim(shed, Vector3(27, 1.2, 23) * s, Vector3(0, 5.4, 0) * s, Color(0.3, 0.33, 0.35), 0.6, 0.3)
	var yellow := Models.material(Color(0.78, 0.6, 0.12), 0.6, 0.3)
	var crane := _piece(root, Models.box(Vector3(3, 30, 3) * s), Vector3(16, 15, 14) * s, yellow, 3)
	crane.set_meta("collapse", "bend")   # vinç devrilir
	crane.set_meta("tilt", 1.15)
	Models.part(crane, Models.box(Vector3(34, 2.2, 2.2) * s), Vector3(12, 14, 0) * s, yellow)
	Models.part(crane, Models.box(Vector3(5, 4, 4) * s), Vector3(-2, 10, 0) * s, Models.material(Color(0.25, 0.25, 0.24), 0.7))
	Models.part(crane, Models.cylinder(0.25 * s, 0.25 * s, 12.0 * s, 4), Vector3(27, 7, 0) * s, Models.material(Color(0.1, 0.1, 0.1), 0.5))
	for i in 4:   # konteyner yığını
		_piece(root, Models.box(Vector3(12, 5, 5) * s), Vector3(-8.0 + (i % 2) * 13.0, 2.5 + (i / 2) * 5.0, 22) * s,
			Models.material([Color(0.55, 0.18, 0.12), Color(0.16, 0.3, 0.45), Color(0.3, 0.4, 0.22), Color(0.6, 0.45, 0.2)][i], 0.8), 1 + i % 3) \
			.set_meta("collapse", "wreck")
	var afloat := Node3D.new()
	afloat.name = "Afloat"
	root.add_child(afloat)
	var concrete := Models.material(Color(0.42, 0.41, 0.38), 0.95)
	Models.part(afloat, Models.box(Vector3(80, 2, 9) * s), Vector3(60, 3, 0) * s, concrete)   # rıhtımdan denize
	for i in 9:   # iskele ayakları
		Models.part(afloat, Models.box(Vector3(1.6, 8, 1.6) * s), Vector3(36.0 + i * 8.0, -1, 3.6 * (1 - 2 * (i % 2))) * s, concrete)
	for side in [-1.0, 1.0]:
		_ship(afloat, s, Vector3(64, 0, side * 12.5) * s, side < 0.0)


static func _ship(parent: Node3D, s: float, at: Vector3, first: bool) -> void:
	var grey := Color(0.46, 0.5, 0.53)
	var ship := Node3D.new()
	ship.position = at
	ship.set_meta("fall", 3 if first else 4)
	ship.set_meta("collapse", "list")
	parent.add_child(ship)
	var hull := Models.material(grey, 0.6, 0.25)
	Models.part(ship, Models.box(Vector3(42, 5, 9) * s), Vector3(-2, 1.5, 0) * s, hull)
	Models.part(ship, Models.box(Vector3(6.4, 5, 6.4) * s), Vector3(19, 1.5, 0) * s, hull, Vector3(0, PI / 4.0, 0))   # pruva
	Models.part(ship, Models.box(Vector3(43, 1.0, 9.2) * s), Vector3(-2, -0.6, 0) * s, Models.material(Color(0.35, 0.12, 0.1), 0.8))
	Models.part(ship, Models.box(Vector3(46, 0.5, 9.4) * s), Vector3(-1, 4.1, 0) * s, Models.material(grey.darkened(0.3), 0.8))
	var house := _piece(ship, Models.box(Vector3(14, 6, 7) * s), Vector3(0, 7, 0) * s, Models.material(grey.lightened(0.08), 0.6, 0.2), 2)
	_trim(house, Vector3(5, 3, 6.6) * s, Vector3(5, 4.5, 0) * s, grey.lightened(0.08), 0.6, 0.2)
	_trim(house, Vector3(0.4, 1.2, 6.8) * s, Vector3(7.6, 5.0, 0) * s, Color(0.08, 0.1, 0.12), 0.2, 0.6)
	_trim(house, Vector3(0.8, 12, 0.8) * s, Vector3(1, 9, 0) * s, Color(0.3, 0.32, 0.34), 0.5, 0.5)
	_trim(house, Vector3(5, 0.5, 0.5) * s, Vector3(1, 12, 0) * s, Color(0.3, 0.32, 0.34), 0.5, 0.5)
	_trim(house, Vector3(3, 3, 3) * s, Vector3(-5, 4.5, 0) * s, Color(0.85, 0.85, 0.82), 0.5)   # radar kubbesi
	var gun := Models.part(ship, Models.box(Vector3(3.5, 2, 3.5) * s), Vector3(13, 5.2, 0) * s, hull)
	Models.part(gun, Models.cylinder(0.35 * s, 0.35 * s, 6.0 * s, 6), Vector3(3.5, 0.2, 0) * s, hull, Vector3(0, 0, PI / 2.0))
	Models.part(ship, Models.box(Vector3(6, 1.2, 5) * s), Vector3(-12, 4.9, 0) * s, Models.material(grey.darkened(0.15), 0.6))   # dikey atış hücreleri


const PATROL_PATH := "res://assets/models/ground/patrol.glb"
## Devriye gemisi grupları (DEPOT_PARTS gibi); iç içe gruplar PATROL_PARENTS'ta, üst grup listede önce gelir. Radar
## durur (1); direk sancağa devrilir (2); köprü katı kırılır, namlu sarkar (3); gemi yan yatıp batar (4).
const PATROL_PARTS := [["Ship", 4, "list", 0.3], ["Super", 3, "cut", 0.3], ["Mast", 2, "bend", 0.7, Vector3.RIGHT],
	["Dish", 1, "stop"], ["Barrel", 3, "bend", 0.25, Vector3.FORWARD], ["Shorad", 2, "wreck"], ["Rhib", 2, "wreck"]]
const PATROL_SINK := 2.0   # m: batan gemi yan yatıp bu kadar oturur (görüntü ayrıca 3 birim indirir); üst yapı su üstünde kalır
const PATROL_PARENTS := {"Super": "Ship", "Mast": "Super", "Dish": "Mast", "Barrel": "Ship", "Shorad": "Ship", "Rhib": "Ship"}


## Devriye gemisi (KURALLAR §65; Blender modeli, 2.0 YER-4): +X yönünde giden 32 m hızlı devriye botu; dönen yüzey arama
## radarı ("Dish"), baş topu, kısa menzilli hava savunma fırlatıcısı (KURALLAR §67: ateş eder; orta hasarda yıkılır ve susar), kıçta bot. "Wake" (dümen suyu)
## yıkılmaz; görüntü gemi durunca ya da batınca gizler (ground_target_view.gd). Model yoksa eski kod çizimi.
static func _patrol(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(PATROL_PATH):
		_ship(root, s, Vector3.ZERO, false)
		var wake := Models.part(root, Models.box(Vector3(22, 0.12, 7) * s), Vector3(-34, 0.15, 0) * s,
			Models.material(Color(0.88, 0.93, 0.95), 0.9))   # dümen suyu
		wake.name = "Wake"
		return
	root.set_meta("unit", UNIT)
	var nodes := _model_structure(root, PATROL_PATH, "Patrol", PATROL_PARTS, [["Wake", ""]], PATROL_PARENTS)
	nodes["Ship"].set_meta("sink", PATROL_SINK * UNIT)


const TUNNEL_PATH := "res://assets/models/ground/tunnel.glb"
## Dağ deposunun grupları (DEPOT_PARTS gibi): sandıklar, kamuflaj ağı ve nöbetçi kulübesi, sonra çelik kapılar, en son
## ağız üstündeki beton saçak çöker.
const TUNNEL_PARTS := [["Crate", 1, "cut", 0.3], ["Net", 2, "drop", 0.3], ["Hut", 2, "cut", 0.4], ["DoorL", 3, "drop", 1.35, Vector3.LEFT],
	["DoorR", 4, "drop", 1.2, Vector3.LEFT], ["Brow", 4, "drop", 0.5, Vector3.LEFT]]


## Dağ içine oyulmuş mühimmat deposu (KURALLAR §92; Blender modeli): kaya yamaçta beton ön duvar, iki kanatlı çelik
## kapı, önünde set duvarlı avlu, kamuflaj ağı, sandıklar ve nöbetçi kulübesi. Ağız +Z yönüne bakar; görüntü gerçek
## yönüne (`facing`) döndürür.
static func _tunnel(root: Node3D) -> void:
	root.set_meta("unit", UNIT)
	_model_structure(root, TUNNEL_PATH, "Tunnel", TUNNEL_PARTS)


const BRIDGE_PATH := "res://assets/models/ground/bridge.glb"
## Köprü açıklıkları (DEPOT_PARTS gibi): orta kafes açıklık önce, sonra batı, en son doğu açıklığı nehre iner.
const BRIDGE_PARTS := [["SpanM", 2, "sag"], ["SpanW", 3, "sag"], ["SpanE", 4, "sag"]]


## Köprü (KURALLAR §65; Blender modeli, 2.0 YER-3): +X boyunca üç açıklıklı iki şeritli karayolu köprüsü; dış
## açıklıklar beton kirişli, ortadaki çelik Warren kafes; kaldırımlar, korkuluk, lambalar; iki kolonlu çekiç başlıklı
## nehir ayakları, kanat duvarlı kenar ayakları. Kök kıyı yüksekliğine konur (görüntü `span_gap`); ayaklar nehir
## yatağına, kenar ayakları kıyıya iner. Açıklıklar yıkılınca bir ucundan nehre iner. Model yoksa eski kod çizimi.
static func _bridge(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(BRIDGE_PATH):
		_bridge_code(root, s)
		return
	root.set_meta("unit", UNIT)
	_model_structure(root, BRIDGE_PATH, "Bridge", BRIDGE_PARTS)


## Köprü: üç açıklıklı yol köprüsü, orta açıklıkta çelik kafes (eski kod çizimi).
static func _bridge_code(root: Node3D, s: float) -> void:
	var concrete := Models.material(Color(0.52, 0.5, 0.46), 0.9)
	var asphalt := Color(0.16, 0.16, 0.17)
	var steel := Color(0.36, 0.4, 0.44)
	for i in 3:
		var x := (i - 1) * 37.0
		var span := _piece(root, Models.box(Vector3(36.8, 2.2, 12) * s), Vector3(x, 2.0, 0) * s, concrete, [3, 2, 4][i])
		span.set_meta("collapse", "sag")
		_trim(span, Vector3(36.8, 0.3, 9.5) * s, Vector3(0, 1.2, 0) * s, asphalt, 0.95)
		for k in 4:   # orta şerit çizgisi
			_trim(span, Vector3(4, 0.32, 0.4) * s, Vector3(-13.5 + k * 9.0, 1.25, 0) * s, Color(0.9, 0.88, 0.8), 0.8)
		for side in [-1.0, 1.0]:   # korkuluk
			_trim(span, Vector3(36.8, 1.2, 0.5) * s, Vector3(0, 1.9, side * 5.7) * s, Color(0.62, 0.62, 0.6), 0.7, 0.3)
		if i == 1:   # orta açıklıkta kafes kiriş
			for side in [-1.0, 1.0]:
				_trim(span, Vector3(36, 0.9, 0.7) * s, Vector3(0, 8.0, side * 6.2) * s, steel, 0.5, 0.6)
				for k in 7:
					_trim(span, Vector3(0.6, 7.0, 0.6) * s, Vector3(-15.0 + k * 5.0, 4.6, side * 6.2) * s, steel, 0.5, 0.6)
					if k < 6:
						var brace := Models.part(span, Models.box(Vector3(0.5, 8.4, 0.5) * s), Vector3(-12.5 + k * 5.0, 4.6, side * 6.2) * s,
							Models.material(steel, 0.5, 0.6), Vector3(0, 0, 0.6 if k % 2 == 0 else -0.6))
						brace.name = "Brace"
	for x in [-18.5, 18.5]:   # nehir ayakları
		Models.part(root, Models.box(Vector3(4.5, 44, 9) * s), Vector3(x, -20.5, 0) * s, concrete)
		Models.part(root, Models.box(Vector3(6, 1.2, 13) * s), Vector3(x, 0.4, 0) * s, concrete)
	for x in [-57.5, 57.5]:   # kenar ayakları kıyıya gömülür
		Models.part(root, Models.box(Vector3(6, 30, 14) * s), Vector3(x, -14.0, 0) * s, concrete)


const AIRFIELD_PATH := "res://assets/models/ground/airfield.glb"
## Havaalanı grupları (DEPOT_PARTS gibi). "HasDoor" "Has"dan önce gelir (ilk uyan önek). Kapı öne (-z) yere yatar.
const AIRFIELD_PARTS := [["Jet1", 1, "wreck"], ["Crater1", 1, "appear"], ["Tower", 2, "cut", 0.35], ["Jet2", 2, "wreck"],
	["TankA", 2, "cut", 0.35], ["Crater2", 2, "appear"], ["Jet3", 3, "wreck"], ["TankB", 3, "cut", 0.5],
	["HasDoor", 3, "drop", 1.45, Vector3.LEFT], ["Crater3", 3, "appear"], ["Has", 4, "cut", 0.4]]


## İleri havaalanı (Blender modeli, 2.0 YER-3): işaretli pist kesiti ve kenar ışıkları, apron ve taksi çizgileri, üç
## savaş uçağı, korunaklı uçak sığınağı (HAS), kontrol kulesi, rüzgâr tulumu, set içinde iki yakıt tankı. Hasarda sırayla
## ilk uçak yanar, pistte ilk krater açılır (1); kule kabini ve bir tank kırılır, ikinci uçak yanar, ikinci krater (2);
## üçüncü uçak yanar, ikinci tank kırılır, sığınak kapısı fırlar, üçüncü krater (3); sığınak kırılır (4).
## Model yoksa eski kod çizimi.
static func _airfield(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(AIRFIELD_PATH):
		_airfield_code(root, s)
		return
	root.set_meta("unit", UNIT)
	_model_structure(root, AIRFIELD_PATH, "Airfield", AIRFIELD_PARTS)


## İleri havaalanı: pist, apron ve üç savaş uçağı, kemer çatılı hangar, kule ve yakıt tankları (eski kod çizimi).
static func _airfield_code(root: Node3D, s: float) -> void:
	var asphalt := surface(Models.material(Color(0.14, 0.14, 0.15), 0.95), ASPHALT)
	Models.part(root, Models.box(Vector3(70, 0.5, 11) * s), Vector3(0, 0.85, -18) * s, asphalt)
	for k in 7:
		_trim(root, Vector3(5, 0.55, 0.6) * s, Vector3(-30.0 + k * 10.0, 0.88, -18) * s, Color(0.9, 0.9, 0.85), 0.8)
	Models.part(root, Models.box(Vector3(44, 0.45, 15) * s), Vector3(-10, 0.82, 2) * s, Models.material(Color(0.33, 0.33, 0.31), 0.95))
	Models.part(root, Models.box(Vector3(8, 0.45, 8) * s), Vector3(-26, 0.82, -9) * s, Models.material(Color(0.33, 0.33, 0.31), 0.95))
	for i in 3:
		_jet(root, s, Vector3(-24.0 + i * 12.0, 1.1, 2), 1 + i)
	var wall := Color(0.46, 0.44, 0.38)
	var hangar := _piece(root, Models.box(Vector3(22, 6, 17) * s), Vector3(20, 4, 16) * s, Models.material(wall, 0.85), 4)
	_trim(hangar, Vector3(0.6, 5, 13) * s, Vector3(-11.2, -0.4, 0) * s, Color(0.2, 0.22, 0.24), 0.6, 0.4)
	var roof := _piece(root, Models.cylinder(8.7 * s, 8.7 * s, 22.4 * s, 20), Vector3(20, 7, 16) * s,
		surface(Models.material(Color(0.32, 0.36, 0.34), 0.55, 0.35), SHEET), 3, Vector3(0, 0, PI / 2.0))
	roof.scale = Vector3(0.6, 1.0, 1.0)
	roof.set_meta("cut_share", 0.72)
	var tower := _piece(root, Models.box(Vector3(4.5, 12, 4.5) * s), Vector3(28, 7, -4) * s, Models.material(wall.lightened(0.1), 0.85), 2)
	_trim(tower, Vector3(7, 3, 7) * s, Vector3(0, 7.2, 0) * s, Color(0.1, 0.17, 0.22), 0.2, 0.6)
	_trim(tower, Vector3(7.6, 0.6, 7.6) * s, Vector3(0, 9.0, 0) * s, Color(0.3, 0.32, 0.34), 0.6)
	for i in 2:
		var tank := _piece(root, Models.cylinder(3.6 * s, 3.6 * s, 7.0 * s, 16), Vector3(-30.0 + i * 8.0, 4.4, 20) * s,
			Models.material(Color(0.6, 0.6, 0.56), 0.45, 0.45), 2 + i)
		Models.part(tank, Models.cylinder(3.7 * s, 3.7 * s, 0.7 * s, 16), Vector3(0, 2.0, 0) * s, Models.material(Color(0.55, 0.13, 0.08), 0.6))


## Park etmiş savaş uçağı (burun +X).
static func _jet(root: Node3D, s: float, at: Vector3, fall: int) -> void:
	var paint := Models.material(Color(0.4, 0.44, 0.42), 0.55, 0.25)
	var jet := _piece(root, Models.box(Vector3(13, 1.8, 2.0) * s), at * s + Vector3(0, 1.4, 0) * s, paint, fall)
	jet.set_meta("collapse", "wreck")   # yerinde yanar
	Models.part(jet, Models.cylinder(0.0, 1.0 * s, 3.2 * s, 10), Vector3(8.0, 0, 0) * s, paint, Vector3(0, 0, -PI / 2.0))
	Models.part(jet, Models.box(Vector3(5.5, 0.35, 11) * s), Vector3(-1.0, -0.2, 0) * s, paint)
	Models.part(jet, Models.box(Vector3(2.6, 0.3, 4.6) * s), Vector3(-5.8, 0.1, 0) * s, paint)
	Models.part(jet, Models.box(Vector3(2.8, 3.2, 0.35) * s), Vector3(-5.4, 2.2, 0) * s, paint)
	Models.part(jet, Models.box(Vector3(2.6, 0.8, 1.2) * s), Vector3(3.6, 1.2, 0) * s, Models.material(Color(0.12, 0.2, 0.26), 0.15, 0.6))


const CONVOY_PATH := "res://assets/models/ground/convoy.glb"
## Konvoy araçları (DEPOT_PARTS gibi): her araç yerinde yanar; sıra eski çizimle aynı (ilk kamyon, tanker, öncü, son kamyon).
const CONVOY_PARTS := [["TruckA", 1, "wreck"], ["Tanker", 2, "wreck"], ["Lead", 3, "wreck"], ["TruckC", 4, "wreck"]]
## Konvoy: zeytin yeşili taban, koyu yeşil ve kara lekeler; branda kumaş.
const CONVOY_PAINT := {
	"paint": [Color(0.29, 0.32, 0.2), 0.72, 0.1, CAMO, [Color(0.2, 0.23, 0.14), Color(0.07, 0.075, 0.06)]],
	"tarp": [Color(0.36, 0.37, 0.27), 0.95, 0.0, CANVAS],
	"dark": [Color(0.07, 0.07, 0.07), 0.5, 0.45, PAINT],
	"metal": [Color(0.3, 0.3, 0.28), 0.55, 0.5, PAINT],
	"rubber": [Color(0.05, 0.05, 0.045), 0.95, 0.0, RUBBER],
	"glass": [Color(0.02, 0.05, 0.08), 0.08, 0.8, WINDOW],
	"grille": [Color(0.09, 0.09, 0.08), 0.8, 0.3, PAINT],
	"lamp": [Color(0.85, 0.85, 0.8), 0.3, 0.1, PAINT],
	"red": [Color(0.6, 0.1, 0.08), 0.6, 0.1, PAINT],
}


## Konvoy (KURALLAR §65; Blender modeli, 2.0 YER-4): +X yönünde sık düzende giden dört araç: önde mayına karşı korumalı
## zırhlı 4x4 (tavanda silah istasyonu), brandalı yük kamyonu, yakıt tankeri, brandalı yük kamyonu. Model yoksa eski
## kod çizimi.
static func _convoy(root: Node3D, s: float) -> void:
	if not ResourceLoader.exists(CONVOY_PATH):
		_convoy_code(root, s)
		return
	root.set_meta("unit", UNIT)
	_model_structure(root, CONVOY_PATH, "Convoy", CONVOY_PARTS, [], {}, CONVOY_PAINT)


## Konvoy: önde zırhlı araç, arkasında üç kamyon (+X yönünde gider). Her araç ayrı yıkılır (eski kod çizimi).
static func _convoy_code(root: Node3D, s: float) -> void:
	var olive := Color(0.3, 0.33, 0.2)
	for i in 4:
		var vehicle := Node3D.new()
		vehicle.position = Vector3(18.0 - i * 14.0, 0, 0) * s
		vehicle.set_meta("fall", [3, 1, 2, 4][i])
		vehicle.set_meta("collapse", "wreck")
		root.add_child(vehicle)
		var body := Models.material(olive.darkened(0.05 * i), 0.85)
		if i == 0:
			Models.part(vehicle, Models.box(Vector3(9, 2.6, 4.2) * s), Vector3(0, 2.4, 0) * s, body)
			Models.part(vehicle, Models.box(Vector3(3.6, 1.4, 3) * s), Vector3(-0.6, 4.4, 0) * s, body)
			Models.part(vehicle, Models.cylinder(0.25 * s, 0.25 * s, 5.0 * s, 6), Vector3(2.4, 4.5, 0) * s, body, Vector3(0, 0, PI / 2.0))
		else:
			Models.part(vehicle, Models.box(Vector3(12, 0.8, 3.2) * s), Vector3(0, 1.4, 0) * s, Models.material(Color(0.12, 0.12, 0.11), 0.8))
			Models.part(vehicle, Models.box(Vector3(3.6, 3.2, 3.6) * s), Vector3(4.0, 3.2, 0) * s, body)
			Models.part(vehicle, Models.box(Vector3(0.2, 1.4, 3.2) * s), Vector3(5.85, 3.8, 0) * s, Models.material(Color(0.1, 0.16, 0.2), 0.2, 0.6))
			Models.part(vehicle, Models.box(Vector3(7.8, 3.6, 3.9) * s), Vector3(-2.2, 3.6, 0) * s,
				surface(Models.material(Color(0.36, 0.38, 0.25), 0.95), CANVAS))   # branda
		for x in [3.5, -1.0, -4.0]:
			for side in [-1.0, 1.0]:
				Models.part(vehicle, Models.cylinder(1.05 * s, 1.05 * s, 0.7 * s, 10), Vector3(x, 1.05, side * 1.9) * s,
					Models.material(Color(0.08, 0.08, 0.08), 0.9), Vector3(PI / 2.0, 0, 0))


const CAMP_PATH := "res://assets/models/ground/camp.glb"


## Hedefin çevresindeki kışla ("barracks") ve yatakhane ("dormitory"); yalnızca görüntü (KURALLAR §58). Blender modeli
## (2.0 YER-5): kışla tek katlı, saçaklı beşik sac çatılı briket bina; yatakhane iki katlı, düz çatılı (parapet, su
## deposu) betonarme bina. Model yoksa eski kod çizimi.
## m: metre başına birim (model_scale). Taban ölçüleri camp_layout.gd › FOOTPRINT ile aynıdır.
## Kapı +Z yüzündedir; zemin y = 0. Hasar görmez.
static func camp_building(kind: String, m: float) -> Node3D:
	if not ResourceLoader.exists(CAMP_PATH):
		return _camp_building_code(kind, m)
	var root := Node3D.new()
	root.name = "Camp_" + kind
	var nodes := _model_vehicle(root, CAMP_PATH, "Dormitory" if kind == "dormitory" else "Barracks", Vector3.ZERO, 0.0, [], "",
		STRUCTURE_PAINT)
	var hull: Node3D = nodes["Hull"]
	hull.transform = Transform3D(Basis().scaled(Vector3.ONE * (m / UNIT)), Vector3.ZERO) * hull.transform   # model metre → m birim
	skin(root, m)
	return root


## Kışla ve yatakhane (eski kod çizimi).
static func _camp_building_code(kind: String, m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Camp_" + kind
	var dark := Color(0.1, 0.13, 0.16)
	var door := Color(0.24, 0.17, 0.11)
	if kind == "dormitory":
		var wall := Color(0.62, 0.58, 0.5)
		Models.part(root, Models.box(Vector3(13, 6, 6) * m), Vector3(0, 3, 0) * m, Models.material(wall, 0.9))
		Models.part(root, Models.box(Vector3(13.1, 0.25, 6.1) * m), Vector3(0, 3, 0) * m, Models.material(wall.darkened(0.2), 0.9))
		Models.part(root, Models.box(Vector3(13.3, 0.5, 6.3) * m), Vector3(0, 6.2, 0) * m, Models.material(wall.darkened(0.35), 0.9))
		for row in [1.6, 4.6]:
			for i in 5:
				if row < 3.0 and i == 2:
					continue   # kapı
				Models.part(root, Models.box(Vector3(1.2, 1.1, 6.1) * m), Vector3(-5.0 + i * 2.5, row, 0) * m,
					Models.material(dark, 0.2, 0.6))
		Models.part(root, Models.box(Vector3(1.4, 2.2, 0.12) * m), Vector3(0, 1.1, 3.02) * m, Models.material(door, 0.8))
		Models.part(root, Models.box(Vector3(2.4, 0.15, 1.2) * m), Vector3(0, 2.6, 3.6) * m, Models.material(wall.darkened(0.35), 0.9))
		Models.part(root, Models.cylinder(0.65 * m, 0.65 * m, 1.3 * m, 12), Vector3(-4.0, 7.1, -1.2) * m,
			Models.material(Color(0.7, 0.71, 0.7), 0.5, 0.3))
		for x in [2.0, 4.0]:   # klima üniteleri
			Models.part(root, Models.box(Vector3(1.0, 0.6, 0.8) * m), Vector3(x, 6.75, -1.5) * m, Models.material(Color(0.78, 0.78, 0.75), 0.6))
	else:
		var wall := Color(0.5, 0.49, 0.36)
		Models.part(root, Models.box(Vector3(16, 3, 5.6) * m), Vector3(0, 1.5, 0) * m, Models.material(wall, 0.9))
		Models.part(root, Models.box(Vector3(16.1, 0.4, 5.7) * m), Vector3(0, 0.2, 0) * m, Models.material(wall.darkened(0.3), 0.95))
		var roof := PrismMesh.new()   # beşik çatı: üçgen kesit, uzun kenar boyunca
		roof.size = Vector3(6.4, 1.7, 16.6) * m
		Models.part(root, roof, Vector3(0, 3.85, 0) * m, Models.material(Color(0.42, 0.2, 0.15), 0.75), Vector3(0, PI / 2.0, 0))
		for i in 6:
			Models.part(root, Models.box(Vector3(1.1, 1.0, 5.7) * m), Vector3(-6.5 + i * 2.6, 1.8, 0) * m,
				Models.material(dark, 0.2, 0.6))
		Models.part(root, Models.box(Vector3(1.2, 2.1, 0.12) * m), Vector3(0, 1.05, 2.82) * m, Models.material(door, 0.8))
		Models.part(root, Models.box(Vector3(2.2, 0.12, 1.0) * m), Vector3(0, 2.5, 3.2) * m, Models.material(wall.darkened(0.35), 0.9))
		Models.part(root, Models.box(Vector3(2.0, 0.25, 0.8) * m), Vector3(0, 0.12, 3.2) * m, Models.material(Color(0.4, 0.39, 0.35), 0.95))
		Models.part(root, Models.box(Vector3(0.6, 1.5, 0.6) * m), Vector3(5.0, 4.3, -1.2) * m, Models.material(Color(0.36, 0.3, 0.26), 0.9))
	skin(root, m)
	return root
