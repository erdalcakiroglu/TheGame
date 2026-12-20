extends RefCounted
## Arayüz sayı biçimleri. Ayırıcılar dil dosyasından gelir.

const Texts := preload("res://scripts/core/texts.gd")


## Görevdeki haritanın ölçeği (metre / birim, KURALLAR §117); 0: ölçeksiz eski harita. Görev sahnesi yazar.
static var map_unit_m := 0.0


## Ekranda mesafe: gerçek ölçekli haritada "850 m" / "12,4 km", eski haritada "73 birim".
static func distance(units: float) -> String:
	if map_unit_m <= 0.0:
		return Texts.t("distance.units", [int(units)])
	var meters := units * map_unit_m
	if meters < 1000.0:
		return Texts.t("distance.m", [int(round(meters / 10.0)) * 10])
	return Texts.t("distance.km", [("%.1f" % (meters / 1000.0)).replace(".", Texts.t("format.decimal"))])


## Binlik ayırıcıyla tam sayı (ör. 49.226).
static func group_digits(value: int) -> String:
	var digits := str(absi(value))
	var parts: Array[String] = []
	while digits.length() > 3:
		parts.push_front(digits.right(3))
		digits = digits.left(digits.length() - 3)
	parts.push_front(digits)
	return ("-" if value < 0 else "") + Texts.t("format.thousands").join(parts)
