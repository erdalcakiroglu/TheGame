extends Node3D
## Hava üssü: pist (işaretler, ışıklar, yaklaşma ışıkları, PAPI), taksi yolları, apron, hangarlar, kontrol kulesi,
## radar, yakıt tankları, kışla, itfaiye, gözetleme kuleleri, araçlar ve çit. Yalnızca görünümdür.
## Parçalar renk köşe rengine yazılarak malzeme türüne göre tek ağda birleştirilir (az çizim çağrısı).
## Yerel eksenler: z pist boyunca (kalkış yönü -z, iniş eşiği +z ucunda), x pistin sağı; başlangıç noktası üs konumudur.

const Models := preload("res://scripts/view3d/models.gd")
const Kit := preload("res://scripts/view3d/aircraft/kit.gd")
const Texts := preload("res://scripts/core/texts.gd")
const TargetModels := preload("res://scripts/view3d/target_models.gd")

## Üs binalarının Blender modeli (2.0 YER-5): hangarlar, kule, radar, yakıt sahası, kışla, itfaiye, aydınlatma direkleri
## ve gözetleme kuleleri. Model metre ölçüsündedir; kurulurken × TargetModels.UNIT (2,5) üs birimine çıkar. Yerler, yer
## izleri ve kapı yükseklikleri kod çizimiyle aynıdır; yazılar, ışıklar, hangar içi, pist ve araçlar kodda kalır.
## Model yoksa binalar eski kod çizimiyle kurulur.
const BUILDINGS_PATH := "res://assets/models/ground/airbase.glb"
## Üs binalarına özgü malzemeler (TargetModels.STRUCTURE_PAINT'e eklenir): ad → renk, pürüz, metallik, yüzey, [oluk ekseni].
const BUILDING_PAINT := {
	"clad_x": [Color(0.5, 0.49, 0.44), 0.55, 0.35, TargetModels.SHEET, Vector3.RIGHT],   # hangar yan duvarı: dik oluklar
	"clad_z": [Color(0.5, 0.49, 0.44), 0.55, 0.35, TargetModels.SHEET, Vector3.BACK],    # ön ve arka duvar, alınlık
	"hangar_roof": [Color(0.32, 0.35, 0.35), 0.5, 0.4, TargetModels.SHEET, Vector3.RIGHT],  # kemer çatı: oluk eğri boyunca
	"hangar_door": [Color(0.4, 0.43, 0.44), 0.5, 0.4, TargetModels.SHEET, Vector3.BACK], # sürgülü kapı kanadı
	"fire_door": [Color(0.62, 0.06, 0.04), 0.45, 0.3, TargetModels.SHEET, Vector3.UP],   # seksiyonel kapı: yatay paneller
	"fire_red": [Color(0.62, 0.06, 0.04), 0.5, 0.2, TargetModels.PAINT],
}

## Pist genişliği: en geniş uçak (Global Hawk, ~100 birim kanat açıklığı; önce AKSUNGUR 61) pistin üstüne sığar (1.9,
## kullanıcı isteği; 2.0 Global Hawk ile 64'ten 110'a).
const RUNWAY_WIDTH := 110.0
const EDGE := RUNWAY_WIDTH / 2.0   # pist kenarı (x); taksi yolu ağızları ve yan yapılar buna göre yerleşir
## Uçağın izlediği yollar (üs eksenlerinde; 2.0, kullanıcı isteği: S kavisi ve pistte U dönüşü yok). Giriş: üs
## noktasından tek bir çeyrek kavisle sağa dönüp A taksi yolundan ana hangara (2) girer. Çıkış: hangar 3'ten C taksi
## yolu boyunca batıya gider, tek bir çeyrek kavisle sağa dönüp pist eksenine oturur ve üs noktasına kalkış yönünde
## (-z) gelir. Yolların iki yanı en geniş uçağın kanat açıklığı kadar boş tutulur (`obstacles`).
const TURN_RADIUS := 18.0
const HANGAR_END := Vector3(EDGE + 58.0, 0, -60)   # ana hangarın (2) içi: giriş yolunun sonu
const EXIT_START := Vector3(EDGE + 58.0, 0, 60)    # hangar 3'ün içi: çıkış yolunun başı
const PATH_STEP := 0.75   # yaylardaki nokta aralığı: yön değişimi adım başına 2 dereceyi geçmez
## Hangarlar: merkez, boyut (derinlik x, duvar yüksekliği y, genişlik z), kemer yüksekliği. 2 (giriş) ve 3 (çıkış)
## açıktır ve en büyük uçağı (Global Hawk) alır; 1 küçük ve kapalıdır.
const HANGARS := [
	{"at": Vector3(EDGE + 56.0, 0, -134), "size": Vector3(24, 8, 24), "rise": 6.5, "open": false},
	{"at": Vector3(EDGE + 59.0, 0, HANGAR_END.z), "size": Vector3(44, 14.5, 112), "rise": 13.0, "open": true},
	{"at": Vector3(EDGE + 59.0, 0, EXIT_START.z), "size": Vector3(44, 14.5, 112), "rise": 13.0, "open": true},
]
## Üs alanı: çitin doğu ve batı kenarı (x), kuzey ve güney ucu (z); apron uzunluğu (z).
const FENCE_EAST := EDGE + 86.0
const FENCE_WEST := -(EDGE + 49.0)
const FENCE_NORTH := -148.0
const FENCE_SOUTH := 122.0
const GATE_X := -78.0
const BATTERY := Vector3(-87, 0, 87)
var _battery_radar: Node3D
var battery_missiles: Array[Node3D] = []
const APRON_EAST := EDGE + 74.0
const APRON_NORTH := -146.0
const APRON_SOUTH := 119.0
## A, B ve C bağlantı yolları: eksen z değeri, genişlik ve konum tabelasının z değeri (tabelalar uçak yollarının dışında).
const TAXIWAYS := [{"z": HANGAR_END.z, "width": 24.0, "sign": -6.0}, {"z": -134.0, "width": 14.0, "sign": -123.0},
	{"z": EXIT_START.z, "width": 24.0, "sign": 6.0}]

const ASPHALT := Color(0.09, 0.095, 0.1)
const SHOULDER := Color(0.17, 0.17, 0.16)
const RUBBER := Color(0.035, 0.036, 0.04)
const CONCRETE := Color(0.27, 0.27, 0.25)
const JOINT := Color(0.19, 0.19, 0.18)
const FLOOR := Color(0.46, 0.43, 0.37)
const PAINT := Color(0.8, 0.8, 0.78)
const YELLOW := Color(0.75, 0.55, 0.05)
const WALL := Color(0.5, 0.47, 0.39)
const ROOF := Color(0.3, 0.33, 0.34)
const DOOR := Color(0.38, 0.42, 0.44)
const DARK := Color(0.07, 0.08, 0.09)
const GLASS := Color(0.08, 0.17, 0.22)
const STEEL := Color(0.55, 0.57, 0.58)
const OLIVE := Color(0.22, 0.26, 0.14)
const RED := Color(0.55, 0.1, 0.07)
const FIRE_RED := Color(0.62, 0.06, 0.04)
const TUG := Color(0.8, 0.6, 0.08)
const EDGE_LIGHT := Color(1.0, 0.9, 0.55)
const WHITE_LIGHT := Color(1.0, 0.98, 0.9)
const LAMP := Color(1.0, 0.92, 0.7)
const GREEN_LIGHT := Color(0.2, 1.0, 0.35)
const RED_LIGHT := Color(1.0, 0.2, 0.15)
const BLUE_LIGHT := Color(0.25, 0.5, 1.0)

## Malzeme türleri: [pürüzlülük, metaliklik, ışık]
const GROUND := [0.95, 0.0, false]
const MATTE := [0.85, 0.0, false]
const METAL := [0.55, 0.35, false]
const SHINY := [0.4, 0.6, false]
const PANE := [0.15, 0.7, false]
const GLOW := [0.5, 0.0, true]


## Aynı malzemeye giden parçaların biriktiği köşe dizileri.
class Batch extends RefCounted:
	var owner: Node3D
	var kind: Array
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()


## Uçak yolunun dışında kalması gereken yüksek yapı ve araçların yer izleri (x, z; üs eksenlerinde).
var obstacles: Array[Rect2] = []
var _batches := {}   # sahip + malzeme türü -> Batch
var _lenses := ShaderMaterial.new()
var _windows: Array[MeshInstance3D] = []
var _building_materials: Array[ShaderMaterial] = []
var _damage_sites := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _rubble: Array[Node3D] = []
var engines: Array[Node3D] = []
var repair_crew: Array[Node3D] = []
var _window_glow := StandardMaterial3D.new()
var _halo_points := PackedVector3Array()
var _halo_colors := PackedColorArray()
var _halos := MultiMeshInstance3D.new()
var _searchlights: Array[SpotLight3D] = []
var _headlights: Array[SpotLight3D] = []
var _apron_lights: Array[SpotLight3D] = []
var _hangar_signs: Array[Label3D] = []
var _hangar_lights: Array[OmniLight3D] = []
var _curtains: Array[Node3D] = []
var _door_beams: Array[Node3D] = []
var _hangar_progress := -1.0
var _lamp_energy := 4.0
var _tractor: Node3D
var _patrol: Node3D
var _walker: Node3D
var _legs: Array[Node3D] = []
var _crew: Array[Node3D] = []
var _signal_arms: Array[Node3D] = []
var _exit_tug: Node3D
var _tow_bar: Node3D
const TUG_BAY := Vector3(-EDGE - 8, 0.68, EXIT_START.z)
const PATROL_CENTER := Vector3(-82, 0.29, -121)
const PATROL_RADIUS := 14.0
var _spill := MultiMeshInstance3D.new()
var _spill_material := ShaderMaterial.new()
var _spill_poses: Array[Transform3D] = []
var _spill_colors := PackedColorArray()
var _pavement: StandardMaterial3D
var _owner: Node3D = self
var _rates := {}
var _time := 0.0
var _radar: Node3D            # dönen hava trafik radarı başlığı
var _strobe: Node3D           # yaklaşma ışıklarında piste doğru koşan çakar
var _strobe_points: Array[Vector3] = []
var _beacon: Node3D           # kule tepesindeki yanıp sönen engel ışığı
var _modelled := false        # binalar Blender modelinden kuruldu (kodda yalnızca yazı, ışık ve iç donanım)
static var _exit_path: Array[Vector3] = []
static var _entry_path: Array[Vector3] = []


## Hangar yolunda 0..1 oranındaki nokta ve gidiş yönü (üs eksenlerinde): {point, direction}.
static func hangar_pose(ratio: float) -> Dictionary:
	return path_pose(hangar_path(), ratio)


## Hangardan çıkış yolunda 0..1 oranındaki nokta ve gidiş yönü: 0 hangarın içi, 1 üs noktası (kalkış yönünde).
static func hangar_exit_pose(ratio: float) -> Dictionary:
	return path_pose(hangar_exit_path(), ratio)


## Uçak hangarın içinde (dışarıdan görünmez).
static func in_hangar(point: Vector3) -> bool:
	return point.x > HANGAR_END.x - 3.0   # iki açık hangarın içi aynı x derinliğindedir


static func path_pose(path: Array[Vector3], ratio: float) -> Dictionary:
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var left := clampf(ratio, 0.0, 1.0) * total
	for i in path.size() - 1:
		var length := path[i].distance_to(path[i + 1])
		if left <= length or i == path.size() - 2:
			return {"point": path[i].move_toward(path[i + 1], left), "direction": path[i].direction_to(path[i + 1])}
		left -= length
	return {}


## Giriş yolu (üs eksenlerinde, sık noktalı): üs noktasından kalkış yönünde (-z) başlar, tek çeyrek kavisle sağa
## dönüp A eksenine (z = -60) oturur ve hangar 2'ye düz gider.
static func hangar_path() -> Array[Vector3]:
	if not _entry_path.is_empty():
		return _entry_path
	var path: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0, HANGAR_END.z + TURN_RADIUS)]
	_arc(path, Vector3.FORWARD, TURN_RADIUS, -PI / 2.0)
	path[-1] = Vector3(TURN_RADIUS, 0, HANGAR_END.z)   # hesap yuvarlamasını temizler
	path.append(HANGAR_END)
	_entry_path = path
	return path


## Çıkış yolu (üs eksenlerinde, sık noktalı): hangar 3'ten C boyunca batıya, tek çeyrek kavisle sağa dönüp pist
## eksenine oturur ve düz giderek üs noktasına kalkış yönünde (-z) gelir; son nokta üs noktasıdır.
static func hangar_exit_path() -> Array[Vector3]:
	if not _exit_path.is_empty():
		return _exit_path
	var path: Array[Vector3] = [EXIT_START, Vector3(TURN_RADIUS, 0, EXIT_START.z)]
	_arc(path, Vector3.LEFT, TURN_RADIUS, -PI / 2.0)
	path[-1] = Vector3(0, 0, EXIT_START.z - TURN_RADIUS)   # hesap yuvarlamasını temizler
	path.append(Vector3.ZERO)
	_exit_path = path
	return path


## Yola yay ekler: angle > 0 sola, < 0 sağa dönüş. Yeni yönü döndürür.
static func _arc(path: Array[Vector3], heading: Vector3, radius: float, angle: float) -> Vector3:
	var side := 1.0 if angle > 0.0 else -1.0
	var center := path[-1] + heading.rotated(Vector3.UP, side * PI / 2.0) * radius
	var start := path[-1] - center
	var steps := maxi(2, ceili(absf(angle) * radius / PATH_STEP))
	for k in range(1, steps + 1):
		path.append(center + start.rotated(Vector3.UP, angle * k / steps))
	return heading.rotated(Vector3.UP, angle)


