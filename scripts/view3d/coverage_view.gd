extends Node3D
## Görüş örtüsü: tespit edilmiş, açık savunmaların seçili kademede aracı görebileceği yerler (kırmızı).
## Dağın gölgesi boş kalır. Yalnızca görünümdür; C tuşu açıp kapatır.

const STEP := 18.0
const CELLS_ACROSS := 34.0   # uzun menzilde kare büyür
const QUICK_REACH := 360.0   # buna kadar örtü tek karede hesaplanır
const COLUMNS_PER_FRAME := 2   # daha uzun menzilde hesap karelere yayılır (takılma olmaz)
const REFRESH_DISTANCE := 20.0   # devriyedeki savunma bu kadar yer değiştirince yeniden hesaplanır
const COLOR := Color(1.0, 0.12, 0.08, 0.025)   # saydamlık view3d.json › coverage_alpha ile ezilir

var mesh_layers := 1   # örtü ağlarının görünürlük katmanı (hedef penceresinde çizilmez, KURALLAR §66)
var enabled := true

var _defenses: Array
var _sight: RefCounted       # SightRules
var _terrain: RefCounted
var _altitude: RefCounted
var _heights: Array = []     # kademe yükseklikleri
var _meters: Array = []      # kademelerin gösterge yüksekliği (savunma tavanı için)
var _clearance := 28.0
var _shown := {}             # instance_id -> {node, level, at, cells}
var _material: Material
var _job := {}               # süren hesap: {id, level, at, reach, step, column, cells}


## material: örtünün malzemesi (hedef çevresinde saydamlaşan, §66); verilmezse düz yarı saydam.
func setup(defenses: Array, sight: RefCounted, terrain: RefCounted, altitude: RefCounted, settings: Dictionary,
		material: Material = null) -> void:
	_defenses = defenses
	_sight = sight
	_terrain = terrain
	_altitude = altitude
	_read_levels(settings)
	_clearance = float(settings["terrain_clearance"])
	if material != null:
		_material = material
		return
	var plain := StandardMaterial3D.new()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	plain.albedo_color = COLOR
	_material = plain


## Uçak değişince kademe yükseklikleri değişir: örtü yeniden hesaplanır.
func set_levels(settings: Dictionary) -> void:
	_read_levels(settings)
	_job = {}
	for entry in _shown.values():
		entry["level"] = -1


func _read_levels(settings: Dictionary) -> void:
	_heights.clear()
	_meters.clear()
	for level in settings["altitudes"]:
		_heights.append(float(level["height"]))
		_meters.append(float(level["meters"]))


## Kare başına en çok bir savunma yeniden hesaplanır: takılma olmaz.
func update() -> void:
	var budget := 1
	for defense in _defenses:
		var id: String = defense.instance_id
		var active: bool = enabled and defense.visible and not defense.is_disabled and not defense.is_dormant
		if not _shown.has(id):
			var node := MeshInstance3D.new()
			node.layers = mesh_layers
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.material_override = _material
			add_child(node)
			_shown[id] = {"node": node, "level": -1, "at": Vector2.INF, "cells": 0, "reach": -1.0}
		var entry: Dictionary = _shown[id]
		entry["node"].visible = active
		if not active:
			if _job.get("id", "") == id:
				_job = {}
			continue
		var moved: bool = (entry["at"] as Vector2).distance_to(defense.position) > REFRESH_DISTANCE
		# Aynı kademede de sensör hasarı ve dış yükün değişmesi örtüyü etkiler.
		var reach: float = _sight.effective_range(defense, defense.weapon_range, _meters[_altitude.level])
		var stale: bool = entry["level"] != _altitude.level or moved or not is_equal_approx(entry["reach"], reach)
		var running: bool = _job.get("id", "") == id
		if budget > 0 and (running or (_job.is_empty() and stale)):
			_advance_job(entry, defense, reach)
			budget -= 1


func cell_count(instance_id: String) -> int:
	return int(_shown[instance_id]["cells"]) if _shown.has(instance_id) and _shown[instance_id]["node"].visible else 0


## Hesabın bir parçasını yapar; bitince ağı yeniler. Süren hesap sırasında eski örtü görünür kalır.
func _advance_job(entry: Dictionary, defense: Node2D, reach: float) -> void:
	if _job.is_empty() or _job["level"] != _altitude.level or not is_equal_approx(_job["reach"], reach):
		_job = {"id": defense.instance_id, "level": _altitude.level, "at": defense.position, "reach": reach,
			"step": maxf(STEP, reach / CELLS_ACROSS), "column": 0, "cells": []}
	var count := -1 if float(_job["reach"]) <= QUICK_REACH else COLUMNS_PER_FRAME
	var done := true
	if float(_job["reach"]) > 0.0:
		(_job["cells"] as Array).append_array(_sight.visible_cells(_job["at"], _job["reach"], _heights[_job["level"]],
			_clearance, _job["step"], _job["column"], count))
		_job["column"] += count
		done = count < 0 or float(_job["column"]) * float(_job["step"]) >= float(_job["reach"]) * 2.0
	if not done:
		return
	var cells: Array = _job["cells"]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rect in cells:
		var corners: Array = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for i in [0, 1, 2, 0, 2, 3]:
			var point: Vector2 = corners[i]
			surface.add_vertex(Vector3(point.x, _terrain.get_surface(point) + 3.0, point.y))
	entry["node"].mesh = surface.commit() if not cells.is_empty() else null
	entry["level"] = _job["level"]
	entry["at"] = _job["at"]
	entry["reach"] = _job["reach"]
	entry["cells"] = cells.size()
	_job = {}
