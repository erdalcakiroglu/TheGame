extends RefCounted
## Uçak kimliği → 3D görünüm.

const BUILDERS := {
	"uav_01": preload("res://scripts/proto3d/aircraft/tb2.gd"),
	"uav_scout": preload("res://scripts/proto3d/aircraft/anka.gd"),
	"uav_heavy": preload("res://scripts/proto3d/aircraft/akinci.gd"),
	"uav_anka3": preload("res://scripts/proto3d/aircraft/anka3.gd"),
	"uav_kizilelma": preload("res://scripts/proto3d/aircraft/kizilelma.gd"),
}


static func build(aircraft_id: String) -> Node3D:
	return BUILDERS[aircraft_id].build()
