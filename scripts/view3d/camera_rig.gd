extends Node3D
## 3D kamera: uçağın arkasından izleyen takip kamerası, içeriden (burun) görünümü ve kuş bakışı.
## Gerçek zamanla çalışır (duraklatmada da döndürülebilir). Oyun durumunu değiştirmez.

signal view_changed(inside: bool)

const OVERHEAD_FOV := 55.0
const GROUND_MARGIN := 14.0   # kamera ile arazi arasında hedeflenen boşluk

var camera: Camera3D
var chase := true
var cinematic := false
var _cinematic_weight := 0.0
var inside := false      # burun kamerası (chase de true kalır)
var wreck := false       # uçak düştü: kamera geri çekilip enkaza yukarıdan bakar (view3d.json › chase › wreck)
var _wreck_weight := 0.0

var _inside_settings: Dictionary
var _inside_fov := 68.0
var _look := Vector2.ZERO   # içeriden bakışta sürükleyerek çevrilen açı (x: yan, y: yukarı)

var _settings: Dictionary
var _aircraft: Node2D
var _view: Node3D
var _terrain: RefCounted
var _focus := Vector3.ZERO
var _yaw := 0.4
var _pitch := 0.62
var _distance := 330.0
var _follow := true
var _chase_distance := 72.0
var _chase_pitch := 0.37
var _chase_offset := 0.0   # sürükleyerek verilen yan açı
var _chase_yaw := 0.0
var _dragging := false
var shake := 0.0           # 0 … 1; zamanla söner
var _shake_offset := 1.6
var _shake_decay := 2.2
var _shake_time := 0.0
var _ground_lift := 0.0   # dağ üstünde kameraya eklenen, yumuşak değişen yükseklik
var _target_focus: Variant = null   # atakta izlenen hedef noktası (Vector3) ya da null
var _last_target := Vector3.ZERO
var target_blend := 0.0              # 0 normal takip … 1 hedef kadrajda
var _sight_raise := 0.0              # hedef dağın arkasındayken kameraya eklenen, yumuşak değişen yükseklik
var _ground_height := -1.0           # takip kamerasında uçağın yerden yumuşatılmış yüksekliği; -1: henüz ölçülmedi
var _ahead_ground := -INF            # yüksekte bakılan ilerideki yerin yumuşatılmış yüksekliği; -INF: henüz ölçülmedi
const TARGET_BLEND_RATE := 1.5
const SIGHT_MARGIN := 8.0            # hedefe bakışta görüş çizgisinin araziden boşluğu
const TARGET_BASE := 8.0             # nişan noktasının zeminden yüksekliği
const MAX_SIGHT_LIFT := 700.0


func setup(aircraft: Node2D, view: Node3D, terrain: RefCounted, chase_settings: Dictionary) -> void:
	_aircraft = aircraft
	_view = view
	_terrain = terrain
	_settings = chase_settings
	camera = Camera3D.new()
	camera.far = float(chase_settings.get("far", 20000.0))   # uzak adalar da çizilsin (KURALLAR §149)
	camera.near = 2.0
	add_child(camera)
	camera.make_current()
	reset()
	_chase_yaw = -aircraft.rotation
	_focus = view.position
	_apply()


func reset() -> void:
	_follow = true
	_chase_distance = float(_settings["distance"])
	_chase_pitch = deg_to_rad(float(_settings["pitch_deg"]))
	_chase_offset = 0.0
	_look = Vector2.ZERO
	_inside_fov = float(_inside_settings.get("fov", 68.0))


func setup_inside(settings: Dictionary) -> void:
	_inside_settings = settings
	_inside_fov = float(settings["fov"])


## İçeriden görünüm; düşmüş uçağın içine girilmez.
func set_inside(on: bool) -> void:
	if on:
		if _aircraft.is_disabled or _inside_settings.is_empty():
			return
		set_chase(true)
		_look = Vector2.ZERO
	if inside != on:
		inside = on
		view_changed.emit(inside)


## true: takip kamerası, false: kuş bakışı. İçeriden görünümden çıkar.
func set_chase(on: bool) -> void:
	if inside:
		inside = false
		view_changed.emit(false)
	if chase == on:
		return
	chase = on
	if not on:   # kuş bakışı, takip kamerasının baktığı yönden başlar
		_yaw = _chase_yaw + _chase_offset
		_focus = _view.position


