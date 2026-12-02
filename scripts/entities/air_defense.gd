extends "res://scripts/entities/ground_object.gd"
## Hava savunması: yer nesnesi gibi can ve hasar durumu taşır (oyuncu ona ateş edebilir),
## ayrıca atış aralığı (yeniden dolum) tutar. Ne zaman ateş edeceğine AirDefenseSystem karar verir.
## Okunabilirlik: menzil halkası, "Aktif / Devre dışı" durumu ve yeniden dolum süresi çizilir.

const Texts := preload("res://scripts/core/texts.gd")

var weapon_range := 0.0
var fire_interval := 0.0
var hit_chance := 0.0
var damage_to_aircraft := 0
var cooldown := 0.0    # saniye; 0 ise atışa hazır

var _last_shown_second := -1


func configure(game_stats: Dictionary) -> void:
	weapon_range = float(game_stats["range"])
	fire_interval = float(game_stats["fire_interval"])
	hit_chance = float(game_stats["hit_chance"])
	damage_to_aircraft = int(game_stats["damage_to_aircraft"])
	cooldown = fire_interval   # görev başında ilk atış bir aralık sonra
	queue_redraw()


## Yeniden dolum süresini oyun zamanıyla azaltır.
func tick_cooldown(game_delta: float) -> void:
	cooldown = maxf(0.0, cooldown - game_delta)
	var shown := ceili(cooldown)
	if shown != _last_shown_second:
		_last_shown_second = shown
		queue_redraw()


func reset_cooldown() -> void:
	cooldown = fire_interval
	queue_redraw()


func _draw() -> void:
	if not is_disabled:
		draw_arc(Vector2.ZERO, weapon_range, 0.0, TAU, 96, Color(1.0, 0.25, 0.2, 0.55), 3.0)
	super._draw()
	var status := Texts.t("defense.disabled") if is_disabled else \
		(Texts.t("defense.ready") if cooldown <= 0.0 else Texts.t("defense.reload", [ceili(cooldown)]))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-_size * 1.5, _size * 1.3 + 32.0), status,
		HORIZONTAL_ALIGNMENT_CENTER, _size * 3.0, 14, Color(1.0, 0.85, 0.6))
