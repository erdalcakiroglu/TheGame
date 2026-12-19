extends RefCounted
## Bırakma zarfı (KURALLAR §122): gerçek ölçekli haritada mühimmatın azami uzaklığı ve uçuş süresi.
## `flight`: munitions.json › flight ({type: glide|rocket|cruise, speed_ms, glide_ratio});
## `rules`: view3d.json › release ({time_compression, rocket_low_factor, full_height_m}).
## `height_m`: uçağın hedeften yüksekliği. Yalnızca hesap yapar; oyun durumunu okumaz.


## Yerde ölçülen azami uzaklık (km). max_km: üreticinin yayımladığı azami menzil.
## Süzülen mühimmat: süzülme oranı × yükseklik, en çok azami (yatay uzaklık). Motorlu ve seyir: eğik menzil, alçakta `rocket_low_factor` kadarı.
static func reach_km(max_km: float, flight: Dictionary, height_m: float, rules: Dictionary) -> float:
	var height_km := absf(height_m) / 1000.0
	if str(flight["type"]) == "glide":
		return clampf(float(flight["glide_ratio"]) * height_m / 1000.0, 0.0, max_km)
	var share := clampf(height_m / float(rules["full_height_m"]), 0.0, 1.0)
	var slant := max_km * lerpf(float(rules["rocket_low_factor"]), 1.0, share)
	return 0.0 if height_km >= slant else sqrt(slant * slant - height_km * height_km)


## Uçuş süresi (oyun saniyesi): eğik mesafe / gerçek hız, oyunun hareket sıkıştırmasıyla kısalır.
static func seconds(horizontal_m: float, height_m: float, flight: Dictionary, rules: Dictionary) -> float:
	return sqrt(horizontal_m * horizontal_m + height_m * height_m) / float(flight["speed_ms"]) / float(rules["time_compression"])