## Pist numarası: 10 dereceye yuvarlanmış yön, 0 yerine 36 ("09", "27" gibi).
static func runway_number(heading_deg: float) -> String:
	var number := int(roundf(fposmod(heading_deg, 360.0) / 10.0)) % 36
	return "%02d" % (36 if number == 0 else number)


## rates: view3d.json › airbase (radar dönüşü, çakar ve engel ışığı süreleri).
func build(runway_length: float, heading_deg := 0.0, rates := {}) -> void:
	_rates = rates
	var middle := -runway_length * 0.15   # pistin ortası üs noktasının ilerisindedir
	_runway(middle, runway_length, heading_deg)
	_approach_lights(middle + runway_length / 2.0)
	_papi(middle + runway_length / 2.0 - 64.0)
	_taxiways()
	_apron()
	_buildings()
	_build_damage()
	for i in HANGARS.size():
		var spec: Dictionary = HANGARS[i]
		_hangar(spec["at"], i + 1, spec["size"], spec["rise"], spec["open"])
	_tower(Vector3(-EDGE - 32.0, 0, 62))   # kule ve radar pistin batısında: doğu yanı iki büyük hangar doldurur
	_radar_mast(Vector3(-EDGE - 14.0, 0, 68))
	_fuel(Vector3(-EDGE - 32.0, 0, 30))
	_barracks(Vector3(-EDGE - 29.0, 0, -34))
	_fire_station(Vector3(-EDGE - 29.0, 0, -84))
	for at in [Vector3(EDGE + 19.0, 0, -144), Vector3(EDGE + 34.0, 0, 0), Vector3(EDGE + 72.0, 0, -144)]:
		_flood_mast(at)
	for at in [Vector3(FENCE_WEST, 0, FENCE_NORTH), Vector3(FENCE_EAST, 0, FENCE_NORTH),
			Vector3(FENCE_WEST, 0, FENCE_SOUTH), Vector3(FENCE_EAST, 0, FENCE_SOUTH)]:
		_watchtower(at)
	# Araçlar uçak yolunun dışındaki park alanlarında durur
	_parking(Vector3(EDGE + 27.0, 0, -120), Vector2(20, 8))
	_truck(Vector3(-EDGE - 17.0, 0, -10), PI / 2.0)
	_truck(Vector3(EDGE + 31.0, 0, -120), PI / 2.0)
	_truck(Vector3(-EDGE - 17.0, 0, 4), PI / 2.0)
	_box(Vector3(5.1, 0.28, 117), Vector3(-64, 0.14, -33), SHOULDER, GROUND)
	_box(Vector3(4.2, 0.28, 65), Vector3(138.6, 0.14, -106), SHOULDER, GROUND)
	_fire_truck(Vector3(-64, 0.28, -84), 0.88)
	_fire_truck(Vector3(138.6, 0.28, -132), 0.72)
	_service_vehicles()
	_munition_cart(Vector3(EDGE + 19.0, 0, -120), 0.0)
	_munition_cart(Vector3(EDGE + 22.8, 0, -120), 0.0)
	_service_bay()
	for spot in [Vector3(-68, 0, -50), Vector3(-70, 0, 20), Vector3(138.6, 0, -86), Vector3(-68, 0, -28)]:
		_technician(spot, PI / 2, false, false, true)
		var mechanic: Node3D = _crew.back().get_parent()
		mechanic.visible = false
		repair_crew.append(mechanic)
	update_service(0.0)
	_fence()
	_air_defense_post()
	_checkpoint()
	_commit()
	_build_halos()
	_build_spill()


func set_wet(enabled: bool) -> void:
	_spill_material.set_shader_parameter("wet", 1.0 if enabled else 0.0)
	_pavement.roughness = 0.32 if enabled else float(GROUND[0])
	_pavement.albedo_color = Color("c9cfd5") if enabled else Color.WHITE


func set_night(enabled: bool) -> void:
	for lamp in _searchlights + _headlights:
		lamp.visible = enabled
	_halos.visible = enabled
	_spill.visible = enabled
	for sign in _hangar_signs:
		sign.shaded = not enabled
		sign.modulate = Color("ffdca1") if enabled else PAINT
	_lamp_energy = 6.0 if enabled else 4.0
	for lamp in _hangar_lights:
		lamp.light_color = Color("e1edff") if enabled else LAMP
	update_hangars(_hangar_progress)
	for pane in _windows:
		pane.material_overlay = _window_glow if enabled else null
	_lenses.set_shader_parameter("intensity", 4.0 if enabled else 1.0)
	for light in _apron_lights:
		light.visible = enabled


func _process(delta: float) -> void:
	_time += delta
	if _radar != null:
		_radar.rotate_y(TAU * float(_rates.get("radar_rpm", 0.0)) / 60.0 * delta)
	if _strobe != null and not _strobe_points.is_empty():
		var step_seconds := maxf(float(_rates.get("strobe_step", 0.1)), 0.01)
		var steps := _strobe_points.size() + int(_rates.get("strobe_pause", 0))
		var step := int(_time / step_seconds) % steps
		_strobe.visible = step < _strobe_points.size()
		if _strobe.visible:
			_strobe.position = _strobe_points[step]
	if _beacon != null:
		var blink := maxf(float(_rates.get("blink_seconds", 1.0)), 0.1)
		_beacon.visible = fmod(_time, blink) < blink * 0.5


## Bina modelini "Buildings" düğümüne kurar; radar başlığı ("RadarHead") ayrı düğümdür ve döner.
func _buildings() -> void:
	_modelled = ResourceLoader.exists(BUILDINGS_PATH)
	if not _modelled:
		return
	var holder := Node3D.new()
	holder.name = "Buildings"
	add_child(holder)
	var nodes := TargetModels._model_vehicle(holder, BUILDINGS_PATH, "Airbase", Vector3.ZERO, 0.0,
		[["RadarHead", "RadarHead", "RadarHeadAxis", ""]], "", TargetModels.STRUCTURE_PAINT.merged(BUILDING_PAINT))
	TargetModels.skin(holder, TargetModels.UNIT)
	for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		var mat := part.material_override as ShaderMaterial
		if mat:
			_building_materials.append(mat)
		if mat and mat.get_shader_parameter("surface") == TargetModels.WINDOW:
			_windows.append(part)
	_radar = nodes["RadarHead"]


const DAMAGE_SITES := [Vector3(-78, 5.7, -50), Vector3(-83, 7.8, 20),
	Vector3(133, 24, -86), Vector3(-78, 5.7, -28)]


func _build_damage() -> void:
	for i in DAMAGE_SITES.size():
		_owner = _joint(self, "StructuralDamage", DAMAGE_SITES[i] - Vector3.UP * (2.2 if i == 1 else 1.3))
		_owner.visible = false
		_rubble.append(_owner)
		var put := _placer(Vector3.ZERO, 0)
		for j in 18:
			var offset := Vector3(6.0 * _hash(j, 41) - 3, -0.32, 6.0 * _hash(j, 42) - 3)
			var tilt := Basis(Vector3.RIGHT, _hash(j, 43) - 0.5) * Basis(Vector3.UP, j * 2.4)
			put.call(Models.box(Vector3(1.5 + _hash(j, 44) * 3, 0.68, 1.35)), offset, DARK.lightened(_hash(j, 45) * 0.15), tilt)
		for j in 4:
			put.call(Models.box(Vector3(0.23, 4, 0.28)), Vector3(j * 1.7 - 2.5, 0.8, 0), DARK,
				Basis(Vector3.BACK, sin(j * 7.0) * 1.2))
	_owner = self


func set_structure_damage(index: int, damaged: bool) -> void:
	if _rubble[index].visible == damaged:
		return
	_rubble[index].visible = damaged
	var p: Vector3 = DAMAGE_SITES[index]
	_damage_sites[index] = Vector4(p.x, p.y, p.z, 15.0 if index == 2 else 11.0) if damaged else Vector4.ZERO
	var active := _rubble.any(func(node): return node.visible)
	for mat in _building_materials:
		mat.set_shader_parameter("damaged_base", active)
		mat.set_shader_parameter("damage_sites", _damage_sites)


func repair_site(index: int, age: float) -> void:
	var worker := repair_crew[index]
	worker.visible = age >= 21 and age < 65
	if worker.visible:
		var walk := smoothstep(21, 25, age) - smoothstep(61, 65, age)
		worker.position.z = DAMAGE_SITES[index].z + 5.0 * (1.0 - walk)
		worker.rotation.y = PI / 2 * (smoothstep(24, 25, age) + smoothstep(61, 62, age))
		var stride := 0.42 * sin(walk * TAU * 2)
		worker.get_node("LegLeft").rotation.x = stride
		worker.get_node("LegRight").rotation.x = -stride


# --- Pist --------------------------------------------------------------------------------------------------------

func _runway(middle: float, length: float, heading_deg: float) -> void:
	var near := middle + length / 2.0   # iniş eşiği
	var far := middle - length / 2.0    # kalkış sonu
	_box(Vector3(RUNWAY_WIDTH + 8, 0.36, length), Vector3(0, 0.46, middle), SHOULDER, GROUND)
	_box(Vector3(RUNWAY_WIDTH, 0.4, length), Vector3(0, 0.5, middle), ASPHALT, GROUND)
	# Asfalt döşeme tonları ve iniş bölgesindeki lastik izleri
	for i in 8:
		var z := far + (i + 0.5) * length / 8.0
		_box(Vector3(RUNWAY_WIDTH - 3.0, 0.04, length / 8.0 - 0.6), Vector3(0, 0.71, z),
			ASPHALT.lightened(0.02 + 0.05 * _hash(i, 1)), GROUND)
	var worn := ASPHALT.lightened(0.045)   # izler açık tonlu döşemenin üstündedir: koyuluk ona göre ölçülür
	for i in 26:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * (2.2 + 2.6 * _hash(i, 2))
		var z := near - 36.0 - 85.0 * _hash(i, 3)
		# Lastik izi ince ve soluk bir şerittir; uçları kademeli açılır. Kalın, keskin uçlu kutular pistte
		# bloklu gölge gibi görünüyordu (oynanış bulgusu).
		var streak := Vector3(0.3 + 0.5 * _hash(i, 4), 0.03, 12.0 + 30.0 * _hash(i, 5))
		var dark := 0.12 + 0.2 * _hash(i, 6)
		_box(Vector3(streak.x, streak.y, streak.z * 0.5), Vector3(x, 0.735, z), worn.lerp(RUBBER, dark), GROUND)
		for fade in [[0.33, 0.6], [0.44, 0.3]]:   # [merkezden uzaklık payı, koyuluk payı]
			for end in [-1.0, 1.0]:
				_box(Vector3(streak.x * (0.5 + 0.5 * fade[1]), streak.y, streak.z * 0.11),
					Vector3(x, 0.735, z + end * streak.z * fade[0]), worn.lerp(RUBBER, dark * fade[1]), GROUND)
	# Eşik: piyano tuşları, eşik çizgisi, pist numarası, temas bölgesi ve nişan işaretleri
	var numbers := [runway_number(heading_deg), runway_number(heading_deg + 180.0)]
	for end in 2:
		var edge := near if end == 0 else far
		var inward := -1.0 if end == 0 else 1.0
		_paint(Vector2(RUNWAY_WIDTH - 2.0, 1.0), Vector3(0, 0, edge + inward * 2.2))
		for i in int((EDGE - 3.0) / 3.1):
			for s in [-1.0, 1.0]:
				_paint(Vector2(1.8, 16.0), Vector3(s * (2.6 + i * 3.1), 0, edge + inward * 12.0))
		var read := Vector3(0, 0, inward)   # harflerin üstü: iniş yönü
		Kit.lettering(self, numbers[end], Vector3(0, 0.83, edge + inward * 30.0), read.cross(Vector3.UP), read, 9.0, PAINT)
		for s in [-1.0, 1.0]:
			for k in 3:
				_paint(Vector2(1.6, 12.0), Vector3(s * (9.0 + k * 2.8), 0, edge + inward * 45.0))
			_paint(Vector2(6.0, 22.0), Vector3(s * 14.0, 0, edge + inward * 64.0))
			for k in 2:
				_paint(Vector2(1.6, 12.0), Vector3(s * (9.0 + k * 2.8), 0, edge + inward * 90.0))
	var dashes := int((length - 104.0) / 22.0)
	for i in dashes:
		_paint(Vector2(1.0, 10.0), Vector3(0, 0, far + 52.0 + 11.0 + i * 22.0))
	for side in [-1.0, 1.0]:
		_paint(Vector2(0.5, length - 4.0), Vector3(side * (RUNWAY_WIDTH / 2.0 - 1.0), 0, middle))
	# Kalkış sonundaki taşma alanı ve sarı oklar
	_box(Vector3(RUNWAY_WIDTH, 0.36, 30), Vector3(0, 0.48, far - 15.0), SHOULDER, GROUND)
	for k in 3:
		var tip := Vector3(0, 0.72, far - 6.0 - k * 9.0)
		for s in [-1.0, 1.0]:
			var arm := Vector3(s * (EDGE - 2.5), 0, -8.0)
			_add(Models.box(Vector3(1.2, 0.08, arm.length())), Transform3D(Basis(Vector3.UP, atan2(arm.x, arm.z)),
				tip + arm / 2.0), YELLOW, GROUND)
	# Işıklar: kenarlar sarımsı beyaz, iniş eşiği yeşil, pist sonu kırmızı
	for i in int(length / 20.0) + 1:
		var z := far + i * 20.0
		for side in [-1.0, 1.0]:
			if side > 0 or absf(z - TUG_BAY.z) > 4.0:
				_post_light(Vector3(side * (RUNWAY_WIDTH / 2.0 + 1.5), 0, z), EDGE_LIGHT)
		if i > 1 and z < near - 40.0:
			_light(Vector3(0, 0.84, z), WHITE_LIGHT, 0.45, Vector3(0.55, 0.08, 0.9))
			_pool(Vector3(0, 0.83, z), Vector2(2.8, 8.0), WHITE_LIGHT)
	var count := int(RUNWAY_WIDTH / 3.6) + 1
	for i in count:
		var x := (i - (count - 1) / 2.0) * 3.6
		_post_light(Vector3(x, 0, near + 2.0), GREEN_LIGHT)
		_post_light(Vector3(x, 0, far - 2.0), RED_LIGHT)


