extends RefCounted
## Gerçek menzil (KURALLAR §116, §117). Menzil değerleri eski haritalar için sıkıştırılmıştır (§52): gerçek uzaklık
## `reference_km × (değer / reference_units)²`. Gerçek ölçekli haritada (`map.json › unit_m`: bir oyun
## biriminin metre karşılığı) değer bu uzaklığın birim karşılığına çevrilir; ayar yoksa değer değişmez.


## reference: `view3d.json › range_scale` ({reference_km, reference_units}).
static func units(value: float, unit_m: float, reference: Dictionary) -> float:
	if unit_m <= 0.0 or value <= 0.0:
		return value
	return float(reference["reference_km"]) * pow(value / float(reference["reference_units"]), 2.0) * 1000.0 / unit_m


## Haritaya göre çevirici: func(değer) -> birim. Gerçek ölçekli olmayan haritada geçersiz Callable döner.
static func converter(map: Dictionary, reference: Dictionary) -> Callable:
	var unit_m := float(map.get("unit_m", 0.0))
	if unit_m <= 0.0:
		return Callable()
	return func(value: float) -> float: return units(value, unit_m, reference)


## Gerçek uzaklık (km): gerçek ölçekli haritada birimden, eski haritada sıkıştırılmış değerden (§52).
static func km(value: float, unit_m: float, reference: Dictionary) -> float:
	if unit_m > 0.0:
		return value * unit_m / 1000.0
	return float(reference["reference_km"]) * pow(value / float(reference["reference_units"]), 2.0)
