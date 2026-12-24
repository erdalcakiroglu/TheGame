extends Node3D
## 3D görsel efektler: uçan mühimmat, patlama, şok halkası, enkaz, yanık izi, isabet, ıska, kıvılcım, toz ve süren duman.
## Yalnızca gösterimdir; oyun durumunu değiştirmez. Gerçek süreyle oynar, oyun duraklatılınca donar.
## Rastgelelik görsel akıştır (oyun zarlarından ayrı).

const Models := preload("res://scripts/view3d/models.gd")
const Kit := preload("res://scripts/view3d/aircraft/kit.gd")

const POWERED_SHAPES := ["missile", "rocket", "som", "pac3", "48n6"]   # motorlu biçimler: alev ve duman izi; ötekiler (MAM, bomba) süzülür
const FLAME_HEIGHT := 23.0   # tam hasarlı kaynağın ana alev boyu (katman birimi)
const STORE_LENGTH := 8.5   # kanat altı biçimi (1 birim boy) uçarken bu boya büyür: uzaktan seçilsin

const SMOKE_INTERVAL := 0.28
const MAX_SCORCHES := 12

## Kamera sarsıntısı için: patlamanın yeri ve gücü (0 … 1).
signal blasted(at: Vector3, power: float)

var ground_height := Callable()   # Vector2 -> zemin yüksekliği; yanık izi ve enkaz için

var run_while_paused := false
var drift := Vector3(4.5, 0, 0)   # dumanın rüzgarla sürüklenme hızı
## Büyütülmüş çizilen hedefte alev, duman ve patlama hedefle orantılı büyür (KURALLAR §178): `view3d.json › effects`.
var fire := {}
var _gain := 1.0   # şu an üretilen parçacıkların boyut çarpanı

var _clock: RefCounted
var _rng := RandomNumberGenerator.new()
var _puffs: Array = []       # {node, age, life, velocity, gravity, from, to, color, kind}
var _munitions: Array = []   # {node, from, to, age, duration, on_arrive, trail}
var _smokes := {}            # anahtar -> {position, level, wait}
var night := false
var _lights: Array = []      # {node, age, life, energy}
var _scorches: Array[Decal] = []
var _scorch_texture: GradientTexture2D
var _soft: GradientTexture2D
var _quad := QuadMesh.new()
var _flame_material := ShaderMaterial.new()
var _plume_material := ShaderMaterial.new()


## Termal sensör görüntüsünde sıcak cisim malzemesi (KURALLAR §66); sahne verir, yoksa mühimmat sıcak çizilmez.
var heat_material: Material


func setup(clock: RefCounted, visual_seed: int) -> void:
	_clock = clock
	_rng.seed = visual_seed
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	_soft = GradientTexture2D.new()
	_soft.gradient = gradient
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(1.0, 0.5)
	_quad.size = Vector2.ONE
	_plume_material.shader = preload("res://scripts/view3d/damage_plume.gdshader")
	_flame_material.shader = _plume_material.shader
	_flame_material.set_shader_parameter("flame", true)
	_flame_material.render_priority = 1
	var burn := Gradient.new()
	burn.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	burn.colors = PackedColorArray([Color(0.015, 0.012, 0.01, 0.92), Color(0.05, 0.04, 0.03, 0.7), Color(0.08, 0.06, 0.04, 0.0)])
	_scorch_texture = GradientTexture2D.new()
	_scorch_texture.gradient = burn
	_scorch_texture.fill = GradientTexture2D.FILL_RADIAL
	_scorch_texture.fill_from = Vector2(0.5, 0.5)
	_scorch_texture.fill_to = Vector2(1.0, 0.5)


