extends RefCounted
## İki dalga arasında bir ikmal hakkı vardır. Saat ve ikmal kararı kaydı geri kurar.
const SECOND := 90.0
const REPAIR_TIME := 65.0
const HANGAR := 2
const FUEL := 1
const Models := preload("res://scripts/view3d/models.gd")
const ALERT := 8.0
const LAUNCH := 14.0
const FLIGHT := 3.0
const INTERVAL := 4.0

signal alert(count: int)
signal intercepted(index: int)
signal cleared(count: int)
signal hit(hp: int)
signal hangar_changed(damaged: bool)
signal auto_reloaded

var resupplied := false
var automatic_resupply := false
var hp := 100
var hangar_damaged := false
var ammo := 4

var drones: Array[Node3D] = []
var _rails: Array[Transform3D] = []
var _base: Node3D
var _effects: Node3D
var _last := 0.0
var _initialized := false


func setup(base: Node3D, effects: Node3D, count: int, elapsed: float, reloaded := false) -> void:
	_base = base
	_effects = effects
	resupplied = reloaded
	for missile in base.battery_missiles:
		_rails.append(missile.transform)
	var hull := Models.material(Color("343c45"))
	var stripe := Models.material(Color("b63e29"))
	for i in count:
		var drone := Node3D.new()
		drone.name = "RaidDrone"
		base.add_child(drone, true)
		drones.append(drone)
		Models.part(drone, Models.cylinder(0.35, 1.25, 13, 10), Vector3.ZERO, hull, Vector3(-PI / 2, 0, 0))
		for side in [-1, 1]:
			var sweep := Vector3(0, -side * 0.44, 0)
			Models.part(drone, Models.box(Vector3(11, 0.55, 3)), Vector3(side * 5, 0, 1), hull, sweep)
			Models.part(drone, Models.box(Vector3(1.5, 0.58, 3)), Vector3(side * 9, 0, 2.88), stripe, sweep)
			Models.part(drone, Models.box(Vector3(0.3, 2.2, 2.4)), Vector3(side * 9.6, 1, 3.2), hull)
	_last = elapsed
	update(elapsed)


func reload_deadline() -> float:
	return SECOND if automatic_resupply else SECOND + ALERT


func can_resupply(now: float) -> bool:
	return not resupplied and now >= LAUNCH + FLIGHT + INTERVAL * (drones.size() - 1) and now < reload_deadline()


func resupply(now: float) -> bool:
	if not can_resupply(now):
		return false
	resupplied = true
	_initialized = false
	update(now)
	return true


func update(now: float) -> void:
	var finish := SECOND + LAUNCH + FLIGHT + INTERVAL * (drones.size() - 1) + REPAIR_TIME
	if _initialized and (now == _last or (now >= finish and _last >= finish)):
		return
	# Yükleme ve hızlandırmada da ikinci dalga hesaplanmadan önce bataryayı doldur.
	var automatic := automatic_resupply and not resupplied and now >= SECOND
	if automatic:
		resupplied = true
	_initialized = true
	var second := now >= SECOND + ALERT
	var offset := SECOND if second else 0.0
	var used := drones.size() if second and not resupplied else 0
	var loaded := resupplied and not second
	ammo = _rails.size() - used
	hp = 100
	for slot in _rails.size():
		var round_node: Node3D = _base.battery_missiles[slot]
		round_node.visible = slot >= used
		round_node.transform = _rails[slot]
	if _last < offset + ALERT and now >= offset + ALERT:
		alert.emit(drones.size())
	for i in drones.size():
		var launch := offset + LAUNCH + INTERVAL * i
		var end := launch + FLIGHT
		var drone := drones[i]
		var burst := Vector3(-115 + 28 * i, 104 + 12 * (i % 2), 222 + 16 * i)
		drone.visible = now >= offset + ALERT and now < end
		drone.position = burst + Vector3(0, 5, 37) * maxf(0, end - now)
		if loaded:
			continue
		var slot := used + i
		if slot >= _rails.size():
			var impact: Vector3 = _base.DAMAGE_SITES[i]
			if now >= launch:
				var from := burst + Vector3(0, 5, 37) * FLIGHT
				drone.position = from.lerp(impact, clampf((now - launch) / FLIGHT, 0, 1))
			if now >= end:
				hp -= 25
				var at := _base.to_global(impact)
				_update_site(i, now - end, _last - end)
				if _last < end:
					_effects.explosion(at)
					hit.emit(hp)
			continue
		var missile: Node3D = _base.battery_missiles[slot]
		var start := _rails[slot]
		if now >= launch:
			ammo -= 1
		missile.visible = now < end
		if now < launch:
			missile.transform = start
		elif now < end:
			var t := (now - launch) / FLIGHT
			var lift := start.origin + start.basis.y * 95.0
			var first := start.origin.lerp(lift, t)
			var next_point := lift.lerp(burst, t)
			missile.position = first.lerp(next_point, t)
			missile.basis = Basis(Quaternion(Vector3.UP, first.direction_to(next_point)))
			if floori(now * 20) > floori(_last * 20):
				_effects.trail_smoke(missile.to_global(Vector3.DOWN * 5), 1)
		if _last < end and now >= end:
			_effects.airburst(_base.to_global(burst))
			intercepted.emit(i + (drones.size() if second else 0))
			if i == drones.size() - 1:
				cleared.emit(drones.size())
	_last = now
	if automatic:
		auto_reloaded.emit()


func _update_site(index: int, age: float, previous_age: float) -> void:
	var site: Vector3 = _base.DAMAGE_SITES[index]
	var at := _base.to_global(site)
	var damaged := age < REPAIR_TIME
	_base.set_structure_damage(index, damaged)
	_base.repair_site(index, age)
	var dispatched := index == FUEL or index == HANGAR
	if dispatched:
		_base.engines[index - 1].respond(age, site)
	if index == HANGAR and hangar_damaged != damaged:
		hangar_damaged = damaged
		hangar_changed.emit(damaged)
	if index == FUEL and previous_age < 1.4 and age >= 1.4:
		_effects.fuel_blast(at)
	_effects.base_fire("base_raid_%d" % index, at, age, dispatched)
