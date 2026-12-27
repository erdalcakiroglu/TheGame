extends "res://scripts/core/mission_scene.gd"
## Görev sahnesi. Görev mantığı (uçuş, süre, enerji, panel, sonuç, kayıt) mission_scene.gd'den devralınır;
## burada aynı durum 3D'de gösterilir, yükseklik eklenir ve fare komutları alınır.
## Harita 3D'de büyütülür; savunma, sensör ve atış arazinin görüş hattını sorar (KURALLAR §42).
## Hava koşulu 3D gökyüzü, pus ve yağmurla gösterilir; kanat altında seçilen yükleme görünür.

const Quality := preload("res://scripts/view3d/quality.gd")
const QualityControl := preload("res://scripts/ui/quality_control.gd")
const SteeringIndicator := preload("res://scripts/ui/steering_indicator.gd")
const ViewSettings := preload("res://scripts/view3d/view_settings.gd")
const TerrainModel := preload("res://scripts/view3d/terrain_model.gd")
const WorldView := preload("res://scripts/view3d/world_3d.gd")
const AircraftView := preload("res://scripts/view3d/aircraft_view.gd")
const CameraRig := preload("res://scripts/view3d/camera_rig.gd")
const AltitudeControl := preload("res://scripts/ui/altitude_control.gd")
const AltitudeSystem := preload("res://scripts/systems/altitude_system.gd")
const Models := preload("res://scripts/view3d/models.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")
const GroundTargetView := preload("res://scripts/view3d/ground_target_view.gd")
const BasePartView := preload("res://scripts/view3d/base_part_view.gd")
const BURNT_OUT_AGE := 1000.0   # sn: bu yaştaki yangın sönmüş ve dumanı dağılmıştır (yalnız görüntü)
const OnboardDefenseView := preload("res://scripts/view3d/onboard_defense_view.gd")
const CampLayout := preload("res://scripts/view3d/camp_layout.gd")
const Effects3D := preload("res://scripts/view3d/effects_3d.gd")
const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const GroundRing := preload("res://scripts/view3d/ground_ring.gd")
const SensorRays := preload("res://scripts/view3d/sensor_rays.gd")
const MapVariant := preload("res://scripts/view3d/map_variant.gd")
const DefenseView := preload("res://scripts/view3d/defense_view.gd")
const CoverageView := preload("res://scripts/view3d/coverage_view.gd")
const OverlayClearing := preload("res://scripts/view3d/overlay_clearing.gd")
const SightRules := preload("res://scripts/systems/sight_rules.gd")
const FogView3D := preload("res://scripts/view3d/fog_view_3d.gd")
const Daytime := preload("res://scripts/view3d/daytime.gd")
const Weather3D := preload("res://scripts/view3d/weather_3d.gd")
const FlightHud := preload("res://scripts/ui/flight_hud.gd")
const TargetWindow := preload("res://scripts/view3d/target_window.gd")
const ShipTargetView := preload("res://scripts/view3d/ship_target_view.gd")
const ShipModels := preload("res://scripts/view3d/ship_models.gd")
const TargetReticle := preload("res://scripts/ui/target_reticle.gd")
const TargetMarks := preload("res://scripts/ui/hud/target_marks.gd")
const MunitionChoice := preload("res://scripts/systems/munition_choice.gd")
const OptionsStore := preload("res://scripts/core/options_service.gd")
const TacticalMap := preload("res://scripts/ui/tactical_map.gd")
const UiFormat := preload("res://scripts/ui/kit/ui_format.gd")
const RadarScope := preload("res://scripts/ui/radar_scope.gd")
const BaseModel := preload("res://scripts/view3d/base_model.gd")
const BaseRaid := preload("res://scripts/view3d/base_raid.gd")
var _base_raid: BaseRaid
var _resupply_button: Button
const SitePlan := preload("res://scripts/view3d/site_plan.gd")
const RoadPlanner := preload("res://scripts/view3d/road_planner.gd")
const RoadView := preload("res://scripts/view3d/road_view.gd")
const RoadTraffic := preload("res://scripts/view3d/road_traffic.gd")
const PackageRoads := preload("res://scripts/view3d/package_roads.gd")
const NavalTraffic := preload("res://scripts/view3d/naval_traffic.gd")
var basin_view: Node3D
var naval_traffic: NavalTraffic
const SceneryView := preload("res://scripts/view3d/scenery_view.gd")
const Packages := preload("res://scripts/data/content_packages.gd")
const RecoveryZoneView := preload("res://scripts/view3d/recovery_zone_view.gd")

const WEATHER_VISUAL_SALT := 0x5A5A5A   # görsel rastgelelik akışı, oyun zarlarından ayrı
const TRAFFIC_SALT := 11   # yol trafiğinin görsel akışı (harita seed'inden)
const CLICK_SLOP := 6.0   # sol düğme bu kadar piksel oynadıysa tık değil kamera sürüklemesidir

var terrain: RefCounted      # TerrainModel
var altitude: RefCounted     # AltitudeSystem
var _guide_start_level := -1   # eğitim adımı "yükseklik değişti" için başlangıç kademesi
var world: Node3D
var aircraft_view: Node3D
var camera_rig: Node3D
var flight_hud: Control       # içeriden görünümün göstergeleri
var target_reticle: Control   # hedef işaretleri ve atak nişangahı
var shown_health := 1.0       # görüntüdeki can payı: isabet görüntüde uçağa varınca düşer (duman ve alev için)
var _damage_wait := 0.0
var _crash_wait := 0.0
var radar_scope: Control
var _dust_wait := 0.0
var _boost_wait := 0.0
var recovery_zone: Node3D   # paraşütle inen uçağın toplama alanı işareti (KURALLAR §70)
var effects_3d: Node3D
var sight: RefCounted         # SightRules
var coverage: Node3D
var overlay_clearing := OverlayClearing.new()   # örtüler hedeflerin çevresinde saydamlaşır (KURALLAR §66)
var part_effects: Effects3D    # üs parçalarının küçültülmüş efekt katmanı (KURALLAR §115)
var _part_scale := 1.0
var target_views := {}        # instance_id -> GroundTargetView
var onboard_views := {}       # gemideki savunmanın instance_id -> OnboardDefenseView (KURALLAR §67)
var camp_spots: Array = []    # hedeflerin çevresindeki kışla ve yatakhaneler (CampLayout)
var _camp_scale := 1.0        # kışla ve askerin çizim ölçeği: araçlarla aynı (§204); eski haritada model_scale
var roads: RefCounted = null       # RoadPlanner; haritada yol yoksa null (KURALLAR §91)
var traffic: Node3D = null         # RoadTraffic
var scenery: Node3D = null         # SceneryView: tank ve topçu bataryaları (KURALLAR §93)
var range_rings := {}         # mühimmat_id -> GroundRing
var fog_3d: MeshInstance3D    # keşfedilmemiş alanın örtüsü
var scan_ring: MeshInstance3D
var min_range_ring: MeshInstance3D   # seçili mühimmatın asgari menzili
var camera_cone: MeshInstance3D
## Yardımcı çizgiler (menzil yayları, sensör ve kamera alanı) oyuncu ayarıdır; HUD tutar ve saklar (KURALLAR §186).
var sensor_overlay_enabled: bool:
	get:
		return _hud != null and _hud.guides
var auto_munition := true      # hedefe göre uygun mühimmat kendiliğinden seçilir (KURALLAR §169; ayarlardan kapatılır)
var _manual_pick := false      # oyuncu mühimmatı elle seçti: o hedef için otomatik seçim susar
var _manual_target: Node2D = null
var _target_states := {}       # instance_id -> [durum, hesaplandığı kare]: hedef çerçevesinin rengi
var sensor_rays: MeshInstance3D   # burundaki sensörden yerdeki koniye ışınlar
var attack_target: Node2D = null   # atak dairesindeki hedef (KURALLAR §57)
var attack_pending := false        # atış, menzil ve görüş uygun olunca kendiliğinden yapılacak
var _pending_reason := ""           # bekleyen atışın son engeli: aynı uyarı yinelenmez
var _attack_wait := 0.0
const ATTACK_CHECK_SECONDS := 0.25
var _confirm_target: Node2D        # ikinci tıklaması beklenen hedef (§138)
var _confirm_until := 0
const ATTACK_WAIT_REASONS := ["out_of_range", "too_low", "too_close", "wrong_side", "beyond_camera", "no_line_of_sight"]
var weather_3d: Node3D
var quality_control: HBoxContainer
var _quality := Quality.new()
var _quality_tick := 0
var altitude_control: HBoxContainer
var steering_indicator: Control
var steering := false        # sol tuş basılı çekiliyor
var stick := Vector2.ZERO    # x: sağa dönüş, y: yükselme; -1 … 1

var _target_marker: MeshInstance3D
var target_window: Control         # atakta hedefin sensör görüntüsü (KURALLAR §66)
var _window_target: Node2D = null   # pencerede izlenen hedef (saldırı bitince enkaz bir süre kalır)
var tactical_map: Control = null   # büyük harita ve üsse dön (§130); yalnız gerçek ölçekli haritada
var _map_size := Vector2.ZERO
var hover_target: Node2D = null       # farenin üstünde durduğu hedef (KURALLAR §121)
var inspected_target: Node2D = null   # sol tıkla bilgisi açılan hedef
var hover_point: Variant = null       # testler için: fare yerine kullanılacak ekran noktası
var _window_down := -1.0            # izlenen hedefin düştüğü oyun saati; -1: düşmedi
var _view_elapsed := 0.0
var _view_settings: Dictionary
var _base_view_settings: Dictionary   # uçağın tavanı uygulanmamış ayarlar
var _in_hangar_visit := false
var daytime_id := ""   # bu görevin gün saati (görünüm); ilk kullanımda belirlenir
var _shot_points: Array = []   # yoldaki mühimmatların çizildiği varış noktaları
var _press_at := Vector2.INF


