extends RefCounted
## Ekipman yükleme kuralı: toplam kapasite maliyeti araç yuva sayısını aşamaz.
## Yükleme: {mühimmat_id: adet}.

static func total_cost(loadout: Dictionary, catalog: RefCounted) -> int:
	var total := 0
	for munition_id in loadout:
		var munition: Dictionary = catalog.get_munition(str(munition_id))
		total += int(loadout[munition_id]) * int(munition["game_stats"]["capacity_cost"])
	return total


static func count(loadout: Dictionary) -> int:
	var n := 0
	for munition_id in loadout:
		n += int(loadout[munition_id])
	return n


## Mühimmat listesinin kredi bedeli (KURALLAR §29). Yalnızca kullanılan mühimmat ödenir.
static func credit_cost(loadout: Dictionary, catalog: RefCounted) -> int:
	var total := 0
	for munition_id in loadout:
		var munition: Dictionary = catalog.get_munition(str(munition_id))
		total += int(loadout[munition_id]) * int(munition["game_stats"]["credit_cost"])
	return total


## Bir mühimmat daha eklenebilir mi?
static func can_add(loadout: Dictionary, munition_id: String, catalog: RefCounted, slots: int) -> bool:
	var cost := int(catalog.get_munition(munition_id)["game_stats"]["capacity_cost"])
	return total_cost(loadout, catalog) + cost <= slots
