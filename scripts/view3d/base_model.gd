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

## Pist genişliği: en geniş uçak (HASANDAĞ, ~100 birim kanat açıklığı; önce AKSUNGUR 61) pistin üstüne sığar (1.9,
## kullanıcı isteği; 2.0 HASANDAĞ ile 64'ten 110'a).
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
## açıktır ve en büyük uçağı (HASANDAĞ) alır; 1 küçük ve kapalıdır.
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
	_fire_truck(Vector3(-EDGE - 12.0, 0, -84), -PI / 2.0)
	_tug(Vector3(EDGE + 33.0, 0, -143), PI / 2.0)
	_munition_cart(Vector3(EDGE + 19.0, 0, -120), 0.0)
	_munition_cart(Vector3(EDGE + 22.8, 0, -120), 0.0)
	_fence()
	_commit()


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
	_radar = nodes["RadarHead"]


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
	for i in 26:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * (2.2 + 2.6 * _hash(i, 2))
		var z := near - 36.0 - 85.0 * _hash(i, 3)
		var streak := Vector3(0.5 + 1.0 * _hash(i, 4), 0.03, 12.0 + 30.0 * _hash(i, 5))
		_box(streak, Vector3(x, 0.735, z), ASPHALT.lerp(RUBBER, 0.2 + 0.4 * _hash(i, 6)), GROUND)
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
			_post_light(Vector3(side * (RUNWAY_WIDTH / 2.0 + 1.5), 0, z), EDGE_LIGHT)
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
## Açık hangarın içi aydınlık; kapalı olanların kapı kanatları görünür. Kapı önünde sarı-siyah tehlike şeridi.
func _hangar(at: Vector3, number: int, size: Vector3, rise: float, open: bool) -> void:
	var front := -size.x / 2.0
	var half := size.z / 2.0
	var height := size.y
	var door := size.z - 6.0
	if not _modelled:
		_hangar_shell(at, size, rise, open)
	if open:
		_box(Vector3(size.x - 1.2, 0.04, size.z - 1.2), at + Vector3(0, 0.62, 0), FLOOR, GROUND)
		_box(Vector3(size.x - 1.2, 0.04, 0.4), at + Vector3(0, 0.65, 0), YELLOW, GROUND)
		_box(Vector3(size.x - 0.6, 0.3, size.z - 0.6), at + Vector3(0, height, 0), ROOF.darkened(0.3))   # iç tavan
		for k in 5:
			_light(at + Vector3(0, height - 0.3, (k - 2) * half * 0.35), LAMP, 0.4, Vector3(size.x * 0.75, 0.2, 0.7))
		for s in [-1.0, 1.0]:
			var lamp := OmniLight3D.new()   # içeriyi aydınlatan tavan ışığı (gölgesiz)
			lamp.name = "HangarLight"
			lamp.position = at + Vector3(2, height - 2.0, s * half * 0.5)
			lamp.light_color = LAMP
			lamp.light_energy = 4.0
			lamp.omni_range = half * 0.75
			add_child(lamp, true)
		var back := -front - 1.4
		for z in [-half + 3.0, -half + 5.0]:   # tezgâh ve takım dolapları (kanat ucunun dışında)
			_box(Vector3(1.6, 1.0, 1.8), at + Vector3(back, 1.1, z), STEEL.darkened(0.2), SHINY)
		for z in [half - 5.6, half - 4.2, half - 2.8]:
			_box(Vector3(0.9, 2.2, 1.2), at + Vector3(back + 0.4, 1.7, z), RED)
	else:
		_block(at, Vector2(size.x + 1.0, size.z + 1.0))
	for k in int(door / 1.25):   # kapı önü sarı-siyah tehlike şeridi
		_box(Vector3(1.0, 0.05, 1.25), at + Vector3(front - 0.6, 0.64, -door / 2.0 + (k + 0.5) * 1.25), YELLOW if k % 2 == 0 else DARK,
			GROUND)
	Kit.lettering(self, Texts.t("airbase.hangar", [number]), at + Vector3(front - 0.45, height + rise * 0.4, 0), Vector3(0, 0, 1),
		Vector3.UP, clampf(size.z / 13.0, 2.0, 3.6), PAINT)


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
	_block(at, Vector2(4.4, 1.0))
	if not _modelled:
		_add(_cylinder(0.3, 0.5, 22.0, 8), Transform3D(Basis(), at + Vector3(0, 11, 0)), STEEL, SHINY)
		_box(Vector3(4.4, 0.4, 0.4), at + Vector3(0, 22.0, 0), STEEL.darkened(0.2), SHINY)
	for x in [-1.6, -0.55, 0.55, 1.6]:
		_light(at + Vector3(x, 21.5, 0), LAMP, 0.8, Vector3(0.9, 0.5, 0.9))