func _ready() -> void:
	super()
	if _clock == null:
		return   # temel sahne hatayı zaten gösterdi
	if not ViewSettings.is_supported():
		_clock.set_speed(0.0)
		_clock = null
		_show_errors(PackedStringArray([Texts.t("error.terrain_plugin")]))
		return
	var errors := PackedStringArray()
	var view_settings := ViewSettings.read(errors)
	if view_settings.is_empty():
		_clock.set_speed(0.0)
		_clock = null
		_show_errors(errors)
		return
	var mission_data := _get_mission_data()
	var map_data := _get_map_data(str(mission_data["map_id"]))
	view_settings = ViewSettings.for_map(view_settings, map_data)
	_ground_objects_root.visible = false   # mantık düğümleri çizilmez
	_aircraft.visible = false
	if SitePlan.is_enabled(view_settings, str(map_data["id"])):
		for spawn in mission_data.get("air_defense_spawns", []):
			var at := _find_ground_object(spawn["id"]).position
			spawn["position"] = [at.x, at.y]
		map_data["level_sites"] = SitePlan.level_sites(mission_data, catalog, view_settings)
	terrain = TerrainModel.new()
	terrain.build(map_data, view_settings)
	_map_size = Vector2(map_data["world_size"][0], map_data["world_size"][1])
	world = WorldView.new()
	add_child(world)
	_base_view_settings = view_settings
	view_settings = AltitudeSystem.for_aircraft(view_settings, catalog.get_aircraft(_aircraft.aircraft_id)["altitude"], _unit_m)
	_view_settings = view_settings
	# Binalar dünya kurulmadan yerleşir: ağaçlar bina yerlerinden de temizlenir.
	# Paket haritasında yükseklik arazi yüklenince okunabilir: kışlalar dünya kurulduktan sonra yerleşir, ağaçlar
	# önceden hedefin çevresindeki halkadan temizlenir (§210). Kışla ve asker de araç ölçeğiyle çizilir (§204).
	var late_camps: bool = map_data.has("terrain_path")
	_camp_scale = _unit_draw("")
	var camp_ratio := _camp_scale / float(_view_settings["model_scale"])
	if not late_camps:
		camp_spots = CampLayout.plan(terrain, _ground_objects, _view_settings["camp"], _camp_scale, camp_ratio)
	_plan_roads(mission_data, str(map_data["id"]))
	var discs := _clear_discs(mission_data)
	if late_camps:
		discs.append_array(CampLayout.clearing(_ground_objects, _view_settings["camp"], _camp_scale, camp_ratio))
	world.build(terrain, map_data, _view_settings,
		_ground_objects.map(func(o): return o.position) + camp_spots.map(func(spot): return spot["position"]), discs)
	if late_camps:
		camp_spots = CampLayout.plan(terrain, _ground_objects, _view_settings["camp"], _camp_scale, camp_ratio)
	if map_data.has("terrain_path") and terrain.dem == null:
		_clock.set_speed(0.0)
		_clock = null
		_show_errors(PackedStringArray([Texts.t("error.map_data")]))
		return
	if _controller.route != null:
		basin_view = preload("res://scripts/view3d/basin_view.gd").new()
		world.add_child(basin_view)
		basin_view.build(world, _controller.route)
	if naval_patrol != null:
		naval_traffic = NavalTraffic.new()
		world.add_child(naval_traffic)
		naval_traffic.build(naval_patrol)
		naval_traffic.list_deg = _view_settings.get("effects", {}).get("ship_list_deg", [])
	effects_3d = Effects3D.new()
	add_child(effects_3d)
	effects_3d.setup(_clock, int(map_data["seed"]) + 7)
	effects_3d.ground_height = terrain.get_surface
	# Üs parçaları gerçek ölçektedir (1 birim = 10 m): patlama, alev ve duman küçültülmüş ikinci katmanda çizilir.
	# Katmanın bir birimi `base_part_effects_unit_m` metre sayılır; ölçek haritanın `unit_m` değerinden türer (§117).
	_part_scale = float(view_settings.get("base_part_effects_unit_m", 12.0)) / float(map_data.get("unit_m", 10.0)) \
			* float(map_data.get("visual_scale", 1.0))
	part_effects = Effects3D.new()
	add_child(part_effects)
	part_effects.setup(_clock, int(map_data["seed"]) + 11)
	part_effects.scale = Vector3.ONE * _part_scale
	part_effects.ground_height = func(point: Vector2) -> float: return terrain.get_surface(point * _part_scale) / _part_scale
	part_effects.fire = view_settings["effects"]
	aircraft_view = AircraftView.new()
	aircraft_view.motion = view_settings["aircraft_motion"]
	aircraft_view.vapor_settings = view_settings.get("jet_vapor", {})
	aircraft_view.ground_height = terrain.get_surface
	add_child(aircraft_view)
	var type_id: String = _aircraft.aircraft_id
	aircraft_view.setup(_aircraft, type_id, str(catalog.get_aircraft(type_id)["display_name"]),
		float(view_settings.get("aircraft_scale", view_settings["model_scale"])), view_settings.get("store_scale", {}), view_settings.get("store_shape", {}))
	altitude = AltitudeSystem.new(_aircraft, terrain, view_settings, aircraft_view.rest)
	if _aircraft.free_flight:
		altitude.altitude = maxf(altitude.altitude, altitude.wanted_height())
	sight = SightRules.new(_aircraft, terrain, altitude, view_settings)
	sight.unit_m = _unit_m
	_defense_system.detector = sight
	_combat.sight = sight
	if _unit_m > 0.0 and view_settings.has("release"):   # bırakma zarfı (KURALLAR §122)
		_combat.unit_m = _unit_m
		_combat.release_rules = view_settings["release"]
		_combat.height_above = height_above
	_fog.sight = sight
	effects_3d.heat_material = TargetWindow.make_heat_material()   # termal sensör görüntüsünde sıcak cisim (KURALLAR §66)
	_setup_scenery(mission_data, int(map_data["seed"]))   # hedeflerden önce: hedef olan birlikler ona bağlanır (§162)
	_setup_targets()
	overlay_clearing.setup(view_settings["overlay_clearing"])
	_setup_rings()
	_setup_fog_view()
	coverage = CoverageView.new()
	coverage.mesh_layers = TargetWindow.OVERLAY_LAYER
	world.add_child(coverage)
	coverage.setup(_air_defenses, sight, terrain, altitude, view_settings, overlay_clearing.make_material(Color(CoverageView.COLOR, float(view_settings.get("coverage_alpha", CoverageView.COLOR.a))), false, true))
	recovery_zone = RecoveryZoneView.new()
	world.add_child(recovery_zone)
	recovery_zone.build(_aircraft.get_recovery_point(), float(map_data["recovery_zone"]["radius"]), terrain.get_surface)
	recovery_zone.visible = _aircraft.uses_recovery()
	aircraft_view.update(altitude.altitude, 0.0)
	camera_rig = CameraRig.new()
	add_child(camera_rig)
	camera_rig.setup(_aircraft, aircraft_view, terrain, view_settings["chase_camera"])
	_connect_shake(view_settings["effects"])
	_setup_weather_3d(int(map_data["seed"]))
	_setup_target_marker()
	_setup_quality()
	_connect_altitude()
	_setup_steering()
	_connect_crash()
	_aircraft.launched.connect(_on_launch_blast)
	var daytime: Dictionary = _view_settings["daytime"]
	if fog_3d != null:
		Daytime.shade_cover(daytime, _resolve_daytime(), fog_3d.material_override)
	if coverage.get("_material") is ShaderMaterial:
		Daytime.shade_danger(daytime, _resolve_daytime(), coverage._material)
	sensor_rays.set_fan_scale(Daytime.sensor_scale(daytime, _resolve_daytime()))
	_hud.instrument_panel.altitude_system = altitude
	_hud.instrument_panel.sight = sight
	_hud.target_info.combat = _combat
	_hud.target_info.attack_pressed.connect(attack_inspected)
	auto_munition = OptionsStore.load_auto_munition()
	_hud.munition_picked.connect(_on_munition_picked)
	target_window = TargetWindow.new()
	target_window.setup(_view_settings["target_window"])
	camera_rig.camera.set_cull_mask_value(TargetWindow.HEAT_LAYER, false)   # sıcak katman yalnız termal pencerede çizilir
	_hud.add_target_window(target_window)
	_setup_inside_view()
	_aircraft.select()   # 3D'de tek araç hep seçilidir
	if not resume_data.is_empty():
		restore_state(resume_data["state"])
	else:
		apply_world()
		for view in target_views.values():   # kalıcı bölgeden gelen hasar görüntüye de yansır
			view.show_damage(view.target.get_state_index(), view.target.hp)
	var raid_size := int(mission_data.get("base_raid", 0))
	if raid_size > 0:
		_base_raid = BaseRaid.new()
		_base_raid.automatic_resupply = mission_id == "basin_final"
		var reloaded := bool(resume_data.get("state", {}).get("battery_reloaded", false))
		_base_raid.setup(world.base, effects_3d, raid_size, _clock.elapsed, reloaded)
		_aircraft.hangar_damaged = _base_raid.hangar_damaged
		_base_raid.hangar_changed.connect(func(damaged):
			_aircraft.hangar_damaged = damaged
			if not damaged:
				_hud.show_message(Texts.t("raid.hangar_ready")))
		_controller.base_hp = _base_raid.hp
		_resupply_button = Button.new()
		_resupply_button.focus_mode = Control.FOCUS_NONE
		_hud.hangar_button.get_parent().add_child(_resupply_button)
		_resupply_button.pressed.connect(_resupply_battery)
		_refresh_battery()
		_base_raid.alert.connect(func(count): _hud.show_message(Texts.t("raid.alert", [count])))
		_base_raid.alert.connect(func(_count): _sound_alarm())
		_base_raid.auto_reloaded.connect(func():
			_hud.show_message(Texts.t("raid.auto_reloaded"))
			_event_log.record(_clock.elapsed, "base", "battery_reloaded", {"automatic": true}))
		_base_raid.intercepted.connect(func(index):
			_event_log.record(_clock.elapsed, "base", "drone_intercepted", {"index": index}))
		_base_raid.cleared.connect(func(count):
			if _base_raid.can_resupply(_clock.elapsed):
				if _base_raid.automatic_resupply:
					_hud.show_message(Texts.t("raid.auto_hint"))
				else:
					_hud.show_message(Texts.t("raid.reload_hint", [_base_raid.ammo]))
			else:
				_hud.show_message(Texts.t("raid.clear", [count])))
		_base_raid.hit.connect(func(hp):
			_hud.show_message(Texts.t("raid.hit_hangar" if _base_raid.hangar_damaged else "raid.hit", [hp]))
			_event_log.record(_clock.elapsed, "base", "base_hit", {"hp": hp}))
	if not resume_data.is_empty():
		effects_3d.restore_burn_ages(resume_data["state"].get("burn_ages", {}))
		part_effects.restore_burn_ages(resume_data["state"].get("burn_ages", {}))
	else:
		# Önceki sortilerde vurulmuş üs parçaları (kalıcı bölge, KURALLAR §115) çoktan sönmüştür: yeniden tutuşmaz.
		var burnt_out := {}
		for key: String in part_effects.burn_ages():
			burnt_out[key] = BURNT_OUT_AGE
		part_effects.restore_burn_ages(burnt_out)


func _refresh_battery() -> void:
	_resupply_button.visible = _base_raid.can_resupply(_clock.elapsed)
	if _resupply_button.visible:
		var seconds := ceili(_base_raid.reload_deadline() - _clock.elapsed)
		_resupply_button.text = Texts.t("raid.auto_reload" if _base_raid.automatic_resupply else "raid.reload", [_base_raid.ammo, seconds])


func _resupply_battery() -> void:
	if _controller.status == _controller.Status.RUNNING and _base_raid.resupply(_clock.elapsed):
		_refresh_battery()
		_hud.show_message(Texts.t("raid.reloaded"))
		_event_log.record(_clock.elapsed, "base", "battery_reloaded", {})


## Yol ağı ağaçlardan önce planlanır: ağaçlar yollardan da temizlenir. Yalnız `view3d.json › maps › roads` açık haritada.
func _plan_roads(mission_data: Dictionary, map_id: String) -> void:
	var config: Dictionary = _view_settings["maps"].get(map_id, {})
	if not bool(config.get("roads", false)):
		return
	roads = RoadPlanner.new()
	var prefix := str(config.get("road_site_prefix", ""))
	var sites: Array = _ground_objects
	if not prefix.is_empty():
		sites = sites.filter(func(o): return o.instance_id.begins_with(prefix))
	roads.plan(terrain, sites, camp_spots, mission_data.get("scenery", []), _pad_top, _view_settings)
	roads.cut_terrain()


## Yolun bağlandığı yükseklik: beton sahanın üstü; dağ deposunda avlu.
func _pad_top(object: Node2D) -> float:
	return _target_ground(object).y + (TargetModels.PAD_TOP if TargetModels.PADDED.has(object.get_shape()) else 0.0)


