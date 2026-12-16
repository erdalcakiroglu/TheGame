extends RefCounted
## Tesis yerleri (KURALLAR §90): hedeflerin, savunmaların ve bataryaların altındaki arazi tesviye edilir. Arazi modeli
## (terrain_model.gd) bu listeyi `map_data.level_sites` olarak okur. Yalnız `view3d.json › maps › <harita> › level_sites`
## açıksa çalışır; eski haritaların arazisi değişmez.

const ON_WATER := ["naval", "bridge", "ship", "convoy"]   # zemini kendisi kuranlar ve hareketliler


## Pusula açısı (0 kuzey, 90 doğu) → harita düzleminde birim yön (pist yönüyle aynı kural).
static func facing(degrees: float) -> Vector2:
	return Vector2.UP.rotated(deg_to_rad(degrees))


static func is_enabled(settings: Dictionary, map_id: String) -> bool:
	return bool((settings.get("maps", {}) as Dictionary).get(map_id, {}).get("level_sites", false))


## Her öğe: {center, dir (birim yön), half (yan, boyuna yarı ölçü), blend (geçiş payı), back (arkadaki geçiş payı),
## level_at (isteğe bağlı: düzeyin ölçüldüğü nokta, yoksa center)}.
static func level_sites(mission: Dictionary, catalog: RefCounted, settings: Dictionary) -> Array:
	var rules: Dictionary = settings["site_leveling"]
	var blend := float(rules["blend"])
	var sites: Array = []
	for spawn in mission.get("object_spawns", []):
		var visual: Dictionary = catalog.get_ground_target(str(spawn["target_id"]))["visual"]
		var shape := str(visual["shape"])
		var size := float(visual["size"])
		if ON_WATER.has(shape):
			continue
		var at := Vector2(spawn["position"][0], spawn["position"][1])
		if shape == "tunnel":
			# Ağzın önündeki avlu tesviye edilir; modelin kaya kabuğunun altı da avlu düzeyine kesilir (arazi ağı seyrek
			# olduğundan yamaç kapının içinden geçmesin). Kesiği modelin kendi kayası örter.
			var yard: Dictionary = rules["tunnel_yard"]
			var out := facing(float(spawn.get("facing_deg", 0.0)))
			var cut := float(yard["back_cut"])
			sites.append({"center": at + out * (float(yard["depth"]) - cut) / 2.0, "dir": out,
				"half": Vector2(float(yard["width"]), float(yard["depth"]) + cut) / 2.0, "blend": blend, "back": float(yard["back_blend"]),
				"level_at": at + out * float(yard["depth"]) / 2.0})
		else:
			sites.append(_site(at, Vector2.DOWN, Vector2(size, size * 0.85) * float(rules["pad_margin"]), blend))
	for spawn in mission.get("air_defense_spawns", []):
		if spawn.has("patrol"):
			continue
		var size := float(catalog.get_air_defense(str(spawn["defense_id"]))["visual"]["size"])
		sites.append(_site(Vector2(spawn["position"][0], spawn["position"][1]), Vector2.DOWN, Vector2(size, size), blend))
	for item in mission.get("scenery", []):
		var half: Array = settings["scenery"][str(item["kind"])]["half"]
		sites.append(_site(Vector2(item["position"][0], item["position"][1]), facing(float(item["facing_deg"])),
			Vector2(half[0], half[1]), blend))
	return sites


static func _site(at: Vector2, dir: Vector2, half: Vector2, blend: float) -> Dictionary:
	return {"center": at, "dir": dir, "half": half, "blend": blend, "back": blend}


## Noktadaki tesviye payı: 1 sahanın içinde, 0 geçiş payının dışında.
static func weight(site: Dictionary, point: Vector2) -> float:
	var offset: Vector2 = point - site["center"]
	var dir: Vector2 = site["dir"]
	var half: Vector2 = site["half"]
	var along := offset.dot(dir)
	var out := Vector2(maxf(0.0, absf(offset.dot(dir.orthogonal())) - half.x) / float(site["blend"]),
		maxf(0.0, absf(along) - half.y) / float(site["blend"] if along > 0.0 else site["back"]))
	return 1.0 - smoothstep(0.0, 1.0, out.length())
