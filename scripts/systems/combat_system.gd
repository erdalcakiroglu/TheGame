extends RefCounted
## Atış kuralları: menzil, mühimmat ve hedef kontrolü; hasarı kataloğa göre uygular.
## Sonuç Dictionary olarak döner ve `attack_resolved` sinyaliyle duyurulur (UI buna bakar).
## NOT (0.0.6): isabet henüz her zaman başarılı. İsabet şansı ve seed'li rastgelelik 0.0.7'de gelecek.

signal attack_resolved(result: Dictionary)

var _catalog: RefCounted


func _init(catalog: RefCounted) -> void:
	_catalog = catalog


## Seçili mühimmatla hedefe atış dener. result["ok"] false ise result["reason"] nedenini verir.
func request_attack(aircraft: Node2D, target: Node2D) -> Dictionary:
	var munition_id: String = aircraft.selected_munition_id
	var result := {
		"ok": false, "reason": "", "munition_id": munition_id,
		"target_id": target.instance_id, "target_name": target.display_name,
		"damage": 0, "target_hp": target.hp, "target_max_hp": target.max_hp,
		"target_disabled": target.is_disabled, "distance": 0, "range": 0,
	}
	result["distance"] = int(aircraft.position.distance_to(target.position))
	result["range"] = int(aircraft.weapon_range)
	if munition_id == "":
		return _finish(result, "no_munition_selected")
	if aircraft.get_ammo(munition_id) <= 0:
		return _finish(result, "no_ammo")
	if target.is_disabled:
		return _finish(result, "target_disabled")
	if aircraft.position.distance_to(target.position) > aircraft.weapon_range:
		return _finish(result, "out_of_range")
	var damage := int(_catalog.get_munition(munition_id)["game_stats"]["damage"])
	aircraft.consume_ammo(munition_id)
	target.apply_damage(damage)  # 0.0.7: isabet şansı burada devreye girecek
	result["ok"] = true
	result["damage"] = damage
	result["target_hp"] = target.hp
	result["target_disabled"] = target.is_disabled
	attack_resolved.emit(result)
	return result


func _finish(result: Dictionary, reason: String) -> Dictionary:
	result["reason"] = reason
	attack_resolved.emit(result)
	return result
