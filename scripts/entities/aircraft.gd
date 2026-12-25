extends Node2D
## Hava aracı: seçilebilir, hareket komutu alır, mühimmat taşır. Durum geçişlerini yalnızca bu sınıf yapar.
## Uçuş (KURALLAR §25): pist doğrultusunda kalkış, sınırlı dönüş hızı, havada duramama (hedefte daire),
## pist doğrultusunda iniş. Basitleştirilmiş oyun hareketidir, uçuş fiziği değildir.
## Görünümü yoktur; 3D model (view3d/aircraft_view.gd) bu durumu okur.

enum State { READY, MOVING, RETURNING, DISABLED, SERVICING }
## Uçuş aşaması. READY durumu yerde (PARKED) veya havada bekleme (LOITER) olabilir.
## MANUAL: oyuncu fareyle yönlendiriyor (durum MOVING). ROLLOUT: teker koydu, pistte yavaşlıyor.
## DESCENT: paraşütle iniyor (yalnız paraşütle inen uçak, KURALLAR §70). Kayıtta sayı olarak tutulur: sona eklenir.
enum Phase { PARKED, TAKEOFF, ENROUTE, LOITER, APPROACH, FINAL, MANUAL, ORBIT, ROLLOUT, DESCENT }

const LoadoutRules := preload("res://scripts/systems/loadout_rules.gd")
const SUBSTEP_SECONDS := 1.0 / 60.0   # uçuş sabit adımla ilerler: yol kare hızından bağımsız
const ARRIVE_RADIUS := 6.0      # hedef noktaya "vardı" sayılan uzaklık
const FINAL_OFFSET := 4.0       # pist uzantısına "oturdu" sayılan eksen sapması
const FINAL_ANGLE := 4.0        # pist uzantısına oturmada izin verilen yön sapması (derece)
const BASE_TURN_BACK := 3.0     # eksene dönüş kapının kaç dönüş yarıçapı gerisinde başlar
const LEAD_MIN := 1.2           # uzantıya oturuşta en kısa ileri bakış (dönüş yarıçapı)
const INTERCEPT_MARGIN := 3.0   # doğrudan kesişte, kesişin kapıdan en az bu kadar (dönüş yarıçapı) önce bitmesi
const TOUCHDOWN_HEIGHT := 3.0   # teker koyma noktasında pistin bu kadar üstündeyse pas geçer
const LINE_LOOKAHEAD := 60.0    # son yaklaşmada pist eksenine yönelme mesafesi
const LANDING_OFFSET := 25.0    # inişte eksenden izin verilen sapma
const LANDING_ANGLE := 25.0     # inişte izin verilen yön sapması (derece)
const EDGE_MARGIN := 160.0      # elle uçarken harita kenarına bu kadar yaklaşınca içeri dönülür
const ROLLOUT_MIN_SPEED := 1.5  # pistte yavaşlarken en düşük hız: durma noktasına sürünerek yaklaşmaz
const ORBIT_LEAD := 0.55        # atak dairesinde daire üstünde bu kadar ilerideki noktaya yönelir (radyan)
const RELEASE_TOLERANCE := 8.0  # paraşüt açma noktasına "vardı" sayılan uzaklık payı (KURALLAR §70)
const RELEASE_ANGLE := 20.0     # paraşüt açılırken nişana izin verilen yön sapması (derece)
const RECOVERY_MISS_ANGLE := 45.0   # nişana bu açıdan fazla sapmış ve yakınsa kaçırmış sayılır
const RECOVERY_MISS_TURNS := 3.0    # "yakın": bekleme dönüş yarıçapının bu katı
const RECOVERY_OUT_TURNS := 5.0     # pas geçince nişandan bu kadar dönüş yarıçapı uzaklaşıp geri döner


signal selected_changed(is_selected: bool)
signal state_changed(new_state: State)
signal move_rejected(target: Vector2)
signal ammo_changed
signal munition_selected(munition_id: String)
signal move_commanded(target: Vector2)
signal manual_started
signal hp_changed(hp: int, max_hp: int)
signal disabled
signal energy_changed(energy: float, max_energy: float)
signal returning_started
signal move_blocked(reason: String)
signal service_started(seconds: float)
signal serviced
signal ammo_shortage   # ikmalde kredi yetmediği için mühimmat eksik yüklendi
signal hangar_started(seconds: float)
signal hangar_change   # hangar ziyaretinin ortası: eski uçak içeride, yenisi çıkacak (KURALLAR §51)
signal loadout_changed   # mühimmat türleri değişti: arayüz düğmeleri yeniden kurulur
signal launched          # rampadan roketli kalkış başladı (KURALLAR §70)
signal parachute_opened  # paraşüt açıldı: uçak toplama alanına iniyor
signal recovery_started(seconds: float)   # paraşütle yere indi: toplama süresi başladı
signal recovered         # toplama bitti: uçak rampada, üs noktasında; ikmal başlar

var aircraft_id := ""
var display_name := ""
var state: State = State.READY
var is_selected := false
var selected_munition_id := ""
var max_hp := 0
var hp := 0
var is_disabled := false
var disabled_reason := ""   # "hp" veya "energy"
var max_energy := 0.0
var energy := 0.0
var landing_energy := 0.0   # son inişte, ikmalden önce kalan enerji (puan için)