## Ağaç dikilmeyen daireler: yollar, batarya sahaları ve dağ deposunun kayası.
func _clear_discs(mission_data: Dictionary) -> Array:
	var discs: Array = []
	if roads != null:
		for edge in roads.edges:
			var reach: float = roads.half_width(str(edge["kind"])) + float(_view_settings["roads"]["tree_clearance"])
			for point in edge["path"]:
				discs.append([point, reach])
	for item in mission_data.get("scenery", []):
		var half: Array = _view_settings["scenery"][str(item["kind"])]["half"]
		var side: Vector2 = SitePlan.facing(float(item["facing_deg"])).orthogonal()
		for k in [-0.7, -0.35, 0.0, 0.35, 0.7]:
			discs.append([Vector2(item["position"][0], item["position"][1]) + side * float(half[0]) * k, float(half[1]), "site"])
		if str(item["kind"]) == "bridge":   # tabliye boyunca: vadideki ağaç köprünün içinden çıkmaz (§193)
			var look: Dictionary = _view_settings["scenery"]["bridge"]
			var along: Vector2 = SitePlan.facing(float(item["facing_deg"]))
			var span := float(item.get("span", look["span"]))
			var reach := float(look["width"]) * 0.5 + float(_view_settings["roads"]["tree_clearance"])
			for step in int(span / reach) + 2:
				var share := float(step) / float(int(span / reach) + 1) - 0.5
				discs.append([Vector2(item["position"][0], item["position"][1]) + along * span * share, reach, "site"])
	for object in _ground_objects:
		if object.get_shape() == "tunnel":
			for k in [-0.8, 0.0, 0.8]:
				var disc: Array = [object.position + object.facing * object.get_visual_size() * k, object.get_visual_size() * 1.1]
				if _unit_m > 0.0:   # paket haritasında yalnız "site" işaretli daireler temizlenir (§181)
					disc.append("site")
				discs.append(disc)
	# Gerçek ölçekli haritada sabit batarya mevzisi (§156): büyütülmüş araçların arasında ağaç kalmaz.
	var site_share := float(_view_settings.get("target_visual_scale", {}).get("site_clear", 0.0))
	for defense in _air_defenses:
		if site_share > 0.0 and _is_real_defense(defense) and defense.get_heading() == Vector2.ZERO:
			discs.append([defense.position, defense.get_visual_size() * _unit_enlarge(defense.target_id) * site_share, "site"])
	return discs


## Paket haritasının servis yollarında araç trafiği (KURALLAR §180): yalnız görüntü. Köprü hedefi yıkılınca geçilmez.
func _setup_package_traffic(mission_data: Dictionary, map_seed: int) -> void:
	var nature: Node3D = world.vegetation
	if nature == null or nature.get("road_paths") == null or nature.road_paths.is_empty() or not _view_settings.has("package_traffic"):
		return
	var bridges: Array = []
	for item: Dictionary in mission_data.get("scenery", []):
		if str(item["kind"]) != "bridge":
			continue
		var at := Vector2(item["position"][0], item["position"][1])
		var half: Vector2 = SitePlan.facing(float(item["facing_deg"])) * float(item.get("span", _view_settings["scenery"]["bridge"]["span"])) * 0.5
		var owner_part := Packages.FIELD_PART + str(item["id"])
		var hit: Array = _ground_objects.filter(func(o): return o.part == owner_part)
		bridges.append({"from": at - half, "to": at + half, "object": hit[0] if not hit.is_empty() else null})
	var network := PackageRoads.new()
	network.build(nature.road_paths, nature.road_classes(), nature.road_tunnels(), bridges, terrain.get_surface, nature.road_style())
	traffic = RoadTraffic.new()
	world.add_child(traffic)
	traffic.build(network, terrain, _view_settings["package_traffic"], 1.0 / maxf(_unit_m, 1.0), map_seed + TRAFFIC_SALT, effects_3d.heat_material)
	effects_3d.blasted.connect(func(at: Vector3, _power: float): traffic.alarm(at))
	part_effects.blasted.connect(func(at: Vector3, _power: float): traffic.alarm(at * _part_scale))


## Bataryalar, yol yüzeyi ve trafik (yalnız görüntü).
func _setup_scenery(mission_data: Dictionary, map_seed: int) -> void:
	scenery = SceneryView.new()
	world.add_child(scenery)
	scenery.build(mission_data.get("scenery", []), terrain, _view_settings["scenery"], _unit_draw("scenery"), effects_3d.heat_material,
		_view_settings["soldiers"])
	if roads == null:
		_setup_package_traffic(mission_data, map_seed)
		return
	var surface := RoadView.new()
	world.add_child(surface)
	surface.build(roads, terrain, _view_settings["roads"], weather_id == "rain")
	traffic = RoadTraffic.new()
	world.add_child(traffic)
	traffic.build(roads, terrain, _view_settings["traffic"], float(_view_settings["model_scale"]), map_seed + TRAFFIC_SALT, effects_3d.heat_material)
	effects_3d.blasted.connect(func(at: Vector3, _power: float): traffic.alarm(at))


## Yeni uçak: model, yükseklik değerleri, görüş kuralları ve menzil halkaları yenilenir.
func _on_aircraft_changed(aircraft_data: Dictionary) -> void:
	_end_steering()
	_view_settings = AltitudeSystem.for_aircraft(_base_view_settings, aircraft_data["altitude"], _unit_m)
	aircraft_view.rebuild(str(aircraft_data["id"]), str(aircraft_data["display_name"]),
		float(_view_settings.get("aircraft_scale", _view_settings["model_scale"])))
	aircraft_view.visible = true
	camera_rig.wreck = false
	aircraft_view.set_body_visible(not camera_rig.inside)
	recovery_zone.visible = _aircraft.uses_recovery()
	altitude.reconfigure(_view_settings, aircraft_view.rest)
	sight.set_settings(_view_settings)
	coverage.set_levels(_view_settings)
	for munition_id in _aircraft.get_ammo_ids():
		if not range_rings.has(munition_id):
			range_rings[munition_id] = _make_ring(Color(1, 1, 1, 0.18), 2.0)
	aircraft_view.update(altitude.altitude, 0.0)


## Hangar ziyareti: ilk yarıda uçak pistten hangara girer, ikinci yarıda (yeni uçak) çıkış yolundan pistte
## dönüp kalkış yönünde üs noktasına gelir (KURALLAR §59).
func _update_hangar_visit() -> void:
	if world.base == null:
		return
	var progress: float = _aircraft.get_hangar_progress()
	if progress >= 0.0 or _in_hangar_visit:
		world.base.update_hangars(progress)
	if progress < 0.0:
		if _in_hangar_visit:
			world.base.update_tow(-1.0, Vector3.ZERO, Vector3.ZERO, 0.0)
			_in_hangar_visit = false
			aircraft_view.visible = true
		return
	_in_hangar_visit = true
	var pose := BaseModel.hangar_pose(progress * 2.0) if progress < 0.5 		else BaseModel.hangar_exit_pose((progress - 0.5) * 2.0)
	var at: Vector3 = world.base.to_global(pose["point"])
	at.y = world.base.global_position.y + aircraft_view.rest + 0.6
	var direction: Vector3 = world.base.global_basis * (pose["direction"] as Vector3)
	aircraft_view.set_ground_pose(at, atan2(-direction.x, -direction.z))
	aircraft_view.visible = not BaseModel.in_hangar(pose["point"])
	var axle: Vector3 = aircraft_view.tow_axle + Vector3.UP * (aircraft_view.rest + 0.6)
	world.base.update_tow(progress, pose["point"], Vector3.ZERO if _aircraft.uses_launcher() else axle, aircraft_view.nose_distance)


## Harita büyütülür ve yazılı konumlar birlikte kaydırılır (data/view3d.json › maps).
func _get_mission_data() -> Dictionary:
	var source: Dictionary = catalog.get_mission(mission_id)
	return source if source.is_empty() else MapVariant.mission_data(source, ViewSettings.read())


func _get_map_data(map_id: String) -> Dictionary:
	return MapVariant.map_data(catalog.get_map(map_id), ViewSettings.read())


func _setup_weather_3d(map_seed: int) -> void:
	world.set_wind(_wind_to)
	aircraft_view.wind_to = _wind_to
	recovery_zone.set_wind(_wind_to)
	var look: Dictionary = (_view_settings.get("weather", {}) as Dictionary).get(weather_id, {})
	effects_3d.drift = Vector3(_wind_to.x, 0, _wind_to.y) * float(catalog.get_weather(weather_id)["wind"]["speed"]) * 0.4
	part_effects.drift = effects_3d.drift
	if look.is_empty():
		return
	weather_3d = Weather3D.new()
	add_child(weather_3d)
	weather_3d.setup(world, look, _wind_to * float(catalog.get_weather(weather_id)["wind"]["speed"]),
		map_seed ^ WEATHER_VISUAL_SALT, camera_rig.camera, _clock)
	weather_3d.thunder.connect(func(): _sfx.play("thunder"))
	var daytime: Dictionary = _view_settings["daytime"]
	Daytime.apply(daytime, _resolve_daytime(), world, float(look["cloud_cover"]))
	if world.base != null:
		world.base.set_night(daytime_id == "night")
	if world.naval_bases != null:
		world.naval_bases.set_night(daytime_id == "night")
	if world.air_bases != null:
		world.air_bases.set_night(daytime_id == "night")
	effects_3d.night = daytime_id == "night"
	part_effects.night = effects_3d.night
	aircraft_view.night = daytime_id == "night"
	var jet_vapor: Dictionary = _view_settings.get("jet_vapor", {})
	aircraft_view.vapor.set_light(float(jet_vapor.get("daytime_light", {}).get(daytime_id, 1.0))
		* float(jet_vapor.get("weather_light", {}).get(weather_id, 1.0)))


## Görevin gün saati: seçenek "random" ise görev seed'inden (kayıttan dönen görevde kaydedilen saat); yalnız görünümdür.
func _resolve_daytime() -> String:
	if daytime_id != "":
		return daytime_id
	var daytime: Dictionary = _view_settings["daytime"]
	daytime_id = Daytime.current_id(daytime)
	if daytime_id == Daytime.RANDOM:
		var saved := str(((resume_data.get("state", {}) as Dictionary).get("view", {}) as Dictionary).get("daytime", ""))
		var known: bool = daytime["levels"].any(func(level): return level["id"] == saved)
		daytime_id = saved if known else MissionConditions.pick_daytime(daytime, _mission_seed)
	return daytime_id


## V ile içeriden görünüm: gövde gizlenir, uçuş göstergesi ve radar ekranı açılır.
func _setup_inside_view() -> void:
	camera_rig.setup_inside(_view_settings["inside_camera"])
	flight_hud = FlightHud.new()
	_hud.add_child(flight_hud)
	_hud.move_child(flight_hud, 0)   # paneller üstte kalır
	target_reticle = TargetReticle.new()
	_hud.add_child(target_reticle)
	_hud.move_child(target_reticle, 0)
	target_reticle.setup(camera_rig.camera, _view_settings["target_marks"])
	flight_hud.setup(camera_rig.camera, _aircraft, aircraft_view, _hud.instrument_panel)
	radar_scope = RadarScope.new()
	_hud.add_child(radar_scope)
	_hud.move_child(radar_scope, 1)
	radar_scope.setup(_aircraft, _ground_objects, _air_defenses, sight)
	if _unit_m > 0.0:
		tactical_map = TacticalMap.new()
		_hud.add_child(tactical_map)
		tactical_map.setup(terrain, _map_size, _aircraft, _ground_objects, _air_defenses, sight)
		tactical_map.unit_m = _unit_m
		tactical_map.places = _map_places()
		_hud.add_map_buttons(tactical_map.buttons)
		_hud.move_child(tactical_map, _hud.pause_menu.get_index())   # duraklatma menüsü haritanın üstünde
		tactical_map.destination_chosen.connect(func(point: Vector2): _aircraft.command_move(point))
		tactical_map.return_requested.connect(func(): _aircraft.command_move(_aircraft.get_base_position()))
	camera_rig.view_changed.connect(func(inside: bool):
		flight_hud.visible = inside and _hud.shows_flight_hud()
		radar_scope.visible = inside
		aircraft_view.set_body_visible(not inside))


var _last_alarm := -INF

func _sound_alarm(source: Node3D = null) -> void:
	if source != null and (not source.is_visible_in_tree() or _clock.elapsed - _last_alarm < 5.0):
		return
	_last_alarm = _clock.elapsed
	_sfx.play("siren")

