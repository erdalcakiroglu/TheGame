extends SceneTree
## Hedef işaretlerinin yerleşimi ve Girit'te işaretle hedef seçimi (KURALLAR §121).

const TargetMarks := preload("res://scripts/ui/hud/target_marks.gd")
const TargetReticle := preload("res://scripts/ui/target_reticle.gd")

var _total := 0
var _failed := 0


func _init() -> void:
	var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/view3d.json"))["target_marks"]
	var lift := float(settings["lift"])
	var spacing := float(settings["spacing"])

	var lone: Array = TargetMarks.layout([Vector2(100, 100), Vector2(400, 300)], settings)
	_check("uzak hedeflerin işareti kendi noktasının üstünde", lone[0] == Vector2(100, 100 - lift) and lone[1] == Vector2(400, 300 - lift), lone)

	# Kastelli'deki dört F-16 gibi: 5-6 piksel arayla duran noktalar
	var anchors := [Vector2(645, 435), Vector2(634, 432), Vector2(651, 437), Vector2(640, 434)]
	var fan: Array = TargetMarks.layout(anchors, settings)
	var closest := INF
	for a in fan.size():
		for b in range(a + 1, fan.size()):
			closest = minf(closest, fan[a].distance_to(fan[b]))
	_check("kümedeki işaretler en az `spacing` arayla açılır", closest >= spacing - 0.01, [closest, fan])
	_check("sıra soldan sağa hedeflerin sırasını korur", fan[1].x < fan[3].x and fan[3].x < fan[0].x and fan[0].x < fan[2].x, fan)
	_check("açılan sıra kümenin üstünde durur", fan.all(func(p): return p.y <= 432 - lift + 0.01), fan)
	for index in anchors.size():
		if TargetMarks.nearest(fan, fan[index], float(settings["pick_radius"])) != index:
			_check("her işaret kendi hedefini seçer", false, index)
	_check("işaretlerden uzakta seçim yok", TargetMarks.nearest(fan, Vector2(900, 100), float(settings["pick_radius"])) == -1, null)

	var many: Array = []
	for index in 20:
		many.append(Vector2(500 + index, 400))
	var rows: Array = TargetMarks.layout(many, settings)
	var heights := {}
	closest = INF
	for a in rows.size():
		heights[rows[a].y] = int(heights.get(rows[a].y, 0)) + 1
		for b in range(a + 1, rows.size()):
			closest = minf(closest, rows[a].distance_to(rows[b]))
	_check("kalabalık küme `row_max`lık sıralara bölünür", heights.size() == 3 and heights.values().max() == int(settings["row_max"])
		and closest >= spacing - 0.01, [heights, closest])

	# Yan yana iki küme açılınca birbirine değerse tek sıra olur
	var near: Array = TargetMarks.layout([Vector2(300, 300), Vector2(304, 300), Vector2(300 + spacing + 6, 300), Vector2(304 + spacing + 6, 300)], settings)
	closest = INF
	for a in near.size():
		for b in range(a + 1, near.size()):
			closest = minf(closest, near[a].distance_to(near[b]))
	_check("açılan komşu kümeler çakışmaz", closest >= spacing - 0.01, [closest, near])
	_check("yerleşim aynı girdide aynı sonucu verir", TargetMarks.layout(anchors, settings) == fan, null)

	_check("simge: üs parçasının listesi, sonra biçim, yoksa eşkenar dörtgen",
		TargetMarks.icon_for("kastelli/aircraft/1", "base_part", settings) == "triangle"
		and TargetMarks.icon_for("kastelli/runways/0", "base_part", settings) == "bar"
		and TargetMarks.icon_for("", "ship", settings) == "boat" and TargetMarks.icon_for("", "depot", settings) == "square"
		and TargetMarks.icon_for("", "bilinmeyen", settings) == "diamond", null)
	var known := true
	for icon in (settings["icons"] as Dictionary).values():
		known = known and TargetReticle.icon_points(str(icon)).size() >= 3 and (str(icon) == "diamond" or TargetReticle.icon_points(str(icon)) != TargetReticle.icon_points("diamond"))
	_check("verideki her simgenin çizimi var", known, settings["icons"])

	await _girit()
	print("%d test, %d başarısız" % [_total, _failed])
	quit(1 if _failed > 0 else 0)


