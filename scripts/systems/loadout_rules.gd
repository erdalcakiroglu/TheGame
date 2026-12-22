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


## ANKA-3'te yalnız SOM-J iç hazneye gider. Yerleşimi atışlarda değişmeyen plan belirler.
static func anka3_internal_som(loadout: Dictionary) -> bool:
	var som := int(loadout.get("somj", 0))
	return som > 0 and som == count(loadout)


## Kapalı hazne uçağın temel izini korur. Dış yük farkı yalnız kalan füzelere bağlıdır.
static func radar_signature(stats: Dictionary, planned: Dictionary, remaining_som: int) -> float:
	var base := float(stats.get("radar_signature", 1.0))
	var extra := float(stats.get("external_somj_signature", 0.0))
	if remaining_som <= 0 or extra == 0.0 or anka3_internal_som(planned):
		return base
	return minf(1.0, base + extra * remaining_som)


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


## Yükleme depodaki stoğa sığıyor mu? (`stock`: mühimmat_id -> adet; KURALLAR §72)
static func fits_stock(loadout: Dictionary, stock: Dictionary) -> bool:
	for munition_id in loadout:
		if int(loadout[munition_id]) > int(stock.get(munition_id, 0)):
			return false
	return true


## Depodan bir adet daha alınabilir mi?
static func can_add_from_stock(loadout: Dictionary, munition_id: String, stock: Dictionary) -> bool:
	return int(loadout.get(munition_id, 0)) + 1 <= int(stock.get(munition_id, 0))


## İki sayımın toplamı (sıfırlar atılır).
static func sum_counts(a: Dictionary, b: Dictionary) -> Dictionary:
	var result := {}
	for counts in [a, b]:
		for munition_id in counts:
			if int(counts[munition_id]) > 0:
				result[str(munition_id)] = int(result.get(str(munition_id), 0)) + int(counts[munition_id])
	return result


## `stock` eksi `taken`; eksiye düşmez. Depodaki her mühimmat anahtar olarak kalır.
static func subtract_counts(stock: Dictionary, taken: Dictionary) -> Dictionary:
	var result := {}
	for munition_id in stock:
		result[str(munition_id)] = maxi(0, int(stock[munition_id]) - int(taken.get(munition_id, 0)))
	return result
