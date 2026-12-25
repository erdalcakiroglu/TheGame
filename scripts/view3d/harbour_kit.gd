extends RefCounted
## Liman ayrıntıları (KURALLAR §195): giriş kapısı, beton bariyer, şamandıra, boru hattı, haberleşme direği, jeneratör,
## hizmet botu ve liman ağzı bariyeri. Kodla çizilir, yalnız görüntüdür. Her tür renk başına tek yüzeyli tek ağda
## birleşir ve paylaşılır (çizim çağrısı az kalsın). Ölçüler metre; `SCALE` ile oyun birimine çevrilir.
const Models := preload("res://scripts/view3d/models.gd")

## tür → model metresi başına oyun birimi: ana üssün süs ölçeği 2,5; direk ve yüzer bariyer daha küçük tutulur.
const SCALE := {
	"gate": 2.5, "barrier": 2.5, "pipes": 2.5, "mast": 1.5, "generator": 2.5,
	"buoy_red": 2.5, "buoy_green": 2.5, "boat": 2.5, "boom": 1.2,
	"drydock": 2.5, "slipway": 2.5, "bunker": 2.5, "flag": 2.5,
}
## Deniz yüzeyinde duranlar (zemine değil suya oturur).
const FLOATING := ["buoy_red", "buoy_green", "boat", "boom", "drydock", "slipway"]
## Çevresinde bitki ve kaya dikilmeyen iri parçalar: tür → yarıçap (oyun birimi).
const CLEAR := {"bunker": 22.0, "slipway": 30.0}
## Gece ışığı: tür → [yükseklik (m), renk, boyut].
const LAMPS := {
	"buoy_red": [3.6, Color("ff5040"), 1.6], "buoy_green": [3.6, Color("60ff80"), 1.6],
	"mast": [31.0, Color("ff4030"), 2.2], "gate": [3.4, Color("ffd9a0"), 2.6], "boat": [4.6, Color("eef4ff"), 1.2],
	"drydock": [15.0, Color("ffd9a0"), 4.0], "bunker": [4.2, Color("ffd9a0"), 1.6],
}

const CONCRETE := Color("a8a59c")
const DARK := Color("2b2d30")
const STEEL := Color("7b8085")
const RED := Color("b8281e")
const WHITE := Color("e6e6e2")
const GREEN := Color("2f7d45")
const OLIVE := Color("5c6248")
const NAVY := Color("5f6b74")
const ORANGE := Color("d9661a")
const YELLOW := Color("d1a81a")
const EARTH := Color("5d6a3e")
const PRIMER := Color("8a3a2c")
const HULL := Color("6f777d")
const FLAG := Color("23406b")

static var _meshes := {}
static var _materials := {}


static func has(kind: String) -> bool:
	return SCALE.has(kind)


## Parça düğümü (yerel ölçek uygulanmış); tabanı y = 0.
static func build(kind: String) -> Node3D:
	if not _meshes.has(kind):
		_meshes[kind] = commit(_parts(kind))
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Model"
	body.mesh = _meshes[kind]
	body.scale = Vector3.ONE * float(SCALE[kind])
	node.add_child(body)
	return node


## Gece ışığının yeri (düğüm yereli, oyun birimi), rengi ve boyutu; ışığı olmayan türde boş.
static func lamp(kind: String) -> Array:
	if not LAMPS.has(kind):
		return []
	var spec: Array = LAMPS[kind]
	return [Vector3(0, float(spec[0]) * float(SCALE[kind]), 0), spec[1], spec[2]]


## Birleştirme: `tools` renk → SurfaceTool. Ağ `at` noktasına, `turn` (radyan, YXZ) dönüşüyle eklenir.
static func add(tools: Dictionary, color: Color, mesh: Mesh, at: Vector3, turn := Vector3.ZERO) -> void:
	if not tools.has(color):
		tools[color] = SurfaceTool.new()
	(tools[color] as SurfaceTool).append_from(mesh, 0, Transform3D(Basis.from_euler(turn), at))