## Pistin iniş eşiği ötesinde orta hat ışık dizisi, çapraz çubuk ve piste doğru koşan çakar.
func _approach_lights(threshold: float) -> void:
	for k in 7:
		var z := threshold + 10.0 + k * 8.0
		_box(Vector3(0.25, 1.0, 0.25), Vector3(0, 0.5, z), STEEL.darkened(0.3), SHINY)
		_box(Vector3(5.4, 0.22, 0.22), Vector3(0, 1.05, z), STEEL.darkened(0.3), SHINY)
		for i in 5:
			_light(Vector3((i - 2) * 1.1, 1.3, z), WHITE_LIGHT, 0.5)
		_strobe_points.push_front(Vector3(0, 1.9, z))
	var bar := threshold + 34.0
	for s in [-1.0, 1.0]:
		_box(Vector3(9.0, 0.22, 0.22), Vector3(s * 8.5, 1.05, bar), STEEL.darkened(0.3), SHINY)
		_box(Vector3(0.25, 1.0, 0.25), Vector3(s * 8.5, 0.5, bar), STEEL.darkened(0.3), SHINY)
		for i in 6:
			_light(Vector3(s * (4.6 + i * 1.6), 1.3, bar), WHITE_LIGHT, 0.5)
	_strobe = Node3D.new()
	_strobe.name = "ApproachStrobe"
	add_child(_strobe)
	_owner = _strobe
	_light(Vector3.ZERO, Color.WHITE, 1.3)
	_owner = self


## Pistin solunda dört kutulu yaklaşma açısı göstergesi: doğru süzülüşte içteki ikisi beyaz, dıştaki ikisi kırmızı.
func _papi(z: float) -> void:
	for i in 4:
		var x := -(RUNWAY_WIDTH / 2.0 + 7.0 + i * 3.4)
		_box(Vector3(2.4, 0.3, 1.6), Vector3(x, 0.15, z), CONCRETE, GROUND)
		_box(Vector3(2.0, 0.9, 1.2), Vector3(x, 0.75, z), DARK, MATTE)
		for lens in [-0.5, 0.5]:
			_light(Vector3(x + lens, 0.8, z + 0.6), WHITE_LIGHT if i < 2 else RED_LIGHT, 0.55)


# --- Taksi yolları ve apron ----------------------------------------------------------------------------------------

func _taxiways() -> void:
	var names := ["A", "B", "C"]
	for t in TAXIWAYS.size():
		var z: float = TAXIWAYS[t]["z"]
		var width: float = TAXIWAYS[t]["width"]
		_box(Vector3(16, 0.4, width), Vector3(EDGE + 8.0, 0.47, z), CONCRETE, GROUND)
		for s in [-1.0, 1.0]:   # köşe dolguları
			_box(Vector3(5, 0.4, 5), Vector3(EDGE + 2.5, 0.47, z + s * (width / 2.0 + 1.5)), CONCRETE, GROUND)
		# Bekleme noktası: iki düz, iki kesik çizgi
		for x in [EDGE + 4.0, EDGE + 4.8]:
			_box(Vector3(0.4, 0.1, width - 1.0), Vector3(x, 0.68, z), YELLOW, GROUND)
		var dashes := int((width - 2.0) / 2.8) + 1
		for x in [EDGE + 5.8, EDGE + 6.6]:
			for k in dashes:
				_box(Vector3(0.4, 0.1, 1.6), Vector3(x, 0.68, z + (k - (dashes - 1) / 2.0) * 2.8), YELLOW, GROUND)
		# Mavi kenar ışıkları
		for s in [-1.0, 1.0]:
			for k in 4:
				_post_light(Vector3(EDGE + 3.5 + k * 3.8, 0, z + s * (width / 2.0 + 0.8)), BLUE_LIGHT, 0.6)
		for k in 5:
			_light(Vector3(EDGE + 2.0 + k * 5.0, 0.78, z), GREEN_LIGHT, 0.5, Vector3(0.65, 0.08, 0.48))
		# Konum tabelası: siyah zemin üstünde sarı harf, piste bakar
		var sign_at := Vector3(EDGE + 12.0, 0, float(TAXIWAYS[t]["sign"]))
		for dz in [-1.0, 1.0]:
			_box(Vector3(0.2, 1.0, 0.2), sign_at + Vector3(0, 0.5, dz), STEEL, SHINY)
		_box(Vector3(0.4, 1.5, 3.0), sign_at + Vector3(0, 1.6, 0), DARK, MATTE)
		_block(sign_at, Vector2(0.4, 3.0))
		Kit.lettering(self, names[t], sign_at + Vector3(-0.22, 1.6, 0), Vector3(0, 0, 1), Vector3.UP, 1.05, YELLOW.lightened(0.2))
	# Sarı taksi çizgileri: A giriş yolunu, C çıkış yolunu izler; B apronda kuzey-güney koluna bağlanır.
	for route in [hangar_path(), hangar_exit_path()]:
		for i in route.size() - 1:
			var a: Vector3 = route[i]
			var b: Vector3 = route[i + 1]
			var door: float = (HANGARS[1]["at"] as Vector3).x - (HANGARS[1]["size"] as Vector3).x / 2.0 - 1.0
			a.x = minf(a.x, door)
			b.x = minf(b.x, door)
			_line(a, b, 0.76 if minf(a.x, b.x) < EDGE + 15.0 else 0.7, 0.5)
	var b_lane: float = TAXIWAYS[1]["z"]
	_line(Vector3(2, 0, b_lane), Vector3(EDGE, 0, b_lane), 0.76)
	_line(Vector3(EDGE, 0, b_lane), Vector3(EDGE + 25.3, 0, b_lane), 0.7)


func _apron() -> void:
	var west := EDGE + 15.0   # apronun pist tarafı
	var wide := APRON_EAST - west
	var middle := (APRON_EAST + west) / 2.0
	var deep := APRON_SOUTH - APRON_NORTH
	var centre := (APRON_NORTH + APRON_SOUTH) / 2.0
	_box(Vector3(wide, 0.4, deep), Vector3(middle, 0.4, centre), CONCRETE, GROUND)
	for k in range(1, 5):   # beton plaka derzleri
		_box(Vector3(0.25, 0.04, deep), Vector3(west + k * wide / 5.0, 0.61, centre), JOINT, GROUND)
	for k in range(1, int(deep / 12.5) + 1):
		_box(Vector3(wide, 0.04, 0.25), Vector3(middle, 0.61, APRON_NORTH + k * 12.5), JOINT, GROUND)
	# Apron kenar çizgisi; taksi yolu ağızları açık
	var from := APRON_NORTH + 0.5
	for t in [1, 0, 2]:   # kuzeyden güneye: B, A, C
		_apron_edge(west, from, float(TAXIWAYS[t]["z"]) - float(TAXIWAYS[t]["width"]) / 2.0)
		from = float(TAXIWAYS[t]["z"]) + float(TAXIWAYS[t]["width"]) / 2.0
	_apron_edge(west, from, APRON_SOUTH - 0.5)
	# B kolundan küçük hangara (1) giriş çizgisi
	_line(Vector3(EDGE + 25.0, 0, float(TAXIWAYS[1]["z"])), Vector3(EDGE + 25.0, 0, (HANGARS[0]["at"] as Vector3).z), 0.66)
	for i in [0]:
		var at: Vector3 = HANGARS[i]["at"]
		var door := at.x - (HANGARS[i]["size"] as Vector3).x / 2.0
		_line(Vector3(EDGE + 24.7, 0, at.z), Vector3(door - 1.0, 0, at.z), 0.66)
		_box(Vector3(0.6, 0.1, 6), Vector3(door - 3.0, 0.66, at.z), YELLOW, GROUND)   # duruş çizgisi


func _apron_edge(west: float, from: float, to: float) -> void:
	if to > from:
		_box(Vector3(0.5, 0.1, to - from), Vector3(west + 1.2, 0.66, (from + to) / 2.0), YELLOW, GROUND)


## Araç park alanı: beyaz çerçeve.
func _parking(at: Vector3, size: Vector2) -> void:
	for s in [-1.0, 1.0]:
		_box(Vector3(size.x, 0.06, 0.4), at + Vector3(0, 0.63, s * size.y / 2.0), PAINT, GROUND)
		_box(Vector3(0.4, 0.06, size.y), at + Vector3(s * size.x / 2.0, 0.63, 0), PAINT, GROUND)


## Zemine sarı çizgi: a'dan b'ye (y yüksekliğinde).
func _line(a: Vector3, b: Vector3, y: float, width := 0.6) -> void:
	var along := Vector3(b.x - a.x, 0, b.z - a.z)
	var middle := (a + b) / 2.0
	_add(Models.box(Vector3(width, 0.1, along.length() + width)), Transform3D(Basis(Vector3.UP, atan2(along.x, along.z)),
		Vector3(middle.x, y, middle.z)), YELLOW, GROUND)


# --- Binalar ---------------------------------------------------------------------------------------------------

## Kemer çatılı hangar; kapısı piste bakar. size: derinlik (x), duvar yüksekliği (y), genişlik (z).
## İki büyük hangarda yukarı katlanan kapı, küçük hangarda sabit kanatlar.
func _hangar(at: Vector3, number: int, size: Vector3, rise: float, open: bool) -> void:
	var front := -size.x / 2.0
	var half := size.z / 2.0
	var height := size.y
	var door := size.z - 6.0
	if not _modelled:
		_hangar_shell(at, size, rise, open)
	# Kapı kenarlarında oluk, köşe koruması ve giriş aydınlatması.
	for s in [-1.0, 1.0]:
		var jamb := at + Vector3(front - 0.28, 0, s * (half - 1.1))
		_box(Vector3(0.38, height, 0.38), jamb + Vector3.UP * height * 0.5, STEEL, METAL)
		for i in 4:
			_box(Vector3(0.72, 0.75, 0.82), jamb + Vector3.UP * (1.0 + i * 0.75), YELLOW if i % 2 else DARK)
		_box(Vector3(1.3, 0.5, 2.6), jamb + Vector3(-0.5, height - 1.0, 0), STEEL, METAL)
		_light(jamb + Vector3(-0.66, height - 1.34, 0), LAMP, 0.4, Vector3(0.85, 0.2, 2.3))
		_pool(jamb + Vector3(-4.0, 0.74, 0), Vector2(14, 12), LAMP)
	if open:
		_folding_door(at + Vector3(front - 0.18, height - 0.8, 0), door)
		_box(Vector3(size.x - 1.2, 0.04, size.z - 1.2), at + Vector3(0, 0.62, 0), FLOOR, GROUND)
		_box(Vector3(size.x - 1.2, 0.04, 0.4), at + Vector3(0, 0.65, 0), YELLOW, GROUND)
		# Bakım alanının kesikli sınırları ve kapıdan içeri uzanan kılavuzlar.
		for side in [-1.0, 1.0]:
			for k in 7:
				var mark := at + Vector3(front + 4 + k * 6, 0.68, side * (half - 8))
				_box(Vector3(3.8, 0.04, 0.42), mark, YELLOW, GROUND)
			for k in 4:
				var guide := at + Vector3(front + 3 + k * 9, 0.72, side * 9)
				_light(guide, BLUE_LIGHT, 0.44, Vector3(0.26, 0.06, 0.26))   # zemine gömülü küçük kılavuz lambası
				_pool(guide, Vector2(4, 3), BLUE_LIGHT)
		_box(Vector3(size.x - 0.6, 0.3, size.z - 0.6), at + Vector3(0, height, 0), ROOF.darkened(0.3))   # iç tavan
		for k in 5:
			_light(at + Vector3(0, height - 0.3, (k - 2) * half * 0.35), LAMP, 0.4, Vector3(size.x * 0.75, 0.2, 0.7))
		for s in [-1.0, 1.0]:
			var lamp := OmniLight3D.new()   # içeriyi aydınlatan tavan ışığı (gölgesiz)
			lamp.name = "HangarLight"
			lamp.position = at + Vector3(2, height - 2.0, s * half * 0.5)
			lamp.light_color = LAMP
			lamp.light_energy = 4.0
			lamp.light_specular = 0.12
			_hangar_lights.append(lamp)
			lamp.omni_range = half * 0.75
			add_child(lamp, true)
		_workshop(at + Vector3(0, 0.65, half - 2.5), RED if number == 2 else OLIVE)
		_hangar_fill(at, size)
	else:
		_block(at, Vector2(size.x + 1.0, size.z + 1.0))
	for k in int(door / 1.25):   # kapı önü sarı-siyah tehlike şeridi
		_box(Vector3(1.0, 0.05, 1.25), at + Vector3(front - 0.6, 0.64, -door / 2.0 + (k + 0.5) * 1.25), YELLOW if k % 2 == 0 else DARK,
			GROUND)
	_hangar_signs.append(Kit.lettering(self, Texts.t("airbase.hangar", [number]), at + Vector3(front - 0.64, height + rise * 0.4, 0), Vector3(0, 0, 1),
		Vector3.UP, clampf(size.z / 13.0, 2.0, 3.6), PAINT))


