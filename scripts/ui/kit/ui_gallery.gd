extends Control
## YALNIZ GELİŞTİRME: bileşen galerisi (UI-01). Oyundan erişilmez; bileşenlerin bütün durumlarını
## 720p/1080p ekran görüntüsüyle denetlemek için açılır. Buradaki sayılar örnek değerdir (SAMPLE), oyun verisi değildir.

const UiTokens := preload("res://scripts/ui/kit/ui_tokens.gd")
const UiThemeV2 := preload("res://scripts/ui/kit/ui_theme_v2.gd")
const ScreenShell := preload("res://scripts/ui/kit/screen_shell.gd")
const ActionButton := preload("res://scripts/ui/kit/components/action_button.gd")
const StatusChip := preload("res://scripts/ui/kit/components/status_chip.gd")
const SelectableCard := preload("res://scripts/ui/kit/components/selectable_card.gd")
const StatBar := preload("res://scripts/ui/kit/components/stat_bar.gd")
const EmptyState := preload("res://scripts/ui/kit/components/empty_state.gd")
const Toast := preload("res://scripts/ui/kit/components/toast.gd")
const ConfirmDialog := preload("res://scripts/ui/kit/components/confirm_dialog.gd")

var shell: Control
var toast: PanelContainer
var dialog: ConfirmationDialog
var start_button: Button
var cards: Array = []


func _ready() -> void:
	theme = UiThemeV2.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	shell = ScreenShell.new()
	add_child(shell)
	shell.set_title("UI KIT · SAMPLE DATA", "Component Gallery")
	shell.show_back("Back")
	for item in [["overview", "Overview", "overview"], ["hangar", "Hangar", "hangar"], ["missions", "Missions", "mission"],
			["maintenance", "Maintenance", "maintenance"], ["market", "Procurement", "market"],
			["history", "History", "history"], ["stats", "Statistics", "stats"], ["settings", "Settings", "settings"]]:
		shell.add_nav(item[0], item[1], item[2])
	shell.select_nav("overview")
	shell.set_status("day", "BASE DAY", "229")
	shell.set_status("fleet", "FLEET", "12/12", UiTokens.WARNING)
	shell.set_status("credits", "CREDITS", "49,226")
	var next_day := ActionButton.make("Next Day", ActionButton.Kind.SECONDARY, "next_day")
	shell.top_actions.add_child(next_day)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.content.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XL))
	scroll.add_child(column)
	_typography(column)
	_buttons(column)
	_chips(column)
	_cards(column)
	_bars(column)
	_empty(column)

	shell.set_action_bar_visible(true)
	var back := ActionButton.make("Back", ActionButton.Kind.SECONDARY, "back")
	shell.action_left.add_child(back)
	var summary := Label.new()
	summary.theme_type_variation = "KitMuted"
	summary.text = "Selection summary · capacity 8/12 · cost 240 CR"
	shell.action_center.add_child(summary)
	var reason := Label.new()
	reason.theme_type_variation = "KitMuted"
	reason.add_theme_color_override("font_color", UiTokens.WARNING)
	reason.text = "Add at least one item to start."
	shell.action_right.add_child(reason)
	start_button = ActionButton.make("Start Mission", ActionButton.Kind.PRIMARY, "play")
	start_button.set_blocked(reason.text)
	shell.action_right.add_child(start_button)

	toast = Toast.new()
	add_child(toast)
	dialog = ConfirmDialog.new()
	add_child(dialog)