var _ammo: Dictionary = {}   # mühimmat_id -> kalan adet
var _move_speed := 0.0
var _wind_to := Vector2.ZERO   # rüzgarın estiği yön × rüzgar hızı
var _wind_effect := 0.0
var _wind_min_factor := 1.0
var _energy_per_second := 0.0
## Haritanın dayanım çarpanı (KURALLAR §111): yakıt bu kat yavaş tükenir. Uçak verisi değişmez; uçak değişse de korunur.
var endurance_scale := 1.0
## Gerçek ölçekli haritada kamera ve tarama menzilini çevirir (KURALLAR §116); `setup`tan önce verilir.
var range_convert := Callable()
var _loadout: Dictionary = {}   # hazırlıkta seçilen yükleme; üste ikmal buna tamamlar
var _used: Dictionary = {}   # mühimmat_id -> görev boyunca harcanan adet
var _depot: Dictionary = {}   # üs deposundaki (uçakta olmayan) mühimmat: mühimmat_id -> adet (KURALLAR §72)
var _depot_limited := false   # hangardan uçulan görevde ikmal depoyla sınırlıdır; değilse sınırsız
var _low_energy_threshold := 0.0
var _service_seconds := 0.0
var hangar_damaged := false
var _service_left := 0.0
var free_flight := false
var needs_sortie := false      # yedek uçak ya da hedefleri baştan tamam harekât: uçup inmeden görev başarılı sayılmaz
var _hangar_total := 0.0       # hangar ziyaretinin süresi; 0: ziyaret yok
var _hangar_from := 0.0        # ziyaretin başladığı ilerleme (yedek yalnızca hangardan çıkar: 0,5)
var _change_pending := false
var phase: Phase = Phase.PARKED
var manual_turn := 0.0         # elle yönlendirme: -1 tam sola … 1 tam sağa
var _turn_rate := 0.0          # radyan/sn
var _loiter_speed := 0.0
var _speed_change := 0.0      # seyirde hız değişimi sınırı (birim/s²); 0: sınırsız
var _entry_turn_share := 1.0   # atak dairesine girerken dönüş hızının payı
var _loiter_widen := 1.0       # tıklanan noktadaki bekleme dairesinin genişleme katı (KURALLAR §148)
var _cruise_speed := -1.0      # yumuşatılmış seyir hızı; -1: yok
var _orbit_entry := false      # daireye henüz oturmadı: geniş dönüş
const ORBIT_ENTRY_DONE := 0.09   # yön farkı bunun altına inince daireye girilmiş sayılır (radyan, ~5°)
var _takeoff_distance := 0.0
var _approach_distance := 0.0   # yaklaşma noktası (dış dönüş hizası) üs noktasının bu kadar gerisinde
var _final_length := 0.0        # pist başına bu kadar kala uçak eksende ve pist yönünde olmalı
var _landing_speed := 0.0
var _slowdown_distance := 0.0
var _rollout_distance := 0.0   # teker koyma noktası üs noktasından bu kadar geridedir; uçak üs noktasında durur
var _return_reserve := 0.0
var _runway_angle := 0.0       # pist yönü (rotation değeri; 0 = kuzey)
var _runway_length := 0.0      # pist üs noktasının 0,35 boy gerisinden 0,65 boy ilerisine uzanır
var _runway_click_width := 0.0 # pistin bu genişlikteki şeridine verilen komut üsse dönüştür
var _landing := false          # hedef üs: inişe gidiliyor
enum ApproachStage { ROUTE, BASE_TURN, INTERCEPT }   # yol seçimi / karşı bacak, eksene dönüş, uzantıya oturma
var _approach_stage := ApproachStage.ROUTE
var _side := 1.0               # karşı bacağın eksenin hangi yanında olduğu
var _pattern_side := 0.0       # karşı bacağın zorunlu yanı: 1 sol, -1 sağ (kalkış yönüne göre), 0 yakın olan
var _turn_sign := 1.0          # eksene dönüşün yönü
var runway_height := 0.0       # gövdenin pist zemininden yüksekliği; 3D'de yükseklik sistemi yazar (2D'de 0)
var _flight_time := 0.0        # henüz uçulmamış oyun süresi (sabit adım biriktirici)
var _base_position := Vector2.ZERO
var _base_radius := 1.0
var _world_rect := Rect2()
var _target := Vector2.ZERO
var _orbit_center := Vector2.ZERO   # atak dairesi: hedefin çevresinde, mühimmat menzili içinde (KURALLAR §57)
var _orbit_radius := 0.0
var sensors: Dictionary = {}   # sis açma değerleri: scan_radius, camera_range, camera_angle_deg
var _munition_ranges: Dictionary = {}   # mühimmat_id -> menzil (yalnızca çizim için)
var _munition_min_ranges: Dictionary = {}
var range_factor := 1.0   # yüksekliğin menzil çarpanı (yalnızca çizim ve bilgi; atış kuralı SightRules'tan okur)
## Rampadan kalkış ve paraşütle iniş (KURALLAR §70; aircraft.json › launch, recovery; maps.json › recovery_zone).
var _boost_seconds := 0.0      # > 0: roket bu sürede durgun hâlden seyir hızına çıkarır
var _recovery: Dictionary = {} # boş değilse uçak piste değil, toplama alanına paraşütle iner
var _zone_side := 0.0          # toplama alanının merkezi: üs noktasının bu kadar solunda (kalkış yönüne göre)
var _zone_radius := 0.0
var _phase_time := 0.0         # kalkışta roketin, paraşütte inişin geçen süresi
var _collect_left := 0.0       # yere indikten sonra kalan toplama süresi; 0: toplama yok
var _descent_from := Vector2.ZERO
var _descent_velocity := Vector2.ZERO   # paraşüt açıldığındaki yatay hız
var _descent_fix := Vector2.ZERO        # iniş noktasını alanın içine çeken düzeltme (iniş boyunca yayılır)
var _recovery_outbound := false         # paraşüt açılamadı: dışarı uçup yeniden geliyor (pas geçme)


## Araç üssün (başlangıç noktasının) üzerinde başlar; üs yarıçapı içindeyken "üste" sayılır.
var _signature_stats := {}
var radar_signature: float:   # radarlı savunmaların bu uçağı fark etme menzili çarpanı
	get:
		return LoadoutRules.radar_signature(_signature_stats, _loadout, get_ammo("somj"))


## Ani hareketleri yumuşatan ayarlar (KURALLAR §126, `game_settings.json › flight_feel`). Verilmezse (0 ve 1) hız ve
## dönüş anında değişir.
func set_flight_feel(settings: Dictionary) -> void:
	_speed_change = float(settings.get("speed_change", 0.0))
	_entry_turn_share = float(settings.get("orbit_entry_turn_share", 1.0))
	_loiter_widen = maxf(1.0, float(settings.get("loiter_radius_factor", 1.0)))


func setup(aircraft_data: Dictionary, start_position: Vector2, world_size: Vector2, base_radius := 1.0) -> void:
	aircraft_id = str(aircraft_data["id"])
	display_name = str(aircraft_data["display_name"])
	_move_speed = float(aircraft_data["game_stats"]["move_speed"])
	max_hp = int(aircraft_data["game_stats"]["hp"])
	_signature_stats = aircraft_data["game_stats"]
	hp = max_hp
	max_energy = float(aircraft_data["game_stats"]["energy"])
	energy = max_energy
	landing_energy = max_energy
	_energy_per_second = float(aircraft_data["game_stats"]["energy_per_second"]) / endurance_scale
	_low_energy_threshold = float(aircraft_data["game_stats"]["low_energy_threshold"])
	_service_seconds = float(aircraft_data["game_stats"]["service_seconds"])
	var flight: Dictionary = aircraft_data["flight"]
	_turn_rate = deg_to_rad(float(flight["turn_rate_deg"]))
	_loiter_speed = float(flight["loiter_speed"])
	_takeoff_distance = float(flight["takeoff_distance"])
	_final_length = float(flight["final_length"])
	_landing_speed = float(flight["landing_speed"])
	_slowdown_distance = float(flight["slowdown_distance"])
	_rollout_distance = float(flight["rollout_distance"])
	_approach_distance = _rollout_distance + _final_length + BASE_TURN_BACK * _move_speed / _turn_rate
	_return_reserve = float(flight["return_reserve_energy"])
	_boost_seconds = float(aircraft_data.get("launch", {}).get("boost_seconds", 0.0))
	_recovery = aircraft_data.get("recovery", {})
	_base_position = start_position
	phase = Phase.PARKED
	_cruise_speed = -1.0
	_orbit_entry = false
	rotation = _runway_angle
	_base_radius = base_radius
	sensors = aircraft_data["sensors"]
	if range_convert.is_valid():
		sensors = sensors.duplicate()
		for key: String in ["camera_range", "scan_radius"]:
			sensors[key] = range_convert.call(float(sensors[key]))
	_world_rect = Rect2(Vector2.ZERO, world_size)
	position = start_position


## Uçak yalnızca yerde, sağlamken ve hangar ziyaretinde değilken değiştirilebilir.
func can_visit_hangar() -> bool:
	return not is_disabled and phase == Phase.PARKED and _hangar_total <= 0.0 and _collect_left <= 0.0


## Hangar ziyareti (ikmalin yerine geçer). from 0: eski uçak girer (ortada `hangar_change`) ve yenisi çıkar;
## from 0,5: yalnızca çıkış.
func begin_hangar_visit(seconds: float, from := 0.0) -> void:
	_hangar_total = maxf(seconds, 0.001)
	_hangar_from = from
	_change_pending = from < 0.5
	_service_left = _hangar_total
	_set_state(State.SERVICING)
	hangar_started.emit(seconds)


## Hangar ziyaretinin ilerlemesi (0..1; 0,5'te uçak değişir); ziyaret yoksa -1.
func get_hangar_progress() -> float:
	if _hangar_total <= 0.0:
		return -1.0
	return lerpf(_hangar_from, 1.0, clampf(1.0 - _service_left / _hangar_total, 0.0, 1.0))


## Yalnızca mühimmat değişimi: ikmal baştan başlar.
func restart_service() -> void:
	_service_left = get_service_seconds()
	_set_state(State.SERVICING)
	service_started.emit(_service_left)
	if _service_left <= 0.0:
		_finish_service()


