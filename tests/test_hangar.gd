extends SceneTree
## Görev içi hangar testleri (KURALLAR §51). Çalıştırma:
##   godot --headless --path . --script tests/test_hangar.gd

const CatalogLoader := preload("res://scripts/data/catalog_loader.gd")
const SaveService := preload("res://scripts/core/save_service.gd")
const OptionsService := preload("res://scripts/core/options_service.gd")
const SceneFlow := preload("res://scripts/core/scene_flow.gd")
const Texts := preload("res://scripts/core/texts.gd")
const BaseModel := preload("res://scripts/view3d/base_model.gd")
const AircraftCatalog := preload("res://scripts/view3d/aircraft/catalog.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")

var _total := 0
var _failed := 0
var _catalog: RefCounted


func _init() -> void:
	SaveService.path = "user://test_hangar_save.json"
	OptionsService.path = "user://test_hangar_options.json"
	DirAccess.remove_absolute("user://test_hangar_options.json")
	DirAccess.remove_absolute(SaveService.path)
	await process_frame
	_catalog = CatalogLoader.new()
	_check("katalog yüklenir", _catalog.load_all(), _catalog.errors)
	load("res://tests/fixed_balance.gd").pin_start(_catalog)
	Texts.load_locale("tr")
	_check("hangar yolu pistten hangarın içine gider", BaseModel.hangar_pose(0.0)["point"] == Vector3.ZERO
		and BaseModel.hangar_pose(1.0)["point"].is_equal_approx(BaseModel.HANGAR_END), BaseModel.hangar_pose(1.0))
	_base_layout()
	_base_buildings()
	await _swap()
	await _replacement()
	await _no_spare()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Hangar yolu (KURALLAR §59): en büyük uçağın gövde boyu ve kanat açıklığı boyunca yolda araç ya da yapı yoktur;
