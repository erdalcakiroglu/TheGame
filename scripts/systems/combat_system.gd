extends RefCounted
## Atış kuralları: menzil, mühimmat ve hedef kontrolü; isabet zarı; hasarı kataloğa göre uygular.
## İsabet şansı = mühimmat temel şansı + hava değiştiricisi (KURALLAR §4), 0–100 arasına sıkıştırılır.
## Zar yalnızca atış geçerliyse atılır ve RandomService'ten gelir (aynı seed = aynı sonuç).
## Sonuç Dictionary olarak döner ve `attack_resolved` sinyaliyle duyurulur (UI ve olay kaydı buna bakar).

signal attack_resolved(result: Dictionary)

## Hava durumu isabet değiştiricisi (yüzde puanı). Açık hava = 0. Hava seçenekleri 0.0.9'da gelecek.
var hit_modifier := 0.0
## 3D görevde SightRules: hedefe görüş hattı yoksa atış reddedilir (KURALLAR §42).
var sight: RefCounted = null

var _catalog: RefCounted
var _random: RefCounted
var _clock: RefCounted   # GameClock; null ise duraklatma denetlenmez


func _init(catalog: RefCounted, random_service: RefCounted, clock: RefCounted = null) -> void:
	_clock = clock
	_catalog = catalog
	_random = random_service


## Seçili mühimmatla hedefe atış dener. result["ok"]: atış yapıldı mı; result["hit"]: isabet oldu mu.
## ok false ise result["reason"] nedenini verir.
func request_attack(aircraft: Node2D, target: Node2D) -> Dictionary:
	var munition_id: String = aircraft.selected_munition_id
	var result := {
		"ok": false, "hit": false, "reason": "", "munition_id": munition_id,
		"target_id": target.instance_id, "target_name": target.display_name,
		"damage": 0, "hit_chance": 0.0, "roll": -1.0,
		"target_hp": target.hp, "target_max_hp": target.max_hp, "target_disabled": target.is_disabled,
		"distance": int(aircraft.position.distance_to(target.position)), "range": 0,
	}
	if aircraft.is_disabled:
		return _reject(result, "aircraft_disabled")
	if aircraft.state == aircraft.State.SERVICING:
		return _reject(result, "servicing")
	if _clock != null and _clock.is_paused():
		return _reject(result, "paused")
	if munition_id == "":
		return _reject(result, "no_munition_selected")
	if aircraft.get_ammo(munition_id) <= 0:
		return _reject(result, "no_ammo")
	if target.is_disabled:
		return _reject(result, "target_disabled")
	var stats: Dictionary = _catalog.get_munition(munition_id)["game_stats"]
	result["range"] = int(stats["range"])
	if aircraft.position.distance_to(target.position) > float(stats["range"]):
		return _reject(result, "out_of_range")
	if sight != null and not sight.can_attack(target):
		return _reject(result, "no_line_of_sight")
	var chance := clampf(float(stats["base_hit_chance"]) + hit_modifier, 0.0, 100.0)
	var roll: float = _random.roll_percent()
	aircraft.consume_ammo(munition_id)
	result["ok"] = true
	result["hit_chance"] = chance
	result["roll"] = snappedf(roll, 0.01)
	if roll < chance:
		var damage := int(stats["damage"])
		target.apply_damage(damage)
		result["hit"] = true
		result["damage"] = damage
		result["target_hp"] = target.hp
		result["target_disabled"] = target.is_disabled
	attack_resolved.emit(result)
	return result


func _reject(result: Dictionary, reason: String) -> Dictionary:
	result["reason"] = reason
	attack_resolved.emit(result)
	return result
