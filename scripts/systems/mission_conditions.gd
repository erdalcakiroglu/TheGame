extends RefCounted
## Görev koşulları (KURALLAR §63): hava ve gün saati "rastgele" seçilmişse görev seed'inden belirlenir.
## Aynı seed aynı havayı ve aynı gün saatini verir; global rastgelelik kullanılmaz. Savaş zarlarının akışına dokunmaz
## (ayrı tuzlu üreteç), bu yüzden rastgele seçim isabet zarlarının sırasını değiştirmez.

const RANDOM := "random"
const WEATHER_SALT := 0x57454154
const DAYTIME_SALT := 0x44415954


## `ids` içinden ağırlıklı seçim. `weights`: kimlik -> ağırlık (yoksa 1, sıfır ya da eksi ise seçilmez).
## Hiçbir ağırlık artı değilse ilk kimlik döner.
static func pick(ids: Array, weights: Dictionary, seed_value: int) -> String:
	if ids.is_empty():
		return ""
	var total := 0.0
	for id in ids:
		total += maxf(0.0, float(weights.get(id, 1.0)))
	if total <= 0.0:
		return str(ids[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var roll := rng.randf() * total
	for id in ids:
		roll -= maxf(0.0, float(weights.get(id, 1.0)))
		if roll < 0.0:
			return str(id)
	return str(ids[-1])


static func pick_weather(catalog: RefCounted, mission_seed: int) -> String:
	var ids: Array = catalog.get_all_weather().map(func(w): return str(w["id"]))
	return pick(ids, catalog.settings.get("weather_random_weights", {}), mission_seed ^ WEATHER_SALT)


## daytime: data/view3d.json › daytime.
static func pick_daytime(daytime: Dictionary, mission_seed: int) -> String:
	var ids: Array = (daytime.get("levels", []) as Array).map(func(l): return str(l["id"]))
	return pick(ids, daytime.get("random_weights", {}), mission_seed ^ DAYTIME_SALT)