## Bakım hattı yan duvar boyunca uzanır. Tüm ekipman kanat açıklığının dışında kalır.
func _workshop(origin: Vector3, paint: Color) -> void:
	_block(origin, Vector2(36, 3.8))
	var put := _placer(origin, 0)
	# Merdivenli platform, çapraz destekler ve korkuluklar.
	put.call(Models.box(Vector3(8, 0.32, 3)), Vector3(-6, 2.64, 0), STEEL)
	for x in [-9.7, -6.0, -2.3]:
		for z in [-1.32, 1.32]:
			put.call(Models.box(Vector3(0.22, 2.5, 0.22)), Vector3(x, 1.25, z), DARK)
			put.call(Models.box(Vector3(0.14, 2.4, 0.14)), Vector3(x, 4, z), YELLOW)
	for z in [-1.32, 1.32]:
		for y in [3.86, 5.2]:
			put.call(Models.box(Vector3(7.6, 0.14, 0.14)), Vector3(-6, y, z), YELLOW)
		for side in [-1, 1]:
			put.call(Models.box(Vector3(4.3, 0.16, 0.15)), Vector3(-6 + side * 1.85, 1.28, z), STEEL, Basis(Vector3.BACK, side * 0.54))
		put.call(Models.box(Vector3(5, 0.15, 0.15)), Vector3(-11.8, 3.94, z), YELLOW, Basis(Vector3.BACK, 0.55))
		put.call(Models.box(Vector3(4.85, 0.26, 0.18)), Vector3(-11.94, 1.27, z), DARK, Basis(Vector3.BACK, 0.58))
		for post in [0, 3]:
			put.call(Models.box(Vector3(0.14, 2.52, 0.14)), Vector3(-13.9 + post * 0.6, 1.4 + post * 0.4, z), YELLOW)
	for i in 7:
		var step := Vector3(-13.9 + i * 0.6, 0.2 + i * 0.4, 0)
		put.call(Models.box(Vector3(0.6, 0.4, 2.8)), step, DOOR)
		put.call(Models.box(Vector3(0.12, 0.1, 2.8)), step + Vector3(-0.26, 0.16, 0), YELLOW)
	# Çekmeceli takım dolabı, çalışma tablası ve duvardaki el aletleri.
	for x in [1.2, 7.8]:
		put.call(Models.box(Vector3(2.8, 2.1, 1.45)), Vector3(x, 1.05, 1), paint)
		for i in 4:
			put.call(Models.box(Vector3(2.45, 0.1, 0.14)), Vector3(x, 0.46 + i * 0.46, 0.24), STEEL)
	put.call(Models.box(Vector3(10, 0.2, 1.8)), Vector3(4.5, 2.2, 0.89), STEEL)
	put.call(Models.box(Vector3(10, 3.1, 0.14)), Vector3(4.5, 3.85, 1.7), DOOR)
	for i in 9:
		var tool := Vector3(1 + i * 0.87, 4.56, 1.54)
		put.call(Models.box(Vector3(0.14, 1.0 + 0.08 * i, 0.14)), tool - Vector3.UP * (0.5 + 0.04 * i), STEEL)
		if i < 4:
			put.call(Models.box(Vector3(0.23, 0.56, 0.22)), tool - Vector3.UP * 0.16, YELLOW)
		else:
			put.call(Models.box(Vector3(0.48, 0.14, 0.16)), tool, STEEL)
			for side in [-1, 1]:
				put.call(Models.box(Vector3(0.14, 0.3, 0.16)), tool + Vector3(side * 0.19, 0.13, 0), STEEL)
	put.call(Models.box(Vector3(10, 0.2, 1.6)), Vector3(4.5, 5.5, 1), DARK)
	_light(origin + Vector3(4.5, 5.35, 0.4), LAMP, 0.5, Vector3(8, 0.13, 0.28))
	var lamp := OmniLight3D.new()
	lamp.position = origin + Vector3(4.5, 4.8, -0.85)
	lamp.omni_range = 10
	lamp.light_energy = 2.5
	lamp.light_color = LAMP
	add_child(lamp)
	# Yedek tekerlekler ve üst raftaki parça sandıkları.
	for x in [10.8, 17.4]:
		for z in [-1.1, 1.1]:
			put.call(Models.box(Vector3(0.18, 4.9, 0.18)), Vector3(x, 2.45, z), STEEL)
	for y in [0.3, 3.25]:
		put.call(Models.box(Vector3(7, 0.18, 2.6)), Vector3(14.1, y, 0), DOOR)
	for i in 5:
		var wheel := Vector3(11.7 + i * 1.2, 1.65, 0)
		put.call(_cylinder(1.25, 1.25, 0.8, 18), wheel, DARK, Basis(Vector3.BACK, PI / 2))
		put.call(_cylinder(0.58, 0.58, 0.86, 14), wheel, STEEL, Basis(Vector3.BACK, PI / 2))
	for x in [12.5, 15.7]:
		put.call(Models.box(Vector3(2.8, 1.5, 2)), Vector3(x, 4.1, 0), OLIVE)
		for offset in [-0.85, 0.85]:
			put.call(Models.box(Vector3(0.16, 1.55, 2.05)), Vector3(x + offset, 4.1, 0), DARK)
	_technician(origin + Vector3(4.5, 0, -0.95), PI)


## Hangarın boş duvarları (yalnız görüntü): bakım hattının karşısındaki yan duvarda parça rafı, sehpada yedek motor,
## yer güç ünitesi, mühimmat arabaları ve yangın noktası; arka duvar boyunca palet rafları, dolaplar, camlı vardiya odası;
## tavanda köprü vinç. Uyarı kuşağı ve park işaretleri.
## Bütün donanım duvar şeridinde, kanat açıklığının dışında kalır. Üç teknisyen çalışır (eğilip doğrulur).
func _hangar_fill(at: Vector3, size: Vector3) -> void:
	var half := size.z / 2.0
	var origin := at + Vector3(0, 0.65, -(half - 2.5))
	_block(origin + Vector3(-1, 0, 0), Vector2(40, 3.8))
	var put := _placer(origin, PI)   # yerel +z duvara bakar (bakım hattıyla aynı düzen), yerel +x kapıya
	# İki katlı parça rafı: dikmeler, raflar, sandıklar ve variller.
	for x in [5.0, 9.0, 13.0, 17.0]:
		for z in [0.2, 1.7]:
			put.call(Models.box(Vector3(0.18, 5.4, 0.18)), Vector3(x, 2.7, z), STEEL)
	for y in [0.3, 2.4, 4.5]:
		put.call(Models.box(Vector3(12.4, 0.16, 1.9)), Vector3(11, y, 0.95), DOOR)
	for i in 5:
		put.call(Models.box(Vector3(1.7, 1.2, 1.5)), Vector3(6.2 + i * 2.4, 1.0, 0.95), OLIVE if i % 2 == 0 else WALL.darkened(0.25))
		put.call(Models.box(Vector3(1.9, 0.9 + 0.2 * (i % 3), 1.4)), Vector3(6.0 + i * 2.4, 2.95 + 0.1 * (i % 3), 0.95), STEEL.darkened(0.3) if i % 2 else OLIVE)
	for i in 4:
		put.call(Models.box(Vector3(2.2, 0.7, 1.3)), Vector3(6.6 + i * 2.9, 4.95, 0.95), TUG if i == 1 else OLIVE.lightened(0.08))
	for i in 3:
		put.call(_cylinder(0.55, 0.55, 1.7, 12), Vector3(19.2 + (i % 2) * 1.15, 0.85, 0.5 + (i / 2) * 1.1), RED if i == 0 else DARK.lightened(0.12))
	# Sehpada yedek motor: sarı kızak, gövde, hava alığı ve egzoz.
	for x in [-1.4, 1.4]:
		put.call(Models.box(Vector3(0.2, 0.2, 2.2)), Vector3(x, 0.3, 0.6), YELLOW)
		for z in [-0.3, 1.5]:
			put.call(Models.box(Vector3(0.18, 1.5, 0.18)), Vector3(x, 0.95, z), YELLOW)
		put.call(Models.box(Vector3(0.22, 0.2, 2.0)), Vector3(x, 1.7, 0.6), YELLOW)
	for z in [-0.3, 1.5]:
		put.call(Models.box(Vector3(3.0, 0.16, 0.16)), Vector3(0, 0.4, z), YELLOW)
	put.call(_cylinder(0.78, 0.86, 3.2, 16), Vector3(0, 2.1, 0.6), STEEL, Basis(Vector3.BACK, PI / 2))
	put.call(_cylinder(0.92, 0.92, 0.5, 16), Vector3(1.75, 2.1, 0.6), DARK, Basis(Vector3.BACK, PI / 2))
	put.call(_cylinder(0.5, 0.74, 0.7, 14), Vector3(-1.9, 2.1, 0.6), DARK.lightened(0.1), Basis(Vector3.BACK, PI / 2))
	for x in [-0.7, 0.4]:
		put.call(Models.box(Vector3(0.5, 0.36, 1.9)), Vector3(x, 2.1, 0.6), DOOR)
	# Yer güç ünitesi: tekerlekli gövde, pano ve yere sarılı kablo.
	put.call(Models.box(Vector3(3.2, 1.7, 1.9)), Vector3(-6, 1.45, 0.7), TUG)
	put.call(Models.box(Vector3(1.1, 0.7, 0.1)), Vector3(-6.6, 1.7, -0.28), DARK)
	put.call(Models.box(Vector3(0.9, 0.5, 0.1)), Vector3(-5.2, 1.6, -0.28), STEEL)
	for x in [-7.1, -4.9]:
		for z in [-0.2, 1.6]:
			put.call(_cylinder(0.42, 0.42, 0.3, 10), Vector3(x, 0.42, z), DARK, Basis(Vector3.RIGHT, PI / 2))
	put.call(Models.box(Vector3(1.6, 0.1, 0.1)), Vector3(-8.4, 1.0, 0.7), STEEL)
	put.call(_cylinder(0.7, 0.7, 0.24, 14), Vector3(-3.4, 0.12, 0.2), DARK)
	# Yangın noktası: kırmızı dolap ve iki söndürücü.
	put.call(Models.box(Vector3(1.6, 2.6, 0.6)), Vector3(-17.5, 1.9, 1.6), FIRE_RED)
	put.call(Models.box(Vector3(1.2, 0.5, 0.06)), Vector3(-17.5, 2.7, 1.28), PAINT)
	for x in [-16.2, -15.5]:
		put.call(_cylinder(0.24, 0.24, 1.2, 10), Vector3(x, 0.6, 1.5), FIRE_RED)
		put.call(_cylinder(0.08, 0.12, 0.3, 8), Vector3(x, 1.35, 1.5), DARK)
	_munition_cart(origin + Vector3(12.0, 0, 0.3), PI / 2)
	_munition_cart(origin + Vector3(16.2, 0, 0.3), PI / 2)
	_technician(origin + Vector3(-11, 0, 0.95), 0)    # raf önünde
	_technician(origin + Vector3(0.4, 0, 0.95), 0)    # yedek motorun başında
	_technician(origin + Vector3(6, 0, 0.95), 0)      # güç ünitesinin panosunda
	# Arka duvar boydan boya: yüksek palet rafları, soyunma dolapları, ortada camlı vardiya odası (duvara asılı).
	var wall_x := size.x / 2.0 - 1.5
	_block(at + Vector3(wall_x + 0.2, 0, 0), Vector2(2.2, size.z - 12.0))
	var back := _placer(at + Vector3(wall_x, 0.65, 0), PI / 2)   # yerel +z arka duvara bakar, yerel +x güneyden kuzeye
	for bay in 8:   # sekiz raf gözü: ortadaki ikisi boş kalır (vardiya odasının altı ve dolaplar)
		var x := -44.0 + bay * 12.6
		if bay == 3 or bay == 4:
			continue
		for post in [-5.6, 0.0, 5.6]:
			for z in [-0.75, 0.85]:
				back.call(Models.box(Vector3(0.22, 9.6, 0.22)), Vector3(x + post, 4.8, z), TUG.darkened(0.15))
		for level in 3:
			var y := 0.25 + level * 3.2
			back.call(Models.box(Vector3(11.4, 0.2, 1.9)), Vector3(x, y, 0.05), DOOR)
			for k in 4:
				var crate := Vector3(x - 4.2 + k * 2.8, y + 0.1, 0.05)
				var pick := (bay * 5 + level * 3 + k) % 6
				if pick == 5:
					continue   # boş palet yeri
				var tall := 1.3 + 0.35 * (pick % 3)
				back.call(Models.box(Vector3(2.3, 0.22, 1.7)), crate + Vector3.UP * 0.11, WALL.darkened(0.35))
				if pick == 3:
					for d in [-0.6, 0.6]:
						back.call(_cylinder(0.52, 0.52, 1.6, 12), crate + Vector3(d, 1.02, 0), BLUE_LIGHT.darkened(0.55) if d < 0 else DARK.lightened(0.15))
				else:
					back.call(Models.box(Vector3(2.1, tall, 1.6)), crate + Vector3.UP * (0.22 + tall / 2.0),
						[OLIVE, OLIVE.lightened(0.12), STEEL.darkened(0.35), WALL.darkened(0.2), OLIVE.darkened(0.2)][pick])
					back.call(Models.box(Vector3(2.14, 0.16, 1.64)), crate + Vector3.UP * (0.22 + tall * 0.55), DARK)
	for i in 12:   # soyunma dolapları ve önünde oturma sırası
		back.call(Models.box(Vector3(1.7, 4.4, 1.2)), Vector3(-10.5 + i * 1.9, 2.2, 0.3), DOOR if i % 2 else STEEL.darkened(0.2))
		back.call(Models.box(Vector3(0.1, 0.5, 0.06)), Vector3(-9.95 + i * 1.9, 2.5, -0.33), DARK)
	back.call(Models.box(Vector3(22, 0.3, 0.8)), Vector3(0, 0.75, -0.5), WALL.darkened(0.35))
	# Vardiya odası: duvara asılı camlı kabin, altında konsollar, yanında merdiven yok (kapısı arka koridora açılır).
	back.call(Models.box(Vector3(24, 4.2, 2.2)), Vector3(0, 8.3, 0.2), WALL.lightened(0.08))
	back.call(Models.box(Vector3(24.6, 0.3, 2.6)), Vector3(0, 6.1, 0.1), STEEL.darkened(0.25))
	back.call(Models.box(Vector3(24.6, 0.3, 2.6)), Vector3(0, 10.5, 0.1), ROOF)
	for k in 5:
		back.call(Models.box(Vector3(0.5, 0.9, 0.5)), Vector3(-10 + k * 5, 5.6, 0.6), STEEL.darkened(0.3), Basis(Vector3.BACK, 0.0))
	_light(at + Vector3(wall_x - 0.95, 0.65 + 8.6, 0), Color(0.75, 0.9, 1.0), 0.3, Vector3(0.08, 2.4, 22.0))   # aydınlık cam şeridi
	for k in 6:
		back.call(Models.box(Vector3(0.22, 2.6, 0.12)), Vector3(-11 + k * 4.4, 8.6, -0.98), DARK)   # cam dikmeleri
	# Tavan vinci: iki ray boyunca yürüyen sarı köprü kirişi ve kanca (uçakların üstünde, yere engel değil).
	var crane_y := size.y - 1.6
	for s in [-1.0, 1.0]:
		_box(Vector3(size.x - 3.0, 0.5, 0.5), at + Vector3(0, crane_y - 0.4, s * (half - 1.2)), STEEL.darkened(0.3))
	_box(Vector3(1.6, 1.3, size.z - 2.4), at + Vector3(11.0, crane_y + 0.5, 0), TUG)
	_box(Vector3(2.2, 1.1, 2.6), at + Vector3(11.0, crane_y - 0.7, -half * 0.42), TUG.darkened(0.25))
	_box(Vector3(0.12, 3.0, 0.12), at + Vector3(11.0, crane_y - 2.7, -half * 0.42), DARK)
	_box(Vector3(0.5, 0.6, 0.5), at + Vector3(11.0, crane_y - 4.4, -half * 0.42), YELLOW)
	# Duvar boyunca uyarı kuşağı ve zeminde park yeri işaretleri.
	_box(Vector3(0.08, 0.5, size.z - 1.4), at + Vector3(size.x / 2.0 - 0.36, 5.4, 0), YELLOW)
	for s in [-1.0, 1.0]:
		_box(Vector3(size.x - 1.6, 0.5, 0.08), at + Vector3(0, 5.4, s * (half - 0.36)), YELLOW)
	for s in [-1.0, 1.0]:   # uçak park yerinin köşe işaretleri
		for e in [-1.0, 1.0]:
			_box(Vector3(5.0, 0.04, 0.5), at + Vector3(e * 13.0, 0.69, s * 30.0), PAINT, GROUND)
			_box(Vector3(0.5, 0.04, 5.0), at + Vector3(e * 15.25, 0.69, s * 27.75), PAINT, GROUND)