## Mühimmat `from`dan `to`ya `duration` saniyede uçar; varınca on_arrive çağrılır.
## `follow` verilirse hareketli hedefe doğru gider (her adımda hedef noktası sorulur).
## game_timed: süre oyun zamanıdır ve `advance_game` ile ilerler. arc: yolun ortasındaki yükselme (birim).
## shape: uçağın attığı mühimmatın kanat altı biçimi (Kit.STORE_SHAPES); boşsa ortak füze (hava savunması füzesi).
func launch(from: Vector3, to: Vector3, duration: float, on_arrive: Callable, follow := Callable(),
		game_timed := false, arc := 0.0, shape := "", bay: Dictionary = {}) -> void:
	var missile := Node3D.new()
	var body := Models.material(Color(0.82, 0.84, 0.86), 0.5, 0.3)
	var powered := shape == "" or POWERED_SHAPES.has(shape)
	if shape == "":
		Models.part(missile, Models.cylinder(0.55, 0.55, 7.0, 10), Vector3.ZERO, body, Vector3(PI / 2.0, 0, 0))
		Models.part(missile, Models.cylinder(0.0, 0.55, 1.8, 10), Vector3(0, 0, -4.4), body, Vector3(-PI / 2.0, 0, 0))
		for angle in [0.0, PI / 2.0]:
			Models.part(missile, Models.box(Vector3(3.0, 0.12, 1.4)), Vector3(0, 0, 2.8), body, Vector3(0, 0, angle))
	elif shape == "pac3":
		_pac3(missile, body)
	elif shape == "48n6":
		_48n6(missile)
	else:
		var model := Node3D.new()
		model.scale = Vector3.ONE * STORE_LENGTH
		missile.add_child(model)
		Kit._store_shape(model, shape, body, Kit.dark())
	if powered:
		var flame := StandardMaterial3D.new()
		flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flame.albedo_color = Color(1.0, 0.7, 0.25)
		Models.part(missile, Models.cylinder(0.45, 0.0, 3.0, 8), Vector3(0, 0, 5.0), flame, Vector3(PI / 2.0, 0, 0))
	missile.set_meta("shape", shape)
	if heat_material != null:   # uçan mühimmat (gövde ve motor alevi) termalde sıcak görünür
		for part in missile.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_overlay = heat_material
	add_child(missile)
	missile.position = from
	# Kapak açılırken katlı mühimmat uçakla taşınır. Ayrılma süresi toplam uçuşa dahildir.
	var delay := float(bay.get("delay", 0.0))
	missile.visible = delay <= 0.0
	_munitions.append({"node": missile, "from": from, "to": to, "age": -delay, "duration": duration - delay,
		"bay_exit": bay.get("point"),
		"on_arrive": on_arrive, "trail": from, "follow": follow,
		"game_timed": game_timed, "arc": arc, "powered": powered})


## PAC-3 MSE önleyicisi (KURALLAR §156): ince uzun gövde, sivri koyu burun, gövde ortasında dört kısa sabit kanat,
## kuyrukta çapraz dört kumanda kanadı. Burun −z yönündedir; uzaktan seçilsin diye gerçeğinden kalın çizilir.
func _pac3(missile: Node3D, body: StandardMaterial3D) -> void:
	var nose := Models.material(Color(0.2, 0.21, 0.2), 0.45, 0.3)
	var band := Models.material(Color(0.42, 0.45, 0.33), 0.6, 0.2)
	Models.part(missile, Models.cylinder(0.4, 0.4, 8.6, 12), Vector3.ZERO, body, Vector3(PI / 2.0, 0, 0))
	Models.part(missile, Models.cylinder(0.0, 0.4, 2.8, 12), Vector3(0, 0, -5.7), nose, Vector3(-PI / 2.0, 0, 0))
	Models.part(missile, Models.cylinder(0.43, 0.43, 0.9, 12), Vector3(0, 0, -3.4), band, Vector3(PI / 2.0, 0, 0))   # yönelim motorları kuşağı
	for quarter in 4:
		var angle := PI / 4.0 + quarter * PI / 2.0
		var out := Vector3(cos(angle), sin(angle), 0)
		Models.part(missile, Models.box(Vector3(0.7, 0.08, 2.4)), out * 0.7 + Vector3(0, 0, 0.6), body, Vector3(0, 0, angle))
		Models.part(missile, Models.box(Vector3(1.3, 0.1, 1.1)), out * 1.0 + Vector3(0, 0, 3.6), band, Vector3(0, 0, angle))


