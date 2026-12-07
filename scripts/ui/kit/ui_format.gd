extends RefCounted
## Arayüz sayı biçimleri. Ayırıcılar dil dosyasından gelir.

const Texts := preload("res://scripts/core/texts.gd")


## Binlik ayırıcıyla tam sayı (ör. 49.226).
static func group_digits(value: int) -> String:
	var digits := str(absi(value))
	var parts: Array[String] = []
	while digits.length() > 3:
		parts.push_front(digits.right(3))
		digits = digits.left(digits.length() - 3)
	parts.push_front(digits)
	return ("-" if value < 0 else "") + Texts.t("format.thousands").join(parts)