## Kumaş kapı üst rayda toplanır. Alt kirişin kalınlığı hareket boyunca sabit kalır.
func _folding_door(top: Vector3, width: float) -> void:
	var drop := top.y - 0.65
	_owner = _joint(self, "HangarCurtain", top)
	_curtains.append(_owner)
	_box(Vector3(0.22, drop, width), Vector3.DOWN * drop * 0.5, DOOR)
	for row in 9:
		_box(Vector3(0.33, 0.13, width), Vector3.DOWN * drop * row / 9.0, STEEL, METAL)
	for i in range(-5, 6):
		_box(Vector3(0.26, drop, 0.22), Vector3(0, -drop * 0.5, i * width / 12.0), DARK)
	_owner = _joint(self, "HangarBeam", Vector3(top.x, 0.65, top.z))
	_door_beams.append(_owner)
	_box(Vector3(0.46, 0.68, width), Vector3.UP * 0.34, DARK)
	for i in 32:
		_box(Vector3(0.5, 0.46, width / 64.0), Vector3(0, 0.34, width * ((i + 0.5) / 32.0 - 0.5)), YELLOW)
	_owner = self


func update_hangars(progress: float) -> void:
	_hangar_progress = progress
	# A yolu girişte, C yolu ise çekici gelmeden önce açılır.
	for i in _curtains.size():
		var opening := smoothstep(0.0, 0.22, progress) - smoothstep(0.51, 0.75, progress) if i == 0 else (
			smoothstep(0.12, 0.33, progress) - smoothstep(0.72, 0.99, progress))
		var curtain := _curtains[i]
		var beam := _door_beams[i]
		curtain.visible = opening < 1.0
		beam.visible = curtain.visible
		curtain.scale.y = maxf(0.001, 1.0 - opening)
		beam.position.y = lerpf(0.65, curtain.position.y, opening)
		for j in 2:
			_hangar_lights[i * 2 + j].light_energy = _lamp_energy * (1.0 + 0.65 * opening)


## Hangar duvarları, kemer çatı ve kapılar (eski kod çizimi; model yoksa).
func _hangar_shell(at: Vector3, size: Vector3, rise: float, open: bool) -> void:
	var front := -size.x / 2.0
	var half := size.z / 2.0
	var height := size.y
	var door := size.z - 6.0
	var bays := int(size.x / 6.0)
	for s in [-1.0, 1.0]:
		_box(Vector3(size.x, height, 0.6), at + Vector3(0, height / 2.0, s * (half - 0.3)), WALL)
		_box(Vector3(size.x * 0.6, 1.4, 0.1), at + Vector3(0, height * 0.68, s * (half + 0.05)), GLASS, PANE)
		for k in bays + 1:   # duvar payandaları
			_box(Vector3(0.5, height + 0.2, 0.3), at + Vector3(front + 0.4 + k * (size.x - 0.8) / bays, height / 2.0 + 0.1,
				s * (half + 0.1)), WALL.darkened(0.12))
	_box(Vector3(0.6, height, size.z), at + Vector3(-front - 0.3, height / 2.0, 0), WALL)
	_arch(at + Vector3(0, height, 0), size.x + 0.6, half + 0.2, rise, ROOF, WALL.lightened(0.06))
	for k in int(size.x / 4.0):   # çatı birleşim kuşakları
		_arch(at + Vector3(front + 2.0 + k * 4.0, height, 0), 0.35, half + 0.3, rise + 0.1, ROOF.darkened(0.25), ROOF.darkened(0.25))
	_box(Vector3(0.9, 0.8, door + 2.0), at + Vector3(front - 0.3, height - 0.4, 0), STEEL, SHINY)   # kapı rayı
	var door_height := height - 0.8
	if open:
		for s in [-1.0, 1.0]:
			_box(Vector3(0.6, height, 3), at + Vector3(front + 0.3, height / 2.0, s * (half - 1.5)), WALL)
			_box(Vector3(0.5, door_height, 2.4), at + Vector3(front - 0.3, door_height / 2.0, s * (half + 1.4)), DOOR, METAL)
		_box(Vector3(0.6, 0.8, door), at + Vector3(front + 0.3, height - 0.4, 0), WALL)
	else:
		_box(Vector3(0.6, height, size.z), at + Vector3(front + 0.3, height / 2.0, 0), WALL)
		var panels := int(door / 5.0)
		var panel := door / panels
		for k in panels:
			var z := -door / 2.0 + (k + 0.5) * panel
			_box(Vector3(0.3, door_height, panel - 0.1), at + Vector3(front - 0.15, door_height / 2.0, z), DOOR, METAL)
			for rib in [-0.33, 0.0, 0.33]:
				_box(Vector3(0.12, door_height - 0.2, 0.15), at + Vector3(front - 0.36, door_height / 2.0, z + rib * panel),
					DOOR.darkened(0.25), METAL)


func _tower(at: Vector3) -> void:
	_block(at, Vector2(16.8, 14.8))
	if not _modelled:
		_box(Vector3(16, 6, 14), at + Vector3(0, 3, 0), WALL)
		_box(Vector3(16.8, 0.8, 14.8), at + Vector3(0, 6.3, 0), ROOF, METAL)
		_box(Vector3(16.2, 1.6, 10), at + Vector3(0, 3.4, 0), GLASS, PANE)
		_box(Vector3(0.2, 2.6, 2.2), at + Vector3(-8.05, 1.9, 4.5), DARK)   # giriş
		_box(Vector3(1.2, 0.2, 3.0), at + Vector3(-8.6, 3.3, 4.5), ROOF, METAL)
		_box(Vector3(6, 18, 6), at + Vector3(0, 15, 0), WALL.lightened(0.1))
		for y in [10.0, 15.0, 20.0]:   # merdiven pencereleri
			_box(Vector3(0.1, 1.6, 1.0), at + Vector3(-3.05, y, 0), GLASS, PANE)
		_add(_cylinder(7.2, 6.0, 1.0, 8), Transform3D(Basis(), at + Vector3(0, 24.4, 0)), CONCRETE)
		_add(_cylinder(7.25, 7.25, 1.0, 8), Transform3D(Basis(), at + Vector3(0, 25.4, 0)), STEEL.darkened(0.2), SHINY)  # korkuluk
		_add(_cylinder(6.4, 5.0, 4.4, 8), Transform3D(Basis(), at + Vector3(0, 27.0, 0)), GLASS, PANE)
		_add(_cylinder(4.0, 7.4, 1.6, 8), Transform3D(Basis(), at + Vector3(0, 30.0, 0)), ROOF, METAL)
		_add(_cylinder(0.2, 0.35, 9.0, 6), Transform3D(Basis(), at + Vector3(0, 35.0, 0)), STEEL, SHINY)
		_box(Vector3(2.4, 1.2, 2.0), at + Vector3(5.5, 7.3, -4.5), STEEL.darkened(0.15), SHINY)   # klima
		var dish := Basis(Vector3.RIGHT, -0.6)
		_add(_cylinder(1.4, 0.3, 0.5, 12), Transform3D(dish, at + Vector3(5.5, 8.0, 4.0)), PAINT)
	_roof_lettering(Texts.t("airbase.tower"), at + Vector3(-5.7, 6.75, 0), Vector3(0, 0, 1), Vector3.RIGHT, 2.4, 13.0, PAINT)
	_beacon = Node3D.new()
	_beacon.name = "TowerBeacon"
	_beacon.position = at + Vector3(0, 39.8, 0)
	add_child(_beacon)
	_owner = _beacon
	_light(Vector3.ZERO, RED_LIGHT, 1.0)
	_owner = self


## Kule yanındaki hava trafik radarı; anten başlığı döner.
func _radar_mast(at: Vector3) -> void:
	_block(at, Vector2(8, 8))   # dönen anten dahil
	if _modelled:
		return   # başlık _buildings içinde kuruldu
	_box(Vector3(5, 0.6, 5), at + Vector3(0, 0.3, 0), CONCRETE, GROUND)
	for x in [-1.4, 1.4]:
		for z in [-1.4, 1.4]:
			_box(Vector3(0.3, 10.4, 0.3), at + Vector3(x, 5.5, z), STEEL, SHINY)
	for y in [3.5, 7.0]:
		_box(Vector3(3.1, 0.2, 3.1), at + Vector3(0, y, 0), STEEL, SHINY)
	_box(Vector3(3.6, 0.4, 3.6), at + Vector3(0, 10.8, 0), STEEL.darkened(0.2), SHINY)
	_radar = Node3D.new()
	_radar.name = "RadarHead"
	_radar.position = at + Vector3(0, 11.0, 0)
	add_child(_radar)
	_owner = _radar
	_add(_cylinder(0.6, 0.6, 1.0, 10), Transform3D(Basis(), Vector3(0, 0.5, 0)), DARK, SHINY)
	_add(Models.box(Vector3(8.0, 1.8, 0.3)), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 1.8, 0.4)), PAINT, SHINY)
	_add(Models.box(Vector3(0.3, 0.3, 2.2)), Transform3D(Basis(), Vector3(0, 1.4, -0.8)), STEEL, SHINY)
	_owner = self


func _fuel(at: Vector3) -> void:
	_block(at, Vector2(27, 35))
	if not _modelled:
		_box(Vector3(26, 0.5, 34), at + Vector3(0, 0.4, 0), CONCRETE, GROUND)
		for x in [-13.0, 13.0]:   # taşma duvarı
			_box(Vector3(0.5, 1.3, 34), at + Vector3(x, 0.9, 0), CONCRETE.lightened(0.15))
		for z in [-17.0, 17.0]:
			_box(Vector3(26.5, 1.3, 0.5), at + Vector3(0, 0.9, z), CONCRETE.lightened(0.15))
		for z in [-10.0, 0.0, 10.0]:
			_add(_cylinder(3.4, 3.4, 18.0, 16), Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), at + Vector3(-2, 4.4, z)),
				Color(0.66, 0.66, 0.6), SHINY)
			for x in [-8.0, 4.0]:
				_box(Vector3(1.2, 2.4, 5), at + Vector3(x, 1.5, z), DARK)
			_box(Vector3(18.4, 0.7, 0.7), at + Vector3(-2, 7.9, z), RED)
			_box(Vector3(0.6, 4.2, 0.6), at + Vector3(7.3, 2.6, z + 2.0), STEEL, SHINY)   # dolum borusu
		_box(Vector3(0.8, 0.8, 24), at + Vector3(7.3, 1.0, 0), STEEL, SHINY)
		_box(Vector3(3, 2.6, 4), at + Vector3(10.0, 1.95, -12.5), WALL.darkened(0.1))   # pompa odası
	Kit.lettering(self, Texts.t("airbase.fuel"), at + Vector3(10.6, 0.68, 4.0), Vector3(0, 0, -1), Vector3.LEFT, 2.2, YELLOW)