static func commit(tools: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for color: Color in tools:
		var surface: ArrayMesh = (tools[color] as SurfaceTool).commit()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface.surface_get_arrays(0))
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(color))
	return mesh


static func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		_materials[color] = Models.material(color, 0.75, 0.1)
	return _materials[color]


static func _parts(kind: String) -> Dictionary:
	var t := {}
	match kind:
		"gate":
			_gate(t)
		"barrier":
			for i in 6:   # beton blok sırası (16 m)
				_jersey(t, Vector3(-6.75 + i * 2.7, 0, 0))
		"buoy_red":
			_buoy(t, RED)
		"buoy_green":
			_buoy(t, GREEN)
		"pipes":
			_pipes(t)
		"mast":
			_mast(t)
		"generator":
			_generator(t)
		"boat":
			_boat(t)
		"drydock":
			_drydock(t)
		"slipway":
			_slipway(t)
		"bunker":
			_bunker(t)
		"flag":
			add(t, CONCRETE, Models.box(Vector3(1.2, 0.4, 1.2)), Vector3(0, 0.2, 0))
			add(t, WHITE, Models.cylinder(0.07, 0.1, 12.0, 8), Vector3(0, 6.0, 0))
			add(t, FLAG, Models.box(Vector3(3.2, 1.9, 0.05)), Vector3(1.7, 10.9, 0))
			add(t, WHITE, Models.box(Vector3(3.2, 0.35, 0.06)), Vector3(1.7, 10.9, 0))
		"boom":
			for i in 13:   # yüzer bariyer: 60 m, turuncu şamandıralar ve aralarında halat
				add(t, ORANGE, Models.cylinder(1.8, 1.8, 1.6, 10), Vector3(-30.0 + i * 5.0, 0.3, 0))
			add(t, DARK, Models.box(Vector3(60.0, 0.4, 0.4)), Vector3(0, 0.5, 0))
	return t


## Yüzer havuz: 60 m; U kesitli ponton, iki yan duvar, duvar üstünde vinçler ve içinde bakımdaki gemi gövdesi
## (alt yarısı astar boyalı, çevresinde iskele). Uzun eksen z.
static func _drydock(t: Dictionary) -> void:
	add(t, DARK, Models.box(Vector3(18.0, 1.6, 60.0)), Vector3(0, 0.0, 0))
	for side in [-1.0, 1.0]:
		add(t, STEEL, Models.box(Vector3(2.4, 8.0, 56.0)), Vector3(side * 7.8, 4.8, 0))
		add(t, YELLOW, Models.box(Vector3(2.5, 0.25, 56.0)), Vector3(side * 7.8, 8.9, 0))
		add(t, DARK, Models.box(Vector3(2.44, 1.0, 56.04)), Vector3(side * 7.8, 1.4, 0))
		for i in 2:   # duvar üstü vinç: kule ve denize paralel bom
			var z := -14.0 + i * 28.0
			add(t, YELLOW, Models.box(Vector3(1.6, 3.6, 1.6)), Vector3(side * 7.8, 10.8, z))
			add(t, YELLOW, Models.box(Vector3(0.5, 0.5, 9.0)), Vector3(side * 7.8, 12.9, z + 3.0))
		for i in 6:   # duvar içi iskele direkleri
			add(t, DARK, Models.cylinder(0.08, 0.08, 6.0, 6), Vector3(side * 5.6, 4.0, -22.5 + i * 9.0))
		add(t, DARK, Models.box(Vector3(0.6, 0.12, 46.0)), Vector3(side * 5.6, 5.2, 0))
	# Bakımdaki gemi: omurga takozları, astarlı karina, gri borda, köprü üstü ve direk.
	for i in 9:
		add(t, YELLOW, Models.box(Vector3(2.0, 0.6, 1.0)), Vector3(0, 1.1, -20.0 + i * 5.0))
	add(t, PRIMER, Models.box(Vector3(6.4, 2.4, 40.0)), Vector3(0, 2.6, 1.0))
	add(t, HULL, Models.box(Vector3(6.6, 2.2, 40.0)), Vector3(0, 4.9, 1.0))
	add(t, PRIMER, Models.cylinder(0.0, 3.2, 8.0, 4), Vector3(0, 2.6, -23.0), Vector3(-PI / 2.0, PI / 4.0, 0))
	add(t, HULL, Models.cylinder(0.0, 3.3, 8.0, 4), Vector3(0, 4.9, -23.0), Vector3(-PI / 2.0, PI / 4.0, 0))
	add(t, HULL, Models.box(Vector3(5.0, 2.6, 10.0)), Vector3(0, 7.3, -2.0))
	add(t, DARK, Models.box(Vector3(5.05, 0.6, 3.0)), Vector3(0, 7.9, -5.6))
	add(t, HULL, Models.box(Vector3(3.2, 1.8, 5.0)), Vector3(0, 9.5, -2.0))
	add(t, STEEL, Models.cylinder(0.12, 0.25, 5.0, 6), Vector3(0, 12.9, -1.0))
	add(t, HULL, Models.cylinder(0.9, 1.1, 2.4, 8), Vector3(0, 8.0, 6.0))
	add(t, PRIMER, Models.box(Vector3(2.4, 1.2, 3.0)), Vector3(1.2, 4.8, 12.0))   # borda yaması