## Yakındaki patlama kamerayı sarsar, uzaklaştıkça etkisi azalır.
func _connect_shake(settings: Dictionary) -> void:
	camera_rig.setup_shake(settings)
	var reach := float(settings["shake_range"])
	effects_3d.blasted.connect(func(at: Vector3, power: float):
		camera_rig.add_shake(power * clampf(1.0 - at.distance_to(aircraft_view.position) / reach, 0.0, 1.0)))
	# Üs parçalarının küçültülmüş katmanı: konum dünya ölçeğine çevrilir, güç katmanın ölçeğiyle azalır.
	part_effects.blasted.connect(func(at: Vector3, power: float):
		camera_rig.add_shake(power * clampf(1.0 - (at * _part_scale).distance_to(aircraft_view.position) / (reach * _part_scale), 0.0, 1.0)))
	# Yakına düşen patlama (ıska dahil) hedefin çevresindeki askerleri kaçırır.
	var alarm_reach := float(_view_settings["soldiers"]["alarm_distance"])
	effects_3d.blasted.connect(func(at: Vector3, _power: float):
		for view in target_views.values():
			if view.get("soldiers") != null and view.soldiers != null and view.position.distance_to(at) <= alarm_reach:
				view.raise_alarm())


## Kalkış ve inişte pist tozu: yalnız pist şeridinin üstünde, tekerler yere değmek üzereyken (`dust_height`);
## pist dışında ve yüksekte toz kalkmaz (jet alevi uçağın modelindedir). game_delta: geçen oyun süresi.
func _update_aircraft_effects(game_delta: float) -> void:
	if game_delta <= 0.0 or _aircraft.is_disabled:
		return
	_update_damage_trail(game_delta)
	if not _aircraft.is_airborne():
		return
	if aircraft_view.is_boosting():   # roket dumanı: arkada kalın beyaz iz (KURALLAR §70)
		_boost_wait = maxf(_boost_wait - game_delta, -0.1)
		while _boost_wait <= 0.0:
			_boost_wait += 0.025
			effects_3d.trail_smoke(aircraft_view.get_booster_point(), 1)
	var ground: Vector3 = world.ground(_aircraft.position)
	_dust_wait -= game_delta
	if _dust_wait <= 0.0 and _aircraft.is_over_runway(_aircraft.position) \
			and altitude.altitude - ground.y - aircraft_view.rest < float(_view_settings["effects"]["dust_height"]):
		_dust_wait = 0.045
		effects_3d.dust(ground + Vector3(0, 2.0, 0), weather_3d != null and weather_3d.rain != null)


## İsabet almış uçaktan duman ve alev, gövdede isabet izleri (KURALLAR §48): gösterilen hasar,
## savunma mühimmatı görüntüde uçağa varınca güncellenir. Canı yenilenen (yeni) uçakta hemen kalkar. Yerde dumanı daha seyrek tüter.
func _update_damage_trail(game_delta: float) -> void:
	var health: float = float(_aircraft.hp) / float(_aircraft.max_hp)
	if health > shown_health:
		shown_health = health
	var damage: Dictionary = _view_settings["aircraft_damage"]
	aircraft_view.show_damage(shown_health, damage)
	if shown_health >= float(damage["smoke_below"]):
		return
	var level := 2 if shown_health < float(damage["dark_below"]) else 1
	var burning := shown_health < float(damage["fire_below"])
	var interval := float(damage["puff_seconds"]) * (1.0 if _aircraft.is_airborne() else 3.0)
	_damage_wait -= game_delta
	while _damage_wait <= 0.0:
		_damage_wait += interval
		var at: Vector3 = aircraft_view.get_damage_point()
		if burning:   # alev kanatta, duman biraz geride başlar: duman alevi örtmez
			effects_3d.trail_fire(at)
			effects_3d.trail_fire(at)
			at = aircraft_view.get_damage_point(0.5)
		effects_3d.trail_smoke(at, level)


func _setup_quality() -> void:
	quality_control = QualityControl.new()
	quality_control.selected.connect(_select_quality)
	_select_quality(Quality.selected_id(_view_settings["quality"]))
	_hud.add_quality_control(quality_control)


func _select_quality(id: String) -> void:
	_quality.select(id)
	_quality_tick = 0
	_apply_quality()


func _apply_quality() -> void:
	aircraft_view.heat_refraction = _quality.active in ["high", "ultra"]
	Quality.apply(_view_settings["quality"], _quality.active, get_viewport(), world)
	quality_control.buttons[Quality.AUTO].tooltip_text = Texts.t("quality." + _quality.active) if _quality.automatic else ""


func _sample_quality() -> void:
	if not _quality.automatic:
		return
	if _clock.multiplier == 0.0 or not get_window().has_focus():
		_quality_tick = 0
		return
	var now := Time.get_ticks_usec()
	if _quality_tick > 0 and _quality.sample((now - _quality_tick) / 1000000.0):
		_apply_quality()
	_quality_tick = now


func _setup_target_marker() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 8.0
	ring.outer_radius = 11.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.8, 0.15)
	_target_marker = Models.part(world, ring, Vector3.ZERO, material)
	_target_marker.layers = TargetWindow.OVERLAY_LAYER
	_target_marker.visible = false
	_aircraft.move_commanded.connect(func(target: Vector2):
		_target_marker.position = world.ground(target) + Vector3(0, 2, 0)
		_warn_route(target))


func _connect_altitude() -> void:
	altitude_control = AltitudeControl.new()
	altitude_control.setup(range(_view_settings["altitudes"].size()).map(func(i): return Texts.t("data.altitude.%d.name" % i)), altitude.level)
	altitude_control.selected.connect(func(level: int):
		if _controller.status == _controller.Status.RUNNING:
			altitude.set_level(level))
	altitude.level_changed.connect(altitude_control.show_level)
	_hud.add_altitude_control(altitude_control)
	altitude.level_changed.connect(func(level: int):
		_hud.show_message(Texts.t("altitude.level", [altitude.level_name()]))
		_sfx.play("click")
		_event_log.record(_clock.elapsed, _aircraft.aircraft_id, "altitude_level", {"level": level}))
	altitude.terrain_warning_changed.connect(func(active: bool):
		if active:
			_hud.show_message(Texts.t("altitude.terrain"))
			_sfx.play("warning"))


func _guide_facts() -> Dictionary:
	var facts := super()
	if altitude != null:
		if _guide_start_level < 0:
			_guide_start_level = altitude.level
		facts["altitude_changed"] = altitude.level != _guide_start_level
	return facts


func _advance(game_step: float) -> void:
	if _base_raid != null:
		_base_raid.update(_clock.elapsed)
		_controller.base_hp = _base_raid.hp
		_refresh_battery()
	if steering and altitude != null:
		_apply_stick(game_step)
	super(game_step)
	if altitude != null:
		altitude.tick(game_step)
	_update_attack(game_step)


func _setup_steering() -> void:
	steering_indicator = SteeringIndicator.new()
	steering_indicator.radius = float(_view_settings["steering"]["full_deflection"])
	_hud.add_child(steering_indicator)
	_aircraft.manual_started.connect(func():
		_event_log.record(_clock.elapsed, _aircraft.aircraft_id, "manual_control", {}))


## Çekme miktarı: ölü bölgeden sonra doğrusal, `full_deflection` pikselde tam.
func _steer_to(screen: Vector2) -> void:
	var settings: Dictionary = _view_settings["steering"]
	var dead := float(settings["dead_zone"])
	var span := float(settings["full_deflection"]) - dead
	var offset := screen - _press_at
	var was_vertical := stick.y != 0.0
	stick.x = signf(offset.x) * clampf((absf(offset.x) - dead) / span, 0.0, 1.0)
	stick.y = -signf(offset.y) * clampf((absf(offset.y) - dead) / span, 0.0, 1.0)   # yukarı çekmek yükseltir
	if was_vertical and stick.y == 0.0:
		altitude.settle()
	steering_indicator.show_stick(_press_at, screen)
	_aircraft.command_steer(stick.x)


func _apply_stick(game_step: float) -> void:
	if not _aircraft.command_steer(stick.x):
		return
	var rate := float(_view_settings["climb_rate"] if stick.y > 0.0 else _view_settings["terrain_follow"]["descend_rate"])
	altitude.adjust(stick.y * rate * game_step)


## Sürükleme biter: uçak o anki yönünü ve seçilen yüksekliği korur.
func _end_steering() -> void:
	if not steering:
		return
	steering = false
	if stick.y != 0.0:
		altitude.settle()
	stick = Vector2.ZERO
	steering_indicator.visible = false
	_aircraft.command_steer(0.0)


## Bırakma arayüz üstünde olsa da sürükleme takılı kalmaz.
func _input(event: InputEvent) -> void:
	if steering and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_end_steering()
		_press_at = Vector2.INF


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_end_steering()
		_press_at = Vector2.INF


func _process(delta: float) -> void:
	super(delta)
	if _clock != null and aircraft_view != null:
		_sample_quality()
		_advance_crash(delta)
		refresh_view()


func refresh_view() -> void:
	if camera_rig.cinematic != _hud.is_cinematic():
		camera_rig.cinematic = _hud.is_cinematic()
		camera_rig.camera.set_cull_mask_value(TargetWindow.OVERLAY_LAYER, not camera_rig.cinematic)
	var game_delta: float = _clock.elapsed - _view_elapsed
	if world.base != null:
		world.base.update_service(_clock.elapsed)
		world.base.update_marshaller(_clock.elapsed, _aircraft.get_hangar_progress(), _aircraft.can_visit_hangar())
	aircraft_view.game_speed = _clock.multiplier
	aircraft_view.update(altitude.altitude, game_delta)
	_update_hangar_visit()
	_update_aircraft_effects(game_delta)
	effects_3d.advance_game(game_delta)
	part_effects.advance_game(game_delta)
	_view_elapsed = _clock.elapsed
	_target_marker.visible = _aircraft.state == _aircraft.State.MOVING and _aircraft.phase != _aircraft.Phase.MANUAL
	for view in target_views.values():
		view.update(game_delta)
	for view in onboard_views.values():
		view.update(game_delta)
	scenery.update(_fog.is_revealed, game_delta, aircraft_view.position if aircraft_view != null else null)
	if basin_view != null:
		basin_view.update(_clock.elapsed)
	if naval_traffic != null:
		naval_traffic.update(_clock.elapsed)
	if traffic != null:
		traffic.update(game_delta, camera_rig.camera.global_position, _fog.is_revealed)
	_update_range_rings()
	_update_sensor_rings()
	var focus: Variant = null
	if attack_target != null and target_views.has(attack_target.instance_id) and target_views[attack_target.instance_id].visible:
		focus = target_views[attack_target.instance_id].get_aim_point()
	camera_rig.set_target_focus(focus)
	_update_hover()
	_update_target_window()
	_hud.arrange_world_labels(camera_rig.camera, target_views.values(), attack_target)
	for view in target_views.values():   # radar alanı dışındaki hedefin adı da yazılmaz (§130)
		if view.target != attack_target and view.target != hover_target and not within_radar(view.target):
			view.label.visible = false
	if tactical_map != null:
		tactical_map.buttons.visible = not _hud.is_cinematic()
	_update_reticle()
	fog_3d.update()
	coverage.update()
	overlay_clearing.update(camera_rig.camera, target_views.values(), attack_target)


## Farenin altındaki hedef (KURALLAR §121). Fare bir arayüz öğesinin üstündeyse hedef aranmaz.
func _update_hover() -> void:
	var at: Variant = hover_point
	if at == null and get_viewport().gui_get_hovered_control() == null and DisplayServer.get_name() != "headless":
		at = get_viewport().get_mouse_position()
	hover_target = target_at(at) if at != null else null
	if inspected_target != null and (not is_instance_valid(inspected_target) or not _hud.target_info.visible):
		inspected_target = null


