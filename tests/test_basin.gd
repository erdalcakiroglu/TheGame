extends SceneTree
const Catalog := preload("res://scripts/data/catalog_loader.gd")
const Route := preload("res://scripts/systems/flight_route.gd")
const Fleet := preload("res://scripts/core/fleet_state.gd")
const Rules := preload("res://scripts/systems/fleet_rules.gd")
const Career := preload("res://scripts/systems/career_rules.gd")
const World := preload("res://scripts/systems/world_state.gd")
var catalog := Catalog.new()
var failed := 0
var total := 0


func _check(ok: bool, title: String) -> void:
	total += 1
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", title)


func _route(id: String) -> RefCounted:
	return Route.new(catalog.get_mission("basin_" + id))


func _visit(route: RefCounted, indices: Array) -> void:
	for i in indices:
		route.update(route.stops[i].at, true)


func _init() -> void:
	_check(catalog.load_all(), "katalog")
	if not catalog.errors.is_empty():
		print(catalog.errors)
		quit(1)
		return
	var state: RefCounted = Fleet.new_game(catalog)
	_check(not catalog.is_mission_open("basin_lake", state.best_scores, state), "kıyı finali gerekir")
	state.best_scores = {"border_final": 500, "harbor_final": 800}
	_check(catalog.is_mission_open("basin_lake", state.best_scores, state), "eski kayıt gölü açar")
	var survey := _route("lake")
	_visit(survey, [3, 1, 4, 2, 0])
	_check(survey.progress() == Vector2i(5, 5), "beş keşif")
	var post := _route("post")
	_visit(post, [7, 7, 0, 7, 3])
	_check(post.progress() == Vector2i(3, 6), "benzersiz ziyaretler")
	World.keep_routes(state, "basin_level_3", "basin_post", {"targets": {}, "fog": {}}, post.snapshot(), false)
	var errors := PackedStringArray()
	var loaded: RefCounted = Fleet.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())), catalog, errors)
	_check(errors.is_empty(), "bölge kaydı")
	var broken: Dictionary = state.to_dict()
	broken.worlds.basin_level_3.routes.basin_post.counts = {"0:0": -1}
	Fleet.from_dict(broken, catalog, errors)
	_check(not errors.is_empty(), "bozuk ziyaret kaydı reddedilir")
	var resumed := _route("post")
	resumed.restore(loaded.worlds.basin_level_3.routes.basin_post, false)
	_visit(resumed, [4, 5, 6, 2, 1])
	_check(resumed.progress() == Vector2i(6, 6), "seçim altıda durur")
	World.keep_routes(loaded, "basin_level_3", "basin_post", {"targets": {}, "fog": {}}, resumed.snapshot(), true)
	_check(not loaded.worlds.basin_level_3.has("routes"), "tekrar sıfırdan başlar")
	var gates := _route("pass")
	_visit(gates, [0, 2, 3, 1])
	_check(gates.progress() == Vector2i(2, 5), "erken geçiş sayılmaz ve ilerleme silinmez")
	var gate_save := _route("pass")
	gate_save.restore(gates.snapshot(), true)
	_visit(gate_save, [2, 3, 4])
	_check(gate_save.progress() == Vector2i(5, 5), "sıra kayıttan sürer")
	var valleys := _route("valleys")
	_visit(valleys, [1, 0, 3, 2, 5, 6])
	_check(valleys.done_in(0) == 3 and valleys.done_in(1) == 2, "batıdaki fazla ziyaret doğuya geçmez")
	_visit(valleys, [4])
	_check(valleys.progress() == Vector2i(6, 6), "iki vadi tamam")
	var supply := _route("supply")
	_visit(supply, [1, 1, 0, 2])
	_check(supply.cargo == 0 and supply.progress() == Vector2i(3, 6), "bir kalkışta üç paket")
	var loaded_supply := _route("supply")
	loaded_supply.restore(JSON.parse_string(JSON.stringify(supply.snapshot())), true)
	_check(loaded_supply.cargo == 0 and loaded_supply.done_in(0) == 3, "askıda yük korunur")
	loaded_supply.update(Vector2.ZERO, false)
	_visit(loaded_supply, [1, 0, 2])
	_check(loaded_supply.cargo == 0 and loaded_supply.done_in(0) == 6, "ikinci kalkışta yalnız eksik paketler")
	var again := _route("supply")
	again.restore(supply.snapshot(), false)
	_check(again.cargo == 3 and again.done_in(0) == 3, "yeni uçuşta teslimatlar kalır ve yük yenilenir")
	var sky := _route("observatory")
	_visit(sky, [3, 4, 0])
	_check(sky.stage == 1 and sky.progress().x == 1, "ölçüm noktaları önce kapalı")
	_visit(sky, [1, 4])
	var sky_again := _route("observatory")
	sky_again.restore(sky.snapshot(), true)
	_check(sky_again.stage == 2 and sky_again.progress() == Vector2i(3, 7), "ikinci aşama korunur")
	_visit(sky_again, [2, 3, 7, 8, 5])
	_check(sky_again.progress() == Vector2i(7, 7), "yedi ölçümden beşi yeterli")
	var city := _route("city")
	_visit(city, [1, 4, 2, 5, 0, 3])
	_check(city.progress() == Vector2i(5, 6), "şehir çıkışları kendi girişini bekler")
	_visit(city, [1])
	_check(city.progress().x == 6, "sırt hatları serbest sırada")
	var finale := _route("final")
	_visit(finale, [8, 0, 1, 5, 3])
	_check(finale.stage == 1 and finale.progress().x == 3, "kesim başına tek posta")
	_visit(finale, [7, 11, 8, 9])
	_check(finale.stage == 2 and finale.progress().x == 6, "dört posta sonrası kapanış kapıları")
	var last := _route("final")
	last.restore(finale.snapshot(), false)
	_visit(last, [10, 11])
	_check(last.progress() == Vector2i(8, 8), "final kayıttan tamamlanır")
	var credits := 0
	for m in catalog.get_available_missions():
		if m.get("world_id") != "basin_level_3":
			continue
		_check(catalog.is_mission_open(m.id, state.best_scores, state), m.id)
		var result := {"mission_id": m.id, "success": true, "aircraft_uid": "ac_1", "reason": "recon_done",
			"aircraft_hp": state.aircraft[0].hp, "score": (Catalog.objective_count(m) + 1) * 100}
		var outcome := Rules.apply_mission_result(state, result, catalog)
		credits += int(outcome.reward)
		_check(not outcome.has("level_up") and Career.level(state, catalog) == 3, "Seviye 4 açılmaz")
		_check(Rules.apply_mission_result(state, result, catalog).reward == 0, "tekrarda kredi yok")
	_check(credits == 14400, "sekiz görevin ilk başarı kredisi")
	print("%d test, %d başarısız" % [total, failed])
	quit(int(failed > 0))