## V tuşu: takip → içeriden → kuş bakışı → takip.
func cycle_view() -> void:
	if not chase:
		set_chase(true)
	elif inside or _aircraft.is_disabled:
		set_chase(false)
	else:
		set_inside(true)


func zoom(direction: int) -> void:
	var factor := 1.15 if direction > 0 else 1.0 / 1.15
	if inside:
		_inside_fov = clampf(_inside_fov * factor, float(_inside_settings["min_fov"]), float(_inside_settings["max_fov"]))
	elif chase:
		_chase_distance = clampf(_chase_distance * factor, 20.0, 400.0)
	else:
		_distance = clampf(_distance * factor, 60.0, 2600.0)


func setup_shake(settings: Dictionary) -> void:
	_shake_offset = float(settings["shake_offset"])
	_shake_decay = float(settings["shake_decay"])


func add_shake(amount: float) -> void:
	shake = clampf(maxf(shake, amount), 0.0, 1.0)


## Görüntüyü kaydırır; kameranın yerini ve baktığı noktayı değiştirmez.
func advance_shake(delta: float) -> void:
	_shake_time += delta
	shake = move_toward(shake, 0.0, _shake_decay * delta)
	var strength := shake * shake * _shake_offset
	camera.h_offset = sin(_shake_time * 53.0) * strength
	camera.v_offset = sin(_shake_time * 71.0 + 1.3) * strength


## Atakta hedefi kadrajda tutar (KURALLAR §57); null verilince normal takibe yumuşakça döner.
func set_target_focus(point: Variant) -> void:
	_target_focus = point
	if point != null:
		_last_target = point


## Takip kamerası uçağın dönüşünü biraz geriden izler: dönüş hissedilir, görüntü sarsılmaz.
func follow_heading(delta: float) -> void:
	var step := delta * float(_settings["turn_follow"])
	var weight := lerpf(minf(1.0, step), 1.0 - exp(-step * 0.65), _cinematic_weight)
	_chase_yaw = lerp_angle(_chase_yaw, -_aircraft.rotation, weight)


func _process(delta: float) -> void:
	if camera == null:
		return
	if inside and _aircraft.is_disabled:   # vurulunca düşüş dışarıdan görülür
		set_chase(true)
	var pan := Input.get_vector(&"pan_left", &"pan_right", &"pan_up", &"pan_down")
	if pan != Vector2.ZERO:
		set_chase(false)
		_follow = false
		_focus += Vector3(pan.x, 0, pan.y).rotated(Vector3.UP, _yaw) * _distance * 0.8 * delta
	if _follow:
		_focus = _focus.lerp(_view.position, minf(1.0, delta * 5.0))
	else:   # kaydırma yalnızca yataydır: uçak yükselip alçalınca görüntüden çıkmaz
		_focus.y = lerpf(_focus.y, _view.position.y, minf(1.0, delta * 5.0))
	_cinematic_weight = move_toward(_cinematic_weight, 1.0 if cinematic and chase and not inside else 0.0, delta * 0.8)
	follow_heading(delta)
	target_blend = move_toward(target_blend, 1.0 if _target_focus != null else 0.0, delta * TARGET_BLEND_RATE)
	_apply(delta)
	advance_shake(delta)


