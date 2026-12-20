extends SceneTree
## UI-01 tasarım sistemi ve bileşen kiti testleri (UI/UX v2.0 §15, TDD arayüz kiti). Çalıştırma:
##   godot --headless --path . --script tests/test_ui_kit.gd

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiFonts := preload("res://scripts/ui/kit/ui_fonts.gd")
const UiIcons := preload("res://scripts/ui/kit/ui_icons.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ScreenShell := preload("res://scripts/ui/kit/screen_shell.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const SelectableCard := preload("res://scripts/ui/kit/components/selectable_card.gd")
const StatBar := preload("res://scripts/ui/kit/components/stat_bar.gd")
const EmptyState := preload("res://scripts/ui/kit/components/empty_state.gd")
const Toast := preload("res://scripts/ui/kit/components/toast.gd")
const ConfirmDialog := preload("res://scripts/ui/kit/components/confirm_dialog.gd")

var _total := 0
var _failed := 0
var _host: Control


func _init() -> void:
	await process_frame
	_host = Control.new()
	_host.theme = UiThemeV2.get_theme()
	root.add_child(_host)
	_host.size = Vector2(1280, 720)
	_tokens()
	_fonts()
	_icons()
	_theme()
	await _buttons()
	await _chips_and_cards()
	_bars()
	await _empty_toast_dialog()
	await _shell()
	await _gallery()
	print("\n%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Ölçek ve okunabilirlik (§15.1, §17): metin ≥ 4.5:1, vurgu/durum renkleri ≥ 3:1.
func _tokens() -> void:
	_check("px: 1080p referansı 720p tabana ölçeklenir", UiTokens.px(72) == 48 and UiTokens.px(1080) == 720, UiTokens.px(72))
	var surfaces := {"BG_BASE": UiTokens.BG_BASE, "SURFACE_1": UiTokens.SURFACE_1, "SURFACE_2": UiTokens.SURFACE_2}
	for surface_name in surfaces:
		for text_name in ["TEXT_PRIMARY", "TEXT_MUTED"]:
			var ratio := UiTokens.contrast(_token(text_name), surfaces[surface_name])
			_check("kontrast %s / %s ≥ 4.5" % [text_name, surface_name], ratio >= 4.5, ratio)
		for accent_name in ["ACCENT", "WARNING", "DANGER", "INFO"]:
			var ratio := UiTokens.contrast(_token(accent_name), surfaces[surface_name])
			_check("kontrast %s / %s ≥ 3" % [accent_name, surface_name], ratio >= 3.0, ratio)
	var action := UiTokens.contrast(UiTokens.TEXT_PRIMARY, UiTokens.ACTION_FILL)
	_check("ana düğme metni okunur (≥ 4.5)", action >= 4.5, action)


func _token(token_name: String) -> Color:
	return (UiTokens as GDScript).get(token_name)


func _fonts() -> void:
	print("font ailesi: ", UiFonts.loaded_family())
	var Tokens: GDScript = load("res://scripts/ui/kit/ui_tokens.gd")
	var theme: Dictionary = Tokens.read_theme()
	_check("tema dosyası okunur ve uygulanır", not theme.is_empty() and Tokens.FONT_BODY == int(theme.font_size.body)
		and Tokens.TEXT_MUTED == Color(str(theme.colors.text_muted)), theme.keys())
	var unknown: Array = []
	for group: Array in [["colors", ""], ["font_size", "FONT_"], ["space", "SPACE_"], ["size", ""], ["motion", ""]]:
		for key: String in theme.get(group[0], {}):
			if Tokens.get(str(group[1]) + key.to_upper()) == null:
				unknown.append(key)
	_check("tema dosyasındaki her anahtar tanınır", unknown.is_empty(), unknown)
	_check("yazı tipi Inter", UiFonts.loaded_family() == "Inter", UiFonts.loaded_family())
	var sample := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,:;!?/%+-·—"
	_check("yazı tipi İngilizce karakterleri kapsar", UiFonts.covers(sample), UiFonts.loaded_family())
	_check("yazı tipi Türkçe karakterleri kapsar", UiFonts.covers("çğıİöşüÇĞÖŞÜ"), UiFonts.loaded_family())
	_check("kalın yazı tipi var", UiFonts.bold() != null and UiFonts.regular() != null, null)


func _icons() -> void:
	var missing: Array = []
	for icon_name in UiIcons.PATHS:
		var tex := UiIcons.texture(icon_name)
		if tex == null or tex.get_width() <= 0:
			missing.append(icon_name)
	_check("bütün ikonlar çizilir", missing.is_empty(), missing)
	_check("ikonlar önbellekten gelir", UiIcons.texture("hangar") == UiIcons.texture("hangar"), null)
	_check("bilinmeyen ikon yok sayılır", not UiIcons.has_icon("does_not_exist"), null)


func _theme() -> void:
	var t: Theme = UiThemeV2.get_theme()
	var missing: Array = []
	for item in [["panel", "KitCard"], ["panel", "KitCardSelected"], ["panel", "KitTopBar"], ["panel", "KitActionBar"],
			["panel", "KitNavRail"], ["panel", "KitToast"], ["normal", "KitPrimary"], ["disabled", "KitPrimary"],
			["focus", "KitSecondary"], ["pressed", "KitNav"], ["hover", "KitIcon"]]:
		if not t.has_stylebox(item[0], item[1]):
			missing.append(item)
	_check("tema stilleri tanımlı", missing.is_empty(), missing)
	_check("logo yazısı 60 ref", t.get_font_size("font_size", "KitLogo") == UiTokens.px(UiTokens.FONT_LOGO), null)
	_check("tema tek kopyadır", UiThemeV2.get_theme() == t, null)


func _buttons() -> void:
	var button: Button = ActionButton.make("Start", ActionButton.Kind.PRIMARY, "play")
	_host.add_child(button)
	await process_frame
	var count := [0]
	button.activated.connect(func(): count[0] += 1)
	button.pressed.emit()
	button.pressed.emit()
	_check("çift tıklama tek işlem yapar", count[0] == 1, count[0])
	_check("düğme yüksekliği 48 ref", button.size.y == UiTokens.px(UiTokens.BUTTON_HEIGHT), button.size)
	_check("ikonlu düğme", button.icon != null and button.theme_type_variation == "KitPrimary", button.theme_type_variation)
	var blocked: Button = ActionButton.make("Buy", ActionButton.Kind.SECONDARY)
	_host.add_child(blocked)
	blocked.set_blocked("Hangar is full (12/12).")
	blocked.pressed.emit()
	_check("engelli düğme gerekçesini gösterir", blocked.disabled and blocked.tooltip_text == "Hangar is full (12/12)."
		and blocked.get_block_reason() == "Hangar is full (12/12).", blocked.tooltip_text)
	blocked.set_blocked("")
	_check("engel kalkar", not blocked.disabled and blocked.tooltip_text == "", blocked.tooltip_text)
	var icon_only: Button = ActionButton.make("Settings", ActionButton.Kind.ICON, "settings")
	_host.add_child(icon_only)
	await process_frame
	_check("ikon düğmesi kare ve metinsiz, ipucu metni var", icon_only.text == "" and icon_only.tooltip_text == "Settings"
		and is_equal_approx(icon_only.size.x, icon_only.size.y), [icon_only.text, icon_only.size])
	for node in [button, blocked, icon_only]:
		node.queue_free()


func _chips_and_cards() -> void:
	var chip: PanelContainer = StatusChip.make(StatusChip.Kind.MAINTENANCE, "MAINTENANCE · 2 DAYS")
	_host.add_child(chip)
	_check("durum etiketi rengi ve ikonu", chip.get_color() == UiTokens.WARNING and chip.has_icon()
		and chip.get_text() == "MAINTENANCE · 2 DAYS", chip.get_text())
	var ready: PanelContainer = StatusChip.make(StatusChip.Kind.READY, "READY")
	_host.add_child(ready)
	_check("hazır etiketi vurgu renginde", ready.get_color() == UiTokens.ACCENT, ready.get_color())

	var card: PanelContainer = SelectableCard.new()
	_host.add_child(card)
	card.setup("UAV-01", "Scout", null, "aircraft")
	var chosen := [0]
	card.chosen.connect(func(): chosen[0] += 1)
	card._gui_input(_click())
	_check("kart tıklanınca seçilir", chosen[0] == 1, chosen[0])
	_check("görsel yokken yer tutucu ikon", not card.has_thumbnail(), null)
	card.set_selected(true)
	_check("seçili kart stili", card.theme_type_variation == "KitCardSelected", card.theme_type_variation)
	card.set_blocked("In maintenance for 1 more day.")
	card._gui_input(_click())
	_check("engelli kart seçilmez ve gerekçe gösterir", chosen[0] == 1 and card.tooltip_text == "In maintenance for 1 more day."
		and card.theme_type_variation == "KitCardDisabled", [chosen[0], card.theme_type_variation])
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var thumb: PanelContainer = SelectableCard.new()
	_host.add_child(thumb)
	thumb.setup("Mission", "", ImageTexture.create_from_image(image))
	_check("görsel verilince yer tutucu gizlenir", thumb.has_thumbnail(), null)
	for node in [chip, ready, card, thumb]:
		node.queue_free()
	await process_frame


func _click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


func _bars() -> void:
	var bar: VBoxContainer = StatBar.new()
	bar.setup("HULL")
	bar.set_values(70, 110)
	_check("değer çubuğu oranı ve metni", is_equal_approx(bar.get_ratio(), 70.0 / 110.0) and bar.get_value_text() == "70/110",
		bar.get_value_text())
	bar.set_values(0, 0)
	_check("veri yoksa — gösterilir", bar.get_value_text() == "—" and bar.get_ratio() == 0.0, bar.get_value_text())
	var capacity: VBoxContainer = StatBar.new()
	capacity.setup("CAPACITY", true)
	capacity.set_values(8, 12)
	var normal: Color = capacity.get_state_color()
	capacity.set_values(12, 12)
	var full: Color = capacity.get_state_color()
	capacity.set_values(13, 12)
	var over: Color = capacity.get_state_color()
	_check("kapasite renkleri: dolu uyarı, aşım tehlike", normal != full and full == UiTokens.WARNING and over == UiTokens.DANGER,
		[normal, full, over])
	bar.free()
	capacity.free()


func _empty_toast_dialog() -> void:
	var empty: VBoxContainer = EmptyState.new()
	_host.add_child(empty)
	empty.setup("No missions flown yet", "Completed missions will appear here.", "history", "Open Mission Center")
	var fired := [0]
	empty.action.connect(func(): fired[0] += 1)
	var action_button: Button = empty.get_action_button()
	action_button.pressed.emit()
	_check("boş durum yönlendirme düğmesi", action_button.visible and fired[0] == 1 and empty.get_title() == "No missions flown yet",
		fired[0])
	var plain: VBoxContainer = EmptyState.new()
	_host.add_child(plain)
	plain.setup("No aircraft in maintenance", "All aircraft are ready.", "check", "", "positive")
	_check("eylemsiz boş durumda düğme gizli", not plain.get_action_button().visible, null)

	var toast: PanelContainer = Toast.new()
	_host.add_child(toast)
	toast.show_message("Saved", Toast.Kind.SUCCESS, 0.0)
	toast.show_message("Hangar is full", Toast.Kind.WARNING, 0.0)
	_check("yeni bildirim eskisinin yerini alır", toast.get_message() == "Hangar is full" and toast.visible, toast.get_message())
	toast.show_message("Short", Toast.Kind.INFO, 0.05)
	await create_timer(0.5).timeout
	_check("bildirim süresi dolunca kapanır", toast.get_message() == "", toast.get_message())

	var dialog: ConfirmationDialog = ConfirmDialog.new()
	_host.add_child(dialog)
	var confirmed := [0]
	dialog.confirmed.connect(func(): confirmed[0] += 1)
	dialog.ask("Start a new career?", "Your current save will be backed up.", "New Career", "Cancel")
	await process_frame
	_check("onay penceresi açılır, odak vazgeçte", dialog.visible and dialog.get_cancel_button().has_focus()
		and dialog.get_ok_button().text == "New Career", dialog.get_cancel_button().has_focus())
	_check("onay düğmeleri 48 ref yüksekliğinde", dialog.get_ok_button().get_combined_minimum_size().y >= UiTokens.px(UiTokens.BUTTON_HEIGHT),
		dialog.get_ok_button().get_combined_minimum_size())
	dialog.hide()
	_check("vazgeçince işlem yapılmaz", confirmed[0] == 0, confirmed[0])
	for node in [empty, plain, toast, dialog]:
		node.queue_free()
	await process_frame


## Ekran iskeleti (§4, §16): 720p ve 21:9'da taşma/çakışma yok; dar ekranda menü ikonlara iner.
func _shell() -> void:
	var shell: Control = ScreenShell.new()
	_host.add_child(shell)
	shell.set_title("BASE", "Command Center")
	shell.show_back("Back")
	for id in ["overview", "hangar", "missions", "maintenance", "market", "history", "stats", "settings"]:
		shell.add_nav(id, id.capitalize(), "overview")
	shell.set_status("day", "BASE DAY", "229")
	shell.set_status("fleet", "FLEET", "12/12", UiTokens.WARNING)
	shell.set_status("credits", "CREDITS", "49,226")
	shell.top_actions.add_child(ActionButton.make("Next Day", ActionButton.Kind.SECONDARY, "next_day"))
	shell.set_action_bar_visible(true)
	shell.action_left.add_child(ActionButton.make("Back", ActionButton.Kind.SECONDARY, "back"))
	shell.action_right.add_child(ActionButton.make("Start Mission", ActionButton.Kind.PRIMARY, "play"))
	var selected := [""]
	shell.nav_selected.connect(func(id): selected[0] = id)
	shell.get_nav_button("hangar").pressed.emit()
	_check("menü seçimi sinyal verir", selected[0] == "hangar", selected[0])
	shell.set_status("credits", "CREDITS", "50,000")
	_check("durum değeri güncellenir", shell.get_status("credits") == "50,000", shell.get_status("credits"))

	for width in [1280.0, 1680.0, 2240.0]:
		_host.size = Vector2(width, 720)
		await process_frame
		await process_frame
		var label := "%dx720" % int(width)
		_check(label + ": üst şerit 72 ref", is_equal_approx(shell.top_bar.size.y, UiTokens.px(UiTokens.TOP_BAR)), shell.top_bar.size)
		_check(label + ": eylem şeridi 72 ref", is_equal_approx(shell.action_bar.size.y, UiTokens.px(UiTokens.ACTION_BAR)),
			shell.action_bar.size)
		_check(label + ": kabuk ekranı doldurur, taşmaz", shell.size == _host.size, shell.size)
		var top: Rect2 = shell.top_bar.get_global_rect()
		var content: Rect2 = shell.content.get_global_rect()
		var nav: Rect2 = shell.nav_rail.get_global_rect()
		var bar: Rect2 = shell.action_bar.get_global_rect()
		_check(label + ": bölgeler çakışmaz", top.end.y <= content.position.y and content.end.y <= bar.position.y
			and nav.end.x <= content.position.x and bar.end.y <= 720.5, [top, nav, content, bar])
		_check(label + ": tam menü", not shell.compact and shell.get_nav_button("hangar").text == "Hangar", shell.compact)
		_check(label + ": üst şerit içeriği sığar", shell.top_bar.get_combined_minimum_size().x <= width, shell.top_bar.get_combined_minimum_size())

	_host.size = Vector2(1000, 720)
	await process_frame
	await process_frame
	_check("dar ekranda menü ikonlara iner", shell.compact and shell.get_nav_button("hangar").text == ""
		and is_equal_approx(shell.nav_rail.size.x, UiTokens.px(UiTokens.NAV_COMPACT)), [shell.compact, shell.nav_rail.size])
	_check("dar ekranda ipucu adı gösterir", shell.get_nav_button("hangar").tooltip_text == "Hangar", null)
	_host.size = Vector2(1280, 720)
	await process_frame
	await process_frame
	_check("genişleyince menü geri gelir", not shell.compact and shell.get_nav_button("hangar").text == "Hangar", shell.compact)
	shell.queue_free()
	await process_frame


func _gallery() -> void:
	var gallery: Control = load("res://scenes/ui/dev/ui_gallery.tscn").instantiate()
	_host.add_child(gallery)
	await process_frame
	await process_frame
	_check("bileşen galerisi açılır", gallery.shell != null and gallery.cards.size() == 4, null)
	_check("galeride Başlat gerekçeyle engelli", gallery.start_button.disabled and gallery.start_button.tooltip_text != "", null)
	gallery.queue_free()
	await process_frame


func _check(test_name: String, condition: bool, details: Variant) -> void:
	_total += 1
	if condition:
		print("PASS  ", test_name)
	else:
		_failed += 1
		print("FAIL  ", test_name, "  ", details)