## Hedef görüntüsü penceresi (KURALLAR §66, §121): orta ve yüksek kademede, sensör çalışırken ve takip
## kamerasındayken açık. Sırayla saldırılan, farenin üstündeki ve bilgisi açık hedefi gösterir. Hedef düşünce
## enkaz `linger_seconds` boyunca gösterilir; saldırı başka türlü biterse kapanır.
func _update_target_window() -> void:
	if target_window == null:
		return
	var settings: Dictionary = _view_settings["target_window"]
	var looked: Node2D = hover_target if hover_target != null else inspected_target
	if attack_target != null and is_instance_valid(attack_target):
		_window_target = attack_target
		_window_down = -1.0
	elif looked != null:
		_window_target = looked
		_window_down = -1.0 if not looked.is_disabled else _clock.elapsed
	elif _window_target != null and is_instance_valid(_window_target) and _window_target.is_disabled:
		if _window_down < 0.0:
			_window_down = _clock.elapsed
		if _clock.elapsed - _window_down > float(settings["linger_seconds"]):
			_window_target = null
	else:
		_window_target = null
	var view: Node3D = target_views.get(_window_target.instance_id) if _window_target != null else null
	var mode := str(_hud.get("sensor_view")) if _hud.get("sensor_view") != null else "auto"
	var shown: bool = view != null and view.visible and altitude.level >= int(settings["min_level"]) \
		and not camera_rig.inside and _sensors_active() and mode != "off"
	if not shown:
		target_window.hide_target()
		return
	var look: Dictionary = settings["thermal"]
	var thermal: bool = mode == "thermal" or (mode == "auto" and (look["auto_daytimes"] as Array).has(_resolve_daytime()))
	if thermal != target_window.thermal:
		target_window.set_thermal(thermal, float(look["gain"].get(_resolve_daytime(), 1.0)))
	target_window.show_target(aircraft_view.get_sensor_point(), view.get_aim_point(), view.get_view_size(),
		Texts.t("hud2.target_window_thermal" if thermal else "hud2.target_window", [_window_target.display_name]))


## Keşfedilmiş, sağlam yer hedeflerine işaret; saldırılan hedefe (savunma da olabilir) nişangah.
func _update_reticle() -> void:
	if target_reticle == null:
		return
	var shown: Array = []
	var marks := mark_layout()
	for view in target_views.values():
		var object: Node2D = view.target
		var attacked: bool = object == attack_target
		if not view.visible or object.is_disabled or (_air_defenses.has(object) and not attacked and not _is_real_defense(object)) \
				or not (attacked or object == hover_target or within_radar(object)):
			continue
		var item := {"point": view.get_aim_point(), "attack": attacked, "size": view.get_view_size(), "state": target_state(object)}
		if marks.has(object.instance_id):
			item["at"] = marks[object.instance_id]
			item["icon"] = TargetMarks.icon_for(object.part, object.get_shape(), _view_settings["target_marks"])
			item["hover"] = object == hover_target
			# Kümede yazılar birbirini gizler: farenin üstündeki hedefin adı işaretin yanında yazılır.
			if object == hover_target and not view.label.visible:
				item["text"] = view.label.text
		shown.append(item)
	target_reticle.show_targets(shown)


## İşaret taşıyan hedeflerin (keşfedilmiş, sağlam, saldırılmayan yer hedefleri) ekrandaki işaret yerleri:
## {instance_id: Vector2}. Birbirine yakın işaretler yan yana açılır (KURALLAR §121).
func mark_layout() -> Dictionary:
	var camera: Camera3D = camera_rig.camera
	var screen := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(-4.0)
	var ids: Array = []
	var anchors: Array = []
	for view in target_views.values():
		var object: Node2D = view.target
		if not view.visible or object.is_disabled or object == attack_target or (_air_defenses.has(object) and not _is_real_defense(object)) \
				or not within_radar(object):
			continue
		var aim: Vector3 = view.get_aim_point()
		if camera.is_position_behind(aim):
			continue
		var at := camera.unproject_position(aim)
		if screen.has_point(at):
			ids.append(object.instance_id)
			anchors.append(at)
	var places := TargetMarks.layout(anchors, _view_settings["target_marks"])
	var result := {}
	for index in ids.size():
		result[ids[index]] = places[index]
	return result


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if _clock == null or altitude == null or _controller.status != _controller.Status.RUNNING:
		return
	if event.is_action_pressed(&"altitude_up"):
		altitude.set_level(altitude.level + 1)
	elif event.is_action_pressed(&"altitude_down"):
		altitude.set_level(altitude.level - 1)
	elif event.is_action_pressed(&"sensor_overlay_toggle"):
		_hud.toggle_guides()
		_update_sensor_rings()
		_update_range_rings()
	elif event.is_action_pressed(&"coverage_toggle"):
		coverage.enabled = not coverage.enabled
	elif event.is_action_pressed(&"attack_selected"):
		attack_inspected()
	elif event is InputEventMouseButton:
		if event.is_action_pressed(&"move_command"):
			command_at(event.position)
		elif event.is_action_pressed(&"select") and not event.shift_pressed:
			_press_at = event.position
		elif event.is_action_released(&"select"):
			if steering:
				_end_steering()   # sürükleme sonu tık sayılmaz
			elif _press_at != Vector2.INF and _press_at.distance_to(event.position) <= CLICK_SLOP:
				inspect_at(event.position)
			_press_at = Vector2.INF
	elif event is InputEventMouseMotion and _press_at != Vector2.INF:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:   # bırakma kaçırılmış
			_end_steering()
			_press_at = Vector2.INF
			return
		if not steering and _press_at.distance_to(event.position) > CLICK_SLOP:
			steering = true
			if not _aircraft.is_airborne():
				_hud.show_message(Texts.t("steer.parked"))
			elif not _aircraft.can_steer():
				_hud.show_message(Texts.t("steer.blocked"))
		if steering:
			_steer_to(event.position)


## Sağ tık: hedefin üstündeyse atak (KURALLAR §57), değilse o yere uçma komutu.
func command_at(screen: Vector2) -> void:
	var object := target_at(screen)
	if object != null:
		begin_attack(object)
		return
	var point: Vector2 = camera_rig.pick_ground(screen)
	if point != Vector2.INF:
		_aircraft.command_move(point)


## Atak: menzildeyse hemen atış yapılır; değilse uçak hedefin çevresindeki atak dairesine gider ve atış,
## menzil ve görüş uygun olunca kendiliğinden yapılır. Her iki durumda uçak dairede kalır, kamera hedefi izler.
func begin_attack(object: Node2D) -> void:
	if _hold_extra_shot(object):
		return
	_auto_select(object)
	var reason: String = _combat.block_reason(_aircraft, object)
	if reason != "" and not ATTACK_WAIT_REASONS.has(reason):
		_combat.request_attack(_aircraft, object)   # nedeni bildirir (mühimmat yok, duraklatıldı...)
		return
	if not _aircraft.command_orbit(object.position, attack_radius(object)):
		_combat.request_attack(_aircraft, object)
		return
	attack_target = object
	var grounded := _on_runway()   # pistteyken atılmaz: atış kalkıştan sonraya kalır
	attack_pending = reason != "" or grounded
	_attack_wait = 0.0
	_pending_reason = reason   # ilk uyarı burada verilir, beklerken yinelenmez
	if grounded and reason == "":
		_hud.show_message(Texts.t("attack.after_takeoff", [object.display_name]))
	elif reason == "too_low":   # yaklaşmak yetmez: oyuncu irtifayı değiştirmeli (oynanış bulgusu)
		_hud.show_message(Texts.t("attack.too_low"))
	elif attack_pending:
		_hud.show_message(Texts.t("attack.approach", [object.display_name]))
	else:
		_combat.request_attack(_aircraft, object)
	_warn_threat(object)


## Uçak yerde ya da kalkış / iniş koşusunda: bu sırada mühimmat bırakılmaz (gerçekte de bırakılamaz).
func _on_runway() -> bool:
	return _aircraft.phase in [_aircraft.Phase.PARKED, _aircraft.Phase.TAKEOFF, _aircraft.Phase.ROLLOUT]


## Yoldaki mühimmat hedefi imha etmeye yetiyorsa ilk tıklama atış yapmaz, uyarır (KURALLAR §138);
## `confirm_shot_seconds` içinde aynı hedefe yeniden tıklanırsa atılır.
func _hold_extra_shot(object: Node2D) -> bool:
	if object.is_disabled or _combat.inbound_damage(object) < object.hp:
		return false
	var now := Time.get_ticks_msec()
	if object == _confirm_target and now < _confirm_until:
		_confirm_target = null
		return false
	_confirm_target = object
	_confirm_until = now + int(float(catalog.settings["ui_settings"]["confirm_shot_seconds"]) * 1000.0)
	_hud.show_message(Texts.t("attack.inbound", [object.display_name]))
	return true


## Uzun menzilli savunma kilitlendiyse ve uçak alçakta değilse: dağların arkasına inmek görüşü keser.
func _warn_lock(defense: Node2D) -> void:
	if altitude != null and altitude.level > int(_view_settings["start_altitude"]) and not defense.is_onboard() \
			and defense.weapon_range >= float(catalog.settings["ui_settings"]["terrain_hint_range"]):
		_hud.show_message(Texts.t("defense.masking_hint", [defense.display_name]))


## Uçağın hedeften yüksekliği (metre); hedef verilmemişse altındaki zeminden.
func height_above(target: Node2D = null) -> float:
	var at: Vector2 = target.position if target != null else _aircraft.position
	return (altitude.altitude - terrain.get_surface(at)) * _unit_m


## Atakta kamera topu hedefe kilitlenir: koni ve sis açma hedefe bakar.
func camera_direction() -> Vector2:
	if attack_target != null and is_instance_valid(attack_target) and not attack_target.is_disabled:
		var toward: Vector2 = attack_target.position - _aircraft.position
		if toward.length() > 1.0:
			return toward.normalized()
	return _aircraft.get_forward()


## Atak dairesinin yarıçapı: seçili mühimmatın şu anki menzilinin `attack_orbit_share` payı; asgari menzilden
## ve uçağın bekleme hızındaki dönüş dairesinden küçük olmaz. Menzil, kamera teması gereken atışta (lazer güdüm,
## hareketli hedef) kamera menziliyle sınırlıdır (KURALLAR §76).
func attack_radius(target: Node2D = null) -> float:
	var settings: Dictionary = _view_settings["attack"]
	var radius := float(settings["fallback_radius"])
	var munition_id: String = _aircraft.selected_munition_id
	if munition_id != "":
		var stats: Dictionary = catalog.get_munition(munition_id)["game_stats"]
		radius = maxf(_combat.get_reach(munition_id, target) * float(settings["orbit_share"]),
			_combat.min_range(munition_id) * float(settings["min_range_margin"]))
	return _standoff_radius(target, maxf(radius, _aircraft.get_orbit_turn_radius() * float(settings["turn_margin"])))


func _update_attack(game_step: float) -> void:
	if attack_target == null:
		return
	var orbiting: bool = _aircraft.is_orbiting() or _aircraft.phase == _aircraft.Phase.TAKEOFF
	if not is_instance_valid(attack_target) or attack_target.is_disabled or not orbiting or _aircraft.is_disabled:
		# Hedef vuruldu: uçak hedefin çevresindeki (mühimmat menzili kadar geniş) atak dairesinde kalmaz,
		# bulunduğu yerde beklemeye geçer (KURALLAR §202).
		var finished: bool = is_instance_valid(attack_target) and attack_target.is_disabled
		attack_target = null
		attack_pending = false
		_pending_reason = ""
		if finished and _aircraft.phase == _aircraft.Phase.ORBIT and not _aircraft.is_disabled:
			_aircraft.command_move(_aircraft.position)
		return
	_aircraft.set_orbit(attack_target.position, attack_radius(attack_target))   # yükseklik değişince menzil de değişir
	if not attack_pending:
		return
	_attack_wait -= game_step
	if _attack_wait > 0.0:
		return
	_attack_wait = ATTACK_CHECK_SECONDS
	if _on_runway():
		return
	var reason: String = _combat.block_reason(_aircraft, attack_target)
	if reason != "" and ATTACK_WAIT_REASONS.has(reason):
		# Beklerken irtifa ve uzaklık değişir: bu koşulda atılabilen mühimmat varsa ona geçilir (KURALLAR §202).
		_auto_select(attack_target)
		reason = _combat.block_reason(_aircraft, attack_target)
	if reason == "" or not ATTACK_WAIT_REASONS.has(reason):
		attack_pending = false
		_pending_reason = ""
		_combat.request_attack(_aircraft, attack_target)
	elif reason != _pending_reason:
		_pending_reason = reason
		if reason == "too_low":   # yaklaşmak yetmez: oyuncu irtifayı değiştirmeli
			_hud.show_message(Texts.t("attack.too_low"))