## Kızak ve tekne barınağı: denize inen eğimli beton rampa (uç -z), raylar, kızak arabasında bot ve karada açık sundurma.
static func _slipway(t: Dictionary) -> void:
	var tilt := Vector3(deg_to_rad(-7.0), 0, 0)
	add(t, CONCRETE, Models.box(Vector3(9.0, 0.6, 30.0)), Vector3(0, -0.6, -6.0), tilt)
	for side in [-1.0, 1.0]:
		add(t, DARK, Models.box(Vector3(0.25, 0.2, 30.0)), Vector3(side * 1.6, -0.2, -6.0), tilt)
		for i in 3:   # sundurma direkleri
			add(t, STEEL, Models.box(Vector3(0.4, 5.6, 0.4)), Vector3(side * 5.2, 2.8, 5.0 + i * 5.5))
	add(t, OLIVE, Models.box(Vector3(11.6, 0.3, 13.0)), Vector3(0, 5.75, 10.5))
	add(t, STEEL, Models.box(Vector3(11.6, 1.4, 0.3)), Vector3(0, 5.0, 16.9))
	add(t, CONCRETE, Models.box(Vector3(11.0, 0.3, 14.0)), Vector3(0, 0.95, 10.5))
	# Kızaktaki bot: araba ve gövde, rampaya paralel.
	add(t, YELLOW, Models.box(Vector3(3.6, 0.5, 7.0)), Vector3(0, 0.55, -3.0), tilt)
	add(t, NAVY, Models.box(Vector3(3.2, 1.5, 9.0)), Vector3(0, 1.6, -3.0), tilt)
	add(t, WHITE, Models.box(Vector3(2.4, 1.3, 3.2)), Vector3(0, 2.95, -2.2), tilt)


## Toprak örtülü mühimmat sığınağı: 12 m; yarım silindir toprak örtü, beton alın duvarı ve çelik kapı (ön yüz -z).
static func _bunker(t: Dictionary) -> void:
	add(t, EARTH, Models.cylinder(4.6, 4.6, 12.0, 14), Vector3(0, 0.0, 0.6), Vector3(PI / 2.0, 0, 0))
	add(t, EARTH, Models.cylinder(0.0, 4.6, 3.0, 14), Vector3(0, 0.0, 8.1), Vector3(PI / 2.0, 0, 0))
	add(t, CONCRETE, Models.box(Vector3(9.6, 5.0, 0.6)), Vector3(0, 2.5, -5.6))
	add(t, DARK, Models.box(Vector3(3.6, 3.4, 0.2)), Vector3(0, 1.7, -5.95))
	add(t, STEEL, Models.box(Vector3(0.15, 3.4, 0.25)), Vector3(0, 1.7, -6.0))
	for side in [-1.0, 1.0]:   # kanat duvarları
		add(t, CONCRETE, Models.box(Vector3(0.5, 2.6, 4.0)), Vector3(side * 4.6, 1.3, -7.6))
	add(t, CONCRETE, Models.cylinder(0.3, 0.3, 1.6, 8), Vector3(1.6, 4.9, 2.0))   # havalandırma