## S-300'ün 48N6E füzesi (KURALLAR §158): kalın uzun gövde, uzun sivri burun, kuyrukta dört küçük kumanda kanadı; kanatsız.
## Burun −z yönündedir; uzaktan seçilsin diye gerçeğinden kalın çizilir.
func _48n6(missile: Node3D) -> void:
	var hull := Models.material(Color(0.62, 0.65, 0.6), 0.5, 0.3)
	var nose := Models.material(Color(0.86, 0.86, 0.82), 0.45, 0.2)
	var dark := Models.material(Color(0.2, 0.22, 0.2), 0.5, 0.3)
	Models.part(missile, Models.cylinder(0.55, 0.55, 9.6, 12), Vector3.ZERO, hull, Vector3(PI / 2.0, 0, 0))
	Models.part(missile, Models.cylinder(0.0, 0.55, 3.6, 12), Vector3(0, 0, -6.6), nose, Vector3(-PI / 2.0, 0, 0))
	Models.part(missile, Models.cylinder(0.58, 0.58, 0.5, 12), Vector3(0, 0, -1.6), dark, Vector3(PI / 2.0, 0, 0))
	Models.part(missile, Models.cylinder(0.58, 0.58, 0.7, 12), Vector3(0, 0, 4.3), dark, Vector3(PI / 2.0, 0, 0))
	for quarter in 4:
		var angle := PI / 4.0 + quarter * PI / 2.0
		var out := Vector3(cos(angle), sin(angle), 0)
		Models.part(missile, Models.box(Vector3(1.1, 0.1, 1.3)), out * 0.95 + Vector3(0, 0, 4.0), dark, Vector3(0, 0, angle))


## Kanisterden çıkış (KURALLAR §156): ağızda kısa parlama ve alev, fırlatıcının çevresinde açık renk duman bulutu.
## `toward`: füzenin gittiği yön. Yalnız görüntü.
func launch_blast(at: Vector3, toward: Vector3) -> void:
	_flash(at, 22.0, 4.0)
	for i in 5:
		_puff("fire", at + toward * (i * 1.6) + _jitter(1.2), toward * 14.0 + _jitter(3.0),
			_rng.randf_range(0.25, 0.45), 4.0, 9.0, Color(1.0, _rng.randf_range(0.6, 0.85), 0.3, 0.95))
	for i in 9:
		_puff("smoke", at - toward * _rng.randf_range(0.0, 6.0) + _jitter(4.0), drift * 0.5 - toward * 5.0 + _jitter(4.0) + Vector3(0, 3, 0),
			_rng.randf_range(2.0, 3.6), 6.0, 22.0, Color(0.86, 0.85, 0.82, 0.6))


## Büyütülmüş hedef için efekt çarpanı: alev boyu hedefin görünen boyunun `fire_size_share` kadarı olur, en çok
## `fire_max_scale` kat. `world_size` sahne birimidir; katmanın kendi ölçeği hesaba katılır. Ayar yoksa 1.
## `share_key`, `limit_key`: başka bir ölçü çifti (gemide `ship_fire_share`, `ship_fire_max_scale`).
func fire_scale_for(world_size: float, share_key := "fire_size_share", limit_key := "fire_max_scale") -> float:
	if fire.is_empty():
		return 1.0
	return clampf(world_size * float(fire[share_key]) / (FLAME_HEIGHT * scale.x), 1.0, float(fire[limit_key]))