func _barracks(at: Vector3) -> void:
	for z in [-16.0, 6.0]:
		var here := at + Vector3(0, 0, z)
		_block(here, Vector2(19, 13))
		if _modelled:
			continue
		_box(Vector3(18, 5, 12), here + Vector3(0, 2.5, 0), WALL.darkened(0.15))
		_box(Vector3(19, 0.8, 13), here + Vector3(0, 5.3, 0), RED.darkened(0.35))
		_box(Vector3(18.2, 1.4, 9), here + Vector3(0, 3.0, 0), GLASS, PANE)
		_box(Vector3(0.2, 2.4, 1.8), here + Vector3(9.05, 1.2, 0), DARK)   # kapı
		_box(Vector3(1.6, 0.3, 3.0), here + Vector3(9.8, 0.15, 0), CONCRETE.lightened(0.1), GROUND)
		_box(Vector3(2.2, 1.0, 1.6), here + Vector3(-4.0, 6.2, 3.0), STEEL.darkened(0.15), SHINY)   # klima
	_roof_lettering(Texts.t("airbase.barracks"), at + Vector3(2.0, 5.75, 6.0), Vector3(0, 0, -1), Vector3.LEFT, 3.0, 11.0, PAINT)


## Üç bölmeli itfaiye binası; kapıları piste bakar.
func _fire_station(at: Vector3) -> void:
	_block(at, Vector2(17, 23))
	if not _modelled:
		_box(Vector3(16, 6.5, 22), at + Vector3(0, 3.25, 0), WALL.lightened(0.05))
		_box(Vector3(16.8, 0.6, 22.8), at + Vector3(0, 6.8, 0), ROOF, METAL)
		for z in [-7.0, 0.0, 7.0]:
			_box(Vector3(0.3, 4.8, 5.4), at + Vector3(8.05, 2.4, z), FIRE_RED, METAL)
			for y in [1.2, 2.4, 3.6]:
				_box(Vector3(0.1, 0.08, 5.2), at + Vector3(8.25, y, z), FIRE_RED.darkened(0.35), METAL)
		_box(Vector3(0.2, 0.9, 20), at + Vector3(8.1, 5.6, 0), FIRE_RED)
	_box(Vector3(12, 0.08, 22), at + Vector3(14.0, 0.04, 0), CONCRETE, GROUND)   # çıkış alanı
	_roof_lettering(Texts.t("airbase.fire"), at + Vector3(0, 7.15, 0), Vector3(0, 0, -1), Vector3.LEFT, 2.8, 20.5, PAINT)


## Apron aydınlatma direği.
func _flood_mast(at: Vector3) -> void:
	var light := SpotLight3D.new()
	light.position = at + Vector3.UP * 21.0
	light.basis = Basis.looking_at(Vector3(-0.55, -1.0, 0.0))
	light.light_color = LAMP
	light.light_energy = 14.0
	light.light_specular = 0.32
	light.spot_range = 55.0
	light.spot_angle = 58.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 450.0
	light.distance_fade_length = 150.0
	light.visible = false
	add_child(light)
	_apron_lights.append(light)
	_block(at, Vector2(4.4, 1.0))
	if not _modelled:
		_add(_cylinder(0.3, 0.5, 22.0, 8), Transform3D(Basis(), at + Vector3(0, 11, 0)), STEEL, SHINY)
		_box(Vector3(4.4, 0.4, 0.4), at + Vector3(0, 22.0, 0), STEEL.darkened(0.2), SHINY)
	for x in [-1.6, -0.55, 0.55, 1.6]:
		_light(at + Vector3(x, 21.5, 0), LAMP, 0.8, Vector3(0.9, 0.5, 0.9))


## Çit köşesindeki gözetleme kulesi.
func _watchtower(at: Vector3) -> void:
	var lamp := _spot(self, at + Vector3.UP * 11.2, 78, 10, Color("deedff"))
	_searchlights.append(lamp)
	var beam := ShaderMaterial.new()
	beam.shader = preload("res://scripts/view3d/searchlight.gdshader")
	var cone := Models.part(lamp, Models.cylinder(0.43, 7.5, 40, 32), Vector3(0, 0, -20.6), beam, Vector3(PI / 2, 0, 0))
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.visibility_range_end = 410
	var lens := Models.material(Color("effaff"))
	lens.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Models.part(lamp, Models.cylinder(0.48, 0.48, 0.18), Vector3(0, 0, -0.52), lens, Vector3(PI / 2, 0, 0))
	Models.part(lamp, Models.cylinder(0.56, 0.56, 1.0), Vector3.ZERO, Models.material(OLIVE), Vector3(PI / 2, 0, 0))
	_block(at, Vector2(5, 5))
	if not _modelled:
		for x in [-1.6, 1.6]:
			for z in [-1.6, 1.6]:
				_box(Vector3(0.35, 7.2, 0.35), at + Vector3(x, 3.6, z), OLIVE.darkened(0.2))
		_box(Vector3(3.6, 0.15, 0.15), at + Vector3(0, 3.5, -1.6), OLIVE.darkened(0.2))
		_box(Vector3(4.4, 0.4, 4.4), at + Vector3(0, 7.2, 0), OLIVE.darkened(0.1))
		_box(Vector3(4.4, 1.2, 4.4), at + Vector3(0, 8.0, 0), OLIVE)
		for x in [-2.0, 2.0]:
			_box(Vector3(0.25, 1.3, 0.25), at + Vector3(x, 9.25, 2.0), OLIVE)
			_box(Vector3(0.25, 1.3, 0.25), at + Vector3(x, 9.25, -2.0), OLIVE)
		_box(Vector3(5.0, 0.4, 5.0), at + Vector3(0, 10.1, 0), ROOF, METAL)


# --- Araçlar ---------------------------------------------------------------------------------------------------

## A ve C taksi yolları arasındaki bakım cebi. Park uçağı yalnızca görseldir.
func _service_bay() -> void:
	var center := Vector3(EDGE + 16, 0, -0.6)
	var scale_factor := 2.5
	var body := preload("res://scripts/view3d/aircraft/tb2.gd").build("")
	body.name = "ParkedUAV"
	for station in Kit.stations_of(body):
		station.get_node("Store").visible = false
	body.scale = Vector3.ONE * scale_factor
	body.position = center + Vector3.UP * (0.68 + float(body.get_meta("ground_height")) * scale_factor)
	for part: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
		part.visibility_range_end = 750.0
		part.visibility_range_end_margin = 40.0
	add_child(body)
	_block(center, Vector2(30.4, 17.8))
	_box(Vector3(12, 0.4, 20), Vector3(EDGE + 9, 0.4, 0), CONCRETE, GROUND)
	_parking(Vector3(EDGE + 17, 0, 0), Vector2(23, 19))
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var cone := center + Vector3(side * 9.6, 0.64, end * 7.6)
			_box(Vector3(1, 0.12, 1), cone, DARK)
			_add(_cylinder(0.08, 0.42, 1.36, 8), Transform3D(Basis(), cone + Vector3.UP * 0.72), Color("ee661c"))
			_add(_cylinder(0.21, 0.27, 0.24, 8), Transform3D(Basis(), cone + Vector3.UP * 0.81), PAINT)
	# Tekerlekli yer güç ünitesi, havalandırma ızgaraları ve kumanda paneli.
	var cart := center + Vector3(9, 0.61, -4.0)
	var put := _placer(cart, PI / 2)
	put.call(Models.box(Vector3(2.1, 1.7, 4.2)), Vector3(0, 1.46, 0), TUG)
	put.call(Models.box(Vector3(2.25, 0.18, 4.35)), Vector3(0, 2.4, 0), DARK)
	put.call(Models.box(Vector3(1.7, 0.8, 0.12)), Vector3(0, 1.65, 2.12), STEEL)
	for i in 5:
		put.call(Models.box(Vector3(2.15, 0.09, 1.8)), Vector3(0, 1.25 + i * 0.18, -0.6), DARK)
	_wheels(put, [-1.35, 1.35], 1.08, 0.52)
	_technician(cart + Vector3(-3.2, 0, 0), -PI / 2)
	_technician(center + Vector3(-5.8, 0.61, -2.8), -1.9)
	_technician(Vector3(EDGE + 27, 0.61, -125), PI, true)
	var station := Vector3(-EDGE - 6, 0, -17)
	_box(Vector3(4, 0.6, 7), station + Vector3.UP * 0.3, CONCRETE, GROUND)
	_parking(station, Vector2(3, 6))
	_technician(station + Vector3.UP * 0.61, -1.84, false, true)
	update_marshaller(0.0, -1.0, false)


