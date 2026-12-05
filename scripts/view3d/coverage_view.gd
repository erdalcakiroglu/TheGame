extends Node3D
## Görüş örtüsü: tespit edilmiş, açık savunmaların seçili kademede aracı görebileceği yerler (kırmızı).
## Dağın gölgesi boş kalır. Yalnızca görünümdür; C tuşu açıp kapatır.

const STEP := 18.0
const REFRESH_DISTANCE := 20.0   # devriyedeki savunma bu kadar yer değiştirince yeniden hesaplanır
const COLOR := Color(1.0, 0.12, 0.08, 0.16)

var enabled := true

var _defenses: Array
var _sight: RefCounted       # SightRules
var _terrain: RefCounted
var _altitude: RefCounted
var _heights: Array = []     # kademe yükseklikleri
var _clearance := 28.0
var _shown := {}             # instance_id -> {node, level, at, cells}
var _material := StandardMaterial3D.new()


func setup(defenses: Array, sight: RefCounted, terrain: RefCounted, altitude: RefCounted, settings: Dictionary) -> void:
	_defenses = defenses
	_sight = sight
	_terrain = terrain
	_altitude = altitude
	for level in settings["altitudes"]:
		_heights.append(float(level["height"]))
	_clearance = float(settings["terrain_clearance"])
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = COLOR


## Uçak değişince kademe yükseklikleri değişir: örtü yeniden hesaplanır.
func set_levels(settings: Dictionary) -> void:
	_heights.clear()
	for level in settings["altitudes"]:
		_heights.append(float(level["height"]))
	for entry in _shown.values():
		entry["level"] = -1


## Kare başına en çok bir savunma yeniden hesaplanır: takılma olmaz.
func update() -> void:
	var budget := 1
	for defense in _defenses:
		var id: String = defense.instance_id
		var active: bool = enabled and defense.visible and not defense.is_disabled and not defense.is_dormant
		if not _shown.has(id):
			var node := MeshInstance3D.new()
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.material_override = _material
			add_child(node)
			_shown[id] = {"node": node, "level": -1, "at": Vector2.INF, "cells": 0}
		var entry: Dictionary = _shown[id]
		entry["node"].visible = active
		if active and budget > 0 and (entry["level"] != _altitude.level
				or (entry["at"] as Vector2).distance_to(defense.position) > REFRESH_DISTANCE):
			_build(entry, defense)
			budget -= 1


func cell_count(instance_id: String) -> int:
	return int(_shown[instance_id]["cells"]) if _shown.has(instance_id) and _shown[instance_id]["node"].visible else 0


func _build(entry: Dictionary, defense: Node2D) -> void:
	var cells: Array = _sight.visible_cells(defense.position, defense.weapon_range, _heights[_altitude.level], _clearance, STEP)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rect in cells:
		var corners: Array = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for i in [0, 1, 2, 0, 2, 3]:
			var point: Vector2 = corners[i]
			surface.add_vertex(Vector3(point.x, _terrain.get_surface(point) + 3.0, point.y))
	entry["node"].mesh = surface.commit() if not cells.is_empty() else null
	entry["level"] = _altitude.level
	entry["at"] = defense.position
	entry["cells"] = cells.size()
