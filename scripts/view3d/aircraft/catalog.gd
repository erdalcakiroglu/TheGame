extends RefCounted
## Uçak kimliği → 3D görünüm.

const BUILDERS := {
	"uav_01": preload("res://scripts/view3d/aircraft/tb2.gd"),
	"uav_scout": preload("res://scripts/view3d/aircraft/anka.gd"),
	"uav_heavy": preload("res://scripts/view3d/aircraft/akinci.gd"),
	"uav_anka3": preload("res://scripts/view3d/aircraft/anka3.gd"),
	"uav_kizilelma": preload("res://scripts/view3d/aircraft/kizilelma.gd"),
	"uav_aksungur": preload("res://scripts/view3d/aircraft/aksungur.gd"),
	"uav_agri": preload("res://scripts/view3d/aircraft/agri.gd"),
	"uav_aladag": preload("res://scripts/view3d/aircraft/aladag.gd"),
	"uav_hasandag": preload("res://scripts/view3d/aircraft/hasandag.gd"),
	"uav_honaz": preload("res://scripts/view3d/aircraft/honaz.gd"),
}
## Rampadan kalkıp paraşütle inen uçaklar (KURALLAR §70): görünümü `recovery_parts()` donanımını da kurar.
const RECOVERY := ["uav_honaz"]


## title: uçağın üzerine yazılacak ad.
static func build(aircraft_id: String, title: String) -> Node3D:
	return BUILDERS[aircraft_id].build(title.to_upper())


## Kalkış ve iniş donanımı: launcher, parachute, airbags, laid_canopy düğümleri ve seat_height, seat_pitch_deg,
## airbag_depth (metre). Pistten kalkan uçakta boştur.
static func recovery_parts(aircraft_id: String) -> Dictionary:
	return BUILDERS[aircraft_id].recovery_parts() if RECOVERY.has(aircraft_id) else {}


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