static func _jersey(t: Dictionary, at: Vector3) -> void:
	add(t, CONCRETE, Models.box(Vector3(2.4, 0.45, 0.7)), at + Vector3(0, 0.225, 0))
	add(t, CONCRETE, Models.box(Vector3(2.4, 0.5, 0.3)), at + Vector3(0, 0.7, 0))


## Giriş kapısı: yol z ekseni boyunca geçer (8 m açıklık); bariyer kolu, nöbetçi kulübesi ve zikzak beton bloklar.
static func _gate(t: Dictionary) -> void:
	for side in [-1.0, 1.0]:
		add(t, CONCRETE, Models.box(Vector3(1.0, 3.0, 1.0)), Vector3(side * 4.5, 1.5, 0))
		add(t, YELLOW, Models.box(Vector3(1.1, 0.4, 1.1)), Vector3(side * 4.5, 2.4, 0))
	for i in 8:   # kırmızı beyaz kol
		add(t, RED if i % 2 == 0 else WHITE, Models.box(Vector3(1.0, 0.18, 0.18)), Vector3(-3.5 + i, 1.1, 0))
	add(t, DARK, Models.box(Vector3(0.5, 1.2, 0.5)), Vector3(-4.0, 0.6, -0.8))
	# Nöbetçi kulübesi: koyu cam bant ve saçaklı çatı.
	add(t, OLIVE, Models.box(Vector3(3.0, 2.6, 3.0)), Vector3(7.0, 1.3, 0))
	add(t, DARK, Models.box(Vector3(3.06, 0.7, 3.06)), Vector3(7.0, 1.8, 0))
	add(t, STEEL, Models.box(Vector3(3.8, 0.2, 3.8)), Vector3(7.0, 2.7, 0))
	add(t, STEEL, Models.cylinder(0.08, 0.08, 3.4, 6), Vector3(5.2, 1.7, 1.6))
	# Araç yavaşlatan zikzak bloklar.
	_jersey(t, Vector3(-2.0, 0, -7.0))
	_jersey(t, Vector3(2.0, 0, -12.0))
	_jersey(t, Vector3(-2.0, 0, 7.0))


static func _buoy(t: Dictionary, color: Color) -> void:
	add(t, color, Models.cylinder(1.3, 1.5, 1.0, 12), Vector3(0, 0.3, 0))
	add(t, color, Models.cylinder(0.25, 0.9, 2.4, 8), Vector3(0, 2.0, 0))
	add(t, DARK, Models.cylinder(0.35, 0.35, 0.4, 8), Vector3(0, 3.4, 0))


## Boru hattı köprüsü: 16 m; üç boru, beş ayak, ortada vana.
static func _pipes(t: Dictionary) -> void:
	var pipe := Models.cylinder(0.28, 0.28, 16.0, 8)
	var tints := [STEEL, WHITE, STEEL]
	for i in 3:
		add(t, tints[i], pipe, Vector3(-0.8 + i * 0.8, 1.5, 0), Vector3(PI / 2.0, 0, 0))
	for i in 5:
		var z := -7.0 + i * 3.5
		add(t, DARK, Models.box(Vector3(2.8, 0.2, 0.25)), Vector3(0, 1.15, z))
		for side in [-1.0, 1.0]:
			add(t, DARK, Models.box(Vector3(0.2, 1.2, 0.25)), Vector3(side * 1.3, 0.6, z))
	add(t, RED, Models.cylinder(0.45, 0.45, 0.2, 10), Vector3(0, 2.2, 0))
	add(t, DARK, Models.cylinder(0.08, 0.08, 0.5, 6), Vector3(0, 1.95, 0))