## Hedef yıkılırken büyük patlama. `size`: büyütülmüş hedefte efekt çarpanı (`fire_scale_for`).
func explosion(at: Vector3, size := 1.0) -> void:
	_gain = size
	_flash(at + Vector3(0, 8, 0) * size, 60.0, 9.0)
	for i in 14:
		_puff("fire", at + _jitter(14.0) + Vector3(0, 8, 0) * size, _jitter(16.0) + Vector3(0, 14, 0),
			_rng.randf_range(0.5, 1.0), 10.0, 30.0, Color(1.0, _rng.randf_range(0.35, 0.75), 0.1, 0.95))
	for i in 16:
		_puff("smoke", at + _jitter(18.0) + Vector3(0, 8, 0) * size, _jitter(10.0) + Vector3(0, _rng.randf_range(8, 22), 0),
			_rng.randf_range(2.0, 4.0), 12.0, 42.0, Color(0.1, 0.09, 0.085, 0.75))
	_sparks(at + Vector3(0, 6, 0) * size, 26, 60.0)
	var floor_y := _floor(at)
	if at.y - floor_y < 16.0 * size and floor_y > 0.5:   # yerdeki patlama (havada veya denizde iz kalmaz)
		_shockwave(Vector3(at.x, floor_y + 2.0, at.z), 75.0 * size)
		_scorch(Vector3(at.x, floor_y, at.z), 42.0 * size)
	_debris(at + Vector3(0, 5, 0) * size, 18)
	_gain = 1.0
	blasted.emit(at, 1.0)


## İsabet: kısa alev ve kıvılcım. `size`: büyütülmüş hedefte efekt çarpanı.
func impact(at: Vector3, size := 1.0) -> void:
	_gain = size
	_flash(at + Vector3(0, 6, 0) * size, 40.0, 5.0)
	for i in 7:
		_puff("fire", at + _jitter(6.0) + Vector3(0, 5, 0) * size, _jitter(10.0) + Vector3(0, 9, 0),
			_rng.randf_range(0.3, 0.6), 6.0, 18.0, Color(1.0, _rng.randf_range(0.45, 0.8), 0.15, 0.95))
	for i in 6:
		_puff("smoke", at + _jitter(8.0) + Vector3(0, 5, 0) * size, _jitter(7.0) + Vector3(0, 10, 0),
			_rng.randf_range(1.2, 2.2), 7.0, 22.0, Color(0.2, 0.18, 0.16, 0.65))
	_sparks(at + Vector3(0, 4, 0) * size, 12, 42.0)
	_debris(at + Vector3(0, 3, 0) * size, 6)
	_gain = 1.0
	blasted.emit(at, 0.55)


## Iska: toprak sütunu, alev yok.
func miss(at: Vector3) -> void:
	for i in 10:
		_puff("dust", at + _jitter(5.0) + Vector3(0, 2, 0), _jitter(8.0) + Vector3(0, _rng.randf_range(10, 28), 0),
			_rng.randf_range(0.8, 1.6), 5.0, 18.0, Color(0.5, 0.42, 0.3, 0.75), 22.0)


## Havada patlama (ıskalayan savunma mühimmatı).
func airburst(at: Vector3) -> void:
	_flash(at, 18.0, 2.5)
	for i in 8:
		_puff("smoke", at + _jitter(5.0), _jitter(9.0), _rng.randf_range(0.9, 1.8), 5.0, 17.0, Color(0.28, 0.27, 0.26, 0.7))
	_sparks(at, 10, 34.0)
	blasted.emit(at, 0.35)


## Tekerleklerin altından kalkan pist tozu; ıslak pistte su serpintisi.
func dust(at: Vector3, wet := false) -> void:
	var color := Color(0.82, 0.86, 0.9, 0.55) if wet else Color(0.72, 0.63, 0.47, 0.65)
	for side in [-5.0, 5.0]:
		_puff("dust", at + _jitter(3.0) + Vector3(side, 0, 0), drift * 0.5 + Vector3(side * 0.8, _rng.randf_range(2.0, 6.0), 0),
			_rng.randf_range(1.2, 2.2), 5.0, 22.0, color)


func scorch_count() -> int:
	return _scorches.size()