## ana hangar en geniş, en uzun ve en yüksek uçağı alır.
func _base_layout() -> void:
	var scale := float(ViewSettings.read()["model_scale"])
	var half_span := 0.0
	var half_length := 0.0
	var top := 0.0
	for id in AircraftCatalog.BUILDERS:
		var body: Node3D = AircraftCatalog.build(id, "X")
		root.add_child(body)
		var box := AABB()
		var parts := body.find_children("*", "MeshInstance3D", true, false)
		for i in parts.size():
			var part := parts[i] as MeshInstance3D
			if str(body.get_path_to(part)).contains("Flame"):
				continue   # art yakıcı alevi yerde yanmaz
			if not part.is_visible_in_tree():
				continue   # sönük çakar/döner ışık halesi ve boş istasyon askısı uçağın boyutu değildir
			var bounds: AABB = part.global_transform * part.get_aabb()
			box = bounds if box.size == Vector3.ZERO else box.merge(bounds)
		half_span = maxf(half_span, box.size.x * scale / 2.0)
		half_length = maxf(half_length, box.size.z * scale / 2.0)
		var rest := float(body.get_meta("ground_height")) * scale + 0.5   # aircraft_view.gd ile aynı
		top = maxf(top, rest + 0.6 + box.end.y * scale)
		body.free()
	var base: Node3D = BaseModel.new()
	root.add_child(base)
	base.build(360.0, 0.0, {})
	_check("iki büyük hangar başlangıçta kapalı", base._curtains.size() == 2
		and base._curtains.all(func(c): return c.visible and c.scale.y == 1.0), [])
	base.update_hangars(0.225)
	var midway: float = base._door_beams[1].position.y
	base.set_night(true)
	_check("geceye geçiş yarı açık kapıyı korur", is_equal_approx(midway, base._door_beams[1].position.y)
		and is_equal_approx(base._curtains[1].scale.y, 0.5)
		and base._hangar_lights[0].light_energy > base._hangar_lights[2].light_energy
		and base._hangar_lights[2].light_energy > 6.0, midway)
	base.set_night(false)
	var clear := true
	for step in range(101):
		var progress := step / 100.0
		base.update_hangars(progress)
		if step >= 25 and step <= 50:
			clear = clear and not base._curtains[0].visible and not base._door_beams[0].visible
		if step >= 34 and step <= 71:
			clear = clear and not base._curtains[1].visible and not base._door_beams[1].visible
	_check("uçak ve çekici geçişinde kapılar tamamen açık", clear, [])
	base.update_hangars(-1.0)
	var parked: Node3D = base.get_node("ParkedUAV")
	var stores := parked.find_children("Store", "Node3D", true, false)
	_check("park uçağı yüksüz", not stores.is_empty() and stores.all(func(s): return not s.visible), stores.size())
	_check("park uçağı bakım cebinde", parked.position.x - 6.0 * parked.scale.x > BaseModel.EDGE
		and parked.position.x + 6.0 * parked.scale.x < BaseModel.EDGE + 31.8
		and is_equal_approx(parked.position.y - float(parked.get_meta("ground_height")) * parked.scale.y, 0.68), parked.position)
	var path := BaseModel.hangar_path()
	var exit := BaseModel.hangar_exit_path()
	for i in [1, 2]:
		var center: Vector3 = BaseModel.HANGARS[i].at
		var technicians := 0
		for torso in base._crew:
			var offset: Vector3 = torso.get_parent().position - center
			if absf(offset.x) < 21 and absf(offset.z) < 55:
				technicians += 1
				_check("hangar %d teknisyeni kanat ucunun dışında" % (i + 1), absf(offset.z) - 0.85 > half_span, offset)
		_check("hangar %d içinde dört teknisyen çalışır (tezgâh, raf, yedek motor, güç ünitesi)" % (i + 1), technicians == 4, technicians)
	var poses := func() -> Array:
		return [base._walker.transform, base._legs[0].transform, base._crew[0].transform,
			base._tractor.transform, base._patrol.transform, base._battery_radar.transform]
	var start_poses: Array = poses.call()
	base.update_service(2.6)
	var moving: Array = poses.call()
	_check("ekip, çekici ve devriye hareket eder", range(moving.size()).all(func(i): return moving[i] != start_poses[i]), [])
	base.update_service(2.6)
	_check("duraklamada servis hareketleri donar", poses.call() == moving, [])
	base.update_service(240.0)
	base.update_service(2.6)
	_check("aynı görev saatinde servis konumları geri gelir", poses.call() == moving, [])
	base.update_service(10.6)
	_check("batarya radarı sekiz saniyede tam tur döner", base._battery_radar.transform.is_equal_approx(moving.back()), [])
	var inside := true
	for step in 221:
		base.update_service(step * 0.1)
		inside = inside and base._patrol.position.x < -BaseModel.EDGE - 5.0 and base._patrol.position.z < -100.0
		inside = inside and absf(base._tractor.position.x - 87.0) <= 6.01 and absf(base._walker.position.x - 85.0) <= 6.01
	_check("hareketli ekip ve araçlar servis alanlarında kalır", inside, [])
	_check("hangar yolunda kanat açıklığı boyunca araç ya da yapı yok", base.obstacles.size() > 20
		and _blocked(base, path, half_span, half_length).is_empty(), [half_span, half_length, _blocked(base, path, half_span, half_length)])
	_check("çıkış yolunda kanat açıklığı boyunca araç ya da yapı yok", _blocked(base, exit, half_span, half_length).is_empty(),
		_blocked(base, exit, half_span, half_length))
	var start: Dictionary = BaseModel.hangar_exit_pose(0.0)
	var end: Dictionary = BaseModel.hangar_exit_pose(1.0)
	_check("çıkış yolu hangar 3'ün içinden başlar, üs noktasında kalkış yönünde (-z) biter",
		start["point"] == BaseModel.EXIT_START and BaseModel.in_hangar(start["point"]) and end["point"] == Vector3.ZERO
		and (end["direction"] as Vector3).dot(Vector3.FORWARD) > 0.999, [start, end])
	var entry_turn := 0.0
	for i in range(1, path.size() - 1):
		entry_turn = maxf(entry_turn, absf((path[i] - path[i - 1]).signed_angle_to(path[i + 1] - path[i], Vector3.UP)))
	_check("giriş yolu yumuşak: yön değişimi adım başına 3 dereceden az",
		entry_turn < deg_to_rad(3.0)
		and (BaseModel.hangar_pose(0.0)["direction"] as Vector3).dot(Vector3.FORWARD) > 0.999
		and (BaseModel.hangar_pose(1.0)["direction"] as Vector3).dot(Vector3.RIGHT) > 0.999, rad_to_deg(entry_turn))
	var off_runway: Array = []
	var max_turn := 0.0
	for i in exit.size() - 1:
		if absf(exit[i].x) > BaseModel.EDGE - 6.0 and absf(exit[i].z - BaseModel.EXIT_START.z) > 0.01:
			off_runway.append(exit[i])
		if i > 0:
			max_turn = maxf(max_turn, absf((exit[i] - exit[i - 1]).signed_angle_to(exit[i + 1] - exit[i], Vector3.UP)))
	_check("çıkışta tekerler pistte kalır (C ağzının dışında)", off_runway.is_empty(), off_runway)
	_check("giriş ve çıkış S çizmez: her yol tek yöne, toplam 90 derece döner", _turns(path)[0] == 0.0 and _turns(exit)[0] == 0.0 and absf(_turns(path)[1] - 90.0) < 2.0 and absf(_turns(exit)[1] - 90.0) < 2.0,
		[_turns(path), _turns(exit)])
	_check("çıkış yolu yumuşak: noktalar arası yön değişimi 6 dereceden az", max_turn < deg_to_rad(6.0), rad_to_deg(max_turn))
	_check("pist en geniş uçağın kanat açıklığından geniş", BaseModel.RUNWAY_WIDTH > half_span * 2.0,
		[BaseModel.RUNWAY_WIDTH, half_span * 2.0])
	for item in [[1, path[-1], "giriş hangarı (2)"], [2, exit[0], "çıkış hangarı (3)"]]:
		var main: Dictionary = BaseModel.HANGARS[item[0]]
		var at: Vector3 = main["at"]
		var size: Vector3 = main["size"]
		var spot: Vector3 = item[1]
		_check("%s en büyük uçağı alır (genişlik, derinlik, kapı yüksekliği)" % item[2], main["open"]
			and size.z / 2.0 - 3.0 > half_span and absf(spot.z - at.z) < 0.01
			and spot.x + half_length < at.x + size.x / 2.0 - 0.6 and spot.x - half_length > at.x - size.x / 2.0 - 4.0
			and size.y - 0.8 > top, [half_span, half_length, top, size])
	base.free()


