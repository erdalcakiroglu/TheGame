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


## title: uçağın üzerine yazılacak ad.
static func build(aircraft_id: String, title: String) -> Node3D:
	return BUILDERS[aircraft_id].build(title.to_upper())
