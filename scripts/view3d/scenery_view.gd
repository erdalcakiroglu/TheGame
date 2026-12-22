extends Node3D
## Tank ve topçu bataryaları, piyade mevzileri (KURALLAR §93, §161). `target_id` verilmemiş birlik yalnızca görüntüdür;
## verilmişse araçları hedef parçasıdır (§162) ve hasarı `base_part_view.gd` gösterir. Hiçbiri ateş etmez.
## Yerleşim data/missions.json › worlds › scenery, dizilişleri data/view3d.json › scenery içindedir. Sis altındaki batarya
## görünmez.

const UnitMeshes := preload("res://scripts/view3d/unit_meshes.gd")
const SitePlan := preload("res://scripts/view3d/site_plan.gd")
const SoldierGroup := preload("res://scripts/view3d/soldier_group.gd")

const TARGET_MESHES := ["tank", "howitzer", "armored"]   # hedef olan birlikte tek tek vurulan araçlar (§162)

var batteries: Array = []   # {id, kind, position: Vector2, node: Node3D, units: araç sayısı, target: GroundObject ya da null}
var parts := {}             # hedef olan birlik kimliği → [MeshInstance3D] (araçlar, vurulma sırasıyla)


## unit: metre başına birim (model_scale).
## soldier_settings: view3d.json › soldiers; piyade mevzisinde (`soldiers` sayısı verilmiş tür) devriye gezen askerler (§161).
func build(items: Array, terrain: RefCounted, settings: Dictionary, unit: float, heat: Material = null,
		soldier_settings: Dictionary = {}) -> void:
	for item in items:
		var layout: Dictionary = settings[str(item["kind"])]
		var at := Vector2(item["position"][0], item["position"][1])
		var forward := SitePlan.facing(float(item["facing_deg"]))
		var right := Vector2(-forward.y, forward.x)
		var holder := Node3D.new()
		holder.name = str(item["id"])
		holder.position = Vector3(at.x, 0.0, at.y)
		add_child(holder)
		var groups := {}   # ağ → [Transform3D]
		var names := {}
		for spec in layout["units"]:
			var offset := Vector2(spec["at"][0], spec["at"][1]) * unit   # sağa, öne (metre)
			var point := right * offset.x + forward * offset.y
			var yaw := atan2(-forward.x, -forward.y) - deg_to_rad(float(spec.get("yaw_deg", 0.0)))
			var mesh := UnitMeshes.mesh(str(spec["mesh"]), deg_to_rad(float(spec.get("gun_deg", 0.0))), deg_to_rad(float(spec.get("turret_deg", 0.0))))
			if mesh == null:
				continue
			if item.has("target_id") and TARGET_MESHES.has(str(spec["mesh"])):   # hedef parçası: kendi düğümü olur
				var vehicle := MeshInstance3D.new()
				vehicle.mesh = mesh
				vehicle.transform = _on_ground(terrain, at + point, yaw, Vector3(point.x, 0, point.y))
				vehicle.material_overlay = heat
				vehicle.visibility_range_end = float(settings["draw_distance"])
				holder.add_child(vehicle)
				if not parts.has(str(item["id"])):
					parts[str(item["id"])] = []
				parts[str(item["id"])].append(vehicle)
				continue
			if not groups.has(mesh):
				groups[mesh] = []
				names[mesh] = spec["mesh"]
			groups[mesh].append(_on_ground(terrain, at + point, yaw, Vector3(point.x, 0, point.y)))
		for mesh in groups:
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = mesh
			multi.instance_count = groups[mesh].size()
			for i in groups[mesh].size():
				multi.set_instance_transform(i, groups[mesh][i])
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = multi
			if not ["berm", "net", "crates"].has(str(names[mesh])):   # termal görüntüde yalnız araçlar sıcaktır
				instance.material_overlay = heat
			instance.visibility_range_end = float(settings["draw_distance"])
			holder.add_child(instance)
		var soldiers: Node3D = null
		if int(layout.get("soldiers", 0)) > 0 and not soldier_settings.is_empty():
			soldiers = SoldierGroup.new()
			holder.add_child(soldiers)
			soldiers.setup(terrain, float(layout["soldier_ring"]), int(layout["soldiers"]), soldier_settings, unit)
		batteries.append({"id": str(item["id"]), "kind": str(item["kind"]), "position": at, "node": holder, "soldiers": soldiers, "target": null,
			"units": layout["units"].filter(func(u): return ["tank", "howitzer"].has(u["mesh"])).size()})


## Araç bulunduğu yerin eğimine yatar.
static func _on_ground(terrain: RefCounted, at: Vector2, yaw: float, local: Vector3) -> Transform3D:
	const REACH := 7.0
	var h: float = terrain.get_surface(at)
	var dx: float = terrain.get_surface(at + Vector2(REACH, 0)) - terrain.get_surface(at - Vector2(REACH, 0))
	var dz: float = terrain.get_surface(at + Vector2(0, REACH)) - terrain.get_surface(at - Vector2(0, REACH))
	var up := Vector3(-dx, REACH * 2.0, -dz).normalized()
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := forward.cross(up).normalized()
	return Transform3D(Basis(right, up, right.cross(up)), Vector3(local.x, h, local.z))


func update(is_revealed: Callable, game_delta := 0.0) -> void:
	for battery in batteries:
		var target: Node2D = battery["target"]
		battery["node"].visible = is_revealed.call(battery["position"]) or (target != null and target.visible)
		if battery["soldiers"] != null:
			battery["soldiers"].visible = target == null or target.hp > 0   # imha edilen mevzide asker kalmaz
			if battery["node"].visible and battery["soldiers"].visible:
				battery["soldiers"].update(game_delta)


## Hedef olan birliği oyun nesnesine bağlar; araç düğümlerini döndürür (yoksa boş).
func bind_target(id: String, target: Node2D) -> Array:
	for battery in batteries:
		if battery["id"] == id:
			battery["target"] = target
	return parts.get(id, [])