## Üs binalarının Blender modeli (2.0 YER-5): model kurulur, düz malzemeler yer malzemesine çevrilir, radar başlığı
## döner; binalar yer izlerinin (engeller ve açık hangarlar) dışına taşmaz; açık hangarların kapı açıklığı boştur;
## kemer çatının tepesi kod çizimiyle aynı yüksekliktedir.
func _base_buildings() -> void:
	_check("üs bina modeli var", ResourceLoader.exists(BaseModel.BUILDINGS_PATH), BaseModel.BUILDINGS_PATH)
	var base: Node3D = BaseModel.new()
	root.add_child(base)
	base.build(360.0, 0.0, {"radar_rpm": 15.0})
	var holder := base.get_node_or_null("Buildings") as Node3D
	_check("binalar 'Buildings' düğümünde kurulur", holder != null, base.get_children())
	if holder == null:
		base.free()
		return
	var parts := holder.find_children("*", "MeshInstance3D", true, false)
	var plain := parts.filter(func(n: Node) -> bool: return not (n as MeshInstance3D).material_override is ShaderMaterial)
	_check("bina parçaları yer malzemesiyle boyanır", parts.size() > 10 and plain.is_empty(), [parts.size(), plain.size()])
	var head: Node3D = base.get("_radar")
	var before := head.global_basis if head != null else Basis()
	if head != null:
		base._process(1.0)
	_check("radar başlığı modelden gelir ve döner", head != null and holder.is_ancestor_of(head)
		and not head.find_children("*", "MeshInstance3D", true, false).is_empty()
		and not head.global_basis.is_equal_approx(before), head)
	var points := PackedVector3Array()
	for part: MeshInstance3D in parts:
		var to_base := base.global_transform.affine_inverse() * part.global_transform
		for p in part.mesh.get_faces():
			points.append(to_base * p)
	var allowed: Array[Rect2] = []
	for rect: Rect2 in base.obstacles:
		allowed.append(rect.grow(1.5))
	for spec: Dictionary in BaseModel.HANGARS:
		var at: Vector3 = spec["at"]
		var size: Vector3 = spec["size"]
		allowed.append(Rect2(at.x - size.x / 2.0 - 2.0, at.z - size.z / 2.0 - 1.5, size.x + 3.5, size.z + 3.0))
	var outside := []
	for p in points:
		if not allowed.any(func(r: Rect2) -> bool: return r.has_point(Vector2(p.x, p.z))):
			outside.append(p)
			if outside.size() > 5:
				break
	_check("binalar yer izlerinin dışına taşmaz", points.size() > 1000 and outside.is_empty(), outside)
	for i in BaseModel.HANGARS.size():
		var spec: Dictionary = BaseModel.HANGARS[i]
		var at: Vector3 = spec["at"]
		var size: Vector3 = spec["size"]
		var front := at.x - size.x / 2.0
		var top := 0.0
		var in_door := []
		var half_door := (size.z - 6.0) / 2.0 - 0.05
		for p in points:
			if absf(p.x - at.x) < size.x / 2.0 + 0.5 and absf(p.z - at.z) < size.z / 2.0 + 0.5:
				top = maxf(top, p.y)
			if spec["open"] and p.x > front - 1.0 and p.x < front + 0.7 and p.y > 0.7 and p.y < size.y - 0.85 \
					and absf(p.z - at.z) < half_door:
				in_door.append(p)
		var rise: float = spec["rise"]
		_check("hangar %d kemer tepesi kod çizimiyle aynı yükseklikte" % (i + 1),
			top > size.y + rise - 0.1 and top < size.y + rise + 0.7, [top, size.y + rise])
		if spec["open"]:
			_check("hangar %d kapı açıklığı boş (yükseklik %.1f)" % [i + 1, size.y - 0.8], in_door.is_empty(), in_door.slice(0, 5))
	base.free()


