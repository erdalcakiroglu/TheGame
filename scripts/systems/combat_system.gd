extends RefCounted
## Atış kuralları: menzil, mühimmat ve hedef kontrolü; isabet zarı; hasarı kataloğa göre uygular.
## İsabet şansı = mühimmat temel şansı + hava değiştiricisi (KURALLAR §4), 0–100 arasına sıkıştırılır.
## Zar yalnızca atış geçerliyse atılır ve RandomService'ten gelir (aynı seed = aynı sonuç).
## Sonuç Dictionary olarak döner ve `attack_resolved` sinyaliyle duyurulur (UI ve olay kaydı buna bakar).

signal attack_resolved(result: Dictionary)
const ReleaseEnvelope := preload("res://scripts/systems/release_envelope.gd")
## Mühimmat ayrıldı; hasar ve `attack_resolved` varışta gelir (uçuş süresi yoksa hemen).
signal attack_launched(result: Dictionary)

## Görev sahnesinde açılır: mühimmat `speed` birim/sn ile uçar, süre `tick` ile oyun zamanında işler.
var timed_flight := false
var _in_flight: Array = []   # {left, result, target, damage}

## Hava durumu isabet değiştiricisi (yüzde puanı). Açık hava = 0. Hava seçenekleri 0.0.9'da gelecek.
var hit_modifier := 0.0
## 3D görevde SightRules: hedefe görüş hattı yoksa atış reddedilir (KURALLAR §42).
var sight: RefCounted = null
## Gerçek ölçekli haritada mühimmat menzillerini çevirir (KURALLAR §116); geçersizse menziller katalogdaki gibidir.
var range_convert := Callable()
## Bırakma zarfı (KURALLAR §122): gerçek ölçekli 3D görevde doldurulur; yoksa §52 ve §53 geçerlidir.
var unit_m := 0.0
var release_rules: Dictionary = {}
var height_above := Callable()   # func(target) -> uçağın hedeften yüksekliği (m)

var _catalog: RefCounted
var _random: RefCounted
var _clock: RefCounted   # GameClock; null ise duraklatma denetlenmez


## Savunmaya gelen isabetin parçasını seçen zar akışı (oyuncunun isabet zarlarını etkilemez).
var part_random: RefCounted = null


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
	if munition_id != "":
		result["range"] = int(get_reach(munition_id, target))
		result["camera_range"] = int(sight.designation_reach()) if sight != null else 0
		result["min_range"] = int(min_range(munition_id))
	var reason := block_reason(aircraft, target)
	if reason != "":
		return _reject(result, reason)
	var stats: Dictionary = _catalog.get_munition(munition_id)["game_stats"]
	var distance: float = aircraft.position.distance_to(target.position)
	var chance := clampf(float(stats["base_hit_chance"]) + hit_modifier - _hit_penalty(target), 0.0, 100.0)
	var roll: float = _random.roll_percent()
	aircraft.consume_ammo(munition_id)
	result["ok"] = true
	result["hit_chance"] = chance
	result["roll"] = snappedf(roll, 0.01)
	result["hit"] = roll < chance   # zar atış anında atılır: aynı seed aynı sonucu verir
	result["flight_seconds"] = _flight_seconds(munition_id, target, distance) if timed_flight else 0.0
	result["guidance"] = str(stats.get("guidance", "laser"))
	var shot := {"left": float(result["flight_seconds"]), "result": result, "target": target, "damage": int(stats["damage"])}
	attack_launched.emit(result)
	if shot["left"] <= 0.0:
		_arrive(shot)
	else:
		_in_flight.append(shot)
	return result


## Mühimmatın şu anki yükseklikte atılabildiği azami uzaklık (KURALLAR §52). Kamera teması gereken atışta
## (lazer güdüm; `target` verilmişse hareketli hedef) kameranın işaretleme menzilini aşamaz (§76).
func get_reach(munition_id: String, target: Node2D = null) -> float:
	var reach := _weapon_reach(munition_id, target)
	if needs_contact(munition_id, target):
		reach = minf(reach, float(sight.designation_reach()))
	return reach