func _joint(parent: Node3D, title: String, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = title
	parent.add_child(joint, true)
	joint.position = at
	return joint


## Bel ve kalça eksenleri ayrı tutulur. Her hareketli bölüm tek ağda birleşir.
func _technician(at: Vector3, yaw: float, walking := false, marshaller := false, repair := false) -> void:
	var person := _joint(self, "GroundCrew", at)
	person.rotation.y = yaw
	if walking:
		_walker = person
		_block(Vector3(85, at.y, at.z), Vector2(16, 3))
	else:
		_block(at, Vector2(3, 7) if marshaller else Vector2(1.7, 1.7))
	var hip := Vector3.UP * 1.96
	var torso := _joint(person, "Torso", hip)
	if not walking and not marshaller:
		_crew.append(torso)
	var put := _placer(-hip, 0)
	var vest := Color("d1d948")
	for side in [-1.0, 1.0]:
		if repair:
			_owner = _joint(person, "LegLeft" if side < 0 else "LegRight", hip)
		elif walking:
			_owner = _joint(person, "Leg", hip)
			_legs.append(_owner)
		else:
			_owner = person
			put = _placer(Vector3.ZERO, 0)
		put.call(Models.box(Vector3(0.43, 0.35, 0.74)), Vector3(side * 0.28, 0.18, -0.09), DARK)
		put.call(_cylinder(0.26, 0.2, 1.75, 7), Vector3(side * 0.28, 1.16, 0), OLIVE)
		_owner = torso
		put = _placer(-hip, 0)
		if marshaller:
			_owner = _joint(torso, "SignalArm", Vector3(side * 0.58, 1.15, 0))
			_signal_arms.append(_owner)
			var arm := _placer(Vector3.ZERO, 0)
			arm.call(_cylinder(0.21, 0.16, 1.27, 8), Vector3.DOWN * 0.62, OLIVE)
			arm.call(_cylinder(0.18, 0.14, 0.44, 8), Vector3.DOWN * 1.41, DARK)
			_light(Vector3.DOWN * 2.08, Color("ff531a"), 0.4, Vector3(0.19, 1.0, 0.19))
			_owner = torso
		else:
			put.call(_cylinder(0.2, 0.16, 0.88, 7), Vector3(side * 0.65, 2.73, -0.1), OLIVE, Basis(Vector3.RIGHT, 0.25))
			put.call(_cylinder(0.16, 0.19, 0.75, 7), Vector3(side * 0.65, 2.34, -0.54), DARK, Basis(Vector3.RIGHT, 1.53))
		put.call(Models.box(Vector3(0.18, 0.44, 0.34)), Vector3(side * 0.39, 3.8, 0), DARK)
	put.call(Models.box(Vector3(1.0, 1.34, 0.64)), Vector3(0, 2.62, 0), vest)
	for y in [2.24, 2.78]:
		put.call(Models.box(Vector3(1.02, 0.13, 0.66)), Vector3(0, y, 0), PAINT)
	put.call(_cylinder(0.36, 0.28, 0.76, 8), Vector3(0, 3.66, 0), Color("a97c5e"))
	put.call(_cylinder(0.28, 0.44, 0.4, 8), Vector3(0, 4.11, 0), TUG)
	if not marshaller:
		put.call(Models.box(Vector3(1.17, 0.12, 0.79)), Vector3(0, 2.57, -0.83), STEEL, Basis(Vector3.RIGHT, 0.26))
	_owner = self


func update_marshaller(elapsed: float, progress: float, ready: bool) -> void:
	var angle := 0.16
	if progress >= 0.5:
		var wave := 1.96 + 0.62 * sin((progress - 0.5) * TAU * 6.0)
		angle = lerpf(angle, wave, smoothstep(0.5, 0.58, progress))
		angle = lerpf(angle, 2.46, smoothstep(0.91, 1.0, progress))
	elif ready:
		angle = 2.46 + 0.12 * sin(elapsed * 2.0)
	_signal_arms[0].rotation.z = -angle
	_signal_arms[1].rotation.z = angle


func _service_vehicles() -> void:
	_box(Vector3(13, 0.6, 8), Vector3(-EDGE - 6, 0.3, TUG_BAY.z), CONCRETE, GROUND)
	_parking(Vector3(TUG_BAY.x, 0, TUG_BAY.z), Vector2(9, 6))
	_block(TUG_BAY, Vector2(9, 4))
	_exit_tug = _joint(self, "HangarTractor", TUG_BAY)
	_exit_tug.rotation.y = -PI / 2
	_owner = _exit_tug
	_tug(Vector3.ZERO, 0.0)
	_tow_bar = _joint(self, "TowBar", Vector3.ZERO)
	_owner = _tow_bar
	_box(Vector3(1, 0.22, 0.26), Vector3(0.5, 0, 0), TUG)
	_tow_bar.visible = false
	_tractor = _joint(self, "TowTractor", Vector3(87, 0.61, -142))
	_headlights.append(_spot(_tractor, Vector3(0, 1.5, -4.3)))
	_tractor.rotation.y = PI / 2
	_owner = _tractor
	_tug(Vector3.ZERO, 0.0)
	_owner = self
	_block(_tractor.position, Vector2(20.4, 3.6))
	# Batıdaki servis yolunun tamamı pist ve taksi alanlarının dışında.
	_block(PATROL_CENTER, Vector2(36, 36))
	_box(Vector3(7, 0.24, 24), Vector3(-96, 0.13, -132), SHOULDER, GROUND)
	_box(Vector3(7, 0.24, 27), Vector3(-68, 0.13, -108), SHOULDER, GROUND)
	# Yol ortasındaki ikmal alanı ve bağlı taşıma sandıkları.
	_add(_cylinder(10.8, 10.8, 0.26, 48), Transform3D(Basis(), PATROL_CENTER - Vector3.UP * 0.16), CONCRETE, GROUND)
	for row in [-1, 1]:
		for i in 3:
			var stack := PATROL_CENTER + Vector3(row * 3.1, 0, (i - 1) * 4.0)
			for layer in (2 if i == 1 or row == 1 else 1):
				var crate := stack + Vector3.UP * (1.15 + 2.35 * layer)
				_box(Vector3(4.5, 2.3, 3.4), crate, OLIVE if row == 1 else STEEL.darkened(0.32))
				for side in [-1, 1]:
					_box(Vector3(0.2, 2.34, 3.46), crate + Vector3.RIGHT * side * 1.4, DARK)
	for i in 48:
		var turn := Basis(Vector3.UP, TAU * i / 48)
		var road := PATROL_CENTER + turn * Vector3.RIGHT * PATROL_RADIUS
		_add(Models.box(Vector3(7, 0.24, 2.4)), Transform3D(turn, road - Vector3.UP * 0.12), SHOULDER, GROUND)
		if i % 2 == 0 and i not in [22, 24, 46, 0]:
			_add(Models.box(Vector3(0.2, 0.03, 1.5)), Transform3D(turn, road + turn * Vector3.RIGHT * 2.9), PAINT, GROUND)
	_patrol = _joint(self, "Patrol", PATROL_CENTER)
	_headlights.append(_spot(_patrol, Vector3(0, 1.85, -3.7)))
	_owner = _patrol
	var put := _placer(Vector3.ZERO, 0)
	put.call(Models.box(Vector3(3.5, 1.45, 7.1)), Vector3(0, 1.6, 0), OLIVE)
	put.call(Models.box(Vector3(3.15, 1.38, 4.4)), Vector3(0, 2.93, 0.62), GLASS)
	put.call(Models.box(Vector3(3.4, 0.28, 4.7)), Vector3(0, 3.68, 0.62), OLIVE)
	put.call(Models.box(Vector3(3.22, 1.35, 0.2)), Vector3(0, 2.94, 0.25), OLIVE)
	put.call(Models.box(Vector3(2.3, 0.7, 0.24)), Vector3(0, 1.65, -3.52), DARK)
	put.call(_cylinder(0.88, 0.88, 0.48, 12), Vector3(0, 2.15, 3.65), DARK, Basis(Vector3.RIGHT, PI / 2))
	put.call(_cylinder(0.36, 0.36, 0.52, 10), Vector3(0, 2.15, 3.65), OLIVE, Basis(Vector3.RIGHT, PI / 2))
	put.call(Models.box(Vector3(3.7, 0.36, 0.42)), Vector3(0, 1.0, 3.62), STEEL)
	_wheels(put, [-2.2, 2.25], 1.68, 0.84)
	for side in [-1.0, 1.0]:
		_light(Vector3(side * 1.37, 1.85, -3.57), WHITE_LIGHT, 0.48)
		_light(Vector3(side * 1.37, 1.7, 3.57), RED_LIGHT, 0.38)
	_owner = self


## Görev saatinden hesaplanır. Duraklatma ve kayıt yükleme fazı değiştirmez.
func _spot(parent: Node3D, at: Vector3, reach := 36.0, cone := 22.0, tint := Color("ffedca")) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.position = at
	lamp.rotation.x = -0.19
	lamp.spot_range = reach
	lamp.spot_angle = cone
	lamp.spot_attenuation = 0.28
	lamp.light_energy = 8.0
	lamp.light_color = tint
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 410
	lamp.distance_fade_length = 120
	lamp.visible = false
	parent.add_child(lamp)
	return lamp

func update_service(elapsed: float) -> void:
	for i in _searchlights.size():
		var lamp := _searchlights[i]
		var inward := Vector3(-lamp.position.x, 0, -lamp.position.z).normalized()
		var heading := inward.rotated(Vector3.UP, 0.68 * sin(elapsed * 0.54 + i * 1.7))
		lamp.basis = Basis.looking_at(heading + Vector3.DOWN * 0.32, Vector3.UP)
	if _battery_radar:
		_battery_radar.rotation.y = fposmod(elapsed, 8.0) * TAU / 8.0
	var angle := elapsed * TAU / 22.0
	_patrol.rotation.y = angle
	_patrol.position = PATROL_CENTER + _patrol.basis.x * PATROL_RADIUS
	var cycle := fposmod(elapsed, 18.0)
	_tractor.position.x = 81.0 + 12.0 * (smoothstep(0, 6, cycle) - smoothstep(9, 15, cycle))
	var t := fposmod(elapsed, 16.0)
	var distance := 12.0 * (smoothstep(0, 6, t) - smoothstep(8, 14, t))
	_walker.position.x = 79.0 + distance
	_walker.rotation.y = -PI / 2 + PI * (smoothstep(6, 8, t) + smoothstep(14, 16, t))
	var stride := sin(distance * TAU / 3.0) * 0.39
	_legs[0].rotation.x = stride
	_legs[1].rotation.x = -stride
	for i in _crew.size():
		var phase := fposmod(elapsed + i * 4.5, 9.0)
		_crew[i].rotation.x = -0.44 * (smoothstep(1, 2.5, phase) - smoothstep(4, 5.5, phase))


func _truck(at: Vector3, yaw: float) -> void:
	_block(at, Vector2(4.6, 11), yaw)
	var put := _placer(at, yaw)
	put.call(Models.box(Vector3(4.4, 1.2, 11)), Vector3(0, 1.8, 0), OLIVE)
	put.call(Models.box(Vector3(4.4, 2.8, 3)), Vector3(0, 3.4, -3.8), OLIVE.lightened(0.1))
	put.call(Models.box(Vector3(4.5, 1.0, 1.8)), Vector3(0, 4.0, -4.5), GLASS)
	put.call(_cylinder(1.9, 1.9, 6.4, 12), Vector3(0, 3.9, 1.6), STEEL.darkened(0.2), Basis(Vector3.RIGHT, PI / 2.0))
	for z in [-0.85, 1.6, 4.05]:
		put.call(_cylinder(1.96, 1.96, 0.24, 12), Vector3(0, 3.9, z), OLIVE, Basis(Vector3.RIGHT, PI / 2))
	put.call(_cylinder(0.68, 0.68, 0.25, 10), Vector3(0, 5.85, 1.6), DARK)
	put.call(Models.box(Vector3(4.2, 0.8, 0.5)), Vector3(0, 2.3, 5.4), YELLOW)
	for side in [-1.0, 1.0]:
		put.call(Models.box(Vector3(0.7, 0.42, 0.18)), Vector3(side * 1.55, 2.9, 5.44), FIRE_RED)
	_wheels(put, [-3.6, 1.6, 4.2], 2.3)


func _fire_truck(at: Vector3, factor: float) -> void:
	_block(at, Vector2(5.4, 13) * factor)
	var engine := preload("res://scripts/view3d/fire_response.gd").new()
	add_child(engine)
	engine.setup(at, factor)
	engines.append(engine)
	_headlights.append(_spot(engine, Vector3(0, 2, -5.9)))
	_owner = engine
	var put := _placer(Vector3.ZERO, 0)
	put.call(Models.box(Vector3(4.6, 3.2, 11)), Vector3(0, 2.8, 0.4), FIRE_RED)
	put.call(Models.box(Vector3(4.6, 1.2, 1.6)), Vector3(0, 3.6, -5.0), GLASS)
	put.call(Models.box(Vector3(4.7, 0.5, 9.0)), Vector3(0, 2.0, 0.8), PAINT)   # yan şerit
	put.call(Models.box(Vector3(1.0, 0.4, 8.0)), Vector3(0, 4.6, 1.2), STEEL)   # merdiven
	_wheels(put, [-3.4, 2.2, 4.2], 2.35)
	_owner = self


## Uçak çekici.
## C yolunun düz kısmında ön aksa bağlanır. Virajdan önce çubuk toplanır.
func update_tow(progress: float, point: Vector3, axle: Vector3, nose: float) -> void:
	_tow_bar.visible = false
	if progress < 0.0:
		_exit_tug.position = TUG_BAY
		return
	# Eski uçak A yolundayken çekici C yolundan çıkış hangarına döner.
	var staging := EXIT_START.x - 19.0
	if progress < 0.5:
		_exit_tug.position.x = lerpf(TUG_BAY.x, staging, smoothstep(0.04, 0.49, progress))
		return
	if axle.z >= 0.0:
		var back := clampf((progress - 0.5) / 0.47, 0.0, 1.0)
		_exit_tug.position.x = lerpf(staging, TUG_BAY.x, back + back * back * (1.0 - back))
		return
	var lead := maxf(nose + 6.0, -axle.z + 7.0)
	var release := 0.64
	var x := lerpf(staging, point.x - lead, smoothstep(0.5, 0.51, progress))
	if progress > release:
		var start := float(hangar_exit_pose((release - 0.5) * 2.0)["point"].x) - lead
		var t := clampf((progress - release) / (0.97 - release), 0.0, 1.0)
		x = lerpf(start, TUG_BAY.x, t + t * t * (1.0 - t))
	_exit_tug.position = Vector3(x, TUG_BAY.y, TUG_BAY.z)
	var reach := smoothstep(0.5, 0.51, progress) - smoothstep(release, release + 0.025, progress)
	if reach > 0.0:
		_tow_bar.visible = true
		_tow_bar.position = _exit_tug.position + Vector3(4, 1, 0)
		var delta := Vector3(lead + axle.z - 4, axle.y - _tow_bar.position.y, 0)
		_tow_bar.rotation.z = atan2(delta.y, delta.x)
		_tow_bar.scale.x = delta.length() * reach


func _tug(at: Vector3, yaw: float) -> void:
	var put := _placer(at, yaw)
	put.call(Models.box(Vector3(3.2, 1.2, 5.6)), Vector3(0, 1.3, 0), TUG)
	put.call(Models.box(Vector3(2.0, 1.4, 1.6)), Vector3(0, 2.6, 1.4), DARK)
	put.call(Models.box(Vector3(0.6, 0.3, 1.6)), Vector3(0, 1.0, -3.4), STEEL)
	_wheels(put, [-1.8, 1.8], 1.7, 0.8)


## Mühimmat arabası: üstünde üç sıra mühimmat.
func _munition_cart(at: Vector3, yaw: float) -> void:
	_block(at, Vector2(2.8, 5.0), yaw)
	var put := _placer(at, yaw)
	put.call(Models.box(Vector3(2.6, 0.4, 5.0)), Vector3(0, 1.1, 0), OLIVE.darkened(0.2))
	for x in [-0.8, 0.0, 0.8]:
		put.call(_cylinder(0.35, 0.35, 3.8, 8), Vector3(x, 1.65, 0), OLIVE.lightened(0.15), Basis(Vector3.RIGHT, PI / 2.0))
	_wheels(put, [-1.7, 1.7], 1.4, 0.6)


func _placer(at: Vector3, yaw: float) -> Callable:
	var turn := Basis(Vector3.UP, yaw)
	return func(mesh: PrimitiveMesh, offset: Vector3, color: Color, basis := Basis()):
		_add(mesh, Transform3D(turn * basis, at + turn * offset), color, MATTE)


func _wheels(put: Callable, positions: Array, track: float, radius := 1.1) -> void:
	for x in [-track, track]:
		for z in positions:
			put.call(_cylinder(radius, radius, 0.8, 10), Vector3(x, radius, z), DARK, Basis(Vector3(0, 0, 1), PI / 2.0))


## Üs dekoru. Düşman hava savunma birimlerine kayıt olmaz.
func _air_defense_post() -> void:
	_block(BATTERY, Vector2(28, 22))
	_add(_cylinder(10, 10, 0.46, 32), Transform3D(Basis(), BATTERY + Vector3.UP * 0.23), CONCRETE, GROUND)
	var put := _placer(BATTERY, 0)
	put.call(_cylinder(5.4, 5.8, 1.4, 24), Vector3.UP * 1.1, OLIVE)
	put.call(_cylinder(4.7, 4.7, 0.5, 24), Vector3.UP * 2, DARK)
	for x in [-3.6, 3.6]:
		put.call(Models.box(Vector3(0.85, 3.8, 3.4)), Vector3(x, 3.8, 0), OLIVE)
		put.call(_cylinder(1, 1, 1.1, 16), Vector3(x, 5, 0), STEEL, Basis(Vector3.BACK, PI / 2))
	# Taşıyıcılar sabit kalır, her füze ayrı hareket eder.
	var tilt := Basis(Vector3.RIGHT, 0.68)
	for i in 4:
		var center := Vector3((i - 1.5) * 1.55, 6.8, 0)
		put.call(Models.box(Vector3(1.36, 10, 0.55)), center + tilt.z * 0.82, OLIVE, tilt)
		_owner = _joint(self, "Interceptor", BATTERY + center)
		_owner.basis = tilt
		battery_missiles.append(_owner)
		var rocket := _placer(Vector3.ZERO, 0)
		rocket.call(_cylinder(0.49, 0.49, 10, 12), Vector3.ZERO, PAINT)
		rocket.call(_cylinder(0.02, 0.49, 2.5, 12), Vector3.UP * 6.25, DARK)
		for band in [3.65, 4.3]:
			rocket.call(_cylinder(0.51, 0.51, 0.23, 12), Vector3.UP * band, YELLOW)
		for axis in [Basis.IDENTITY, Basis(Vector3.UP, PI / 2)]:
			rocket.call(Models.box(Vector3(1.46, 1.7, 0.12)), Vector3.DOWN * 4.1, DOOR, axis)
		_owner = self
	var mast := BATTERY + Vector3(-10, 0, -6)
	_box(Vector3(5, 3, 5), mast + Vector3.UP * 1.5, OLIVE)
	_add(_cylinder(0.38, 0.68, 8, 12), Transform3D(Basis(), mast + Vector3.UP * 7), STEEL, METAL)
	_battery_radar = _joint(self, "BatteryRadar", mast + Vector3.UP * 11)
	_owner = _battery_radar
	_box(Vector3(7, 3.6, 0.6), Vector3.ZERO, OLIVE)
	for i in 8:
		_box(Vector3(0.75, 3, 0.75), Vector3(i * 0.84 - 2.94, 0, 0), DARK)
	_light(Vector3(0, 2, 0), RED_LIGHT, 0.46)
	_owner = self
	for x in [-9, 9]:
		_sandbags(BATTERY + Vector3(x, 0, 4), PI / 2, 6)


func _sandbags(at: Vector3, yaw: float, count: int) -> void:
	var put := _placer(at, yaw)
	var bag := SphereMesh.new()
	bag.radial_segments = 8
	bag.rings = 4
	for row in 3:
		for i in count - row % 2:
			var x := (i - (count - row % 2 - 1) * 0.5) * 1.8
			put.call(bag, Vector3(x, 0.36 + row * 0.58, 0), Color("958562").darkened(0.06 * ((i + row) % 3)),
				Basis.from_scale(Vector3(2.25, 0.86, 1.38)))


func _checkpoint() -> void:
	var post := Vector3(-93, 0, 110)
	_block(post, Vector2(17, 16))
	var put := _placer(post, 0)
	put.call(Models.box(Vector3(12, 3.1, 8)), Vector3(0, 1.55, 0), CONCRETE)
	put.call(Models.box(Vector3(11, 1, 7)), Vector3(0, 3.6, 0), DARK)
	put.call(Models.box(Vector3(13, 1, 9)), Vector3(0, 4.6, 0), OLIVE)
	for x in [-5.5, 0, 5.5]:
		put.call(Models.box(Vector3(1, 1, 8)), Vector3(x, 3.6, 0), CONCRETE)
	_sandbags(post + Vector3(0, 0, 5), 0, 7)
	_sandbags(post + Vector3(6.7, 0, -1), PI / 2, 5)
	# Direkler arasına sarkan, aralıklı kamuflaj ağı.
	for x in [-7, 7]:
		for z in [-6, 6]:
			put.call(_cylinder(0.12, 0.16, 7, 8), Vector3(x, 3.5, z), DARK)
	var colors := [OLIVE, Color("555437"), Color("363e25"), Color("82764e")]
	for i in 14:
		var x := i - 6.5
		var y := 5.5 + 1.5 * x * x / 49.0
		var slope := Basis(Vector3.BACK, atan(3 * x / 49.0))
		put.call(Models.box(Vector3(0.09, 0.1, 12.4)), Vector3(x, y, 0), DARK)
		for j in 12:
			var key := hash(Vector2i(i, j)) >> 12
			put.call(Models.box(Vector3(1.12, 0.08, 0.09)), Vector3(x, y, j - 5.5), DARK, slope)
			if key % 7 != 0:
				put.call(Models.box(Vector3(1.02, 0.1, 0.94)), Vector3(x, y + 0.04, j - 5.5), colors[key % 4], slope)
	var gate := Vector3(GATE_X, 0, FENCE_SOUTH)
	_block(gate, Vector2(13, 3))
	_box(Vector3(11, 0.35, 25), gate + Vector3(0, 0.15, -5), SHOULDER, GROUND)
	_box(Vector3(8.6, 0.04, 0.62), gate + Vector3(0, 0.35, 2.5), PAINT, GROUND)
	for side in [-1, 1]:
		_box(Vector3(0.24, 0.04, 25), gate + Vector3(side * 4.3, 0.35, -5), YELLOW, GROUND)
		var pole := gate + Vector3(side * 5, 0, 0)
		_box(Vector3(1, 3, 1), pole + Vector3.UP * 1.5, YELLOW)
		_light(pole + Vector3.UP * 3.3, RED_LIGHT, 0.58)
	for i in 12:
		_box(Vector3(0.84, 0.48, 0.38), gate + Vector3((i - 5.5) * 0.83, 2.4, 0), FIRE_RED if i % 2 else PAINT)


## Pistin iki ucu açık kalır; güney çitinde bariyer için boşluk bırakılır.
func _fence() -> void:
	var length := FENCE_SOUTH - FENCE_NORTH
	var middle := (FENCE_NORTH + FENCE_SOUTH) / 2.0
	var open := EDGE + 15.0   # pist ekseninden bu uzaklığa kadar güney kenar açıktır
	var side_posts := roundi(length / 10.0)
	for x in [FENCE_WEST, FENCE_EAST]:
		_block(Vector3(x, 0, middle), Vector2(0.5, length))
		for i in side_posts + 1:
			_box(Vector3(0.5, 3.4, 0.5), Vector3(x, 1.7, FENCE_NORTH + i * length / side_posts), STEEL.darkened(0.35))
		for y in [1.6, 3.0]:
			_box(Vector3(0.2, 0.2, length), Vector3(x, y, middle), STEEL.darkened(0.35))
	for span in [[FENCE_WEST, GATE_X - 5], [GATE_X + 5, -open], [open, FENCE_EAST]]:
		var wide: float = span[1] - span[0]
		_block(Vector3(span[0] + wide / 2.0, 0, FENCE_SOUTH), Vector2(wide, 0.5))
		var posts := maxi(1, roundi(wide / 12.0))
		for i in posts + 1:
			_box(Vector3(0.5, 3.4, 0.5), Vector3(span[0] + i * wide / posts, 1.7, FENCE_SOUTH), STEEL.darkened(0.35))
		_box(Vector3(wide, 0.2, 0.2), Vector3(span[0] + wide / 2.0, 3.0, FENCE_SOUTH), STEEL.darkened(0.35))


# --- Yardımcılar -----------------------------------------------------------------------------------------------

## Yarım elips kemer: x boyunca uzanır, eğrisi y-z düzleminde; önde ve arkada kapak yüzü.
func _arch(base: Vector3, length: float, half_width: float, rise: float, roof: Color, cap: Color) -> void:
	var sides := 18
	var half := length / 2.0
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in sides + 1:
		var angle := PI * i / sides
		var point := Vector3(0, sin(angle) * rise, cos(angle) * half_width)
		var normal := Vector3(0, sin(angle) / rise, cos(angle) / half_width).normalized()
		vertices.append_array(PackedVector3Array([point + Vector3(-half, 0, 0), point + Vector3(half, 0, 0)]))
		normals.append_array(PackedVector3Array([normal, normal]))
	for i in sides:
		var a := i * 2
		indices.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	_append(vertices, normals, indices, Transform3D(Basis(), base), roof, METAL)
	for front in [true, false]:
		var x := -half if front else half
		var face := PackedVector3Array([Vector3(x, 0, 0)])
		var facing := PackedVector3Array([Vector3(-1 if front else 1, 0, 0)])
		var fan := PackedInt32Array()
		for i in sides + 1:
			var angle := PI * i / sides
			face.append(Vector3(x, sin(angle) * rise, cos(angle) * half_width))
			facing.append(facing[0])
		for i in sides:
			fan.append_array(PackedInt32Array([0, i + 2, i + 1] if front else [0, i + 1, i + 2]))
		_append(face, facing, fan, Transform3D(Basis(), base), cap, MATTE)


## Çatıya yatırılmış yazı: uzun metin (dile göre) çatının parapet içine sığacak kadar küçülür. width: en fazla uzunluk.
func _roof_lettering(text: String, center: Vector3, right: Vector3, up: Vector3, height: float, width: float, color: Color) -> void:
	var wide := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x * height / (128.0 * 0.72)
	Kit.lettering(self, text, center, right, up, height * minf(1.0, width / maxf(wide, 0.01)), color)


## Yüksek bir yapının ya da aracın yer izini kaydeder (dönük dikdörtgenin eksen hizalı sınırı).
func _block(center: Vector3, size: Vector2, yaw := 0.0) -> void:
	var c := absf(cos(yaw))
	var s := absf(sin(yaw))
	var extent := Vector2(size.x * c + size.y * s, size.x * s + size.y * c)
	obstacles.append(Rect2(Vector2(center.x, center.z) - extent / 2.0, extent))


## Işık: gölgesiz, kendinden parlak kutu.
func _light(at: Vector3, color: Color, size := 0.9, shape := Vector3.ZERO) -> void:
	if _owner == self and shape.z < 1.5:
		_halo_points.append(at)
		var tint := color.srgb_to_linear()
		tint.a = size * 6.5
		_halo_colors.append(tint)
	var extent := shape if shape != Vector3.ZERO else Vector3(size, size * 0.75, size)
	_add(Models.box(extent), Transform3D(Basis(), at), color, GLOW)


func _build_halos() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = _halo_points.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, _halo_points[i]))
		batch.set_instance_custom_data(i, _halo_colors[i])
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view3d/airfield_halo.gdshader")
	_halos.multimesh = batch
	_halos.material_override = material
	_halos.extra_cull_margin = 8.0
	_halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halos.visible = false
	add_child(_halos)