## Yolun sola ve sağa toplam dönüşü (derece, yuvarlanmış): [sol, sağ]. S çizen yolda ikisi de sıfırdan büyüktür.
func _turns(path: Array[Vector3]) -> Array:
	var left := 0.0
	var right := 0.0
	for i in range(1, path.size() - 1):
		var angle := (path[i] - path[i - 1]).signed_angle_to(path[i + 1] - path[i], Vector3.UP)
		if angle > 0.0:
			left += angle
		else:
			right -= angle
	return [snappedf(rad_to_deg(left), 0.1), snappedf(rad_to_deg(right), 0.1)]


## Yolun parçalarını gövde boyu ve kanat açıklığıyla süpürür; çakışan engelleri döndürür.
func _blocked(base: Node3D, path: Array[Vector3], half_span: float, half_length: float) -> Array:
	var blocked: Array = []
	for rect: Rect2 in base.obstacles:
		var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)])
		for i in path.size() - 1:
			var a := Vector2(path[i].x, path[i].z)
			var b := Vector2(path[i + 1].x, path[i + 1].z)
			var along := a.direction_to(b) * half_length
			var side := a.direction_to(b).orthogonal() * half_span
			var swept := PackedVector2Array([a - along + side, b + along + side, b + along - side, a - along - side])
			if not Geometry2D.intersect_polygons(swept, corners).is_empty():
				blocked.append([rect, i, path[i]])
				break
	return blocked