func get_service_seconds() -> float:
	return _service_seconds * (1.5 if hangar_damaged else 1.0)


## Aynı düğüm başka bir uçağa dönüşür: üste, yerde. Harcanan mühimmat toplamı görev boyunca korunur.
func reconfigure(aircraft_data: Dictionary, new_name: String, new_hp: int) -> void:
	is_disabled = false
	disabled_reason = ""
	_flight_time = 0.0
	manual_turn = 0.0
	_landing = false
	_phase_time = 0.0
	_collect_left = 0.0
	if state == State.DISABLED:
		_set_state(State.READY)
	setup(aircraft_data, _base_position, _world_rect.size, _base_radius)
	display_name = new_name
	hp = clampi(new_hp, 1, max_hp)
	hp_changed.emit(hp, max_hp)
	energy_changed.emit(energy, max_energy)


## Görev sırasında yüklemeyi değiştirir: fazlası depoya döner, eksiği depodan alınır; depoda yoksa eksik yüklenir.
func apply_loadout(loadout: Dictionary) -> void:
	_loadout = {}
	for munition_id in loadout:
		if int(loadout[munition_id]) > 0:
			_loadout[str(munition_id)] = int(loadout[munition_id])
	var short := _reload_ammo()
	loadout_changed.emit()
	ammo_changed.emit()
	_select_default()
	munition_selected.emit(selected_munition_id)
	if short:
		ammo_shortage.emit()


## Görev başında hazırlıkta seçilen yüklemeyi alır: {mühimmat_id: adet}.
func set_loadout(loadout: Dictionary) -> void:
	_ammo = {}
	for munition_id in loadout:
		if int(loadout[munition_id]) > 0:
			_ammo[str(munition_id)] = int(loadout[munition_id])
	_loadout = _ammo.duplicate()
	_used = {}
	selected_munition_id = ""
	ammo_changed.emit()
	_select_default()
	munition_selected.emit(selected_munition_id)


func get_ammo(munition_id: String) -> int:
	return int(_ammo.get(munition_id, 0))


func get_ammo_ids() -> Array:
	return _ammo.keys()


## Seçilen yükleme (ikmalin tamamladığı adetler).
func get_planned_loadout() -> Dictionary:
	return _loadout.duplicate()


## Seçim yoksa ya da seçili mühimmat bittiyse eldeki ilk mühimmatı (mühimmat çubuğundaki sıra) seçer
## (KURALLAR §13). Oyuncu istediği zaman başkasını seçebilir.
func _select_default() -> void:
	if selected_munition_id != "" and get_ammo(selected_munition_id) > 0:
		return
	selected_munition_id = ""
	for munition_id in _ammo:
		if get_ammo(munition_id) > 0:
			selected_munition_id = str(munition_id)
			return


## Mühimmat seçer (hedefe atış için). Mühimmat yoksa false döner; aynı mühimmatı tekrar seçmek seçimi kaldırmaz.
func select_munition(munition_id: String) -> bool:
	if get_ammo(munition_id) <= 0:
		return false
	selected_munition_id = munition_id
	munition_selected.emit(munition_id)
	return true


## Bir mühimmat harcar. Seçili mühimmat biterse eldeki ilk mühimmat seçilir, hiç kalmadıysa seçim kalkar.
func consume_ammo(munition_id: String) -> bool:
	if get_ammo(munition_id) <= 0:
		return false
	_ammo[munition_id] = get_ammo(munition_id) - 1
	_used[munition_id] = int(_used.get(munition_id, 0)) + 1
	if _ammo[munition_id] == 0 and selected_munition_id == munition_id:
		_select_default()
		munition_selected.emit(selected_munition_id)
	ammo_changed.emit()
	return true


func get_move_speed() -> float:
	return _move_speed


## Rüzgar: from_deg rüzgarın geldiği pusula yönü. Arkadan esen rüzgar hızlandırır, karşıdan esen yavaşlatır.
func set_wind(wind_speed: float, from_deg: float, effect_per_unit: float, min_factor: float) -> void:
	_wind_to = -Vector2.UP.rotated(deg_to_rad(from_deg)) * wind_speed
	_wind_effect = effect_per_unit
	_wind_min_factor = min_factor


## Verilen uçuş yönünde yere göre hız (birim/sn). airspeed verilmezse seyir hızı.
func get_ground_speed(direction: Vector2, airspeed := -1.0) -> float:
	return (_move_speed if airspeed < 0.0 else airspeed) * maxf(_wind_min_factor, 1.0 + _wind_effect * _wind_to.dot(direction.normalized()))


## Rüzgarsız uçuş hızı: beklemede bekleme hızı; inişte teker koymadan önceki son `slowdown_distance`
## birimde kalan yola orantılı olarak seyir hızından iniş hızına düşer; pistte sabit yavaşlamayla
## (hız² kalan yola orantılı) üs noktasında durur; diğer hallerde seyir hızı.
func get_airspeed() -> float:
	if _speed_change > 0.0 and _cruise_speed >= 0.0 and _cruising():
		return _cruise_speed
	return _wanted_airspeed()


## Hızın yumuşatıldığı evreler: yolda, beklemede, dairede, elle uçuşta ve paraşütsüz yaklaşmada. Kalkış ve iniş
## hızları kendi kurallarıyla hesaplanır.
func _cruising() -> bool:
	return phase == Phase.ENROUTE or phase == Phase.LOITER or phase == Phase.ORBIT or phase == Phase.MANUAL \
		or (phase == Phase.APPROACH and not uses_recovery())


func _wanted_airspeed() -> float:
	if phase == Phase.LOITER or (phase == Phase.ORBIT and _on_orbit()):
		return _loiter_speed
	if phase == Phase.TAKEOFF and uses_launcher():   # roket: durgun hâlden seyir hızına (KURALLAR §70)
		return _move_speed * clampf(_phase_time / _boost_seconds, 0.0, 1.0)
	if phase == Phase.DESCENT:
		return _descent_step(_phase_time).length()
	if phase == Phase.APPROACH and uses_recovery():
		return _recovery_approach_speed()
	if phase == Phase.ROLLOUT:
		var left := maxf(0.0, get_landing_distance())
		return maxf(ROLLOUT_MIN_SPEED, _landing_speed * sqrt(clampf(left / _rollout_distance, 0.0, 1.0)))
	var remaining := get_landing_distance()
	if remaining < 0.0:
		return _move_speed
	return lerpf(_landing_speed, _move_speed, clampf((remaining - _rollout_distance) / _slowdown_distance, 0.0, 1.0))


## Anlık yer hızı; yerde veya devre dışıyken 0. Beklemede en düşük (bekleme) hızı.
func get_current_speed() -> float:
	if is_disabled or not is_airborne():
		return 0.0
	if phase == Phase.DESCENT:   # paraşütte rüzgâr sürüklemesi hıza dahildir
		return get_airspeed()
	return get_ground_speed(get_forward(), get_airspeed())


## Mevcut enerjiyle havada kalınabilecek oyun süresi (sn).
## Haritanın dayanım çarpanı (KURALLAR §111). Kalan enerji değişmez; tüketim hızı çarpanla bölünür.
func set_endurance_scale(scale_factor: float) -> void:
	_energy_per_second *= endurance_scale / scale_factor
	endurance_scale = scale_factor


func get_endurance_seconds() -> float:
	return energy / _energy_per_second


## Burnun (kameranın) baktığı yön, dünya koordinatında.
func get_forward() -> Vector2:
	return Vector2.UP.rotated(rotation)


## Menzil halkaları için mühimmat menzillerini alır. Atış kuralı menzili katalogdan okur.
## Mühimmatın bu haritadaki azami menzili (yükseklik çarpanı hariç); bilinmiyorsa `fallback`.
func get_munition_range(munition_id: String, fallback := 0.0) -> float:
	return float(_munition_ranges.get(munition_id, fallback))