## Hareketli hedef konumunu her karede bildirir. Yalnız artan hasar yeniden tutuşturur.
## lasting: yangın ve duman süresinin çarpanı (gemi uzun yanar, KURALLAR §189).
func set_smoke(key: String, at: Vector3, level: int, size := 1.0, lasting := 1.0) -> void:
	if not _smokes.has(key):
		_smokes[key] = {"level": 0, "flames": [], "light": null, "age": 0.0, "wait": 0.0}
	var source: Dictionary = _smokes[key]
	source.position = at
	source.size = size
	source.lasting = lasting
	if level > source.level:
		source.age = 0.0
		source.wait = 0.0
	source.level = level


## Yeni isabet sönmüş ya da sönmekte olan yangını yeniden başlatır.
func reignite(key: String) -> void:
	if _smokes.has(key):
		_smokes[key].age = 0.0
		_smokes[key].wait = 0.0


## Yangın ve dumanı kaldırır (onarılan hedef).
func clear_smoke(key: String) -> void:
	if not _smokes.has(key):
		return
	var source: Dictionary = _smokes[key]
	if source.light != null:
		source.light.queue_free()
	for flame in source.flames:
		flame.queue_free()
	_smokes.erase(key)


func base_fire(key: String, at: Vector3, age: float, dispatched: bool) -> void:
	set_smoke(key, at, 2)
	var source: Dictionary = _smokes[key]
	source.base_fire = true
	source.age = age
	source.suppressed = dispatched and age >= 6.0


func depot_blast(key: String) -> void:
	if _smokes.has(key):
		_smokes[key].depot = true


func fuel_blast(at: Vector3, size := 1.0) -> void:
	_gain = size
	_flash(at + Vector3.UP * 7, 46, 8)
	for i in 18:
		_puff("fire", at + _jitter(5), _jitter(6) + Vector3.UP * _rng.randf_range(10, 26),
			_rng.randf_range(0.75, 1.4), 9, 29, Color(1, 0.32, 0.04, 0.9))
	_sparks(at, 20, 36)
	_gain = 1.0
	blasted.emit(at, 0.6)


func _burn(source: Dictionary, delta: float) -> void:
	var lasting: float = source.get("lasting", 1.0)
	if source.age >= (6.0 * source.level + 24.0) * lasting and source.light == null:
		return
	var before: float = source.age
	if not source.get("base_fire", false):
		source.age += delta
	var age: float = source.age
	var level: int = source.level
	var at: Vector3 = source.position
	if source.get("depot", false):
		for delay in [0.6, 1.1, 1.8]:
			if before < delay and age >= delay:
				impact(at + _jitter(10))
	var duration := 10.0 if source.get("suppressed", false) else 6.0 * level * lasting
	var heat := 1.0 - smoothstep(duration * 0.62, duration, age)
	var size: float = source.get("size", 1.0)
	var strength := (0.48 + level * 0.24) * size
	if heat > 0.0:
		if source.light == null:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("ff862f")
			lamp.omni_range = 27.0 * strength
			add_child(lamp)
			source.light = lamp
		source.light.position = at + Vector3.UP * 3.0
		source.light.light_energy = strength * heat * (3.6 + sin(age * 19.0) + 0.6 * sin(age * 31.0))
		while source.flames.size() < level + 2:
			var tongue := MeshInstance3D.new()
			tongue.mesh = _quad
			tongue.material_override = _flame_material
			tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tongue.custom_aabb = AABB(Vector3.ONE * -0.8, Vector3.ONE * 1.6)
			add_child(tongue)
			tongue.set_instance_shader_parameter("seed", _rng.randf_range(0, 90))
			source.flames.append(tongue)
		for i in source.flames.size():
			var flame: MeshInstance3D = source.flames[i]
			var height := (FLAME_HEIGHT / 0.96 if i == 0 else 16.0) * strength * (0.25 + 0.75 * heat)
			height *= 1.0 + sin(age * 8.0 + i * 1.9) * 0.13
			var spread := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.0 if i == 0 else 5.0 * strength)
			flame.position = at + spread + Vector3.UP * (height * 0.32 - 1.0)
			flame.scale = Vector3(height * 0.74, height, 1)
			flame.set_instance_shader_parameter("age", age)
			flame.set_instance_shader_parameter("tint", Vector4(1, 1, 1, minf(1.0, heat * 3)))
	elif source.light != null:
		source.light.queue_free()
		source.light = null
		for flame in source.flames:
			flame.queue_free()
		source.flames.clear()
	var cooling := smoothstep(duration, duration + 24.0 * lasting, age)
	source.wait -= delta
	if source.wait > 0 or cooling >= 1.0:
		return
	source.wait = SMOKE_INTERVAL * (0.68 + cooling * 2.5)
	var shade := lerpf(0.15 - level * 0.035, 0.36, cooling)
	var color := Color(shade, shade * 0.94, shade * 0.9, (0.68 + 0.06 * level) * (1.0 - cooling))
	var rise := sqrt(size)   # büyük duman daha yükseğe çıkar ama aynı hızla büyümez
	_puff("smoke", at + Vector3.UP * (3 + 7 * heat) * size + _jitter(2.5 * size),
		drift + Vector3(_jitter(2).x, _rng.randf_range(7, 11) * rise, _jitter(2).z),
		_rng.randf_range(4, 6) * rise, 9 * strength, 35 * strength, color, 0.0, true)
	if heat > 0.15:
		for i in level:
			_puff("spark", at + _jitter(4 * size), drift * 0.6 + Vector3(_jitter(4).x, _rng.randf_range(10, 21) * rise, _jitter(4).z),
				_rng.randf_range(0.7, 1.6), 1.3 * rise, 0.2, Color(1, 0.48, 0.09), 3.0)


