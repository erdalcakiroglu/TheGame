extends ConfirmationDialog
## Onay penceresi (UI/UX v2.0 §15.3): geri dönülmez veya kritik işlem için açık açıklama.
## Açılınca odak "vazgeç" düğmesindedir; Enter yanlışlıkla işlemi onaylamaz. Esc vazgeçer.

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")


func _init() -> void:
	theme = UiThemeV2.get_theme()
	dialog_autowrap = true
	exclusive = true
	get_ok_button().theme_type_variation = "KitPrimary"
	get_cancel_button().theme_type_variation = "KitSecondary"


## Pencereyi metinlerle açar. Metinler çağırandan gelir (dil dosyası).
func ask(title_text: String, body: String, ok_text: String, cancel_text: String) -> void:
	title = title_text
	dialog_text = body
	ok_button_text = ok_text
	cancel_button_text = cancel_text
	popup_centered(Vector2i(UiTokens.px(620), 0))
	get_cancel_button().grab_focus()