## Yeni kayıt: 3 TB2 ve 1 ANKA; İHA-01 ile "Örnek B".
func _start() -> Node:
	DirAccess.remove_absolute(SaveService.path)
	var state: RefCounted = SaveService.load_or_create(_catalog)["state"]
	state.add_aircraft(_catalog, "uav_anka")
	state.credits = 1000
	SaveService.save(state)
	SceneFlow.start_mission(self, _catalog, {"light": 4}, "clear", "sample_standard", "ac_1")
	for i in 5:
		await process_frame
	current_scene.set_process(false)
	return current_scene


func _run(scene: Node, seconds: float) -> void:
	for i in int(round(seconds / 0.1)):
		scene._clock.elapsed += 0.1
		scene._advance(0.1)
		scene.refresh_view()


func _swap() -> void:
	var scene: Node = await _start()
	var normal: float = scene._aircraft.get_service_seconds()
	scene._aircraft.hangar_damaged = true
	scene._aircraft.restart_service()
	_check("hasarlı hangar ikmali yarı yarıya uzatır", is_equal_approx(scene._aircraft.get_service_remaining(), normal * 1.5), normal)
	scene._aircraft.hangar_damaged = false
	_check("onarım sonraki işlemi hızlandırır, süren ikmali değiştirmez", scene._aircraft.get_service_seconds() == normal
		and is_equal_approx(scene._aircraft.get_service_remaining(), normal * 1.5), normal)
	_run(scene, normal * 1.5 + 0.1)
	var aircraft: Node2D = scene._aircraft
	var panel: PanelContainer = scene._hud.hangar_panel
	scene._hud._process(0.0)
	_check("yerde Hangar düğmesi görünür", scene._hud.hangar_button.visible, [])
	scene._hud.hangar_button.pressed.emit()
	_check("pencere açılır, dört uçak listelenir", panel.visible and not panel.forced and panel.aircraft_buttons.size() == 4,
		panel.aircraft_buttons.keys())
	_check("varsayılan: şu anki uçak ve yüklemesi", panel.selected_uid == "ac_1" and panel.get_loadout() == {"light": 4},
		[panel.selected_uid, panel.get_loadout()])
	var other: String = scene._roster.entries[3]["uid"]
	panel.select_aircraft(other)
	panel.change_count("light", -1)
	panel.apply_button.pressed.emit()
	_check("uygulayınca hangar ziyareti başlar", not panel.visible and aircraft.state == aircraft.State.SERVICING
		and aircraft.get_hangar_progress() == 0.0, [aircraft.state, aircraft.get_hangar_progress()])
	_check("ziyarette hareket, atış ve yeni değişim yok", not aircraft.command_move(aircraft.position + Vector2(500, 0))
		and not scene.request_hangar("ac_2", {}), [])
	var base: Vector3 = scene.aircraft_view.position
	var arms: Array = scene.world.base._signal_arms
	_run(scene, 3.0)
	_check("hangara girişte işaret çubukları aşağıda", arms[1].rotation.z < 0.2, arms[1].rotation.z)
	_check("çekici çıkış hangarına gider", scene.world.base._exit_tug.position.x > BaseModel.TUG_BAY.x
		and scene.world.base._exit_tug.position.x < BaseModel.EXIT_START.x, scene.world.base._exit_tug.position)
	_check("eski uçak hangara doğru gider", aircraft.aircraft_id == "uav_tb2" and scene.aircraft_view.position.distance_to(base) > 40.0,
		[aircraft.aircraft_id, scene.aircraft_view.position.distance_to(base)])
	_run(scene, 3.0)
	_check("çıkışta görevli iki kolunu simetrik kaldırır", arms[1].rotation.z > 1.0
		and is_equal_approx(arms[0].rotation.z, -arms[1].rotation.z), arms[1].rotation.z)
	var tug: Node3D = scene.world.base._exit_tug
	var bar: Node3D = scene.world.base._tow_bar
	var axle: Vector3 = scene.aircraft_view.to_global(scene.aircraft_view.tow_axle)
	_check("çekme çubuğu ANKA ön aksına bağlı", tug.visible and bar.visible
		and bar.to_global(Vector3.RIGHT).distance_to(axle) < 0.05, [bar.to_global(Vector3.RIGHT), axle])
	_check("ortada uçak değişir: ANKA", aircraft.aircraft_id == "uav_anka" and scene.aircraft_uid == other
		and scene._controller._context["aircraft_uid"] == other, [aircraft.aircraft_id, scene.aircraft_uid])
	_check("yeni uçağın sensörü, hızı ve yüklemesi", float(aircraft.sensors["scan_radius"]) == 900.0
		and aircraft.get_ammo("light") == 3, [aircraft.sensors, aircraft.get_ammo("light")])
	var anka: Dictionary = _catalog.get_aircraft("uav_anka")
	_check("tavan yeni uçağın", scene.altitude._settings["altitudes"][3]["meters"] == float(anka["altitude"]["ceiling_m"]), [])
	_run(scene, 1.0)
	_check("pist dönüşünden önce çekici ayrılır", not bar.visible and tug.position.x < 45, tug.position)
	_run(scene, 3.5)
	_check("çekici pist dışında park eder", tug.position.is_equal_approx(BaseModel.TUG_BAY), tug.position)
	_check("ziyaret bitince kapılar kapanır ve çalışma ışıkları normale döner",
		scene.world.base._curtains.all(func(c): return c.visible and is_equal_approx(c.scale.y, 1.0))
		and scene.world.base._hangar_lights.all(func(l): return l.light_energy == scene.world.base._lamp_energy), [])
	_check("10 sn sonunda hazır, pistte", aircraft.state == aircraft.State.READY and aircraft.get_hangar_progress() < 0.0
		and scene.aircraft_view.visible and scene.aircraft_view.position.distance_to(base) < 5.0,
		[aircraft.state, scene.aircraft_view.position.distance_to(base)])
	_check("yeni uçak kalkar", aircraft.command_move(aircraft.position + Vector2(400, 0)), [])
	_check("hazır uçağa son işaret verildi", arms[1].rotation.z > 2.3, arms[1].rotation.z)
	_run(scene, 8.0)
	_check("kalkıştan sonra görevli beklemeye döner", arms[1].rotation.z < 0.2, arms[1].rotation.z)
	_check("havada Hangar düğmesi yok, değişim reddedilir", not scene.request_hangar("ac_1", {}), [])
	# Aynı uçakta yalnız mühimmat
	aircraft.position = aircraft.get_base_position()
	aircraft.phase = aircraft.Phase.PARKED
	aircraft.state = aircraft.State.READY
	_check("aynı uçakta mühimmat değişir", scene.request_hangar(other, {"light": 2}) and aircraft.get_ammo("light") == 2
		and aircraft.get_hangar_progress() < 0.0 and aircraft.state == aircraft.State.SERVICING, [aircraft.get_ammo("light")])
	_check("sığmayan yükleme reddedilir", not scene.request_hangar(other, {"light": 99}), [])
	_run(scene, 11.0)
	# Hasarlı bırakılan uçak tamire girer
	aircraft.apply_damage(40)
	var hp: int = aircraft.hp
	scene._clock.set_speed(0.0)   # duraklatılmışken seçim oyunu sürdürür (KURALLAR §177)
	_check("hasarlıyken değişim; duraklatılmış oyun seçimle sürer", scene._clock.is_paused() and scene.request_hangar("ac_2", {"light": 1})
		and not scene._clock.is_paused(), scene._clock.multiplier)
	_run(scene, 11.0)
	_check("hasarlı bırakılan seçilemez", scene._roster.block_reason(other) == "repair"
		and not scene.request_hangar(other, {}), scene._roster.block_reason(other))
	_check("hasarsız bırakılan yeniden seçilir", scene._roster.block_reason("ac_1") == "", [])
	scene._controller.abandon()
	for i in 5:
		await process_frame
	var state: RefCounted = SaveService.load_or_create(_catalog)["state"]
	var stored: Dictionary = state.get_aircraft(other)
	_check("görev sonunda hasarlı uçak tamire girer", int(stored["hp"]) == hp and int(stored["repair_days"]) > 0, stored)
	_check("sonuç ekranı diğer uçağı yazar", current_scene.result["fleet"]["others"].size() == 1
		and current_scene.result["aircraft_uid"] == "ac_2", current_scene.result["fleet"])