## delta verilmezse arazi payı yumuşatılmadan uygulanır (ilk kare, anlık yerleştirme).
func _apply(delta := -1.0) -> void:
	if inside:
		_apply_inside()
		return
	var focus := _focus
	var yaw := _yaw
	var pitch := _pitch
	var distance := _distance
	if chase:
		var forward := Vector3(_aircraft.get_forward().x, 0, _aircraft.get_forward().y)
		# Alttan bakışta ileriye bakış payı kalkar: uçak ekranın ortasında durur.
		var frame := _frame_scale()
		focus = _view.position + forward * float(_settings["look_ahead"]) * frame * smoothstep(-0.15, 0.05, _chase_pitch)
		yaw = _chase_yaw + _chase_offset
		pitch = _chase_pitch
		var glide := smoothstep(0.0, 1.0, _cinematic_weight) * (1.0 - target_blend)
		distance = _chase_distance * frame * (1.0 + 0.22 * glide)
		pitch -= 0.06 * glide
		_wreck_weight = (1.0 if wreck else 0.0) if delta < 0.0 else move_toward(_wreck_weight, 1.0 if wreck else 0.0, delta * 0.8)
		if _wreck_weight > 0.0:   # yerde kalan kamera boş toprağa bakmasın: enkaz ve çevresi kadrajda
			var wreck_view: Dictionary = _settings.get("wreck", {})
			var share := smoothstep(0.0, 1.0, _wreck_weight)
			focus = focus.lerp(_view.position, share)
			pitch = lerpf(pitch, maxf(pitch, deg_to_rad(float(wreck_view.get("pitch_deg", 40.0)))), share)
			distance *= lerpf(1.0, float(wreck_view.get("distance_scale", 2.4)), share)
	var height_share := _height_share(delta) if chase else 0.0
	# Alttan bakışta (oyuncu kamerayı uçağın altına indirdiyse) yükseklik uyumu kapanır: bakış uçakta kalır.
	height_share *= smoothstep(-0.15, 0.05, _chase_pitch)
	if height_share > 0.0:   # yükseldikçe kamera dikleşir: uçağın önündeki yer ekranın ortasına gelir
		var view: Dictionary = _settings["height_view"]
		pitch = minf(pitch + (deg_to_rad(float(view["pitch_deg"])) - deg_to_rad(float(_settings["pitch_deg"]))) * height_share, 1.3)
	camera.fov = float(_settings["fov"]) if chase else OVERHEAD_FOV
	if height_share > 0.0:   # yüksekte görüş açısı biraz daralır: yerdeki birimler büyür
		var wide := float(_settings["fov"])
		camera.fov = lerpf(camera.fov, float(_settings["height_view"]["fov"]), height_share)
		# Açı daralınca uçak ekranda büyümesin: kamera aynı oranda geri çekilir (chase_camera.frame.hold_size).
		var grown := tan(deg_to_rad(wide) * 0.5) / tan(deg_to_rad(camera.fov) * 0.5)
		distance *= lerpf(1.0, grown, float(_settings.get("frame", {}).get("hold_size", 0.0)))
	var at := focus + Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * distance
	if height_share > 0.0:   # bakış uçaktan önündeki yere iner; uçak ekranın altında kalır, ilerisini örtmez
		var view: Dictionary = _settings["height_view"]
		var forward := Vector3(_aircraft.get_forward().x, 0, _aircraft.get_forward().y)
		var ahead := _view.position + forward * _ground_height * float(view["aim_ahead"])
		# İlerideki yer yavaş izlenir: sarp arazide bakış her karede inip çıkmaz, uçak ekranda sarsılmaz.
		var ground: float = _terrain.get_surface(Vector2(ahead.x, ahead.z))
		_ahead_ground = ground if delta < 0.0 or _ahead_ground == -INF \
			else lerpf(_ahead_ground, ground, minf(1.0, delta * float(view["smooth"])))
		ahead.y = _ahead_ground
		focus = focus.lerp(ahead, float(view["aim_share"]) * height_share)
	if chase and target_blend > 0.0:
		# Kamera hedeften uçağa uzanan doğrultuda uçağın arkasında ve biraz yukarıda: uçak hedefi kapatmaz,
		# ekranın altında kalır; bakış hedef ile uçağın arasına döner.
		# Kamera doğrultudan biraz yana kayar: uçak hedefin önüne geçmez (KURALLAR §66).
		var attack: Dictionary = _settings["attack"]
		var away := _view.position - _last_target
		away = away.normalized() if away.length() > 1.0 else Vector3.BACK
		away = away.rotated(Vector3.UP, deg_to_rad(float(attack["side_deg"])))
		var spot := _view.position + (away + Vector3.UP * float(attack["lift"])).normalized() * distance * float(attack["distance_scale"])
		var smooth := target_blend * target_blend * (3.0 - 2.0 * target_blend)
		at = at.lerp(spot, smooth)
		focus = focus.lerp(_last_target.lerp(_view.position, float(attack["focus_share"])), smooth)
		# Hedefle kamera arasında dağ varsa kamera hedef görünene dek yükselir (görüş çizgisi araziyi aşar).
		var wanted := _sight_lift(at, _last_target - Vector3(0, TARGET_BASE, 0)) * smooth   # binanın dibi de görünsün
		_sight_raise = wanted if delta < 0.0 else lerpf(_sight_raise, wanted, minf(1.0, delta * (2.5 if wanted > _sight_raise else 0.8)))
		at.y += _sight_raise
	else:
		_sight_raise = 0.0
	# Arazi yaklaşırken kamera yavaşça yükselir ve iner; sırtların üstünde zıplamaz.
	var needed := 0.0
	for along in [0.0, 0.2, 0.4]:   # kameradan bakılan noktaya doğru
		var p := at.lerp(focus, along)
		needed = maxf(needed, (_terrain.get_surface(Vector2(p.x, p.z)) + GROUND_MARGIN - p.y) / (1.0 - along))
	var rate := 3.0 if needed > _ground_lift else 1.2
	_ground_lift = needed if delta < 0.0 else lerpf(_ground_lift, needed, minf(1.0, delta * rate))
	at.y += _ground_lift
	at.y = maxf(at.y, _terrain.get_surface(Vector2(at.x, at.z)) + 4.0)   # kamera dağın içine girmez
	camera.position = at
	camera.look_at(focus)
	if chase and target_blend > 0.0:
		var smooth := target_blend * target_blend * (3.0 - 2.0 * target_blend)
		camera.fov = lerpf(camera.fov, _attack_fov(at, focus), smooth)