func burn_ages() -> Dictionary:
	var ages := {}
	for key in _smokes:
		if not _smokes[key].get("base_fire", false):
			ages[key] = _smokes[key].age
	return ages


func restore_burn_ages(ages: Dictionary) -> void:
	for key in ages:
		if _smokes.has(key) and not _smokes[key].get("base_fire", false) and typeof(ages[key]) in [TYPE_FLOAT, TYPE_INT]:
			_smokes[key].age = maxf(0.0, float(ages[key]))


func smoke_level(key: String) -> int:
	return int(_smokes[key]["level"]) if _smokes.has(key) else 0


## Hasarlı uçağın arkasında kalan duman: level 1 açık gri, 2 koyu; uçak ilerledikçe iz olur.
func trail_smoke(at: Vector3, level: int) -> void:
	var shade := 0.62 if level <= 1 else 0.2
	_puff("smoke", at + _jitter(0.8), drift * 0.4 + Vector3(_jitter(1.0).x, _rng.randf_range(1.5, 3.5), _jitter(1.0).z),
		_rng.randf_range(2.2, 3.2), 2.2 + level, 9.0 + 3.0 * level, Color(shade, shade, shade, 0.4 + 0.15 * level))


## Hasarlı uçakta yanan yer: kısa ömürlü, parlak alev dilleri.
func trail_fire(at: Vector3) -> void:
	_puff("fire", at + _jitter(0.8), Vector3(0, _rng.randf_range(1.0, 3.0), 0), _rng.randf_range(0.35, 0.55),
		_rng.randf_range(3.0, 4.2), 1.4, Color(1.0, _rng.randf_range(0.45, 0.75), 0.12, 1.0))


func munitions_in_flight() -> int:
	return _munitions.size()


func count(kind: String) -> int:
	return _puffs.filter(func(p): return p["kind"] == kind).size()


func _process(delta: float) -> void:
	if _clock == null or (_clock.multiplier == 0.0 and not run_while_paused):
		return
	advance(delta)


## Oyun zamanıyla uçan mühimmatlar (2x ve 5x hızda aynı oranda hızlanır).
func advance_game(game_delta: float) -> void:
	if game_delta > 0.0:
		_advance_munitions(game_delta, true)


