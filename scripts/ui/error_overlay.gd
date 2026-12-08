extends CanvasLayer
## Veri/başlatma hatalarını ekranda gösteren basit kaplama. Oyun durumuna dokunmaz.

const Texts := preload("res://scripts/core/texts.gd")


## Veri hatası başlığı: dil dosyası yüklenemediyse (hata tam da bu olabilir) İngilizce yedek kullanılır.
static func data_title() -> String:
	if Texts.has_key("error.data_title"):
		return Texts.t("error.data_title")
	return "DATA ERROR — the game could not start (check the data/ folder):"


func setup(title: String, messages: PackedStringArray) -> void:
	layer = 100
	var background := ColorRect.new()
	background.color = Color(0.1, 0.0, 0.0, 0.92)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 24
	label.offset_top = 24
	label.offset_right = -24
	label.offset_bottom = -24
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = "%s\n\n%s" % [title, "\n".join(messages)]
	background.add_child(label)
