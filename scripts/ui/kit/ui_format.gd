extends RefCounted
## Arayüz sayı biçimleri. Ayırıcılar dil dosyasından gelir.

const Texts := preload("res://scripts/core/texts.gd")
const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const RealRange := preload("res://scripts/systems/real_range.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")


## Görevdeki haritanın ölçeği (metre / birim, KURALLAR §117); 0: ölçeksiz eski harita. Görev sahnesi yazar.
static var map_unit_m := 0.0


## Aynı yerleşim bilgisi görev hazırlığında ve görev içi hangarda gösterilir.
static func somj_location(aircraft: Dictionary, loadout: Dictionary) -> String:
	var som := int(loadout.get("somj", 0))
	if som <= 0 or aircraft.get("id") != "uav_anka3":
		return ""
	var signature := LoadoutRules.radar_signature(aircraft["game_stats"], loadout, som)
	var key := "briefing.somj_internal" if LoadoutRules.anka3_internal_som(loadout) else "briefing.somj_external"
	return Texts.t(key, [roundi(signature * 100.0)])


## Ekranda mesafe: gerçek ölçekli haritada "850 m" / "12,4 km", eski haritada "73 birim".
static func distance(units: float) -> String:
	if map_unit_m <= 0.0:
		return Texts.t("distance.units", [int(units)])
	return meters(units * map_unit_m)


## Katalogdaki menzil değeri (kamera, mühimmat) görev dışındaki ekranlarda gerçek uzaklık olarak (§117).
static func reference_distance(value: float) -> String:
	return meters(RealRange.km(value, 0.0, ViewSettings.read()["range_scale"]) * 1000.0)


## "490 m" / "12,4 km"; 100 km ve üstünde ondalıksız.
static func meters(length: float) -> String:
	if length < 1000.0:
		return Texts.t("distance.m", [int(round(length / 10.0)) * 10])
	var km := length / 1000.0
	var text := str(int(round(km))) if km >= 100.0 else ("%.1f" % km).replace(".", Texts.t("format.decimal"))
	return Texts.t("distance.km", [text])


## Binlik ayırıcıyla tam sayı (ör. 49.226).
static func group_digits(value: int) -> String:
	var digits := str(absi(value))
	var parts: Array[String] = []
	while digits.length() > 3:
		parts.push_front(digits.right(3))
		digits = digits.left(digits.length() - 3)
	parts.push_front(digits)
	return ("-" if value < 0 else "") + Texts.t("format.thousands").join(parts)