func advance(delta: float) -> void:
	_advance_munitions(delta, false)
	for smoke in _smokes.values():
		_burn(smoke, delta)
	for puff in _puffs:
		puff["age"] += delta
		var node: MeshInstance3D = puff["node"]
		puff["velocity"].y -= puff["gravity"] * delta
		node.position += puff["velocity"] * delta
		if puff["kind"] == "debris":
			if puff["spin"] != Vector3.ZERO:   # yere düşmüş parça dönmez
				node.rotate(puff["spin"], 9.0 * delta)
			if node.position.y < puff["floor"]:   # yere düşen parça durur
				node.position.y = puff["floor"]
				puff["velocity"] = Vector3.ZERO
				puff["gravity"] = 0.0
				puff["spin"] = Vector3.ZERO
		var t: float = clampf(puff["age"] / puff["life"], 0.0, 1.0)
		var size: float = lerpf(puff["from"], puff["to"], t)
		if puff["kind"] != "debris":   # parçanın boyu değişmez (dönüşü ölçekle bozulmasın)
			node.scale = Vector3(size, size, size)
		var color: Color = puff["color"]
		if node.material_override == _plume_material:
			node.set_instance_shader_parameter("age", puff.age)
			node.set_instance_shader_parameter("tint", Vector4(color.r, color.g, color.b, color.a * (1.0 - t * t)))
		else:
			node.material_override.albedo_color = Color(color.r, color.g, color.b, color.a * (1.0 - t * t))
		if puff["age"] >= puff["life"]:
			node.queue_free()
	_puffs = _puffs.filter(func(p): return p["age"] < p["life"])
	for light in _lights:
		light["age"] += delta
		light["node"].light_energy = light["energy"] * maxf(0.0, 1.0 - light["age"] / light["life"])
		if light["age"] >= light["life"]:
			light["node"].queue_free()
	_lights = _lights.filter(func(l): return l["age"] < l["life"])


func _advance_munitions(delta: float, game_timed: bool) -> void:
	var arrived: Array = []
	for munition in _munitions:
		if munition["game_timed"] != game_timed:
			continue
		munition["age"] += delta
		if munition["age"] < 0.0:
			continue
		var t: float = clampf(munition["age"] / munition["duration"], 0.0, 1.0)
		var node: Node3D = munition["node"]
		if not node.visible:
			var marker: Variant = munition["bay_exit"]
			if is_instance_valid(marker) and marker.is_inside_tree():
				munition["from"] = marker.global_position
			node.position = munition["from"]
			munition["trail"] = node.position
			node.visible = true
		var from: Vector3 = munition["from"]
		if (munition["follow"] as Callable).is_valid():
			munition["to"] = (munition["follow"] as Callable).call()
		var to: Vector3 = munition["to"]
		var next := from.lerp(to, t)
		next.y = lerpf(from.y, to.y, t * t * 0.45 + t * 0.55)   # hafif dalış eğrisi
		next.y += sin(t * PI) * float(munition["arc"])
		var ahead := next - node.position
		if ahead.length() > 0.5 and absf(ahead.normalized().y) < 0.99:
			node.look_at_from_position(next, next + ahead)
		else:
			node.position = next
		var travelled: float = (next - munition["trail"]).length()
		for i in (int(travelled / 6.0) if munition["powered"] else 0):   # motorsuz mühimmat duman izi bırakmaz
			_puff("trail", (munition["trail"] as Vector3).lerp(next, float(i) / maxf(1.0, travelled / 6.0)),
				_jitter(0.6), 1.1, 4.5, 8.0, Color(0.86, 0.86, 0.84, 0.35))
		if travelled >= 6.0:
			munition["trail"] = next
		if t >= 1.0:
			arrived.append(munition)
	for munition in arrived:
		_munitions.erase(munition)
		munition["node"].queue_free()
		(munition["on_arrive"] as Callable).call()