## Büyük haritada yazılacak üs adları: harita paketindeki hava ve deniz üsleri (ad: `map.place.<kimlik>`).
func _map_places() -> Array:
	var map: Dictionary = catalog.get_map(str(catalog.get_mission(mission_id).get("map_id", "")))
	var list: Array = []
	for base: Dictionary in map.get("air_bases", []):
		var runway: Dictionary = (base.get("runways", []) as Array)[0] if not (base.get("runways", []) as Array).is_empty() else {}
		if not runway.is_empty():
			list.append({"name": _place_name(str(base["id"])), "below": false,
				"position": (Vector2(runway["from"][0], runway["from"][1]) + Vector2(runway["to"][0], runway["to"][1])) / 2.0})
	for base: Dictionary in map.get("naval_bases", []):
		var yards: Array = base.get("yards", [])
		if not yards.is_empty():
			list.append({"name": _place_name(str(base["id"])), "below": true,
				"position": Vector2((float(yards[0][0]) + float(yards[0][2])) / 2.0, (float(yards[0][1]) + float(yards[0][3])) / 2.0)})
	return list


func _place_name(id: String) -> String:
	var key := "map.place." + id
	var text := Texts.t(key)
	return id.capitalize() if text == "[%s]" % key else text


## Oyuncu mühimmatı elle seçti: seçim, o sırada ilgilenilen hedef (yoksa bir sonraki emrin hedefi) için korunur.
func _on_munition_picked(_munition_id: String) -> void:
	_manual_pick = true
	_manual_target = attack_target if attack_target != null else inspected_target
	_target_states.clear()


## Elle seçim bu hedef için geçerli mi (otomatik seçim susar, çerçeve yalnız seçili mühimmata bakar).
func _keeps_manual(object: Node2D) -> bool:
	return not auto_munition or (_manual_pick and (_manual_target == null or not is_instance_valid(_manual_target) or _manual_target == object))


## Hedefe uygun mühimmatı seçer (KURALLAR §169). Elle seçim başka bir hedefe emir verilince düşer.
func _auto_select(object: Node2D) -> void:
	if not auto_munition or _aircraft.is_disabled:
		return
	if _manual_pick:
		if _manual_target == null or not is_instance_valid(_manual_target):
			_manual_target = object
		if _manual_target == object:
			return
		_manual_pick = false
		_manual_target = null
	var munition_id := MunitionChoice.choose(_aircraft, object, _combat, catalog, catalog.settings.get("targeting", {}))
	if munition_id != "" and munition_id != _aircraft.selected_munition_id:
		_aircraft.select_munition(munition_id)
		_target_states.clear()


## Hedefin atış durumu (çerçeve rengi): "ready", "out_of_range", "blocked", "none". Otomatik seçim açıkken
## bu hedef için seçilecek mühimmata, elle seçimde seçili mühimmata bakar. Birkaç karede bir yenilenir.
func target_state(object: Node2D) -> String:
	var frame := Engine.get_process_frames()
	var cached: Array = _target_states.get(object.instance_id, [])
	var every := int(catalog.settings.get("targeting", {}).get("state_refresh_frames", 12))
	if not cached.is_empty() and frame - int(cached[1]) < every:
		return str(cached[0])
	var munition_id: String = _aircraft.selected_munition_id if _keeps_manual(object) \
		else MunitionChoice.choose(_aircraft, object, _combat, catalog, catalog.settings.get("targeting", {}))
	var state := MunitionChoice.state(_aircraft, object, _combat, [munition_id])
	# Hedefler aynı karede yenilenmesin diye ilk hesap kareye yayılır.
	_target_states[object.instance_id] = [state, frame if not cached.is_empty() else frame - (_target_states.size() % maxi(every, 1))]
	return state


## Bilgi panelinde seçili hedefe atak (R tuşu ya da paneldeki düğme): sağ tıkla aynı kural.
func attack_inspected() -> void:
	if inspected_target != null and is_instance_valid(inspected_target) and not inspected_target.is_disabled:
		begin_attack(inspected_target)


## Sol tık: hedefin bilgisini gösterir; boş yere tıklayınca panel kapanır.
func inspect_at(screen: Vector2) -> void:
	inspected_target = target_at(screen)
	if inspected_target != null:
		var before: String = _aircraft.selected_munition_id
		_auto_select(inspected_target)
		if _aircraft.selected_munition_id != before:
			_hud.show_message(Texts.t("auto.selected", [catalog.get_munition(_aircraft.selected_munition_id)["display_name"]]))
	_hud.target_info.show_target(inspected_target)


## Ekrandaki noktadaki hedef; yoksa null. Önce işaretlere bakılır (kümede işaretler ayrıktır, KURALLAR §121),
## sonra nişan noktası en yakın görünür hedefe.
func target_at(screen: Vector2) -> Node2D:
	var camera: Camera3D = camera_rig.camera
	var marks := mark_layout()
	var marked := TargetMarks.nearest(marks.values(), screen, float(_view_settings["target_marks"]["pick_radius"]))
	if marked >= 0:
		return target_views[marks.keys()[marked]].target
	var minimum := float(catalog.settings["input_settings"]["select_min_screen_radius"])
	var best: Node2D = null
	var best_distance := 1e9
	for view in target_views.values():
		var aim: Vector3 = view.get_aim_point()
		if not view.target.visible or camera.is_position_behind(aim):
			continue
		var at := camera.unproject_position(aim)
		var edge := camera.unproject_position(aim + camera.global_basis.x * view.get_view_size())
		var distance := screen.distance_to(at)
		if distance <= maxf(minimum, at.distance_to(edge)) and distance < best_distance:
			best = view.target
			best_distance = distance
	return best


func _setup_targets() -> void:
	var highlight := ShaderMaterial.new()   # hedef vurgusu (KURALLAR §66)
	highlight.shader = preload("res://scripts/view3d/target_highlight.gdshader")
	var light: Dictionary = _view_settings["target_highlight"]
	highlight.set_shader_parameter("color", Color.html(str(light["color"])))
	for key in ["rim_strength", "rim_power", "lift"]:
		highlight.set_shader_parameter(key, float(light[key]))
	var heat: ShaderMaterial = effects_3d.heat_material
	highlight.next_pass = heat
	var thermal_look: Dictionary = _view_settings["target_window"]["thermal"]
	for object in _ground_objects:
		var defense := _air_defenses.has(object)
		var looping: bool = naval_traffic != null and not object.route.is_empty()
		var view: Node3D = DefenseView.new() if defense else (ShipTargetView.new() if looping \
			else (BasePartView.new() if object.part != "" else GroundTargetView.new()))
		var hull: Node3D = null
		if object.part != "":   # üs parçası (KURALLAR §115): model üs görünümündedir, görünüm yalnız bağlanır
			world.add_child(view)
			var part: Node3D = _base_part(object.part)
			var others: Array = object.parts.slice(1).map(_base_part).filter(func(node): return node != null)
			if object.part.begins_with(Packages.FIELD_PART):   # hedef olan kara birliği (§162): araçlar birlik görünümünde
				var unit_path: String = str(object.part).trim_prefix(Packages.FIELD_PART)
				var unit_id: String = unit_path.get_slice("/", 0)
				var vehicles: Array = scenery.bind_target(unit_path, object)
				var tank_name := str(_view_settings["scenery"].get("tank_names", {}).get(scenery.tank_type(unit_id), ""))
				if tank_name != "":   # hedef yazısında tankın tipi (§165)
					object.display_name = "%s · %s" % [object.display_name, tank_name]
				part = vehicles[0] if not vehicles.is_empty() else null
				others = vehicles.slice(1)
			var at: Vector2 = object.position
			var ground_y: float = terrain.get_surface(at)
			if part != null and object.part.begins_with(Packages.FIELD_PART):   # köprü tabliyesi vadinin üstündedir (§171)
				ground_y = maxf(ground_y, part.global_position.y)
			view.setup_part(object, part, Vector3(at.x, ground_y, at.y), object.get_visual_size(), part_effects, _part_scale,
				1.0 / _unit_m if _unit_m > 0.0 else 0.1,
				others,
				_target_enlarge("runways") if object.part.get_slice("/", 1) == "runways" else 1.0)   # öteki parçalar üssün ölçeğinde (§132)
			if object.part.get_slice("/", 1) == "ships":
				view.lighten(_scale_setting("ship_lighten", 0.0))
		elif looping:   # gerçek ölçekli devriye gemisi (§123)
			var length: float = object.get_visual_size() * 2.0 if _unit_m <= 0.0 else float(catalog.get_ground_target(object.target_id)["visual"]["size_m"]) / _unit_m
			var enlarge := _target_enlarge("ships")
			var ship_hull: Node3D = naval_traffic.register(view, object, length * enlarge, _scale_setting("wake_length", 1.0))
			view.setup_ship(object, ship_hull, minf(object.get_visual_size(), length) * enlarge, part_effects, _part_scale, 1.0 / _unit_m)
			view.lighten(_scale_setting("ship_lighten", 0.0))
		elif naval_traffic != null and object.ship_class != "":
			hull = naval_traffic.register(view, object)
		else:
			world.add_child(view)
		if object.part == "" and not looping:
			var effects := effects_3d
			if defense and _is_real_defense(object):   # gerçek ölçekli araç ve küçültülmüş efekt katmanı (§127)
				view.real_enlarge = _unit_enlarge(object.target_id)
				view.real_scale = _unit_draw(object.target_id) / TargetModels.UNIT
				view.effects_scale = _part_scale
				effects = part_effects
			elif hull == null:   # genel hedef ve ölçüsü verilmemiş savunma: aynı kural, tam boy efekt katmanı (§204)
				view.unit_scale = _unit_draw(object.target_id) / TargetModels.UNIT
			view.setup(object, _target_ground(object), object.get_visual_size(), effects, hull)
		if object.part != "" or looping:
			pass
		elif defense:
			view.setup_defense(terrain, sight, aircraft_view)
			view.canister = _view_settings.get("canister", {})
		else:
			view.face_sea(terrain, object.get_visual_size())
			view.span_gap(terrain, object.get_visual_size())
			if object.is_moving():
				view.setup_motion(terrain)
			view.setup_buildings(camp_spots.filter(func(spot): return spot["target"] == object.instance_id), _camp_scale)
			view.setup_soldiers(terrain, object.get_soldier_count(), _view_settings["soldiers"], _camp_scale, camp_spots)
			if view.response != null:
				view.response.alarm_started.connect(_sound_alarm.bind(view))
		# Soğuk cisimler (köprü gibi motoru, insanı olmayan yapılar) bütünüyle soğuk kalır.
		var all_cold: bool = (thermal_look["cold_shapes"] as Array).has(object.get_shape())
		view.add_highlight(highlight, range(32) if all_cold else thermal_look["cold_surfaces"])
		view.add_heat(heat)
		view.label.layers = 1 << (TargetWindow.LABEL_LAYER - 1)
		view.visible = object.visible
		target_views[object.instance_id] = view
	_fit_base_parts()
	for defense in _air_defenses:
		if defense.is_onboard():
			var onboard: Node3D = OnboardDefenseView.new()
			world.add_child(onboard)
			onboard.setup(defense, sight, aircraft_view)
			if defense.host.ship_class != "":
				onboard.ship_view = target_views[defense.host.instance_id]
			onboard_views[defense.instance_id] = onboard
	if naval_traffic != null:
		naval_patrol.update(_clock.elapsed)
		naval_traffic.update(_clock.elapsed)


## Büyütülen üs yapıları komşularına girmesin (§124).
func _fit_base_parts() -> void:
	var structures: Array = []
	for bases in [world.air_bases, world.naval_bases]:
		if bases != null:
			for path: String in bases.parts:
				if path.get_slice("/", 1) in ["shelters", "buildings", "aircraft"]:
					structures.append(bases.parts[path])
	BasePartView.fit(target_views.values().filter(func(view): return view is BasePartView), structures,
		_scale_setting("fit_min", 1.0), _scale_setting("fit_step", 0.0))


