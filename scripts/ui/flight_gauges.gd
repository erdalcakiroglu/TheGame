extends Control
## Pusula (yön iğnesi, üs işareti, rüzgar oku) ve küçük yapay ufuk. Yalnızca verilen değerleri çizer.
## Yapay ufuk süslemedir: tırmanış/alçalışta burun açısını, dönüşte yatışı gösterir.

const Texts := preload("res://scripts/core/texts.gd")
const RADIUS := 48.0      # çizim ölçüsü
const SCALE := 0.65       # ekranda küçültme

var heading := 0.0        # derece, 0 = kuzey, saat yönünde
var home_bearing := 0.0   # üssün pusula yönü
var wind_from := 0.0      # rüzgarın geldiği yön
var pitch := 0.0          # -1..1 (alçalış..tırmanış)
var roll := 0.0           # derece


func _init() -> void:
	custom_minimum_size = Vector2(RADIUS * 4.0 + 20.0, RADIUS * 2.0 + 6.0) * SCALE


static func direction(degrees: float) -> Vector2:
	return Vector2.UP.rotated(deg_to_rad(degrees))


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(SCALE, SCALE))
	_draw_compass(Vector2(RADIUS + 2.0, RADIUS + 2.0))
	_draw_horizon(Vector2(RADIUS * 3.0 + 14.0, RADIUS + 2.0))


func _draw_compass(c: Vector2) -> void:
	var font := ThemeDB.fallback_font
	draw_circle(c, RADIUS, Color(0.03, 0.08, 0.1, 0.9))
	draw_arc(c, RADIUS, 0.0, TAU, 48, Color(0.5, 1.0, 0.7), 1.5)
	for i in 8:
		var d := direction(i * 45.0)
		draw_line(c + d * (RADIUS - 6.0), c + d * RADIUS, Color(0.7, 0.8, 0.85), 1.0)
	for mark in [0.0, 90.0, 180.0, 270.0].map(func(angle): return [Texts.compass(angle), angle]):
		var at: Vector2 = c + direction(mark[1]) * (RADIUS - 14.0)
		draw_string(font, at + Vector2(-4.0, 4.0), mark[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	# Rüzgar oku: geldiği kenardan merkeze doğru
	var from := direction(wind_from)
	var tip := c + from * (RADIUS * 0.45)
	draw_line(c + from * (RADIUS - 2.0), tip, Color(0.45, 0.8, 1.0), 2.0)
	draw_colored_polygon(PackedVector2Array([tip - from * 6.0, tip + from.orthogonal() * 4.0, tip - from.orthogonal() * 4.0]),
		Color(0.45, 0.8, 1.0))
	# Üs işareti ve yön iğnesi
	draw_circle(c + direction(home_bearing) * (RADIUS - 3.0), 3.5, Color(1.0, 0.85, 0.2))
	draw_line(c, c + direction(heading) * (RADIUS - 8.0), Color(1.0, 0.4, 0.35), 3.0)
	draw_circle(c, 3.0, Color.WHITE)


## Daire içindeki gökyüzü/yer ayrımı: ufuk çizgisi burun açısıyla kayar, yatışla döner.
func _draw_horizon(c: Vector2) -> void:
	var sky := Color(0.2, 0.45, 0.75)
	var ground := Color(0.45, 0.32, 0.18)
	draw_circle(c, RADIUS, sky)
	var tilt := deg_to_rad(roll)
	var offset := clampf(pitch, -1.0, 1.0) * RADIUS * 0.5   # tırmanışta ufuk aşağı iner
	# Yer: dairenin ufuk çizgisinin altında kalan parçası (yay uçları kendiliğinden kirişle kapanır).
	var half := acos(offset / RADIUS)
	var points := PackedVector2Array()
	for i in 25:
		var angle := PI / 2.0 + tilt + lerpf(-half, half, i / 24.0)
		points.append(c + Vector2.RIGHT.rotated(angle) * RADIUS)
	draw_colored_polygon(points, ground)
	# Ufuk çizgisi ve yunuslama işaretleri: yatış ve burun açısı gözle görülsün
	var across := Vector2.RIGHT.rotated(tilt)
	var down := across.orthogonal() * -1.0
	var chord := sqrt(maxf(0.0, RADIUS * RADIUS - offset * offset))
	draw_line(c + down * offset - across * chord, c + down * offset + across * chord, Color.WHITE, 2.0)
	for mark in [-24.0, -12.0, 12.0, 24.0]:
		var half_width := 12.0 if absf(mark) > 20.0 else 7.0
		var at: Vector2 = c + down * (offset + mark)
		if at.distance_to(c) < RADIUS - 10.0:
			draw_line(at - across * half_width, at + across * half_width, Color(1, 1, 1, 0.55), 1.0)
	draw_arc(c, RADIUS, 0.0, TAU, 48, Color(0.5, 1.0, 0.7), 1.5)
	# Sabit uçak sembolü
	draw_line(c + Vector2(-20, 0), c + Vector2(-7, 0), Color(1.0, 0.9, 0.2), 3.0)
	draw_line(c + Vector2(7, 0), c + Vector2(20, 0), Color(1.0, 0.9, 0.2), 3.0)
	draw_circle(c, 2.5, Color(1.0, 0.9, 0.2))