func set_munition_ranges(ranges: Dictionary, min_ranges := {}) -> void:
	_munition_ranges = ranges
	_munition_min_ranges = min_ranges


## Çizilecek halkalar: araç seçiliyken eldeki her mühimmat için bir menzil; seçili mühimmatınki vurgulu.
func get_range_rings() -> Array:
	var rings: Array = []
	if not is_selected or is_disabled:
		return rings
	for munition_id in _ammo:
		if get_ammo(munition_id) > 0 and _munition_ranges.has(munition_id):
			rings.append({"id": munition_id, "radius": float(_munition_ranges[munition_id]) * range_factor,
				"min": float(_munition_min_ranges.get(munition_id, 0.0)),
				"active": munition_id == selected_munition_id})
	return rings


## Üs deposu (uçaktaki yükleme hariç). `limited` ise ikmal depodakinden fazlasını yüklemez; değilse ikmal sınırsızdır.
func set_ammo_depot(depot: Dictionary, limited: bool) -> void:
	_depot = _int_map(depot)
	_depot_limited = limited


## Görev askıdayken satın alınan mühimmat depoya eklenir (KURALLAR §176).
func add_to_depot(counts: Dictionary) -> void:
	for munition_id in counts:
		_depot[str(munition_id)] = int(_depot.get(str(munition_id), 0)) + int(counts[munition_id])


func get_depot() -> Dictionary:
	return _depot.duplicate()


func is_depot_limited() -> bool:
	return _depot_limited


## Uçaktaki mühimmat (sıfır olanlar atılır).
func get_ammo_counts() -> Dictionary:
	var counts := {}
	for munition_id in _ammo:
		if get_ammo(munition_id) > 0:
			counts[munition_id] = get_ammo(munition_id)
	return counts


## Düşen uçağın üstündeki mühimmat yitirilir: sayımı döndürür ve uçağı boşaltır (depoya dönmez).
func drop_ammo() -> Dictionary:
	var dropped := get_ammo_counts()
	_ammo = {}
	return dropped


## Görev boyunca harcanan mühimmat (ikmallerden bağımsız toplam).
func get_used_ammo() -> Dictionary:
	return _used.duplicate()


func select() -> void:
	if is_selected:
		return
	is_selected = true
	selected_changed.emit(true)


func deselect() -> void:
	if not is_selected:
		return
	is_selected = false
	selected_changed.emit(false)


## Hasar uygular (komut). Can 0 olunca araç devre dışı kalır, hareket durur.
func apply_damage(amount: int) -> void:
	if amount <= 0 or is_disabled:
		return
	hp = maxi(0, hp - amount)
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		_disable("hp")


## Pist yönü (pusula derecesi), boyu ve tıklama şeridinin genişliği. Araç yerdeyken pist
## doğrultusunda durur.
func set_runway(heading_deg: float, length := 0.0, click_width := 0.0) -> void:
	_runway_angle = deg_to_rad(heading_deg)
	_runway_length = length
	_runway_click_width = click_width
	if phase == Phase.PARKED:
		rotation = _runway_angle


## Üste, yerde.
func is_docked() -> bool:
	return phase == Phase.PARKED


func get_base_position() -> Vector2:
	return _base_position


## Nokta üs dairesinde ya da pistin üzerindeyse (paraşütle inen uçakta toplama alanında da) true: oraya verilen
## komut üsse dönüştür (KURALLAR §25, §70).
func is_base_point(point: Vector2) -> bool:
	if free_flight:
		return false
	return point.distance_to(_base_position) <= _base_radius or is_over_runway(point) \
		or (uses_recovery() and point.distance_to(get_recovery_point()) <= _zone_radius)


## Meydan turu yanı (maps.json › pattern_side, KURALLAR §25): karşı bacak hangarların üstünden geçmesin diye
## pistin belirli bir yanında uçulur. "left" / "right" kalkış yönüne göredir; "nearest" uçağın geldiği yandır.
func set_pattern_side(side: String) -> void:
	_pattern_side = 1.0 if side == "left" else (-1.0 if side == "right" else 0.0)


## Toplama alanı (maps.json › recovery_zone): merkezi üs noktasının `side` birim solunda (kalkış yönüne göre).
func set_recovery_zone(side: float, radius: float) -> void:
	_zone_side = side
	_zone_radius = radius


## Uçak piste değil, toplama alanına paraşütle iner (KURALLAR §70).
func uses_recovery() -> bool:
	return not _recovery.is_empty()


## Rampadan roketle kalkar (KURALLAR §70).
func uses_launcher() -> bool:
	return _boost_seconds > 0.0


## Roketin yanma ilerlemesi (0 ateşlendi, 1 bitti); rampadan kalkışta değilse -1. Yalnız görünüm okur.
func get_boost_ratio() -> float:
	if not uses_launcher() or phase != Phase.TAKEOFF:
		return -1.0
	return clampf(_phase_time / _boost_seconds, 0.0, 1.0)


## Pistin kalkış yönü (rotation değeri): üs noktasında bekleyen uçak bu yöne bakar.
func get_runway_rotation() -> float:
	return _runway_angle


func get_recovery_point() -> Vector2:
	return _base_position + _runway_direction().orthogonal() * _zone_side


func get_recovery_radius() -> float:
	return _zone_radius


## Yere indikten sonra toplanıyor (hareket, atış, uçak ve mühimmat değişimi yok).
func is_collecting() -> bool:
	return _collect_left > 0.0


## Nokta pist şeridinin üzerinde mi (üs noktasının 0,35 boy gerisinden 0,65 boy ilerisine, tıklama şeridi genişliğinde).
func is_over_runway(point: Vector2) -> bool:
	var offset := point - _base_position
	var along := offset.dot(_runway_direction())
	var cross := offset.dot(_runway_direction().orthogonal())
	return along >= -0.35 * _runway_length and along <= 0.65 * _runway_length and absf(cross) <= _runway_click_width / 2.0


## Hedef harita içindeyse hareketi başlatır. Geçersiz hedefte, devre dışı veya üsse dönen araçta false döner.
func command_move(target: Vector2) -> bool:
	if is_disabled:
		move_blocked.emit("disabled")
		return false
	if state == State.RETURNING:
		move_blocked.emit("returning")
		return false
	if state == State.SERVICING:
		move_blocked.emit("servicing")
		return false
	if phase == Phase.ROLLOUT or phase == Phase.DESCENT:
		move_blocked.emit("parachute" if phase == Phase.DESCENT else "landing")
		return false
	if not _world_rect.has_point(target):
		move_rejected.emit(target)
		return false
	# Havadaki uçakta pistin her yeri üstür; yerde ve kalkış koşusunda pist ilerisi kalkış yönüdür.
	var airborne_order := phase != Phase.PARKED and phase != Phase.TAKEOFF
	var to_base := is_base_point(target) if airborne_order else target.distance_to(_base_position) <= _base_radius
	if phase == Phase.PARKED:
		if to_base:
			return false
		rotation = _runway_angle
		_flight_time = 0.0
		_phase_time = 0.0
		phase = Phase.TAKEOFF
		if uses_launcher():
			launched.emit()
	elif phase != Phase.TAKEOFF:
		phase = Phase.APPROACH if to_base else Phase.ENROUTE
	_landing = to_base
	_approach_stage = ApproachStage.ROUTE
	_recovery_outbound = false
	manual_turn = 0.0
	_orbit_radius = 0.0
	_target = _base_position if to_base else target
	_set_state(State.MOVING)
	move_commanded.emit(_target)
	return true