## Çit köşesindeki gözetleme kulesi.
func _watchtower(at: Vector3) -> void:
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

func _truck(at: Vector3, yaw: float) -> void:
	_block(at, Vector2(4.6, 11), yaw)
	var put := _placer(at, yaw)
	put.call(Models.box(Vector3(4.4, 1.2, 11)), Vector3(0, 1.8, 0), OLIVE)
	put.call(Models.box(Vector3(4.4, 2.8, 3)), Vector3(0, 3.4, -3.8), OLIVE.lightened(0.1))
	put.call(Models.box(Vector3(4.5, 1.0, 1.8)), Vector3(0, 4.0, -4.5), GLASS)
	put.call(_cylinder(1.9, 1.9, 6.4, 12), Vector3(0, 3.9, 1.6), STEEL.darkened(0.2), Basis(Vector3.RIGHT, PI / 2.0))
	_wheels(put, [-3.6, 1.6, 4.2], 2.3)


func _fire_truck(at: Vector3, yaw: float) -> void:
	_block(at + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.4), Vector2(4.7, 11.6), yaw)
	var put := _placer(at, yaw)
	put.call(Models.box(Vector3(4.6, 3.2, 11)), Vector3(0, 2.8, 0.4), FIRE_RED)
	put.call(Models.box(Vector3(4.6, 1.2, 1.6)), Vector3(0, 3.6, -5.0), GLASS)
	put.call(Models.box(Vector3(4.7, 0.5, 9.0)), Vector3(0, 2.0, 0.8), PAINT)   # yan şerit
	put.call(Models.box(Vector3(1.0, 0.4, 8.0)), Vector3(0, 4.6, 1.2), STEEL)   # merdiven
	put.call(_cylinder(0.35, 0.35, 2.6, 8), Vector3(0, 4.7, -2.4), STEEL, Basis(Vector3.RIGHT, PI / 2.0))   # su topu
	_wheels(put, [-3.4, 2.2, 4.2], 2.35)
	_add(Models.box(Vector3(1.4, 0.4, 0.6)), Transform3D(Basis(Vector3.UP, yaw), at + Basis(Vector3.UP, yaw) * Vector3(-0.8, 4.6, -4.6)),
		RED_LIGHT, GLOW)
	_add(Models.box(Vector3(1.4, 0.4, 0.6)), Transform3D(Basis(Vector3.UP, yaw), at + Basis(Vector3.UP, yaw) * Vector3(0.8, 4.6, -4.6)),
		BLUE_LIGHT, GLOW)


## Uçak çekici.
func _tug(at: Vector3, yaw: float) -> void:
	_block(at, Vector2(3.4, 8.4), yaw)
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


## Pistin iki ucu açık kalır; çit yalnızca yanlarda ve geride.
func _fence() -> void:
	var length := FENCE_SOUTH - FENCE_NORTH
	var middle := (FENCE_NORTH + FENCE_SOUTH) / 2.0
	var open := EDGE + 15.0   # pist ekseninden bu uzaklığa kadar güney kenar açıktır
	_block(Vector3((FENCE_WEST - open) / 2.0, 0, FENCE_SOUTH), Vector2(-open - FENCE_WEST, 0.5))
	_block(Vector3((FENCE_EAST + open) / 2.0, 0, FENCE_SOUTH), Vector2(FENCE_EAST - open, 0.5))
	var side_posts := roundi(length / 10.0)
	for x in [FENCE_WEST, FENCE_EAST]:
		_block(Vector3(x, 0, middle), Vector2(0.5, length))
		for i in side_posts + 1:
			_box(Vector3(0.5, 3.4, 0.5), Vector3(x, 1.7, FENCE_NORTH + i * length / side_posts), STEEL.darkened(0.35))
		for y in [1.6, 3.0]:
			_box(Vector3(0.2, 0.2, length), Vector3(x, y, middle), STEEL.darkened(0.35))
	for span in [[FENCE_WEST, -open], [open, FENCE_EAST]]:
		var wide: float = span[1] - span[0]
		var posts := roundi(wide / 12.0)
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
	var extent := shape if shape != Vector3.ZERO else Vector3(size, size * 0.75, size)
	_add(Models.box(extent), Transform3D(Basis(), at), color, GLOW)


## Yere oturan kısa ayaklı ışık.
func _post_light(at: Vector3, color: Color, size := 0.8) -> void:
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
	for batch: Batch in _batches.values():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = batch.vertices
		arrays[Mesh.ARRAY_NORMAL] = batch.normals
		arrays[Mesh.ARRAY_COLOR] = batch.colors
		arrays[Mesh.ARRAY_INDEX] = batch.indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := Models.material(Color.WHITE, float(batch.kind[0]), float(batch.kind[1]))
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = material
		if bool(batch.kind[2]):
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.owner.add_child(instance)
	_batches.clear()