## Atış için uçağın kamerası hedefi o an görmeli mi (KURALLAR §76): lazer güdümlü mühimmat hedefi işaretler;
## hareketli hedefin eski koordinatına GPS ile atılmaz. Görüş kuralı yoksa (2D testler) aranmaz.
func needs_contact(munition_id: String, target: Node2D = null) -> bool:
	if sight == null:
		return false
	var stats: Dictionary = _catalog.get_munition(munition_id)["game_stats"]
	if str(stats.get("guidance", "laser")) == "laser":
		return true
	# Kendi arayıcısı olan mühimmat (`seeker`, SOM-J) hareketli hedefi son safhada kendisi bulur.
	if bool(stats.get("seeker", false)):
		return false
	return target != null and target.has_method("is_moving") and target.is_moving()


func _weapon_reach(munition_id: String, target: Node2D = null) -> float:
	var stats: Dictionary = _catalog.get_munition(munition_id)["game_stats"]
	var flight := _flight_data(munition_id)
	if not flight.is_empty():
		var max_km := _converted(float(stats["range"])) * unit_m / 1000.0
		return ReleaseEnvelope.reach_km(max_km, flight, float(height_above.call(target)), release_rules) * 1000.0 / unit_m
	return _converted(float(stats["range"])) * (float(sight.weapon_factor()) if sight != null else 1.0)


## Bırakma zarfı geçerliyse mühimmatın uçuş verisi, değilse boş.
func _flight_data(munition_id: String) -> Dictionary:
	if unit_m <= 0.0 or release_rules.is_empty() or not height_above.is_valid():
		return {}
	return _catalog.get_munition(munition_id).get("flight", {})


func _flight_seconds(munition_id: String, target: Node2D, distance: float) -> float:
	var flight := _flight_data(munition_id)
	if flight.is_empty():
		return distance / float(_catalog.get_munition(munition_id)["game_stats"]["speed"])
	return ReleaseEnvelope.seconds(distance * unit_m, float(height_above.call(target)), flight, release_rules)


## Mühimmatın asgari atış uzaklığı (haritanın ölçeğinde).
func min_range(munition_id: String) -> float:
	return _converted(float(_catalog.get_munition(munition_id)["game_stats"].get("min_range", 0.0)))


func _converted(value: float) -> float:
	return float(range_convert.call(value)) if range_convert.is_valid() else value


## Korunaklı hedefin isabet düşüşü (KURALLAR §92): yüzde puanı.
func _hit_penalty(target: Node2D) -> float:
	var protection: Variant = target.get("protection")
	return float(protection["hit_penalty"]) if protection is Dictionary and not protection.is_empty() else 0.0


## Yalnız uzaklık, yön ve görüşle ilgili engel: "", "too_low", "out_of_range", "too_close", "wrong_side", "beyond_camera",
## "no_line_of_sight".
## Seçili mühimmat yoksa "". Hedef bilgisi paneli de bunu okur.
## munition_id verilirse seçili mühimmat yerine o değerlendirilir (otomatik seçim ve hedef çerçevesi, §169).
func range_reason(aircraft: Node2D, target: Node2D, munition_id := "") -> String:
	if munition_id == "":
		munition_id = aircraft.selected_munition_id
	if munition_id == "":
		return ""
	var stats: Dictionary = _catalog.get_munition(munition_id)["game_stats"]
	# Azami menzil yüksekliğe göre değişir; asgari menzil sabittir (KURALLAR §52).
	var distance: float = aircraft.position.distance_to(target.position)
	var reach := _weapon_reach(munition_id, target)
	# Bu yükseklikte menzil asgari uzaklığın altında: hiçbir uzaklıktan atılamaz, tırmanmak gerekir (§122).
	if not _flight_data(munition_id).is_empty() and reach <= min_range(munition_id):
		return "too_low"
	if distance > reach:
		return "out_of_range"
	if distance < min_range(munition_id):
		return "too_close"
	# Dağ deposu yalnız kapısının önünden vurulur; GPS güdümlü mühimmat da kayayı delemez (KURALLAR §92).
	if target.has_method("is_exposed_to") and not target.is_exposed_to(aircraft.position):
		return "wrong_side"
	# Lazer güdüm ve hareketli hedef: kamera menzili ve görüş hattı. GPS güdümlü mühimmat haritalanmış sabit
	# hedefe kamera menzilinin dışından ve arazi arkasından da atılır (§53, §76).
	if needs_contact(munition_id, target):
		if distance > float(sight.designation_reach()):
			return "beyond_camera"
		if not sight.can_attack(target):
			return "no_line_of_sight"
	return ""