## Zeminde kalan ışık izi. Tüm izler aynı ağda çizilir.
func _pool(at: Vector3, span: Vector2, color: Color) -> void:
	_spill_poses.append(Transform3D(Basis.from_scale(Vector3(span.x, 1.0, span.y)), at))
	_spill_colors.append(color.srgb_to_linear())


func _build_spill() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = plane
	batch.instance_count = _spill_poses.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i, _spill_poses[i])
		batch.set_instance_custom_data(i, _spill_colors[i])
	_spill_material.shader = preload("res://scripts/view3d/airfield_spill.gdshader")
	_spill.multimesh = batch
	_spill.material_override = _spill_material
	_spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spill.visibility_range_end = 1100
	_spill.visible = false
	add_child(_spill)
	_spill_poses.clear()
	_spill_colors.clear()


func _post_light(at: Vector3, color: Color, size := 0.8) -> void:
	_pool(at + Vector3.UP * 0.82, Vector2(7, 10) * size, color)
	_box(Vector3(0.2, 0.6, 0.2), at + Vector3(0, 0.4, 0), STEEL.darkened(0.3), SHINY)
	_light(at + Vector3(0, 0.9, 0), color, size)


## Pist boyası: size.x genişlik, size.y uzunluk (z boyunca).
func _paint(size: Vector2, at: Vector3) -> void:
	_box(Vector3(size.x, 0.1, size.y), Vector3(at.x, 0.76, at.z), PAINT, GROUND)


## Kodla sabit, tekrarlanabilir 0..1 değer (rastgelelik değil; görüntü çeşitliliği için).
static func _hash(i: int, salt: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(salt) * 78.233) * 43758.5453, 1.0)


func _box(size: Vector3, at: Vector3, color: Color, kind := MATTE) -> void:
	_add(Models.box(size), Transform3D(Basis(), at), color, kind)


func _cylinder(top: float, bottom: float, height: float, sides: int) -> CylinderMesh:
	var mesh := Models.cylinder(top, bottom, height, sides)
	mesh.rings = 0
	return mesh


func _add(mesh: PrimitiveMesh, at: Transform3D, color: Color, kind := MATTE) -> void:
	var arrays := mesh.get_mesh_arrays()
	_append(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], at, color, kind)


func _append(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, at: Transform3D,
		color: Color, kind: Array) -> void:
	var key := "%d %s" % [_owner.get_instance_id(), str(kind)]
	if not _batches.has(key):
		var fresh := Batch.new()
		fresh.owner = _owner
		fresh.kind = kind
		_batches[key] = fresh
	var batch: Batch = _batches[key]
	var start := batch.vertices.size()
	var turn := at.basis.inverse().transposed()
	for vertex in vertices:
		batch.vertices.append(at * vertex)
	for normal in normals:
		batch.normals.append((turn * normal).normalized())
	var tint := PackedColorArray()
	tint.resize(vertices.size())
	tint.fill(color)
	batch.colors.append_array(tint)
	if indices.is_empty():
		for i in vertices.size():
			batch.indices.append(start + i)
	else:
		for index in indices:
			batch.indices.append(start + index)


func _commit() -> void:
	_window_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_window_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_window_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_window_glow.albedo_color = Color("ffd29a", 0.42)
	_lenses.shader = preload("res://scripts/view3d/airfield_lights.gdshader")
	for batch: Batch in _batches.values():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = batch.vertices
		arrays[Mesh.ARRAY_NORMAL] = batch.normals
		arrays[Mesh.ARRAY_COLOR] = batch.colors
		arrays[Mesh.ARRAY_INDEX] = batch.indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		if bool(batch.kind[2]):
			instance.material_override = _lenses
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var material := Models.material(Color.WHITE, float(batch.kind[0]), float(batch.kind[1]))
			if batch.kind == GROUND and batch.owner == self:
				_pavement = material
			if batch.kind == PANE and batch.owner == self:
				_windows.append(instance)
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
			instance.material_override = material
		batch.owner.add_child(instance)
	_batches.clear()