## Kadraj ölçeği: kamera uzaklığı kanat açıklığıyla orantılıdır, böylece küçük ve büyük uçak ekranda aynı
## genişliği kaplar (chase_camera.frame). Ayar yoksa ya da görünüm açıklık bildirmiyorsa 1.
func _frame_scale() -> float:
	var frame: Dictionary = _settings.get("frame", {})
	if frame.is_empty() or _view == null or not _view.has_method("get_span"):
		return 1.0
	var span: float = _view.get_span()
	if span <= 0.0:
		return 1.0
	return clampf(span / float(frame["span"]), float(frame["min_scale"]), float(frame["max_scale"]))


## Takip kamerasının yüksekliğe uyumu (0 alçak … 1 yüksek). Yükseklik yerden ölçülür ve yavaş değişir: dağ
## sırtlarının üstünde kamera zıplamaz.
func _height_share(delta: float) -> float:
	if not _settings.has("height_view"):
		return 0.0
	var view: Dictionary = _settings["height_view"]
	var height := maxf(_view.position.y - _terrain.get_surface(Vector2(_view.position.x, _view.position.z)), 0.0)
	if _ground_height < 0.0 or delta < 0.0:
		_ground_height = height
	else:
		_ground_height = lerpf(_ground_height, height, minf(1.0, delta * float(view["smooth"])))
	return smoothstep(float(view["from"]), float(view["to"]), _ground_height)


## Atakta görüş açısı hedefi ve uçağı kadrajda tutacak kadar daralır: uzaktaki hedef büyük görünür.
## Takip kamerasının açısından geniş olmaz.
func _attack_fov(eye: Vector3, focus: Vector3) -> float:
	var attack: Dictionary = _settings["attack"]
	var forward := eye.direction_to(focus)
	var half := 0.0
	for item in [[_last_target, float(attack["target_frame"])], [_view.position, float(attack["aircraft_frame"])]]:
		var point: Vector3 = item[0]
		var reach := maxf(eye.distance_to(point), 1.0)
		var off := forward.angle_to(eye.direction_to(point)) + atan(float(item[1]) / reach)
		half = maxf(half, off)
	var wanted := rad_to_deg(half * 2.0) * float(attack["frame_margin"])
	return clampf(wanted, float(attack["min_fov"]), float(_settings["fov"]))


## Kameradan hedefe giden çizgi araziyi aşsın diye kameranın yükselmesi gereken pay. Kamera yükselince
## çizginin kameraya yakın kısmı daha çok yükselir; hedefin hemen yanı (son %8) sayılmaz.
func _sight_lift(eye: Vector3, target: Vector3) -> float:
	var lift := 0.0
	for i in range(1, 24):
		var t := i / 25.0
		var p := eye.lerp(target, t)
		lift = maxf(lift, (_terrain.get_surface(Vector2(p.x, p.z)) + SIGHT_MARGIN - p.y) / (1.0 - t))
	return minf(lift, MAX_SIGHT_LIFT)


