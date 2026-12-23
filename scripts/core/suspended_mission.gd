extends RefCounted
## Askıdaki görev (SAVE-02): ekranların ortak soruları ve komutları. Ekranlar görev kaydını doğrudan okumaz.
## - check(): kayıt var mı, yüklenebilir mi; yüklenemeyen kayıt yedeklenip kaldırılır (kredi ve filo etkilenmez).
## - block_reason(): askıda görev varken kapalı işlemlerin (yeni görev, Sonraki Gün, sipariş) gerekçesi.
## - abandon(): görevi sahneyi açmadan, görev içindeki "Görevi Bırak" ile aynı kuralla bitirir.

const MissionSaveService := preload("res://scripts/core/mission_save_service.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const FleetRules := preload("res://scripts/systems/fleet_rules.gd")
const SortieRoster := preload("res://scripts/systems/sortie_roster.gd")
const WorldState := preload("res://scripts/systems/world_state.gd")
const Texts := preload("res://scripts/core/texts.gd")


## {status, data, notice}. status: "none" | "ok" | "corrupt" | "version" | "catalog". Yüklenemeyen kayıt burada
## kaldırılır (`.bak` kalır) ve notice oyuncuya gösterilecek açıklamayı taşır; sonraki çağrı "none" verir.
static func check(catalog: RefCounted = null) -> Dictionary:
	var path := MissionSaveService.file_path()
	var pending := path + ".content"
	if not MissionSaveService.exists() and FileAccess.file_exists(pending):
		if MissionSaveService.read(catalog, pending).status == "ok":
			DirAccess.rename_absolute(pending, path)
	var loaded: Dictionary = MissionSaveService.read(catalog)
	var status := str(loaded["status"])
	if status == "none" or status == "ok":
		return {"status": status, "data": loaded["data"], "notice": ""}
	if status == "content":
		if FileAccess.file_exists(pending):
			pending += "." + str(Time.get_ticks_usec())
		if DirAccess.rename_absolute(path, pending) != OK:
			push_error("Could not retain suspended flight: " + path)
		return {"status": status, "data": {}, "notice": Texts.t("save.missing_content")}
	push_warning("Mission save discarded (%s): %s" % [status, loaded["error"]])
	MissionSaveService.delete(true)
	return {"status": status, "data": {}, "notice": Texts.t("save.discarded_" + status)}


## Askıda görev varken kapalı işlemlerin gerekçesi; yoksa boş.
static func block_reason() -> String:
	return Texts.t("save.blocked") if MissionSaveService.exists() else ""


## Askıdaki görev hangardan uçulan bir görev mi (serbest uçuş değil): öyleyse sipariş anında teslim edilir (KURALLAR §176).
static func supplies_now(catalog: RefCounted = null) -> bool:
	if not MissionSaveService.exists():
		return false
	var loaded: Dictionary = MissionSaveService.read(catalog)
	return loaded["status"] == "ok" and str(loaded["data"]["setup"].get("aircraft_uid", "")) != ""


## Kart metni: {title, detail}. Adlar seçili dilde katalogdan gelir.
static func describe(save: Dictionary, catalog: RefCounted) -> Dictionary:
	var summary: Dictionary = save["summary"]
	var mission: Dictionary = catalog.get_mission(str(summary.get("mission_id", "")))
	var title := "%s · %s" % [str(mission.get("display_name", summary.get("mission_id", ""))), str(summary.get("aircraft_name", ""))]
	var progress_key := "save.card_recon" if bool(summary.get("recon", false)) else "save.card_targets"
	var detail := Texts.t("save.card_detail", [clock_text(float(summary.get("elapsed", 0.0))),
		clock_text(float(summary.get("time_limit", 0.0))) if float(summary.get("time_limit", 0.0)) > 0.0 else Texts.t("save.no_limit"),
		Texts.t(progress_key, [int(summary.get("targets_done", 0)), int(summary.get("targets_total", 0))]),
		int(summary.get("hp", 0)), int(summary.get("max_hp", 0)),
		roundi(100.0 * float(summary.get("energy", 0.0)) / maxf(1.0, float(summary.get("max_energy", 1.0))))])
	return {"title": title, "detail": detail}


static func clock_text(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]


## Askıdaki görevi bırakır: görev başarısız sayılır, uçak aldığı hasarla döner, harcanan mühimmat ödenir
## (görev içindeki bırakmayla aynı FleetRules komutu). Kariyer kaydı yazılır, askı kaydı silinir.
## Dönen sözlük: {result, loadout, weather_id} (sonuç ekranı için); kayıt yüklenemiyorsa boş.
static func abandon(catalog: RefCounted) -> Dictionary:
	var loaded: Dictionary = MissionSaveService.read(catalog)
	if loaded["status"] != "ok":
		return {}
	var save: Dictionary = loaded["data"]
	var summary: Dictionary = save["summary"]
	var setup: Dictionary = save["setup"]
	if catalog.get_mission(str(setup.get("mission_id", ""))).get("free_flight", false):
		MissionSaveService.delete()
		return {}
	var plane: Dictionary = save["state"]["aircraft"]
	var roster := SortieRoster.new([], "")
	roster.from_save(save["state"]["roster"])
	var result := {
		"success": false, "reason": "abandoned", "elapsed": float(save["state"]["clock"]["elapsed"]),
		"aircraft_hp": int(plane["hp"]), "aircraft_max_hp": int(summary["max_hp"]),
		"energy_left": int(float(plane["energy"])),
		"targets_down": int(summary["targets_done"]), "targets_total": int(summary["targets_total"]),
		"munitions_used": MissionSaveService.int_map(plane["used"]), "munitions_left": MissionSaveService.int_map(plane["ammo"]),
		"munitions_lost": MissionSaveService.int_map(save["state"].get("munitions_lost", {})), "score": 0,
		"seed": str(setup["seed"]).to_int(), "weather_id": str(setup["weather_id"]),
		"mission_id": str(setup["mission_id"]), "objective": "recon" if bool(summary["recon"]) else "strike",
		"aircraft_uid": str(setup["aircraft_uid"]), "difficulty_id": str(setup["difficulty_id"]),
		"previous_aircraft": roster.get_previous_results(),
	}
	if result["aircraft_uid"] != "":
		var state: RefCounted = SaveService.load_or_create(catalog)["state"]
		var world_id := str(catalog.get_mission(str(setup["mission_id"])).get("world_id", ""))
		if world_id != "":   # bölge durumu bırakılan görevden de taşınır (KURALLAR §82)
			WorldState.keep_routes(state, world_id, str(setup["mission_id"]), WorldState.from_mission_save(save["state"]), save["state"].get("route", {}), false)
		result["fleet"] = FleetRules.apply_mission_result(state, result, catalog)
		SaveService.save(state)
	MissionSaveService.delete()
	return {"result": result, "loadout": MissionSaveService.int_map(setup["loadout"]),
		"weather_id": str(setup.get("weather_choice", setup["weather_id"]))}
