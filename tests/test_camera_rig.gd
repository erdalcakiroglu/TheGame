extends SceneTree
## Takip kamerası: yüksekte sarp arazinin üstünde uçak ekranda sarsılmaz (kullanıcı hatası, 18 Aralık 2026:
## "yüksek irtifada uçak ileri geri hareket ediyor gibi görünüyor"). Kamera ilerideki yere bakar; o yerin
## yüksekliği yumuşatılmazsa bakış her karede inip çıkar.

const CameraRig := preload("res://scripts/view3d/camera_rig.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")

var _total := 0
var _failed := 0


## Girit'teki gibi sarp: geniş sırtlar ve 30 m'lik (3 birim) hücrelerde ölçülmüş yükseklik pürüzü (1 birim = 10 m).
class RuggedTerrain:
	extends RefCounted
	func get_surface(point: Vector2) -> float:
		var cell := point / 3.0
		var base := cell.floor()
		var f := cell - base
		var rough := lerpf(lerpf(_bump(base), _bump(base + Vector2(1, 0)), f.x),
			lerpf(_bump(base + Vector2(0, 1)), _bump(base + Vector2(1, 1)), f.x), f.y)
		return maxf(0.0, 80.0 + 45.0 * sin(point.x * 0.031 + 0.7) * cos(point.y * 0.017) + rough)

	func _bump(at: Vector2) -> float:
		return 12.0 * (fposmod(sin(at.x * 12.9898 + at.y * 78.233) * 43758.5453, 1.0) - 0.5)


class FakeAircraft:
	extends Node2D
	var is_disabled := false
	func get_forward() -> Vector2:
		return Vector2.UP.rotated(rotation)


func _init() -> void:
	await process_frame   # düğümler ağaca girsin
	preload("res://scripts/core/input_setup.gd").register_actions()
	var settings := ViewSettings.read()
	_check("görünüm ayarları okunur", not settings.is_empty(), [])
	var plane := FakeAircraft.new()
	root.add_child(plane)
	var view := Node3D.new()
	root.add_child(view)
	var rig: Node3D = CameraRig.new()
	root.add_child(rig)
	rig.set_process(false)
	var terrain := RuggedTerrain.new()
	var altitude := 450.0   # en yüksek kademeye yakın, deniz seviyesinden (4,5 km)
	plane.position = Vector2(0, 0)
	view.position = Vector3(0, altitude, 0)
	rig.setup(plane, view, terrain, settings["chase_camera"])
	var dt := 1.0 / 60.0
	var speed := 12.0   # birim/sn (yaklaşık 430 km/sa: 2x hızda TB2)
	var jitter := 0.0
	var worst := 0.0
	var points: Array[Vector2] = []
	for frame in 900:
		plane.position += plane.get_forward() * speed * dt
		view.position = Vector3(plane.position.x, altitude, plane.position.y)
		rig._process(dt)
		points.append(rig.camera.unproject_position(view.position))
		if points.size() >= 3 and frame > 120:   # ilk iki saniye kamera yüksekliğe yerleşir
			var bend: Vector2 = points[-1] - points[-2] * 2.0 + points[-3]
			jitter += bend.length_squared()
			worst = maxf(worst, bend.length())
	var rms := sqrt(jitter / (points.size() - 123))
	_check("yüksekte sarp arazide uçak ekranda sarsılmaz (kare başına ivme < 0,2 px)", rms < 0.2 and worst < 0.6,
		[rms, worst])
	print("sarsıntı rms %.3f px, en kötü %.2f px" % [rms, worst])
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(name: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if ok:
		print("PASS  ", name)
	else:
		_failed += 1
		print("FAIL  ", name, "  ", detail)
