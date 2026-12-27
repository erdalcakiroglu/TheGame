extends RefCounted
## Araçların ortak hasar görüntüsü (KURALLAR §205): hedef yazısı, yangın ve duman, yanık renk, araç enkazı.
## Bütün hedef görünümleri (genel hedef, hava savunması, konvoy, üs parçası, gemi) bu kuralları kullanır: bir aracın
## hasar görüntüsü görünüm sınıfına, yerleştirildiği listeye ya da haritaya göre değişmez. Yalnız görüntüdür.

const Texts := preload("res://scripts/core/texts.gd")
const Models := preload("res://scripts/view3d/models.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")

const BURNT := Color("2b2826")               # yanmış gövde rengi
const DESTROYED_TINT := Color(1.0, 0.55, 0.45)   # imha edilmiş hedefin yazısı
const WRECK_ROLL := 0.14      # rad: yanan aracın yana yatması
const WRECK_SQUASH := 0.85    # çöken süspansiyon: yükseklik katsayısı


## Hedef yazısı: sağken ad ve can, imha edilince çarpı, ad ve hasar durumu.
static func caption(label: Label3D, target: Node2D, hp: int) -> void:
	if hp <= 0:
		label.text = "✕ %s · %s" % [target.display_name, Texts.t("damage." + target.state_id)]
		label.modulate = DESTROYED_TINT
	else:
		label.text = "%s %d/%d" % [target.display_name, hp, target.max_hp]
		label.modulate = Color.WHITE


## Hasar durumuna göre yangın şiddeti (1 duman, 2 alev, 3 büyük alev): her isabette en az duman (§189).
static func fire_level(state_index: int) -> int:
	return maxi(state_index - 1, 1)


## Hasarlı hedefin yangını ve dumanı. at: efekt katmanının koordinatında yangın noktası (görünümün `get_fire_point`).
## Boyut hedefin ekrandaki boyundan türer; canı tam hedefte bir şey yapmaz.
static func burn(effects: Node3D, target: Node2D, hp: int, state_index: int, at: Vector3, view_size: float) -> void:
	if effects == null or hp >= int(target.max_hp):
		return
	effects.set_smoke(target.instance_id, at, fire_level(state_index), effects.fire_scale_for(view_size))


## Parçaları yanık renge boyar.
static func char_meshes(meshes: Array) -> void:
	var burnt := Models.material(BURNT, 1.0)
	for mesh: MeshInstance3D in meshes:
		mesh.material_override = burnt


## Kademeli yanık (§207): hasar durumu ilerledikçe aracın boyası kararır (yer aracı malzemesinin `wear` payı; kod
## çizimi savunma modelleriyle aynı tablo). Malzeme araca özel kopyalanır: aynı ağı paylaşan öbür araçlar etkilenmez.
## Durum 0'da (onarılmış ya da hiç vurulmamış) kopyalar kaldırılır.
static func wear_meshes(meshes: Array, state_index: int) -> void:
	var wear: float = TargetModels.WEAR[clampi(state_index, 0, TargetModels.WEAR.size() - 1)]
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface) as ShaderMaterial
			if source == null or source.shader != TargetModels.KIT:
				continue
			if state_index <= 0:
				mesh.set_surface_override_material(surface, null)
				continue
			var own := mesh.get_surface_override_material(surface) as ShaderMaterial
			if own == null:
				own = source.duplicate()
				mesh.set_surface_override_material(surface, own)
			own.set_shader_parameter("wear", wear)


## Yanan araç: süspansiyonu çöker, yana yatar.
static func wreck_vehicle(node: Node3D) -> void:
	node.rotate_object_local(Vector3.FORWARD, WRECK_ROLL)
	node.scale.y *= WRECK_SQUASH
