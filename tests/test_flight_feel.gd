extends SceneTree
## Ani hareketlerin yumuşatılması (KURALLAR §126): hız sınırlı değişir, atak dairesine geniş dönüşle girilir.

const Aircraft := preload("res://scripts/entities/aircraft.gd")
const STEP := 0.05

var _total := 0
var _failed := 0


func _init() -> void:
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	var feel: Dictionary = catalog.settings.get("flight_feel", {})
	_check("ayar dosyasında yumuşatma var", float(feel.get("speed_change", 0.0)) > 0.0
		and float(feel.get("orbit_entry_turn_share", 1.0)) < 1.0, feel)

	var sharp := _orbit(catalog, {})
	var soft := _orbit(catalog, feel)
	_check("ayarsız: hız tek adımda bekleme hızına düşer", sharp.largest_drop > 10.0, sharp)
	_check("ayarlı: hız bir adımda en çok sınır kadar değişir", soft.largest_drop <= float(feel["speed_change"]) * STEP + 0.01, soft)
	_check("ayarlı: sonunda bekleme hızına iner", absf(soft.speed - sharp.speed) < 0.5, [soft, sharp])
	_check("ayarlı: daireye girişte dönüş daha yavaş", soft.turn < sharp.turn * 0.7, [soft.turn, sharp.turn])

	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Düz uçan uçağa yanındaki hedef için daire komutu verilir; ilk saniyedeki dönüş ve hız değişimi ölçülür.
func _orbit(catalog: RefCounted, feel: Dictionary) -> Dictionary:
	var plane := Aircraft.new()
	plane.set_flight_feel(feel)
	plane.setup(catalog.get_aircraft("uav_tb2"), Vector2(5000, 5000), Vector2(20000, 20000), 50.0)
	plane.start_free_flight(Rect2(0, 0, 20000, 20000), Vector2(8000, 8000), 0.0)
	plane.command_move(Vector2(8000, 2000))
	for i in 40:
		plane.tick(STEP)
	var start_heading: float = plane.rotation
	var before: float = plane.get_airspeed()
	plane.command_orbit(plane.position + Vector2(150, 0), 500.0)   # dairenin içinde: keskin dönüş ister
	var result := {"largest_drop": 0.0, "turn": 0.0, "speed": 0.0}
	for i in 400:
		plane.tick(STEP)
		var speed: float = plane.get_airspeed()
		result.largest_drop = maxf(result.largest_drop, before - speed)
		before = speed
		if i == 19:
			result.turn = absf(wrapf(plane.rotation - start_heading, -PI, PI))
	result.speed = before
	plane.free()
	return result


func _check(label: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if not ok:
		_failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", label, "" if ok else "  " + str(detail)])