## Hedefin çevresinde `radius` uzaklıkta daire çizer (atak dairesi). Önce daireye yaklaşır; dairede
## bekleme hızına iner. Hareket komutunun kurallarıyla reddedilebilir.
func command_orbit(center: Vector2, radius: float) -> bool:
	if not command_move(center):
		return false
	_orbit_center = center
	_orbit_radius = radius
	_orbit_entry = true
	if phase != Phase.TAKEOFF:
		phase = Phase.ORBIT
	return true


## Hareketli hedefi ve değişen menzili izlemek için daire güncellenir.
func set_orbit(center: Vector2, radius: float) -> void:
	_orbit_center = center
	_orbit_radius = radius


## Bekleme hızındaki dönüş dairesinin yarıçapı (atak dairesi bundan küçük olamaz).
func get_orbit_turn_radius() -> float:
	return _loiter_speed / _turn_rate


func is_orbiting() -> bool:
	return phase == Phase.ORBIT


func get_orbit_center() -> Vector2:
	return _orbit_center


## Daireye yaklaşırken üstündeki biraz ilerideki noktaya yönelir: uçak daireye teğet girer.
func _orbit_aim() -> Vector2:
	var radial := position - _orbit_center
	if radial.length() < 1.0:
		radial = -get_forward()
	return _orbit_center + radial.normalized().rotated(ORBIT_LEAD) * _orbit_radius


func _on_orbit() -> bool:
	return absf(position.distance_to(_orbit_center) - _orbit_radius) <= _orbit_radius * 0.25


## Elle yönlendirme yalnızca havada: kalkış, pistte yavaşlama, iniş sonrası ikmal ve otomatik dönüş sırasında yapılamaz.
func can_steer() -> bool:
	return not is_disabled and is_airborne() and phase != Phase.TAKEOFF and phase != Phase.ROLLOUT \
		and phase != Phase.DESCENT and state != State.RETURNING and state != State.SERVICING


## Serbest keşifte pist, yakıt ve otomatik üsse dönüş yoktur.
func start_free_flight(bounds: Rect2, at: Vector2, heading: float) -> void:
	_world_rect = bounds
	position = at
	rotation = heading
	phase = Phase.MANUAL
	_set_state(State.MOVING)


func fly_free(turn: float, dt: float) -> void:
	if not command_steer(turn):
		return
	var speed := get_airspeed()
	_fly_manual(speed,dt)
	position += get_forward()*speed*dt


## Otomatik rotayı bırakıp elle yönlendirmeye geçer. turn: -1 … 1, dönüş hızının payı.
## 0 verilince uçak o anki yönünde düz uçmayı sürdürür.
func command_steer(turn: float) -> bool:
	if not can_steer():
		return false
	manual_turn = clampf(turn, -1.0, 1.0)
	if phase != Phase.MANUAL:
		phase = Phase.MANUAL
		_landing = false
		_orbit_radius = 0.0
		_set_state(State.MOVING)
		manual_started.emit()
	return true


## Oyun zamanı adımıyla ilerler (GameClock adımı; kare süresi değil).
## Araç havadayken enerji zamanla sürekli azalır; dönüşe yetecek kadar kalınca otomatik üsse döner,
## 0 olunca devre dışı kalır. Üse inince ikmal `service_seconds` oyun zamanı sürer (KURALLAR §17).
func tick(game_delta: float) -> void:
	if state == State.SERVICING and _collect_left > 0.0:
		_collect_left -= game_delta
		if _collect_left <= 0.000001:
			_finish_collect()
		return
	if state == State.SERVICING:
		_service_left -= game_delta
		if _change_pending and get_hangar_progress() >= 0.5 - 0.000001:
			_change_pending = false
			hangar_change.emit()
		if _service_left <= 0.000001:
			_hangar_total = 0.0
			_finish_service()
		return
	if is_disabled or not is_airborne():
		return
	_flight_time += game_delta
	while _flight_time >= SUBSTEP_SECONDS - 0.000001 and not is_disabled and is_airborne():
		_flight_time -= SUBSTEP_SECONDS
		_fly(SUBSTEP_SECONDS)


func is_airborne() -> bool:
	return phase != Phase.PARKED


## Yükseklik payı (0 yerde, 1 seyirde): gölge ve sensörün yerden kesilme eşiği için (KURALLAR §50).
func get_visual_lift() -> float:
	if is_disabled or not is_airborne():
		return 0.0
	if phase == Phase.TAKEOFF:
		return clampf(position.distance_to(_base_position) / _takeoff_distance, 0.0, 1.0)
	if phase == Phase.ROLLOUT:
		return 0.0
	if phase == Phase.DESCENT:
		return 1.0 - get_descent_ratio()
	if uses_recovery():   # toplama alanına yaklaşırken yaklaşma yüksekliğinde kalır; alçalma paraşütledir
		return 1.0
	var remaining := get_landing_distance()
	return 1.0 if remaining < 0.0 else clampf((remaining - _rollout_distance) / _slowdown_distance, 0.0, 1.0)


func _fly(dt: float) -> void:
	if phase == Phase.DESCENT:   # paraşütte motor durmuştur: enerji harcanmaz
		_descend(dt)
		return
	if _speed_change > 0.0:
		var wanted := _wanted_airspeed()
		_cruise_speed = wanted if not _cruising() or _cruise_speed < 0.0 else move_toward(_cruise_speed, wanted, _speed_change * dt)
	var speed := get_ground_speed(get_forward(), get_airspeed())
	var needed := dt * _energy_per_second
	if needed >= energy - 0.000001:   # enerji yetmiyor: yettiği yere kadar gider, düşer
		position += get_forward() * speed * (energy / _energy_per_second)
		_set_energy(0.0)
		_disable("energy")
		return
	match phase:
		Phase.ENROUTE:
			_steer(_target, speed, dt)
		Phase.LOITER:
			rotation = wrapf(rotation + _turn_rate / _loiter_widen * dt, -PI, PI)
		Phase.ORBIT:
			var aim := _orbit_aim()
			if _orbit_entry and absf(_aim_offset(aim)) < ORBIT_ENTRY_DONE:
				_orbit_entry = false
			_steer(aim, speed, dt, _entry_turn_share if _orbit_entry else 1.0)
		Phase.MANUAL:
			_fly_manual(speed, dt)
		Phase.APPROACH when uses_recovery():
			_recovery_steer(speed, dt)
		Phase.APPROACH:
			var aim := _approach_aim()
			if _approach_stage == ApproachStage.BASE_TURN:
				_base_turn(dt)
			else:
				_steer(aim, speed, dt)
		Phase.FINAL:
			# Pist ekseni üzerinde, biraz ilerideki noktaya yönelir: eksene yumuşakça oturur.
			var along := (position - _base_position).dot(_runway_direction())
			_steer(_base_position + _runway_direction() * (along + LINE_LOOKAHEAD), speed, dt)
		Phase.ROLLOUT:
			_roll(speed * dt)
	if phase != Phase.ROLLOUT:
		position += get_forward() * speed * dt
	_set_energy(energy - needed)
	if phase == Phase.TAKEOFF:
		_phase_time += dt
	match phase:
		Phase.TAKEOFF:
			if position.distance_to(_base_position) >= _takeoff_distance:
				phase = Phase.APPROACH if _landing else (Phase.ORBIT if _orbit_radius > 0.0 else Phase.ENROUTE)
				_approach_stage = ApproachStage.ROUTE
		Phase.ENROUTE:
			if position.distance_to(_target) <= ARRIVE_RADIUS:
				phase = Phase.LOITER
				_set_state(State.READY)
		Phase.ORBIT:
			if state == State.MOVING and _on_orbit():
				_set_state(State.READY)
		Phase.APPROACH when uses_recovery():
			if _can_deploy():
				_deploy()
		Phase.APPROACH:
			if _on_final_course():
				phase = Phase.FINAL
		Phase.FINAL:
			if absf(_cross_track()) > LANDING_OFFSET:
				_go_around()
			else:
				_try_touchdown()
		Phase.ROLLOUT:
			if get_landing_distance() <= 0.001:
				_park()
	if is_airborne():
		_check_low_energy()


