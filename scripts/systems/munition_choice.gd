extends RefCounted
## Hedefe uygun mühimmatın seçimi ve hedefin atış durumu (KURALLAR §169). Yalnız okur: mühimmat harcamaz,
## zar atmaz, seçimi kendisi değiştirmez; çağıran (görev sahnesi) uçağa uygular.
##
## Seçim sırası:
##   1. Hedefe göre israf sayılan mühimmat (hasarı hedef canının `overkill_factor` katından büyük) ayrılır;
##      başka mühimmat yoksa o da kullanılır.
##   2. Şu an atılabilenler içinde hedefi tek atışta imha etmeye yeten en ucuzu; hiçbiri yetmiyorsa en hasarlısı.
##   3. Hiçbiri şu an atılamıyorsa en uzun erişimlisi: uçak ona göre yaklaşır. Bu irtifada hiç atılamayan
##      ("too_low") mühimmat, atılabilen bir başkası varken seçilmez.

const READY := "ready"                 # şu an atılabilir
const OUT_OF_RANGE := "out_of_range"   # yaklaşmak gerekir
const BLOCKED := "blocked"             # menzilde, ama başka engel var (irtifa, çok yakın, görüş, kamera)
const NONE := "none"                   # mühimmat yok


## Uçakta kalan mühimmat türleri, mühimmat çubuğundaki sırayla.
static func carried(aircraft: Node2D) -> Array:
	return aircraft.get_ammo_counts().keys()


## settings: data/game_settings.json › targeting. Uygun mühimmat yoksa "".
static func choose(aircraft: Node2D, target: Node2D, combat: RefCounted, catalog: RefCounted, settings: Dictionary) -> String:
	var ids := carried(aircraft)
	if ids.is_empty():
		return ""
	var limit := float(target.hp) * float(settings.get("overkill_factor", 4.0))
	var modest: Array = ids.filter(func(id: Variant) -> bool: return _number(catalog, id, "damage") <= limit)
	if modest.is_empty():
		modest = ids
	var ready: Array = modest.filter(func(id: Variant) -> bool: return combat.range_reason(aircraft, target, str(id)) == "")
	if ready.is_empty():
		modest.sort_custom(func(a: Variant, b: Variant) -> bool: return _before([_too_low(combat, aircraft, target, a), -combat.get_reach(str(a), target), _number(catalog, a, "credit_cost")], [_too_low(combat, aircraft, target, b), -combat.get_reach(str(b), target), _number(catalog, b, "credit_cost")]))
		return str(modest[0])
	var enough: Array = ready.filter(func(id: Variant) -> bool: return _number(catalog, id, "damage") >= float(target.hp))
	if enough.is_empty():
		ready.sort_custom(func(a: Variant, b: Variant) -> bool: return _before([-_number(catalog, a, "damage"), _number(catalog, a, "credit_cost")], [-_number(catalog, b, "damage"), _number(catalog, b, "credit_cost")]))
		return str(ready[0])
	enough.sort_custom(func(a: Variant, b: Variant) -> bool: return _before([_number(catalog, a, "credit_cost"), _number(catalog, a, "capacity_cost"), _number(catalog, a, "damage")], [_number(catalog, b, "credit_cost"), _number(catalog, b, "capacity_cost"), _number(catalog, b, "damage")]))
	return str(enough[0])


## Hedefin atış durumu: `ids` içindeki mühimmatlardan biri atılabiliyorsa READY; hepsi menzil dışındaysa
## OUT_OF_RANGE; aksi halde BLOCKED. Mühimmat yoksa NONE.
static func state(aircraft: Node2D, target: Node2D, combat: RefCounted, ids: Array) -> String:
	var far := 0
	var count := 0
	for id: Variant in ids:
		if str(id) == "" or aircraft.get_ammo(str(id)) <= 0:
			continue
		count += 1
		var reason: String = combat.range_reason(aircraft, target, str(id))
		if reason == "":
			return READY
		if reason == "out_of_range":
			far += 1
	if count == 0:
		return NONE
	return OUT_OF_RANGE if far == count else BLOCKED


## Bu irtifada hiçbir uzaklıktan atılamıyorsa 1, yoksa 0 (sıralama anahtarı).
static func _too_low(combat: RefCounted, aircraft: Node2D, target: Node2D, id: Variant) -> float:
	return 1.0 if combat.range_reason(aircraft, target, str(id)) == "too_low" else 0.0


static func _number(catalog: RefCounted, id: Variant, key: String) -> float:
	return float(catalog.get_munition(str(id))["game_stats"].get(key, 0))


## Sayı dizilerini sırayla karşılaştırır (ilk farklı öğe belirler); eşitse sıra korunur.
static func _before(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] < b[i]
	return false