## Kamera uçağın burnunda durur; onunla birlikte döner, yatar ve yunuslar.
func _apply_inside() -> void:
	var heading := Basis(Vector3.UP, _view.rotation.y)
	var eye := _view.position + heading * Vector3(0, float(_inside_settings["up"]), -float(_inside_settings["forward"]))
	eye.y = maxf(eye.y, _terrain.get_surface(Vector2(eye.x, eye.z)) + 3.0)
	camera.position = eye
	camera.rotation = Vector3(_view.rotation.x - deg_to_rad(float(_inside_settings["pitch_deg"])) + _look.y,
		_view.rotation.y + _look.x, _view.rotation.z)
	camera.fov = _inside_fov


func _unhandled_input(event: InputEvent) -> void:
	if camera == null:
		return
	if event.is_action_pressed(&"zoom_in"):
		zoom(-1)
	elif event.is_action_pressed(&"zoom_out"):
		zoom(1)
	elif event.is_action_pressed(&"camera_toggle"):
		cycle_view()
	elif event.is_action_pressed(&"camera_reset"):
		reset()
	elif event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_MIDDLE
			or (event.button_index == MOUSE_BUTTON_LEFT and (event.shift_pressed or not event.pressed))):
		_dragging = event.pressed   # düz sol sürükleme uçağı yönlendirir
	elif event is InputEventMouseMotion and _dragging:
		# Düğme arayüz üstünde bırakıldıysa sürükleme takılı kalmasın.
		if event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE) == 0:
			_dragging = false
		elif inside:
			_look.x = clampf(_look.x - event.relative.x * 0.004, -2.4, 2.4)
			_look.y = clampf(_look.y - event.relative.y * 0.003, -1.1, 0.6)
		elif chase:
			_chase_offset = wrapf(_chase_offset - event.relative.x * 0.006, -PI, PI)
			# Alt sınır yatayın altındadır (min_pitch_deg): kamera uçağın altına iner, kanat altı görünür.
			_chase_pitch = clampf(_chase_pitch + event.relative.y * 0.005, deg_to_rad(float(_settings.get("min_pitch_deg", 3.0))), 1.3)
		else:
			_yaw -= event.relative.x * 0.006
			_pitch = clampf(_pitch + event.relative.y * 0.005, 0.12, 1.45)


## Ekrandaki noktanın altındaki zemin (veya su) noktası; bulunamazsa Vector2.INF.
func pick_ground(screen: Vector2) -> Vector2:
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	var travelled := 0.0
	while travelled < 8000.0:
		var p := origin + direction * travelled
		if p.y <= _terrain.get_surface(Vector2(p.x, p.z)):
			return Vector2(p.x, p.z)
		travelled += 4.0
	return Vector2.INF


## Görev kaydı: oyuncunun kamera seçimi (görünüm, yakınlık, açı). Sarsıntı ve hedef kadrajı kaydedilmez.
func to_save() -> Dictionary:
	return {"inside": inside, "chase": chase, "follow": _follow, "yaw": _yaw, "pitch": _pitch, "distance": _distance,
		"chase_distance": _chase_distance, "chase_pitch": _chase_pitch, "chase_offset": _chase_offset,
		"inside_fov": _inside_fov, "look": [_look.x, _look.y], "focus": [_focus.x, _focus.y, _focus.z]}


## Eski kayıtta yalnız `inside` vardır; eksik alanlar bugünkü değerinde kalır.
func from_save(data: Dictionary) -> void:
	set_chase(bool(data.get("chase", true)))
	set_inside(bool(data.get("inside", false)))
	_follow = bool(data.get("follow", _follow))
	_yaw = float(data.get("yaw", _yaw))
	_pitch = float(data.get("pitch", _pitch))
	_distance = float(data.get("distance", _distance))
	_chase_distance = float(data.get("chase_distance", _chase_distance))
	_chase_pitch = float(data.get("chase_pitch", _chase_pitch))
	_chase_offset = float(data.get("chase_offset", _chase_offset))
	_inside_fov = float(data.get("inside_fov", _inside_fov))
	var look: Array = data.get("look", [_look.x, _look.y])
	_look = Vector2(float(look[0]), float(look[1]))
	var focus: Array = data.get("focus", [_focus.x, _focus.y, _focus.z])
	_focus = Vector3(float(focus[0]), float(focus[1]), float(focus[2]))