## Oyuncunun istediği yöne döner; harita kenarında dışarı gidiyorsa kendiliğinden içeri döner.
func _fly_manual(speed: float, dt: float) -> void:
	var inner := _world_rect.grow(-EDGE_MARGIN)
	var inward := position.clamp(inner.position, inner.end) - position
	if inward != Vector2.ZERO and get_forward().dot(inward) <= 0.0:
		_steer(_world_rect.get_center(), speed, dt)
	else:
		rotation = wrapf(rotation + manual_turn * _turn_rate * dt, -PI, PI)


## Sınırlı dönüş hızıyla noktaya yönelir. Nokta dönüş dairesinin içinde kalıyorsa önce düz uzaklaşır.
func _aim_offset(point: Vector2) -> float:
	return wrapf((point - position).angle() + PI / 2.0 - rotation, -PI, PI)


func _steer(point: Vector2, speed: float, dt: float, share := 1.0) -> void:
	var difference := _aim_offset(point)
	var rate := _turn_rate * share
	var radius := speed / rate
	var turn_center := position + get_forward().rotated(signf(difference) * PI / 2.0) * radius
	if point.distance_to(turn_center) < radius * 0.98:
		return
	rotation = wrapf(rotation + clampf(difference, -rate * dt, rate * dt), -PI, PI)


func _runway_direction() -> Vector2:
	return Vector2.UP.rotated(_runway_angle)


## Son yaklaşmanın başladığı nokta: pist ekseni üzerinde, üsten geride.
func get_approach_point() -> Vector2:
	return _base_position - _runway_direction() * _approach_distance


func _along_track() -> float:
	return (position - _base_position).dot(_runway_direction())


func _cross_track() -> float:
	return (position - _base_position).dot(_runway_direction().orthogonal())


## Hizalanma kapısı: pist başından `final_length` geride. Uçak buraya eksende ve pist yönünde gelir.
func _gate_along() -> float:
	return -(_rollout_distance + _final_length)


## Dönüş noktası: kapının BASE_TURN_BACK dönüş yarıçapı gerisinde, eksenin iki dönüş yarıçapı yanında.
## Uçak buradan pist yönüne 180° dönünce tam eksenin üstüne gelir.
func _turn_point(side: float) -> Vector2:
	var radius := _move_speed / _turn_rate
	var direction := _runway_direction()
	return _base_position + direction * (_gate_along() - BASE_TURN_BACK * radius) + direction.orthogonal() * side * 2.0 * radius


## Yaklaşma (KURALLAR §25). Uçak pist yönünde ilerliyor ve uzantıyı kapıdan en az INTERCEPT_MARGIN dönüş
## yarıçapı önce kesebilecekse uzantı üzerinde ilerideki noktaya yönelir (en çok 45°, yaklaştıkça yumuşak).
## Değilse pistin yanından eksene paralel, ters yönde uçar (karşı bacak); dönüş noktasında eksene döner.
func _approach_aim() -> Vector2:
	var radius := _move_speed / _turn_rate
	var direction := _runway_direction()
	var along := _along_track()
	var cross := _cross_track()
	if _approach_stage == ApproachStage.ROUTE:
		var lead := maxf(LEAD_MIN * radius, absf(cross))
		var inbound := get_forward().dot(direction) > 0.3 or along < _gate_along() - 8.0 * radius
		if inbound and along + lead <= _gate_along() - INTERCEPT_MARGIN * radius:
			_approach_stage = ApproachStage.INTERCEPT
		else:
			_side = _pattern_side if _pattern_side != 0.0 else (1.0 if cross >= 0.0 else -1.0)
			var offset := cross - _side * 2.0 * radius
			var turn := _turn_point(_side)
			var outbound := rad_to_deg(absf(wrapf(rotation - _runway_angle - PI, -PI, PI)))
			if along <= _gate_along() - (BASE_TURN_BACK - 0.2) * radius and outbound <= 20.0 and absf(offset) <= 0.4 * radius:
				_approach_stage = ApproachStage.BASE_TURN
				# Dönüş yönü baştan belirlenir: eksen tarafına (sağa ya da sola) tam dönüş.
				_turn_sign = signf(get_forward().rotated(PI / 2.0).dot(-_side * direction.orthogonal()))
			else:   # karşı bacak çizgisini ileri bakarak izler
				var ahead := maxf(1.5 * radius, absf(offset))
				return turn + direction * (along - ahead - turn.dot(direction) + _base_position.dot(direction))
	if _approach_stage == ApproachStage.INTERCEPT:
		if along > _gate_along():
			_approach_stage = ApproachStage.ROUTE   # kapıya hizalanmadan geldi: karşı bacaktan yeniden
			return _approach_aim()
		return _base_position + direction * (along + maxf(LEAD_MIN * radius, absf(cross)))
	return position + get_forward()   # eksene dönüş _fly içinde


## Eksene dönüş: tam dönüş hızıyla, eksene doğru; pist yönüne yaklaşınca uzantıya oturma başlar.
func _base_turn(dt: float) -> void:
	rotation = wrapf(rotation + _turn_sign * _turn_rate * dt, -PI, PI)
	if _heading_error() <= 15.0:
		_approach_stage = ApproachStage.INTERCEPT


## Pist uzantısında ve pist yönünde: son yaklaşma başlar.
func _on_final_course() -> bool:
	return _approach_stage == ApproachStage.INTERCEPT and absf(_cross_track()) <= FINAL_OFFSET and _heading_error() <= FINAL_ANGLE


## Pas geçme: yaklaşma baştan, uzantının dışından yeniden kurulur.
func _go_around() -> void:
	phase = Phase.APPROACH
	_approach_stage = ApproachStage.ROUTE


func _heading_error() -> float:
	return absf(rad_to_deg(wrapf(rotation - _runway_angle, -PI, PI)))


## Teker koyma noktasına (üs noktasından `rollout_distance` geride, pist başı) gelince eksende, doğru
## yönde ve piste inmişse (süzülüş, 3D) teker koyar; değilse pas geçip yeniden dener.
func _try_touchdown() -> void:
	if _along_track() < -_rollout_distance:
		return
	if absf(_cross_track()) > LANDING_OFFSET or _heading_error() > LANDING_ANGLE or runway_height > TOUCHDOWN_HEIGHT:
		_go_around()
		return
	phase = Phase.ROLLOUT


## Son yaklaşmada teker koyma noktasına kalan yol (süzülüş için); son yaklaşmada değilse -1.
func get_glide_distance() -> float:
	return maxf(0.0, -_along_track() - _rollout_distance) if phase == Phase.FINAL else -1.0


## Teker koyma noktası: pist başı.
func get_touchdown_point() -> Vector2:
	if uses_recovery():   # paraşütle inen uçakta toplama alanı (yaklaşma yüksekliği buna göre)
		return get_recovery_point()
	return _base_position - _runway_direction() * _rollout_distance


## Üsse dönüş rotasında (üs komutu veya otomatik dönüş; pistte yavaşlama dahil, park edince biter).
func is_returning_to_base() -> bool:
	return _landing and not is_disabled


## Üsse dönüyor, henüz son yaklaşmada değil.
func is_approaching() -> bool:
	return phase == Phase.APPROACH


## Pistte yavaşlarken: burun pist yönüne, gövde eksene yumuşakça oturur; üs noktasını geçmez.
func _roll(step: float) -> void:
	var direction := _runway_direction()
	var offset := position - _base_position
	var along := minf(offset.dot(direction) + step, 0.0)
	var side := move_toward(offset.dot(direction.orthogonal()), 0.0, step * 0.5)
	position = _base_position + direction * along + direction.orthogonal() * side
	rotation = rotate_toward(rotation, _runway_angle, _turn_rate * step / maxf(1.0, _landing_speed))