## Girit Harekâtı'nda Kastelli'ye yüksekten bakış: her işaret kendi hedefini seçer; fare hedefin üstündeyken
## sensör penceresi atış başlamadan açılır.
func _girit() -> void:
	load("res://scripts/core/save_service.gd").path = "user://marks_save.json"
	load("res://scripts/core/options_service.gd").path = "user://marks_options.json"
	var sortie = load("res://scripts/core/mission_save_service.gd")
	sortie.path = "user://marks_sortie.json"
	sortie.delete()
	DirAccess.remove_absolute("user://marks_save.json")
	await process_frame
	var catalog = load("res://scripts/data/catalog_loader.gd").new()
	catalog.load_all()
	load("res://scripts/core/save_service.gd").load_or_create(catalog)
	load("res://scripts/core/scene_flow.gd").start_mission(self, catalog, {"light": 2, "standard": 1}, "clear", "girit_strike", "ac_1")
	var scene: Node = null
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.is_node_ready() and str(current_scene.name).begins_with("MissionScene"):
			scene = current_scene
			break
	if scene == null:
		_check("Girit Harekâtı sahnesi açılır", false, null)
		return
	for i in 5:
		await process_frame
	var aircraft: Node2D = scene._aircraft
	var target: Node2D = scene._find_ground_object("kastelli_f16")
	aircraft.position = target.position + Vector2(600, 0)
	aircraft.command_move(target.position)
	scene.altitude.set_level(3)
	for i in 240:   # uçak aynı uzaklıkta tutulur: kare süresine bağlı olarak hedefin üstüne varmasın
		aircraft.position = target.position + Vector2(600, 0)
		await process_frame
	var marks: Dictionary = scene.mark_layout()
	var kastelli: Array = marks.keys().filter(func(id): return str(id).begins_with("kastelli"))
	var spacing := float(scene._view_settings["target_marks"]["spacing"])
	var closest := INF
	var wrong: Array = []
	for id in kastelli:
		if scene.target_at(marks[id]).instance_id != id:
			wrong.append(id)
		for other in kastelli:
			if other != id:
				closest = minf(closest, marks[id].distance_to(marks[other]))
	_check("Kastelli'nin 17 hedefi (7 üs parçası, 4 tank, 4 obüs, 2 mevzi) işaretli, işaretler ayrık", kastelli.size() == 17 and closest >= spacing - 0.01, [kastelli.size(), closest])
	_check("her işarete tıklayınca kendi hedefi seçilir", wrong.is_empty(), wrong)
	var camera: Camera3D = scene.get_viewport().get_camera_3d()
	var aim: Vector2 = camera.unproject_position(scene.target_views[target.instance_id].get_aim_point())
	_check("işaretlerin dışında, hedefin kendi yerine tıklamak da hedef bulur", scene.target_at(aim) != null, aim)

	scene.hover_point = marks[target.instance_id]
	scene.refresh_view()
	var shown: Array = scene.target_reticle.get_shown().filter(func(m): return m.get("hover", false))
	_check("fare işaretin üstünde: hedef vurgulanır, simgesi uçak", scene.hover_target == target and shown.size() == 1
		and shown[0]["icon"] == "triangle" and shown[0]["at"] == marks[target.instance_id], [scene.hover_target, shown])
	_check("kümede yazısı gizlenen hedefin adı işaretin yanında yazılır",
		scene.target_views[target.instance_id].label.visible or str(shown[0].get("text", "")).contains(target.display_name), shown)
	_check("atış başlamadan sensör penceresi açılır, başlıkta hedefin adı; pencerede yazı çizilmez", scene.target_window.visible
		and scene.target_window.caption.text.contains(target.display_name) and scene.attack_target == null
		and not scene.target_window.camera.get_cull_mask_value(scene.target_window.LABEL_LAYER),
		[scene.target_window.visible, scene.target_window.caption.text])
	scene.hover_point = Vector2(5, 5)
	scene.refresh_view()
	_check("fare çekilince pencere kapanır", scene.hover_target == null and not scene.target_window.visible, scene.hover_target)
	scene.inspect_at(marks[target.instance_id])
	scene.refresh_view()
	_check("sol tıkla seçilen hedef pencerede kalır", scene.inspected_target == target and scene.target_window.visible, scene.inspected_target)
	scene.inspect_at(Vector2(5, 5))
	scene.refresh_view()
	_check("boş yere tıklayınca pencere kapanır", scene.inspected_target == null and not scene.target_window.visible, null)
	scene.command_at(marks[target.instance_id])
	_check("işarete sağ tık o hedefe atak başlatır", scene.attack_target == target, scene.attack_target)
	scene.refresh_view()
	_check("saldırılan hedef işaret sırasından çıkar, nişangah alır", not scene.mark_layout().has(target.instance_id)
		and scene.target_reticle.get_shown().filter(func(m): return m["attack"]).size() == 1, null)
	sortie.delete()
	DirAccess.remove_absolute("user://marks_save.json")
	DirAccess.remove_absolute("user://marks_options.json")


func _check(name: String, ok: bool, detail: Variant) -> void:
	_total += 1
	if ok:
		print("PASS  ", name)
	else:
		_failed += 1
		print("FAIL  ", name, "  ", detail)
