extends RefCounted
## "Sonraki Gün" komutu (KURALLAR §27): günü FleetRules ile ilerletir, kaydeder ve gün raporu metnini döndürür.
## Eski üs ekranı ve Komuta Merkezi aynı komutu kullanır (kural tek yerde, ekran yalnız metni gösterir).

const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const Texts := preload("res://scripts/core/texts.gd")


## Rapor: tamiri biten, teslim edilen ve (tıkanma önleminden) yola çıkan uçaklar; depoya giren ve yola çıkan
## mühimmat paketleri (KURALLAR §72).
static func emergency_text(emergency: Dictionary, catalog: RefCounted) -> String:
	var munition_id := str(emergency.get("munition_id", ""))
	return Texts.t("base.emergency_granted", [", ".join(PackedStringArray(emergency.get("aircraft", []))),
		str(catalog.get_munition(munition_id).get("display_name", munition_id))])


static func advance(state: RefCounted, catalog: RefCounted) -> String:
	var repairing: int = state.aircraft.filter(func(e): return int(e["repair_days"]) > 0).size()
	var owned: int = state.aircraft.size()
	var pending: int = state.deliveries.size()
	var packs_due: int = state.munition_deliveries.filter(func(d): return int(d["days_left"]) <= 1).size()
	var packs_pending: int = state.munition_deliveries.size()
	FleetRules.advance_day(state, catalog)
	SaveService.save(state)
	var arrived: int = state.aircraft.size() - owned
	var repaired: int = repairing - state.aircraft.filter(func(e): return int(e["repair_days"]) > 0).size()
	var parts := PackedStringArray()
	if repaired > 0:
		parts.append(Texts.t("base.day_repaired", [repaired]))
	if arrived > 0:
		parts.append(Texts.t("base.day_arrived", [arrived]))
	if not state.last_emergency.is_empty():   # acil durum (KURALLAR §87): uçaklar hemen verildi
		parts.erase(Texts.t("base.day_arrived", [arrived]))
		parts.append(emergency_text(state.last_emergency, catalog))
	elif state.deliveries.size() > pending - arrived:
		parts.append(Texts.t("base.day_emergency"))
	if packs_due > 0:
		parts.append(Texts.t("base.day_packs", [packs_due]))
	if state.munition_deliveries.size() > packs_pending - packs_due:
		parts.append(Texts.t("base.day_emergency_pack"))
	var report := Texts.t("base.day_report", [state.day])
	if not parts.is_empty():
		report = report.trim_suffix(".") + ": " + " · ".join(parts) + "."
	return report