## Paraşüt açma noktasının nişanı: alan merkezinin rüzgâr üstü (iniş boyunca sürüklenme kadar geride).
func _recovery_aim() -> Vector2:
	return get_recovery_point() - _drift() * float(_recovery["descent_seconds"])


## Paraşüt açıldıktan sonra uçağın kendi hızıyla süzüleceği yol (açma hızında).
func _release_glide() -> float:
	var tau := float(_recovery["deploy_seconds"])
	return _landing_speed * tau * (1.0 - exp(-float(_recovery["descent_seconds"]) / tau))


## Paraşütün rüzgârla yatay sürüklenme hızı.
func _drift() -> Vector2:
	return _wind_to * float(_recovery["wind_drift"])


## Toplama alanına yaklaşma: nişana yönelir. Nişanı kaçırırsa (çok yüksekte geldi ya da yanından geçiyor) düz
## uzaklaşır; bekleme dönüş yarıçapının RECOVERY_OUT_TURNS katı uzaklaşınca geri dönüp yeniden gelir. Böylece
## nişanın çevresinde sonsuza kadar daire çizmez.
func _recovery_steer(speed: float, dt: float) -> void:
	var to_aim := _recovery_aim() - position
	var turn_radius := _landing_speed / _turn_rate
	if _recovery_outbound:
		if to_aim.length() >= RECOVERY_OUT_TURNS * turn_radius:
			_recovery_outbound = false
		return
	var off_course := to_aim.length() > 0.5 and rad_to_deg(absf(get_forward().angle_to(to_aim))) > RECOVERY_MISS_ANGLE
	var too_high := to_aim.length() <= _release_glide() + RELEASE_TOLERANCE and runway_height > float(_recovery["release_height"])
	if (off_course and to_aim.length() < RECOVERY_MISS_TURNS * turn_radius) or too_high:
		_recovery_outbound = true
		return
	_steer(_recovery_aim(), speed, dt)


## Nişana süzülme yolu kadar kala, ona yönelmiş ve yeterince alçaktaysa paraşüt açılır; değilse dolaşıp yeniden gelir.
func _can_deploy() -> bool:
	if _recovery_outbound:
		return false
	var to_aim := _recovery_aim() - position
	if to_aim.length() > _release_glide() + RELEASE_TOLERANCE or runway_height > float(_recovery["release_height"]):
		return false
	return to_aim.length() < 0.5 or rad_to_deg(absf(get_forward().angle_to(to_aim))) <= RELEASE_ANGLE


## Paraşüt açılır: motor durur, uçak `descent_seconds` içinde yere iner. Yatay hız `deploy_seconds` zaman
## sabitiyle söner, rüzgâr sürükler; iniş noktası alanın yarı yarıçapının dışına düşecekse yol oraya çekilir.
func _deploy() -> void:
	phase = Phase.DESCENT
	_phase_time = 0.0
	manual_turn = 0.0
	_descent_from = position
	_descent_velocity = get_forward() * _recovery_approach_speed()
	var seconds := float(_recovery["descent_seconds"])
	var landing := position + _descent_offset(seconds)
	var center := get_recovery_point()
	_descent_fix = center + (landing - center).limit_length(_zone_radius * 0.5) - landing
	parachute_opened.emit()


## Toplama alanına yaklaşırken hız: açma noktasına son `slowdown_distance` birimde seyir hızından paraşüt açma
## hızına (`landing_speed`) iner.
func _recovery_approach_speed() -> float:
	var left := maxf(0.0, position.distance_to(_recovery_aim()) - _release_glide())
	return lerpf(_landing_speed, _move_speed, clampf(left / _slowdown_distance, 0.0, 1.0))


## Paraşüt açıldıktan t saniye sonra yatay yer değiştirme (düzeltme hariç).
func _descent_offset(t: float) -> Vector2:
	var tau := float(_recovery["deploy_seconds"])
	return _descent_velocity * tau * (1.0 - exp(-t / tau)) + _drift() * t


## Paraşüt açıldıktan t saniye sonra yatay hız (düzeltme hariç).
func _descent_step(t: float) -> Vector2:
	return _descent_velocity * exp(-t / float(_recovery["deploy_seconds"])) + _drift()


func _descend(dt: float) -> void:
	var seconds := float(_recovery["descent_seconds"])
	_phase_time = minf(_phase_time + dt, seconds)
	position = _descent_from + _descent_offset(_phase_time) + _descent_fix * smoothstep(0.0, 1.0, _phase_time / seconds)
	if _phase_time >= seconds - 0.000001:
		_touch_down()


## Paraşütle inişin ilerlemesi (0 açıldı, 1 yerde); paraşütte değilse -1. Yükseklik sistemi buna göre alçaltır.
func get_descent_ratio() -> float:
	if phase != Phase.DESCENT:
		return -1.0
	return clampf(_phase_time / float(_recovery["descent_seconds"]), 0.0, 1.0)


## Yere indi: iniş sayılır (görev bitebilir), toplama süresi başlar. Uçak toplanana kadar alanda yatar.
func _touch_down() -> void:
	phase = Phase.PARKED
	_landing = false
	needs_sortie = false
	landing_energy = energy
	_collect_left = maxf(float(_recovery["collect_seconds"]), 0.000001)
	_set_state(State.SERVICING)
	recovery_started.emit(float(_recovery["collect_seconds"]))


## Toplama bitti: uçak rampayla üs noktasına getirilmiştir, ikmal başlar.
func _finish_collect() -> void:
	_collect_left = 0.0
	position = _base_position
	rotation = _runway_angle
	recovered.emit()
	_start_service()


## Pistte durdu: üse yerleşir, ikmal başlar.
func _park() -> void:
	position = _base_position
	rotation = _runway_angle
	phase = Phase.PARKED
	_landing = false
	needs_sortie = false
	_set_state(State.READY)
	_start_service()


## İniş rotasında durma noktasına (üs noktası) kalan tahmini yol (yaklaşma + dönüş payı); inişte değilse -1.
## Teker koymaya kalan yol bundan `rollout_distance` kısadır.
func get_landing_distance() -> float:
	var turn_radius := _move_speed / _turn_rate
	if uses_recovery():   # toplama alanına kalan yol; paraşütte 0
		if phase == Phase.DESCENT:
			return 0.0
		return position.distance_to(_recovery_aim()) if phase == Phase.APPROACH else -1.0
	if phase == Phase.ROLLOUT:
		return maxf(0.0, -(position - _base_position).dot(_runway_direction()))
	if phase == Phase.APPROACH:
		if _approach_stage != ApproachStage.ROUTE:
			return -_along_track() + absf(_cross_track()) * 0.5
		return position.distance_to(get_approach_point()) + _approach_distance + PI * turn_radius
	if phase == Phase.FINAL:
		return -_along_track() + deg_to_rad(_heading_error()) * turn_radius
	return -1.0


## İkmalin kalan süresi (oyun saniyesi); ikmal yoksa 0.
## Toplanıyorsa toplamanın ve ardından gelecek ikmalin toplamıdır.
func get_service_remaining() -> float:
	if state != State.SERVICING:
		return 0.0
	if _collect_left > 0.0:
		return _collect_left + get_service_seconds()
	return maxf(0.0, _service_left)


## İkmal süresince araç hareket edemez ve atış yapamaz.
func _start_service() -> void:
	landing_energy = energy
	restart_service()


## İkmal sonu: enerji dolar, mühimmat hazırlıkta seçilen yüklemeye tamamlanır. Can onarılmaz.
func _finish_service() -> void:
	_set_state(State.READY)
	_set_energy(max_energy)
	var short := _reload_ammo()
	ammo_changed.emit()
	serviced.emit()
	if short:
		ammo_shortage.emit()