## Hedef işareti ve adı yalnız radar alanındayken gösterilir (§130): radar dairesi ile kamera erişiminden büyüğü.
## Eski haritalarda (gerçek ölçek yok) sınır yoktur.
func within_radar(object: Node2D) -> bool:
	if _unit_m <= 0.0 or object.get("is_tracking") == true:   # kilitleyen savunma her uzaklıkta (§131)
		return true
	var onboard: Variant = object.get("onboard_defenses")
	if onboard != null and (onboard as Array).any(func(d): return d.is_tracking and not d.is_disabled):
		return true
	var sensors: Dictionary = _aircraft.sensors
	var reach: float = maxf(float(sensors["scan_radius"]), float(sensors["camera_range"])) * sight.sensor_factor() \
		* float(_view_settings["target_marks"]["radar_factor"])
	return _aircraft.position.distance_to(object.position) <= reach


## Atış dairesini tehdit edebilecek, keşfedilmiş ve çalışan savunmalar: [savunma, menzil].
func _known_threats() -> Array:
	var list: Array = []
	for defense in _air_defenses:
		if defense.is_disabled or defense.is_dormant or not (defense.host.visible if defense.is_onboard() else defense.visible):
			continue
		var reach: float = sight.effective_range(defense, defense.weapon_range)
		if reach > 0.0:
			list.append([defense, reach])
	return list


## Atak dairesi savunmanın dışında kalabiliyorsa yarıçap ona göre büyür (mühimmat menzili yetiyorsa, §130).
func _standoff_radius(target: Node2D, radius: float) -> float:
	var munition_id: String = _aircraft.selected_munition_id
	if _unit_m <= 0.0 or target == null or munition_id == "":
		return radius
	var settings: Dictionary = _view_settings["attack"]
	var needed := 0.0
	for threat in _known_threats():
		var away: float = threat[0].position.distance_to(target.position)
		if away - radius < threat[1]:   # daire bu savunmanın menziline değiyor
			needed = maxf(needed, threat[1] * float(settings["standoff_margin"]) + away)
	if needed > radius and needed <= _combat.get_reach(munition_id, target) * float(settings["standoff_reach_share"]):
		return needed
	return radius


## Atak dairesi bir savunmanın menzilinden geçiyorsa o savunma; yoksa null.
func attack_threat(target: Node2D) -> Node2D:
	if _unit_m <= 0.0:
		return null
	var radius := attack_radius(target)
	for threat in _known_threats():
		if absf(threat[0].position.distance_to(target.position) - radius) < threat[1]:
			return threat[0]
	return null


## Atak emri savunma menzilinden geçiyorsa uyarır.
func _warn_threat(object: Node2D) -> void:
	var threat := attack_threat(object)
	if threat != null:
		# Alçak kademede bırakma zarfı menzili kısaltır (§122): uyarı yükselmeyi de söyler (§147'den sonraki oynanış bulgusu).
		var low: bool = altitude != null and altitude.level <= int(_view_settings["start_altitude"]) and not _combat.release_rules.is_empty()
		_hud.show_message(Texts.t("attack.threat_low" if low else "attack.threat", [threat.display_name,
			int(round(sight.effective_range(threat, threat.weapon_range) * _unit_m / 1000.0))]))


## Uçuş emrinin varış noktası bilinen, açık bir savunmanın menzilindeyse uyarır (oynanış bulgusu: haritadan
## Tor dairesinin içine tıklanınca uyarı çıkmıyordu). Uçak zaten o menzilin içindeyse yinelemez.
func route_threat(point: Vector2) -> Node2D:
	var nearest: Node2D = null
	for defense in _air_defenses:
		if not defense.visible or defense.is_disabled or defense.is_dormant:
			continue
		var reach: float = sight.effective_range(defense, defense.weapon_range)
		if defense.position.distance_to(point) <= reach and defense.position.distance_to(_aircraft.position) > reach \
				and (nearest == null or defense.position.distance_to(point) < nearest.position.distance_to(point)):
			nearest = defense
	return nearest


func _warn_route(point: Vector2) -> void:
	var threat := route_threat(point)
	if threat != null and attack_target == null:
		var reach: float = sight.effective_range(threat, threat.weapon_range)
		_hud.show_message(Texts.t("route.threat", [threat.display_name,
			UiFormat.reference_distance(reach) if _unit_m <= 0.0 else UiFormat.meters(reach * _unit_m)]))


## Kataloğunda gerçek boyu olan bağımsız savunma, gerçek ölçekli haritada (§127).
func _is_real_defense(object: Node2D) -> bool:
	return _unit_m > 0.0 and not object.is_onboard() and catalog.get_air_defense(object.target_id).get("visual", {}).has("size_m")


## Tek ölçek kuralı (KURALLAR §204): bir aracın çizim ölçeği, birim / metre. Gerçek ölçekli haritada
## `target_visual_scale.units` (görsel büyütme) / harita ölçeği; eski haritada modelin kendi ölçeği (`model_scale`).
## Bütün araç aileleri (hava savunması, genel hedef, kara birliği) bu tek sayıyı kullanır.
func _unit_draw(id: String) -> float:
	return ViewSettings.unit_draw(_view_settings, _unit_m, id)


## Araçların görsel büyütmesi: türe özel katsayı yazılmışsa o, yoksa ortak `units`.
func _unit_enlarge(id: String) -> float:
	return ViewSettings.unit_enlarge(_view_settings, id)


## Gerçek ölçekli hedeflerin görsel büyütmesi (§124, `view3d.json › target_visual_scale`); kurallar etkilenmez.
func _target_enlarge(kind: String) -> float:
	var setting: Dictionary = _view_settings.get("target_visual_scale", {})
	if (setting.get("skip", []) as Array).has(kind):
		return 1.0
	return float(setting.get(kind, setting.get("factor", 1.0)))   # tür adı verilmişse kendi katsayısı (gemiler)


## `target_visual_scale` içindeki tek bir sayı (gemi görünümü, yapı sığdırma; §124); ayar yoksa `fallback`.
func _scale_setting(key: String, fallback: float) -> float:
	return float(_view_settings.get("target_visual_scale", {}).get(key, fallback))


func _base_part(path: String) -> Node3D:
	for bases in [world.air_bases, world.naval_bases]:
		if bases != null and bases.parts.has(path):
			return bases.parts[path]
	return null


## Modelin oturduğu nokta. Deniz üssünün rıhtımı kıyıdaki noktaya, dağ deposu tesviye edilmiş avluya oturur; diğer
## zeminler ayak izindeki en yüksek noktaya.
func _target_ground(object: Node2D) -> Vector3:
	var at: Vector2 = object.position
	if object.get_shape() == "tunnel":
		return Vector3(at.x, terrain.get_surface(at + object.facing * float(_view_settings["site_leveling"]["tunnel_yard"]["depth"]) * 0.5), at.y)
	if _air_defenses.has(object) or ["naval", "bridge", "ship", "convoy", "thaad"].has(object.get_shape()):
		return Vector3(at.x, terrain.get_surface(at), at.y)
	return _pad_point(at, object.get_visual_size())


## Beton zemin, ayak izindeki en yüksek noktaya oturur: arazi üstünden taşmaz.
func _pad_point(at: Vector2, size: float) -> Vector3:
	var top: float = terrain.get_surface(at)
	for x in range(-4, 5):
		for z in range(-4, 5):
			top = maxf(top, terrain.get_surface(at + Vector2(x * size / 4.0, z * size * 0.85 / 4.0)))
	return Vector3(at.x, top, at.y)


## Menzil halkaları ile sensörün taradığı daire ve kamera konisi.
func _setup_rings() -> void:
	scan_ring = _make_ring(Color(0.45, 0.85, 1.0, 0.23), 0.8)
	camera_cone = _make_ring(Color(0.45, 0.85, 1.0, 0.23), 0.8)
	sensor_rays = SensorRays.new()
	world.add_child(sensor_rays)
	sensor_rays.setup(terrain, Color(0.45, 0.85, 1.0), overlay_clearing.make_material(Color.WHITE, true))
	min_range_ring = _make_ring(Color(1.0, 0.55, 0.25, 0.8), 1.5)
	for overlay in [scan_ring, camera_cone, sensor_rays, min_range_ring]:   # hedef penceresinde çizilmez (§66)
		overlay.layers = TargetWindow.OVERLAY_LAYER
	for munition_id in _aircraft.get_ammo_ids():
		var ring := GroundRing.new()
		world.add_child(ring)
		ring.setup(terrain, Color(1, 1, 1, 0.18), 2.0)
		ring.layers = TargetWindow.OVERLAY_LAYER
		ring.visible = false
		range_rings[munition_id] = ring


func _make_ring(color: Color, width: float) -> MeshInstance3D:
	var ring := GroundRing.new()
	world.add_child(ring)
	ring.setup(terrain, color, width)
	ring.visible = false
	return ring


## Keşfedilmemiş alan arazinin üstünde bir sis örtüsüdür (KURALLAR §21 ve §42).
func _setup_fog_view() -> void:
	fog_3d = FogView3D.new()
	world.add_child(fog_3d)
	fog_3d.setup(_fog, terrain, Color.html(catalog.settings["fog_settings"]["color"]))


func _sensors_active() -> bool:
	return super() and (sight == null or sight.sensors_active())


## Sensör ve kameranın şu anki yükseklikte eriştiği alanın sınırı (arazi gölgesi örtüden okunur).
func _update_sensor_rings() -> void:
	# Tekerler yerdeyken sensör çalışmaz; çizimleri de gösterilmez (KURALLAR §50, §66).
	if not sensor_overlay_enabled or _hud.is_cinematic() or not _sensors_active():
		scan_ring.visible = false
		camera_cone.visible = false
		sensor_rays.visible = false
		return
	var fade: float = 1.0 - float(_hud.guides_alpha) / 100.0
	for overlay: GeometryInstance3D in [scan_ring, camera_cone, sensor_rays]:
		overlay.transparency = fade
	var sensors: Dictionary = _aircraft.sensors
	var factor: float = sight.sensor_factor()
	# Halka ve koni burun altındaki sensörün yere izdüşümünden çizilir; ışınlar sensörden iner.
	var sensor: Vector3 = aircraft_view.get_sensor_point()
	var below := Vector2(sensor.x, sensor.z)
	var reach := float(sensors["camera_range"]) * factor
	var heading: float = camera_direction().angle()
	var half := deg_to_rad(float(sensors["camera_angle_deg"])) / 2.0
	scan_ring.show_ring(below, float(sensors["scan_radius"]) * factor)
	camera_cone.show_sector(below, reach, heading, half)
	sensor_rays.show_rays(sensor, below, reach, heading, half)
	sensor_rays.visible = not camera_rig.inside


## Eldeki mühimmatların menzili uçağın çevresinde; seçili olanınki belirgin.
func _update_range_rings() -> void:
	var shown := {}
	var minimum := 0.0
	_aircraft.range_factor = sight.weapon_factor()
	if not sensor_overlay_enabled or _hud.is_cinematic():   # menzil kuralı aynı; yalnız çizim kapalı
		min_range_ring.visible = false
		for munition_id in range_rings:
			range_rings[munition_id].visible = false
		return
	var fade: float = 1.0 - float(_hud.guides_alpha) / 100.0
	min_range_ring.transparency = fade
	for ring_data in _aircraft.get_range_rings():
		if ring_data["active"]:
			minimum = ring_data["min"]
		var ring: MeshInstance3D = range_rings.get(ring_data["id"])
		if ring == null:
			continue
		# Lazer güdümlü mühimmatın halkası kamera menzilini aşmaz (KURALLAR §76).
		ring.show_ring(_aircraft.position, minf(float(ring_data["radius"]), _combat.get_reach(str(ring_data["id"]))))
		ring.transparency = fade
		(ring.mesh as ImmediateMesh).surface_get_material(0).albedo_color = \
			Color(0.4, 1.0, 0.55, 0.85) if ring_data["active"] else Color(1, 1, 1, 0.16)
		shown[ring_data["id"]] = true
	if minimum > 0.0:
		min_range_ring.show_ring(_aircraft.position, minimum)
	else:
		min_range_ring.visible = false
	for munition_id in range_rings:
		if not shown.has(munition_id):
			range_rings[munition_id].visible = false