## Kafes haberleşme direği: 30 m; dört yüzlü sivrilen gövde, kırmızı beyaz kuşaklar, çanak ve çubuk antenler.
static func _mast(t: Dictionary) -> void:
	for i in 6:
		var low := 1.3 - i * 0.18
		add(t, RED if i % 2 == 0 else WHITE, Models.cylinder(low - 0.18, low, 5.0, 4), Vector3(0, 2.5 + i * 5.0, 0), Vector3(0, PI / 4.0, 0))
	add(t, CONCRETE, Models.box(Vector3(4.0, 0.4, 4.0)), Vector3(0, 0.2, 0))
	add(t, WHITE, Models.cylinder(0.9, 0.9, 0.3, 12), Vector3(0.9, 22.0, 0), Vector3(0, 0, PI / 2.0))
	add(t, WHITE, Models.cylinder(0.7, 0.7, 0.3, 12), Vector3(0, 17.0, 0.9), Vector3(PI / 2.0, 0, 0))
	add(t, DARK, Models.cylinder(0.06, 0.06, 4.0, 6), Vector3(0, 32.0, 0))
	add(t, OLIVE, Models.box(Vector3(2.4, 2.2, 3.0)), Vector3(3.6, 1.1, 0))   # cihaz kulübesi


## Jeneratör sahası: iki konteyner jeneratör, egzoz bacaları ve küçük yakıt tankı.
static func _generator(t: Dictionary) -> void:
	for i in 2:
		var x := -1.7 + i * 3.4
		add(t, OLIVE, Models.box(Vector3(2.6, 2.6, 6.0)), Vector3(x, 1.3, 0))
		add(t, DARK, Models.box(Vector3(2.0, 1.2, 0.1)), Vector3(x, 1.4, -3.02))
		add(t, STEEL, Models.cylinder(0.18, 0.18, 1.4, 8), Vector3(x + 0.7, 3.3, 2.0))
	add(t, STEEL, Models.cylinder(0.9, 0.9, 3.2, 10), Vector3(4.6, 1.1, 0), Vector3(PI / 2.0, 0, 0))
	add(t, DARK, Models.box(Vector3(0.3, 0.6, 2.4)), Vector3(4.6, 0.3, 0))
	add(t, CONCRETE, Models.box(Vector3(9.5, 0.2, 7.5)), Vector3(1.0, 0.1, 0))


## Hizmet / devriye botu: 15 m; sivrilen pruva, kamara, direk ve kıç tarafta usturmaça lastikleri. Pruva -z.
static func _boat(t: Dictionary) -> void:
	add(t, NAVY, Models.box(Vector3(4.0, 1.6, 10.0)), Vector3(0, 0.5, 1.5))
	add(t, NAVY, Models.cylinder(0.0, 2.0, 5.0, 4), Vector3(0, 0.5, -3.5), Vector3(-PI / 2.0, PI / 4.0, 0))
	add(t, DARK, Models.box(Vector3(4.1, 0.3, 10.0)), Vector3(0, 0.0, 1.5))
	add(t, WHITE, Models.box(Vector3(3.0, 1.6, 4.0)), Vector3(0, 2.1, 0.5))
	add(t, DARK, Models.box(Vector3(3.05, 0.6, 4.05)), Vector3(0, 2.4, 0.5))
	add(t, STEEL, Models.box(Vector3(3.4, 0.15, 4.4)), Vector3(0, 2.95, 0.5))
	add(t, STEEL, Models.cylinder(0.06, 0.08, 1.8, 6), Vector3(0, 3.9, 1.0))
	add(t, STEEL, Models.box(Vector3(1.2, 0.5, 1.6)), Vector3(0, 1.55, 4.8))
	for side in [-1.0, 1.0]:
		for i in 3:
			add(t, DARK, Models.cylinder(0.35, 0.35, 0.3, 8), Vector3(side * 2.1, 0.9, -0.5 + i * 2.5), Vector3(0, 0, PI / 2.0))