func _replacement() -> void:
	var scene: Node = await _start()
	var aircraft: Node2D = scene._aircraft
	aircraft.command_move(aircraft.position + Vector2(600, 0))
	_run(scene, 6.0)
	aircraft.apply_damage(10000)
	_run(scene, 1.0)
	_check("yedek varken düşmek görevi bitirmez", scene._controller.status == scene._controller.Status.RUNNING, scene._controller.status)
	scene.offer_replacement()
	var panel: PanelContainer = scene._hud.hangar_panel
	_check("yedek penceresi açılır, oyun durur", panel.visible and panel.forced and scene._clock.multiplier == 0.0
		and panel.aircraft_buttons["ac_1"].disabled, [panel.visible, scene._clock.multiplier])
	panel.apply_button.pressed.emit()
	_check("yedek hangardan çıkar", not aircraft.is_disabled and aircraft.hp == aircraft.max_hp and aircraft.is_docked()
		and is_equal_approx(aircraft.get_hangar_progress(), 0.5) and scene._clock.multiplier > 0.0,
		[aircraft.is_disabled, aircraft.get_hangar_progress()])
	scene.refresh_view()
	_check("yedek hangarın içinden başlar", not scene.aircraft_view.visible, [])
	_run(scene, 11.0)
	_check("yedek pistte hazır ve görünür", aircraft.state == aircraft.State.READY and scene.aircraft_view.visible, aircraft.state)
	# Hedefler bitmiş olsa da yedek uçup inmeden görev kazanılmaz
	for object in scene._ground_objects:
		if not scene._air_defenses.has(object):
			object.apply_damage(10000)
	_run(scene, 1.0)
	_check("yedek uçmadan görev başarılı sayılmaz", scene._controller.status == scene._controller.Status.RUNNING, scene._controller.status)
	aircraft.command_move(aircraft.position + Vector2(400, 0))
	_run(scene, 8.0)
	aircraft.command_move(aircraft.get_base_position())
	for i in 900:
		_run(scene, 0.1)
		if scene._controller.status != scene._controller.Status.RUNNING:
			break
	_check("inince görev başarılı", scene._controller.status == scene._controller.Status.COMPLETED, scene._controller.status)
	for i in 5:
		await process_frame
	var state: RefCounted = SaveService.load_or_create(_catalog)["state"]
	_check("düşen uçak hangardan silinir", state.get_aircraft("ac_1").is_empty() and state.aircraft.size() == 3, state.aircraft)


func _no_spare() -> void:
	DirAccess.remove_absolute(SaveService.path)
	SceneFlow.start_mission(self, _catalog, {"light": 2}, "clear", "sample_standard")
	for i in 5:
		await process_frame
	var scene := current_scene
	scene.set_process(false)
	_check("hangarsız görevde yalnız eldeki uçak", scene._roster.entries.size() == 1 and scene._roster.spares().is_empty(), [])
	scene._aircraft.apply_damage(10000)
	_run(scene, 0.5)
	_check("yedek yoksa görev biter", scene._controller.status == scene._controller.Status.FAILED, scene._controller.status)


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