## Mühimmat uçağın altından hedefe oyun zamanıyla uçar; GPS güdümlü olan arazinin üstünden aşar.
func _on_attack_launched(result: Dictionary) -> void:
	var view: Node3D = target_views.get(str(result["target_id"]))
	var seconds := float(result["flight_seconds"])
	if view == null or seconds <= 0.0:
		return
	var to := _impact_point(view, bool(result["hit"]))
	_shot_points.append({"result": result, "to": to})
	var from: Vector3 = aircraft_view.get_release_point()
	var arc := 0.0
	if result["guidance"] == "gps":
		arc = clampf(from.distance_to(to) * 0.18, 40.0, 220.0)
	var follow := Callable()
	if view.target.is_moving() and bool(result["hit"]):   # gemi ve konvoy: mühimmat hareketli hedefi izler
		follow = func(): return _impact_point(view, true)
	var shape := str((_view_settings.get("store_shape", {}) as Dictionary).get(str(result.get("munition_id", "")), Kit.DEFAULT_STORE_SHAPE))
	var bay: Dictionary = aircraft_view.begin_bay_release(str(result.get("munition_id", "")), seconds)
	effects_3d.launch(from, to, seconds, func(): pass, follow, true, arc, shape, bay)


## Varış: hasar görüntüsü ve patlama (ıskada hedefin yanında toz).
func _on_attack_effect(result: Dictionary) -> void:
	if not result["ok"]:
		return
	var view: Node3D = target_views.get(str(result["target_id"]))
	if view == null:
		return
	var to := Vector3.INF
	for shot in _shot_points:
		if is_same(shot["result"], result):
			to = shot["to"]
			_shot_points.erase(shot)
			break
	if to == Vector3.INF or (view.target.is_moving() and bool(result["hit"])):
		to = _impact_point(view, bool(result["hit"]))
	var effects := effects_3d
	var at: Vector3 = view.global_position
	if view is BasePartView or view.real_scale > 0.0:   # gerçek ölçekli hedef: küçültülmüş katman, koordinat o katmanın ölçeğinde
		effects = part_effects
		to = view.get_aim_point() / _part_scale if bool(result["hit"]) else to / _part_scale
		at /= _part_scale
	if not result["hit"]:
		effects.miss(to)
		return
	view.show_damage(view.target.get_state_index(), view.target.hp)
	var size: float = effects.fire_scale_for(view.get_view_size())   # büyütülmüş hedefte efekt de büyür (KURALLAR §178)
	if result["target_disabled"]:
		effects.explosion(at, size)
		if view.target.target_id in ["depot", "mountain_depot"]:
			effects.depot_blast(view.target.instance_id)
		elif view.target.target_id in ["base_fuel_tank", "base_fuel_farm"]:
			effects.fuel_blast(at, size)
		_secondary_blasts(view, effects, at)
	else:
		effects.impact(to, minf(size, float(_view_settings["effects"]["impact_max_scale"])))


## Mühimmat ya da akaryakıt taşıyan hedefin art arda patlamaları (KURALLAR §123): `ground_targets.json › blast`.
## `at` efekt katmanının ölçeğindedir; patlama yerleri sabit açılarla dağılır (rastgelelik yok).
func _secondary_blasts(view: Node3D, effects: Effects3D, at: Vector3) -> void:
	var blast: Dictionary = catalog.get_ground_target(str(view.target.get("target_id") if view.target.get("target_id") != null else "")).get("blast", {})
	if blast.is_empty():
		return
	var radius := float(blast["radius_m"]) / maxf(_unit_m, 1.0) / (_part_scale if effects == part_effects else 1.0)
	var bursts := int(blast["bursts"])
	effects.fuel_blast(at)
	for i in bursts:
		var spot := at + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * radius * (0.35 + 0.65 * float(i + 1) / float(bursts))
		_cues.after(float(blast["seconds"]) * float(i + 1) / float(bursts), func():
			effects.fuel_blast(spot)
			if i % 3 == 0:
				effects.explosion(spot))


func _impact_point(view: Node3D, hit: bool) -> Vector3:
	if hit:   # gerçek ölçekli üs parçasında mühimmat parçanın kendisine iner
		return view.get_aim_point() if view is BasePartView or view.real_scale > 0.0 else view.global_position + Vector3(0, 6 * view.unit_scale, 0)
	var object: Node2D = view.target
	return world.ground(object.position + _miss_offset().normalized() * (object.get_visual_size() * 1.9))


## Uçak düşerse patlar ve enkazı tüter; vurulduysa patlama gelen mühimmatın varışını bekler.
## Devre dışı kalan uçak (KURALLAR §48): havadaysa savunma mühimmatı varınca isabet alır, yanarak ve
## dönerek yere düşer, yerde patlar ve tüter. Yerdeyse olduğu yerde patlar.
## Roket ateşlenince rampanın arkasında toz ve duman bulutu kalkar (yalnızca görünüm).
func _on_launch_blast() -> void:
	var at: Vector3 = aircraft_view.get_launcher_point()
	if at == Vector3.INF:
		return
	var nozzle: Vector3 = aircraft_view.get_booster_point()
	var wet: bool = weather_3d != null and weather_3d.rain != null
	for i in 3:
		effects_3d.dust(Vector3(nozzle.x, at.y + 2.0, nozzle.z), wet)
		effects_3d.trail_smoke(nozzle, 1)


func _connect_crash() -> void:
	_aircraft.disabled.connect(func():
		var shot_down: bool = _aircraft.disabled_reason == "hp"
		_cues.after(_defense_flight_time() if shot_down else 0.0, func():
			var ground: Vector3 = world.ground(_aircraft.position)
			if aircraft_view.position.y - ground.y < aircraft_view.rest + 4.0:
				_on_crashed(ground)
				return
			if shot_down:
				effects_3d.impact(aircraft_view.position)
			shown_health = 0.0
			aircraft_view.show_damage(0.0, _view_settings["aircraft_damage"])
			camera_rig.set_inside(false)   # burun kamerası dönen gövdeyle savrulmasın
			_crash_wait = 0.0
			aircraft_view.start_fall(_aircraft.get_airspeed(), func(at: Vector2) -> float: return world.ground(at).y,
				_view_settings["crash"])))
	aircraft_view.crashed.connect(_on_crashed)


func _on_crashed(at: Vector3) -> void:
	effects_3d.explosion(at)
	aircraft_view.visible = false
	camera_rig.wreck = true   # kamera yerde kalmaz: geri çekilip düşüş yerine yukarıdan bakar
	effects_3d.set_smoke("aircraft", world.ground(Vector2(at.x, at.z)) + Vector3(0, 4, 0), 3)
	if _sfx != null:
		_sfx.play("aircraft_down")


func _plays_down_sound_on_disable() -> bool:
	return false


## Düşen uçağı gerçek süreyle ilerletir; oyun duraklatılınca bekler (görev sonunda beklemez).
## Arkasında kara duman ve alev bırakır.
func _advance_crash(delta: float) -> void:
	if not aircraft_view.is_falling() or (_clock.multiplier == 0.0 and not _cues.run_while_paused):
		return
	aircraft_view.advance_fall(delta)
	_crash_wait -= delta
	while _crash_wait <= 0.0 and aircraft_view.is_falling():
		_crash_wait += float(_view_settings["aircraft_damage"]["puff_seconds"])
		var at: Vector3 = aircraft_view.get_damage_point()
		effects_3d.trail_fire(at)
		effects_3d.trail_fire(at)
		effects_3d.trail_smoke(aircraft_view.get_damage_point(0.5), 2)


## Savunma ateşi: tespit edilmemiş savunmanın mühimmatı çizilmez, yerini belli etmez (KURALLAR §23).
func _on_defense_effect(result: Dictionary) -> void:
	var view: Node3D = target_views.get(str(result["defense_id"]), onboard_views.get(str(result["defense_id"])))
	if view == null:
		return
	var hit: bool = result["hit"]
	var offset := Vector3.ZERO
	if not hit:
		var side := _miss_offset()
		offset = Vector3(side.x, 8.0, side.y)
	var aim := func() -> Vector3: return aircraft_view.position + offset
	if view.target.visible:
		var naval: bool = view.target.is_onboard() and view.target.host.ship_class != ""
		var launch: Vector3 = view.get_launch_point() if naval or not view.target.is_onboard() else view.get_mast_point()
		if view.target.is_onboard() and not naval:   # piyade mevziinin Stinger'ı nişancının omzundan çıkar (§163)
			var shoulder: Variant = scenery.launch_point(view.target.host.instance_id)
			if shoulder != null:
				launch = shoulder
		var shape: String = view.get_missile_shape() if view.has_method("get_missile_shape") else ""
		var vertical: bool = view.has_method("is_vertical_launch") and view.is_vertical_launch()
		effects_3d.launch(launch, aim.call(), _defense_flight_time(), func(): pass, aim, false, 65.0 if naval or vertical else 0.0, shape)
		if shape != "" or (view.has_method("has_launch_blast") and view.has_launch_blast()):   # ağızda parlama ve duman
			effects_3d.launch_blast(launch, Vector3.UP if vertical else (aim.call() - launch).normalized())
	_cues.after(_defense_flight_time(), func():
		if hit:
			effects_3d.impact(aim.call() - Vector3(0, 4, 0))
			var before := shown_health
			shown_health = minf(shown_health, float(_aircraft.hp) / float(_aircraft.max_hp))
			if shown_health < before:
				aircraft_view.add_hit(before - shown_health, float(_view_settings["aircraft_damage"]["hit_radius"]))
		else:
			effects_3d.airburst(aim.call()))


func _defense_flight_time() -> float:
	return float(_view_settings.get("defense_flight_seconds", 0.0))


func _on_mission_finished(result: Dictionary) -> void:
	if _base_raid != null:
		result["base_hp"] = _base_raid.hp
		result["battery_ammo"] = _base_raid.ammo
	if effects_3d != null:
		effects_3d.run_while_paused = true   # enkaz patlaması görülsün
	super(result)


# --- Görev kaydı (SAVE-01) ----------------------------------------------------------------------------------------

func capture() -> Dictionary:
	var data := super()
	if _base_raid != null:
		data["state"]["battery_reloaded"] = _base_raid.resupplied
	var attack_id := ""
	if attack_target != null and is_instance_valid(attack_target):
		attack_id = attack_target.instance_id
	data["state"]["altitude"] = altitude.to_save()
	data["state"]["burn_ages"] = effects_3d.burn_ages().merged(part_effects.burn_ages())
	data["state"]["attack"] = {"target_id": attack_id, "pending": attack_pending, "wait": _attack_wait}
	data["state"]["view"] = camera_rig.to_save()
	data["state"]["view"]["daytime"] = _resolve_daytime()
	return data


func restore_state(state: Dictionary) -> void:
	super(state)
	altitude.from_save(state["altitude"])
	altitude_control.show_level(altitude.level)
	var attack: Dictionary = state["attack"]
	attack_target = _find_ground_object(str(attack["target_id"])) if str(attack["target_id"]) != "" else null
	attack_pending = bool(attack["pending"]) and attack_target != null
	_attack_wait = float(attack["wait"])
	# Görüntü kayıttaki durumdan yeniden kurulur: hasar, duman ve uçağın konumu.
	shown_health = float(_aircraft.hp) / float(_aircraft.max_hp)
	for view in target_views.values():
		view.show_damage(view.target.get_state_index(), view.target.hp)
	_view_elapsed = _clock.elapsed
	camera_rig.from_save(state["view"])
	refresh_view()


func _restores_after_view() -> bool:
	return true
