extends SceneTree
## Ortak hasar görüntüsü (KURALLAR §205): yazı, yangın şiddeti ve boyutu, yanık renk, araç enkazı tek kuraldan gelir.

const UnitDamage := preload("res://scripts/view3d/unit_damage.gd")
const GroundTargetView := preload("res://scripts/view3d/ground_target_view.gd")
const BasePartView := preload("res://scripts/view3d/base_part_view.gd")
const DefenseView := preload("res://scripts/view3d/defense_view.gd")
const ShipTargetView := preload("res://scripts/view3d/ship_target_view.gd")

var _total := 0
var _failed := 0


class FakeTarget extends Node2D:
	var instance_id := "t1"
	var display_name := "Depo"
	var max_hp := 100
	var state_id := "destroyed"


class FakeEffects extends Node3D:
	var calls: Array = []
	func set_smoke(key: String, at: Vector3, level: int, size := 1.0, _lasting := 1.0) -> void:
		calls.append([key, at, level, size])
	func fire_scale_for(world_size: float, _a := "", _b := "") -> float:
		return world_size / 10.0


func _init() -> void:
	var target := FakeTarget.new()
	var effects := FakeEffects.new()
	var label := Label3D.new()
	UnitDamage.caption(label, target, 40)
	_check("sağ hedefin yazısı ad ve can", label.text == "Depo 40/100" and label.modulate == Color.WHITE, label.text)
	UnitDamage.caption(label, target, 0)
	_check("imha edilen hedefin yazısı çarpı ve renk", label.text.begins_with("✕ Depo") and label.modulate == UnitDamage.DESTROYED_TINT, label.text)
	_check("yangın şiddeti: her isabette en az duman, hasarla artar",
		[0, 1, 2, 3, 4].map(UnitDamage.fire_level) == [1, 1, 1, 2, 3], [0, 1, 2, 3, 4].map(UnitDamage.fire_level))
	UnitDamage.burn(effects, target, 100, 0, Vector3.ZERO, 50.0)
	_check("canı tam hedef yanmaz", effects.calls.is_empty(), effects.calls)
	UnitDamage.burn(effects, target, 60, 3, Vector3(1, 2, 3), 50.0)
	_check("hasarlı hedef: konum, şiddet ve ekrandaki boydan türeyen yangın boyutu birlikte verilir",
		effects.calls == [["t1", Vector3(1, 2, 3), 2, 5.0]], effects.calls)
	var node := Node3D.new()
	UnitDamage.wreck_vehicle(node)
	_check("yanan araç çöker ve yana yatar", is_equal_approx(node.scale.y, UnitDamage.WRECK_SQUASH)
		and absf(absf(node.rotation.z) - UnitDamage.WRECK_ROLL) < 0.001, [node.scale, node.rotation])
	var mesh := MeshInstance3D.new()
	UnitDamage.char_meshes([mesh])
	_check("yanık renk tek tanımdan", (mesh.material_override as StandardMaterial3D).albedo_color.is_equal_approx(UnitDamage.BURNT), [])
	# Dört görünüm sınıfı da aynı bileşeni ve aynı yangın noktası arayüzünü kullanır.
	var classes := [GroundTargetView, BasePartView, DefenseView, ShipTargetView]
	_check("bütün hedef görünümleri ortak yangın noktası arayüzünü taşır", classes.all(func(c): return c.new().has_method("get_fire_point")), [])
	var sources := ["ground_target_view", "base_part_view", "defense_view", "ship_target_view"].map(
		func(n): return FileAccess.get_file_as_string("res://scripts/view3d/%s.gd" % n))
	_check("görünümlerde doğrudan yangın çağrısı kalmadı (gemi kendi çok noktalı yangını dışında)",
		sources[0].count("set_smoke(") == 0 and sources[1].count("set_smoke(") == 0 and sources[2].count("set_smoke(") == 0
		and sources[3].count("set_smoke(") == 1, sources.map(func(s): return s.count("set_smoke(")))
	node.free()
	mesh.free()
	label.free()
	target.free()
	effects.free()
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