## Atış şu an yapılamıyorsa nedeni, yapılabiliyorsa "". Sinyal yaymaz ve mühimmat harcamaz
## (atak dairesinde atışın ne zaman yapılacağını sınamak için).
func block_reason(aircraft: Node2D, target: Node2D) -> String:
	var munition_id: String = aircraft.selected_munition_id
	if aircraft.is_disabled:
		return "aircraft_disabled"
	if aircraft.state == aircraft.State.SERVICING:
		return "servicing"
	if _clock != null and _clock.is_paused():
		return "paused"
	if munition_id == "":
		return "no_munition_selected"
	if aircraft.get_ammo(munition_id) <= 0:
		return "no_ammo"
	if target.is_disabled:
		return "target_disabled"
	return range_reason(aircraft, target)


## Yoldaki mühimmatı oyun zamanıyla ilerletir.
func tick(game_delta: float) -> void:
	if _in_flight.is_empty():
		return
	for shot in _in_flight:
		shot["left"] -= game_delta
	var due := _in_flight.filter(func(s): return s["left"] <= 0.000001)
	_in_flight = _in_flight.filter(func(s): return s["left"] > 0.000001)
	for shot in due:
		_arrive(shot)


func in_flight() -> int:
	return _in_flight.size()


## Bu hedefe yoldaki mühimmatın toplam hasarı (hepsi isabet ederse). İsabet zarını açığa vurmaz.
func inbound_damage(target: Node2D) -> int:
	var total := 0
	for shot in _in_flight:
		if shot["target"] == target:
			total += int(shot["damage"])
	return total


func _arrive(shot: Dictionary) -> void:
	var result: Dictionary = shot["result"]
	var target: Node2D = shot["target"]
	var already: bool = target.is_disabled
	if result["hit"]:
		var damage: int = 0 if already else int(shot["damage"])
		if damage > 0 and target.has_method("damage_part"):
			# Savunmada isabet sensöre ya da rampaya gelir (KURALLAR §55); zar ayrı akıştan.
			var part: String = target.pick_part(part_random.roll_percent() if part_random != null else 0.0)
			target.damage_part(part, damage)
			result["part"] = part
		else:
			if target.has_method("absorb"):
				damage = target.absorb(damage)
			target.apply_damage(damage)
		result["damage"] = damage
	result["target_hp"] = target.hp
	result["target_disabled"] = target.is_disabled and not already
	attack_resolved.emit(result)


func _reject(result: Dictionary, reason: String) -> Dictionary:
	result["reason"] = reason
	attack_resolved.emit(result)
	return result


## Görev kaydı (SAVE-01): yoldaki mühimmat. Zar atış anında atıldığı için sonuç sözlüğü de saklanır.
func to_save() -> Dictionary:
	return {"in_flight": _in_flight.map(func(shot: Dictionary) -> Dictionary:
		return {"left": shot["left"], "damage": shot["damage"], "target_id": shot["target"].instance_id,
			"result": (shot["result"] as Dictionary).duplicate(true)})}


## find_target: instance_id -> düğüm. Hedefi bulunamayan mühimmat atlanır.
func from_save(data: Dictionary, find_target: Callable) -> void:
	_in_flight = []
	for item in data["in_flight"]:
		var target: Node2D = find_target.call(str(item["target_id"]))
		if target == null:
			continue
		_in_flight.append({"left": float(item["left"]), "damage": int(item["damage"]), "target": target,
			"result": (item["result"] as Dictionary).duplicate(true)})