## Mühimmatı hazırlıktaki yüklemeye tamamlar: yüklemeden fazlası depoya döner, eksiği depodan alınır. Depo sınırlıysa
## ve yetmiyorsa eksik yükler. Eksik kaldıysa true döner.
func _reload_ammo() -> bool:
	var short := false
	var ids := _loadout.keys()
	for munition_id in _ammo:
		if not ids.has(munition_id):
			ids.append(munition_id)
	for munition_id in ids:
		var target := int(_loadout.get(munition_id, 0))
		var have := get_ammo(munition_id)
		if have > target:
			_depot[munition_id] = int(_depot.get(munition_id, 0)) + have - target
			have = target
		elif have < target:
			var take := target - have
			if _depot_limited:
				take = mini(take, int(_depot.get(munition_id, 0)))
				_depot[munition_id] = int(_depot.get(munition_id, 0)) - take
			have += take
			short = short or have < target
		if have > 0 or _loadout.has(munition_id):
			_ammo[munition_id] = have
		else:
			_ammo.erase(munition_id)
	var before := selected_munition_id
	_select_default()
	if selected_munition_id != before:
		munition_selected.emit(selected_munition_id)
	return short


func _set_energy(value: float) -> void:
	energy = maxf(0.0, value)
	energy_changed.emit(energy, max_energy)


## Üsse inişle dönmek için gereken enerji tahmini: yaklaşma yolu + dönüş payı, karşı rüzgarla.
func get_return_energy() -> float:
	var path := position.distance_to(get_approach_point()) + _approach_distance + TAU * _move_speed / _turn_rate
	if uses_recovery():   # piste hizalanmaz: doğrudan toplama alanına, bir dönüş payıyla (KURALLAR §70)
		path = position.distance_to(get_recovery_point()) + TAU * _move_speed / _turn_rate
	var wind_factor := maxf(_wind_min_factor, 1.0 - _wind_effect * _wind_to.length())
	# İnişteki yavaşlama bölümü daha uzun sürer (ortalama hız kadar).
	var slow_part := minf(path, _slowdown_distance)
	var seconds := (path - slow_part) / _move_speed + slow_part / ((_move_speed + _landing_speed) / 2.0)
	return seconds / wind_factor * _energy_per_second


## Otomatik dönüş eşiği: sabit alt sınır veya dönüş için gereken enerji + yedek (büyük olanı).
func get_return_threshold() -> float:
	return maxf(_low_energy_threshold, get_return_energy() + _return_reserve)


func _check_low_energy() -> void:
	if free_flight:
		return
	if is_disabled or state == State.RETURNING or energy >= get_return_threshold():
		return
	_target = _base_position
	if not _landing and phase != Phase.TAKEOFF:
		_go_around()
	_landing = true
	_set_state(State.RETURNING)
	returning_started.emit()


func _disable(reason: String) -> void:
	if is_disabled:
		return
	is_disabled = true
	disabled_reason = reason
	_set_state(State.DISABLED)
	disabled.emit()


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(new_state)


# --- Görev kaydı (SAVE-01) ----------------------------------------------------------------------------------------

## Görev sırasında değişen bütün durum. Katalogdan gelen değerler (hız, dönüş, kapasite…) yazılmaz: yüklemede
## sahne aynı uçak tipiyle kurulur, sonra `from_save` bu durumu üstüne yazar.
func to_save() -> Dictionary:
	return {
		"aircraft_id": aircraft_id, "display_name": display_name,
		"position": [position.x, position.y], "rotation": rotation,
		"state": int(state), "phase": int(phase), "is_selected": is_selected,
		"selected_munition_id": selected_munition_id,
		"hp": hp, "is_disabled": is_disabled, "disabled_reason": disabled_reason,
		"energy": energy, "landing_energy": landing_energy,
		"ammo": _ammo.duplicate(), "loadout": _loadout.duplicate(), "used": _used.duplicate(), "depot": _depot.duplicate(),
		"service_left": _service_left, "needs_sortie": needs_sortie,
		"hangar_total": _hangar_total, "hangar_from": _hangar_from, "change_pending": _change_pending,
		"manual_turn": manual_turn, "landing": _landing, "approach_stage": int(_approach_stage),
		"side": _side, "turn_sign": _turn_sign, "runway_height": runway_height, "flight_time": _flight_time,
		"target": [_target.x, _target.y], "orbit_center": [_orbit_center.x, _orbit_center.y], "orbit_radius": _orbit_radius,
		"phase_time": _phase_time, "collect_left": _collect_left, "descent_from": [_descent_from.x, _descent_from.y],
		"descent_velocity": [_descent_velocity.x, _descent_velocity.y], "descent_fix": [_descent_fix.x, _descent_fix.y],
		"recovery_outbound": _recovery_outbound,
		"cruise_speed": _cruise_speed, "orbit_entry": _orbit_entry,
	}


func from_save(data: Dictionary) -> void:
	display_name = str(data["display_name"])
	position = Vector2(float(data["position"][0]), float(data["position"][1]))
	rotation = float(data["rotation"])
	phase = int(data["phase"]) as Phase
	is_selected = bool(data["is_selected"])
	hp = clampi(int(data["hp"]), 0, max_hp)
	is_disabled = bool(data["is_disabled"])
	disabled_reason = str(data["disabled_reason"])
	energy = clampf(float(data["energy"]), 0.0, max_energy)
	landing_energy = float(data["landing_energy"])
	_ammo = _int_map(data["ammo"])
	_loadout = _int_map(data["loadout"])
	_used = _int_map(data["used"])
	_depot = _int_map(data.get("depot", _depot))
	selected_munition_id = str(data["selected_munition_id"])
	_service_left = float(data["service_left"])
	needs_sortie = bool(data["needs_sortie"])
	_hangar_total = float(data["hangar_total"])
	_hangar_from = float(data["hangar_from"])
	_change_pending = bool(data["change_pending"])
	manual_turn = float(data["manual_turn"])
	_landing = bool(data["landing"])
	_approach_stage = int(data["approach_stage"]) as ApproachStage
	_side = float(data["side"])
	_turn_sign = float(data["turn_sign"])
	runway_height = float(data["runway_height"])
	_flight_time = float(data["flight_time"])
	_target = Vector2(float(data["target"][0]), float(data["target"][1]))
	_orbit_center = Vector2(float(data["orbit_center"][0]), float(data["orbit_center"][1]))
	_orbit_radius = float(data["orbit_radius"])
	# Paraşüt ve toplama (2.0 Valkyrie): eski kayıtlarda yoktur.
	_phase_time = float(data.get("phase_time", 0.0))
	_collect_left = float(data.get("collect_left", 0.0))
	_cruise_speed = float(data.get("cruise_speed", -1.0))   # §126; eski kayıtlarda yoktur
	_orbit_entry = bool(data.get("orbit_entry", false))
	_descent_from = _vector(data.get("descent_from", [0.0, 0.0]))
	_descent_velocity = _vector(data.get("descent_velocity", [0.0, 0.0]))
	_descent_fix = _vector(data.get("descent_fix", [0.0, 0.0]))
	_recovery_outbound = bool(data.get("recovery_outbound", false))
	state = int(data["state"]) as State
	# Arayüz kayıttaki duruma göre yenilenir (yeni bir oyun olayı duyurulmaz).
	loadout_changed.emit()
	ammo_changed.emit()
	munition_selected.emit(selected_munition_id)
	hp_changed.emit(hp, max_hp)
	energy_changed.emit(energy, max_energy)
	state_changed.emit(state)
	selected_changed.emit(is_selected)


func _vector(value: Variant) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))


func _int_map(value: Variant) -> Dictionary:
	var result := {}
	if typeof(value) == TYPE_DICTIONARY:
		for key in value:
			result[str(key)] = int(value[key])
	return result
