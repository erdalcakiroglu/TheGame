extends SceneTree
const Terrain := preload("res://scripts/view3d/terrain_model.gd")
const Builder := preload("res://scripts/view3d/terrain_builder.gd")
const River := preload("res://scripts/view3d/river_view.gd")
const Settings := preload("res://scripts/view3d/view_settings.gd")


func _init() -> void:
	var model := Terrain.new()
	model.layout = Terrain.MapLayout.new()
	model.size = 16
	model.heights.resize(256)
	model.heights.fill(12.0)
	model.coast.resize(256)
	model.coast.fill(120.0)
	var plain := Builder._maps(model, 37)
	model.river_influence.resize(256)
	model.river_influence[0] = 255
	var river := Builder._maps(model, 37)
	var ok := plain[0].get_data() == river[0].get_data()
	ok = ok and plain[1].get_data() != river[1].get_data()
	ok = ok and plain[2].get_pixel(0, 0).v > river[2].get_pixel(0, 0).v
	ok = ok and plain[2].get_pixel(8, 8) == river[2].get_pixel(8, 8)
	model.heights.fill(0.2)
	model.coast.fill(1.0)
	var wet := Builder._maps(model, 37)
	model.heights.fill(3.0)
	var dry := Builder._maps(model, 37)
	ok = ok and wet[2].get_pixel(8, 8).v < dry[2].get_pixel(8, 8).v
	model.free_layout()
	ok = ok and model.river_influence.is_empty()
	ok = ok and _check_mouths()
	print("Vadi ve sahil kontrolü ", ok)
	quit(0 if ok else 1)


func _check_mouths() -> bool:
	var settings := Settings.read()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json")).maps[0]
	var model := Terrain.new()
	model.build(data, settings)
	var checked := 0
	for river in model.rivers:
		var mouth: int = river.mouth
		if mouth >= river.path.size():
			continue
		if River.water_level(settings.river, river, mouth) >= 0.0:
			return false
		for i in range(maxi(0, mouth - 8), mouth):
			var level := River.water_level(settings.river, river, i)
			if model.get_height(river.path[i]) >= maxf(0.0, level):
				push_error("Nehir ağzında açıkta kalan yatak %s" % river.path[i])
				return false
		checked += 1
	print("Denize bağlanan nehir sayısı ", checked)
	return checked > 0