func _section(parent: Control, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	parent.add_child(box)
	var label := Label.new()
	label.theme_type_variation = "KitCaption"
	label.text = title
	box.add_child(label)
	return box


func _typography(parent: Control) -> void:
	var box := _section(parent, "TYPOGRAPHY")
	for item in [["KitLogo", "AIR FORCE COMMANDER"], ["KitScreenTitle", "Screen Title 36"], ["KitPanelTitle", "Panel Title 24"],
			["KitBody", "Body text 18 · Türkçe: çğıİöşü ÇĞÖŞÜ · 0123456789"], ["KitMuted", "Secondary text 15"],
			["KitKPI", "49,226"], ["KitAccent", "Accent text"]]:
		var label := Label.new()
		label.theme_type_variation = item[0]
		label.text = item[1]
		box.add_child(label)


func _buttons(parent: Control) -> void:
	var box := _section(parent, "BUTTONS · normal / hover / focus / pressed / disabled")
	for kind in [ActionButton.Kind.PRIMARY, ActionButton.Kind.SECONDARY, ActionButton.Kind.ICON]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
		box.add_child(row)
		var icon_name := "play" if kind == ActionButton.Kind.PRIMARY else ("info" if kind == ActionButton.Kind.SECONDARY else "settings")
		var normal := ActionButton.make("Normal", kind, icon_name)
		row.add_child(normal)
		var hover := ActionButton.make("Hover", kind, icon_name)
		row.add_child(hover)
		# Tema ancak ağaca eklendikten sonra çözülür; önizleme stili ondan sonra okunur.
		hover.add_theme_stylebox_override("normal", hover.get_theme_stylebox("hover"))
		var focus := ActionButton.make("Focus", kind, icon_name)
		row.add_child(focus)
		if kind == ActionButton.Kind.PRIMARY:
			focus.grab_focus.call_deferred()
		var pressed := ActionButton.make("Pressed", kind, icon_name)
		pressed.toggle_mode = true
		pressed.button_pressed = true
		row.add_child(pressed)
		var blocked := ActionButton.make("Disabled", kind, icon_name)
		blocked.set_blocked("Hangar is full (12/12).")
		row.add_child(blocked)
		var reason := Label.new()
		reason.theme_type_variation = "KitMuted"
		reason.text = blocked.get_block_reason()
		row.add_child(reason)


func _chips(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	_section(parent, "STATUS CHIPS").add_child(row)
	for item in [[StatusChip.Kind.READY, "READY"], [StatusChip.Kind.MAINTENANCE, "MAINTENANCE · 2 DAYS"],
			[StatusChip.Kind.SUPPLY, "IN SUPPLY"], [StatusChip.Kind.SUCCESS, "SUCCESS"], [StatusChip.Kind.FAILED, "FAILED"],
			[StatusChip.Kind.WARNING, "CAPACITY FULL"], [StatusChip.Kind.INFO, "INFO"]]:
		row.add_child(StatusChip.make(item[0], item[1]))


func _cards(parent: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_L))
	grid.add_theme_constant_override("v_separation", UiTokens.px(UiTokens.SPACE_L))
	_section(parent, "CARDS · normal / hover / selected / disabled (placeholder thumbnails)").add_child(grid)
	var specs := [["UAV-01", "Bayraktar TB2", StatusChip.Kind.READY, "READY", ""],
		["UAV-07", "TUSAŞ ANKA", StatusChip.Kind.READY, "READY", ""],
		["UAV-12", "Bayraktar AKINCI", StatusChip.Kind.READY, "READY", ""],
		["UAV-32", "TUSAŞ ANKA-3", StatusChip.Kind.MAINTENANCE, "MAINTENANCE · 1 DAY", "In maintenance for 1 more day."]]
	for i in specs.size():
		var spec: Array = specs[i]
		var card := SelectableCard.new()
		card.custom_minimum_size = Vector2(UiTokens.px(300), 0)
		grid.add_child(card)
		card.setup(spec[0], spec[1], null, "aircraft")
		card.add_footer(StatusChip.make(spec[2], spec[3]))
		card.set_blocked(spec[4])
		card.chosen.connect(_on_card_chosen.bind(card))
		cards.append(card)
		if i == 1:
			card.set_meta("hover_preview", true)
			card.theme_type_variation = "KitCardHover"
	cards[2].set_selected(true)


func _on_card_chosen(card: Control) -> void:
	for other in cards:
		other.set_selected(other == card)
	toast.show_message("%s selected" % card.get_title(), Toast.Kind.SUCCESS)


func _bars(parent: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", UiTokens.px(UiTokens.SPACE_XL))
	_section(parent, "STAT / CAPACITY BARS").add_child(grid)
	for item in [["HULL", 70.0, 110.0, false], ["CAPACITY", 12.0, 12.0, true], ["ENERGY", 0.0, 0.0, false]]:
		var bar := StatBar.new()
		bar.custom_minimum_size = Vector2(UiTokens.px(320), 0)
		bar.setup(item[0], item[3])
		bar.set_values(item[1], item[2])
		grid.add_child(bar)


func _empty(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_XXL))
	_section(parent, "EMPTY STATES · TOAST · CONFIRM").add_child(row)
	var positive := EmptyState.new()
	positive.setup("No aircraft in maintenance", "All aircraft are ready.", "check", "", "positive")
	row.add_child(positive)
	var empty := EmptyState.new()
	empty.setup("No missions flown yet", "Completed missions will appear here.", "history", "Open Mission Center")
	row.add_child(empty)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", UiTokens.px(UiTokens.SPACE_M))
	row.add_child(actions)
	for item in [["Show info toast", Toast.Kind.INFO], ["Show warning toast", Toast.Kind.WARNING]]:
		var button := ActionButton.make(item[0], ActionButton.Kind.SECONDARY)
		button.activated.connect(func(): toast.show_message(item[0].trim_prefix("Show ").capitalize(), item[1]))
		actions.add_child(button)
	var ask := ActionButton.make("Open confirm dialog", ActionButton.Kind.SECONDARY, "warning")
	ask.activated.connect(func(): dialog.ask("Start a new career?", "Your current save will be backed up and replaced.",
		"New Career", "Cancel"))
	actions.add_child(ask)