func _sparks(at: Vector3, amount: int, speed: float) -> void:
	for i in amount:
		var direction := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.3, 1.4), _rng.randf_range(-1, 1)).normalized()
		_puff("spark", at, direction * speed * _rng.randf_range(0.5, 1.2), _rng.randf_range(0.5, 1.1), 2.2, 0.6,
			Color(1.0, 0.82, 0.35, 1.0), 55.0)


func _floor(at: Vector3) -> float:
	return float(ground_height.call(Vector2(at.x, at.z))) if ground_height.is_valid() else at.y


func _shockwave(at: Vector3, radius: float) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.9
	ring.outer_radius = 1.0
	ring.rings = 48
	ring.ring_segments = 3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_add_piece("shock", ring, material, at, Vector3.ZERO, 0.55, 6.0, radius, Color(1.0, 0.82, 0.55, 0.8))


## Savrulan koyu parçalar; yerçekimiyle düşer.
func _debris(at: Vector3, amount: int) -> void:
	for i in amount:
		var size := _rng.randf_range(0.7, 2.2)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.12, 0.1, 0.08)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var direction := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.5, 1.6), _rng.randf_range(-1, 1)).normalized()
		_add_piece("debris", Models.box(Vector3(size, size * 0.4, size * 0.7)), material, at,
			direction * _rng.randf_range(22.0, 55.0), _rng.randf_range(1.6, 3.0), 1.0, 1.0, material.albedo_color, 48.0)


## Kalıcı yanık izi; arazinin üstüne yansıtılır (Decal). En eskisi silinir.
func _scorch(at: Vector3, width: float) -> void:
	var mark := Decal.new()
	mark.texture_albedo = _scorch_texture
	mark.size = Vector3(width, 30.0, width)
	mark.position = at
	mark.rotation.y = _rng.randf() * TAU
	add_child(mark)
	_scorches.append(mark)
	if _scorches.size() > MAX_SCORCHES:
		_scorches.pop_front().queue_free()


func _add_piece(kind: String, mesh: Mesh, material: StandardMaterial3D, at: Vector3, velocity: Vector3, life: float,
		from_size: float, to_size: float, color: Color, gravity := 0.0) -> void:
	material.albedo_color = color
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.scale = Vector3.ONE * from_size
	add_child(node)
	_puffs.append({"node": node, "age": 0.0, "life": life, "velocity": velocity, "gravity": gravity,
		"from": from_size, "to": to_size, "color": color, "kind": kind,
		"spin": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(0.1, 1)).normalized(),
		"floor": _floor(at) + 0.4})


func _jitter(reach: float) -> Vector3:
	return Vector3(_rng.randf_range(-reach, reach), _rng.randf_range(-reach, reach) * 0.4, _rng.randf_range(-reach, reach))


func _puff(kind: String, at: Vector3, velocity: Vector3, life: float, from_size: float, to_size: float, color: Color,
		gravity := 0.0, plume := false) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _quad
	if plume:
		node.material_override = _plume_material
		node.set_instance_shader_parameter("seed", _rng.randf_range(0, 90))
	else:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale = true
		material.albedo_texture = _soft
		material.albedo_color = color
		if kind == "fire" or kind == "spark" or kind == "exhaust":
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		node.material_override = material
	reach *= _gain
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.scale = Vector3(from_size, from_size, from_size)
	add_child(node)
	_puffs.append({"node": node, "age": 0.0, "life": life, "velocity": velocity, "gravity": gravity,
	if _gain != 1.0:   # büyütülmüş hedef: parçacık boyu ve hızı birlikte büyür
		velocity *= _gain
		from_size *= _gain
		to_size *= _gain
		gravity *= _gain
		"from": from_size, "to": to_size, "color": color, "kind": kind})


func _flash(at: Vector3, radius: float, energy: float) -> void:
	if night:
		energy *= 1.45
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = radius * 2.0 * _gain
	light.light_color = Color(1.0, 0.66, 0.3)
	light.light_energy = energy
	add_child(light)
	_lights.append({"node": light, "age": 0.0, "life": 0.85 if night else 0.45, "energy": energy})
