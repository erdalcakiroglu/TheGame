extends RefCounted
## Uçak kimliği → 3D görünüm.

## Editör kataloğu ayrıştırırken model betiklerini de çözmek zorunda kalmasın.
const BUILDERS := {
	"uav_tb2": "res://scripts/view3d/aircraft/tb2.gd",
	"uav_anka": "res://scripts/view3d/aircraft/anka.gd",
	"uav_akinci": "res://scripts/view3d/aircraft/akinci.gd",
	"uav_anka3": "res://scripts/view3d/aircraft/anka3.gd",
	"uav_kizilelma": "res://scripts/view3d/aircraft/kizilelma.gd",
	"uav_aksungur": "res://scripts/view3d/aircraft/aksungur.gd",
	"uav_mq9b": "res://scripts/view3d/aircraft/mq9b.gd",
	"uav_wing_loong2": "res://scripts/view3d/aircraft/wing_loong2.gd",
	"uav_global_hawk": "res://scripts/view3d/aircraft/global_hawk.gd",
	"uav_valkyrie": "res://scripts/view3d/aircraft/valkyrie.gd",
}
## Rampadan kalkıp paraşütle inen uçaklar (KURALLAR §70): görünümü `recovery_parts()` donanımını da kurar.
const RECOVERY := ["uav_valkyrie"]

static var _loaded: Dictionary[String, Script] = {}


static func _builder(aircraft_id: String) -> Script:
	if not _loaded.has(aircraft_id):
		_loaded[aircraft_id] = load(BUILDERS[aircraft_id])
	return _loaded[aircraft_id]


## title: uçağın üzerine yazılacak ad.
static func build(aircraft_id: String, title: String) -> Node3D:
	return _builder(aircraft_id).build(title.to_upper())


## Kalkış ve iniş donanımı: launcher, parachute, airbags, laid_canopy düğümleri ve seat_height, seat_pitch_deg,
## airbag_depth (metre). Pistten kalkan uçakta boştur.
static func recovery_parts(aircraft_id: String) -> Dictionary:
	return _builder(aircraft_id).recovery_parts() if RECOVERY.has(aircraft_id) else {}


## Hangar ve önizleme görünümü: rampalı uçak römorkunun üstünde, burnu kalkık durur (zemin y = 0'da,
## "ground_height" 0); diğerleri `build` ile aynıdır.
static func build_display(aircraft_id: String, title: String) -> Node3D:
	var body := build(aircraft_id, title)
	var parts := recovery_parts(aircraft_id)
	if parts.is_empty():
		return body
	var root := Node3D.new()
	root.set_meta("ground_height", 0.0)
	root.add_child(parts["launcher"])
	body.position = Vector3(0, float(parts["seat_height"]), 0)
	body.rotation.x = deg_to_rad(float(parts["seat_pitch_deg"]))
	root.add_child(body)
	for key in ["parachute", "airbags", "laid_canopy"]:
		(parts[key] as Node).free()
	return root
