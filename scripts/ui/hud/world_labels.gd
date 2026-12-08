extends RefCounted
## Dünya etiketlerinin sadeleştirilmesi (UI/UX v2.0 §5.9, UI-07 / HUD-06). Hedeflerin üstündeki ad/can
## yazıları (Label3D) ekranda üst üste binerse önemli olan kalır, diğeri o karede gizlenir:
## saldırılan hedef > sağlam hedef (yakın olan önce) > enkaz. Yalnızca yazının görünürlüğünü değiştirir;
## hedefin modeli, keşif durumu ve oyun kuralları değişmez. Yeni tespit veya hedefleme hesabı yoktur.

const GAP := 4.0   # etiketler arasında bırakılan boşluk (piksel)


## Etiketin ekrandaki kutusu. Kamera arkasındaysa boş kutu.
static func screen_rect(camera: Camera3D, label: Label3D) -> Rect2:
	var at := label.global_position
	if camera.is_position_behind(at):
		return Rect2()
	var center := camera.unproject_position(at)
	var font: Font = label.font if label.font != null else ThemeDB.fallback_font
	var text_size := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size)
	text_size += Vector2.ONE * float(label.outline_size) * 2.0
	# Sabit boyutlu etiket derinlikle büyür: bir yazı pikselinin ekrandaki boyu kameradan ölçülür.
	var depth := -(camera.global_transform.affine_inverse() * at).z
	var step := float(label.pixel_size) * (depth if label.fixed_size else 1.0)
	var unit := camera.unproject_position(at + camera.global_basis.x * step).distance_to(center)
	var size := text_size * unit
	return Rect2(center - size / 2.0, size)


## items: [{"rect": Rect2, "priority": float}] (küçük öncelik önce yerleşir). Döner: her öğe için görünür mü.
static func pick(items: Array) -> Array:
	var order := range(items.size())
	order.sort_custom(func(a, b): return float(items[a]["priority"]) < float(items[b]["priority"]))
	var shown := []
	shown.resize(items.size())
	var placed: Array[Rect2] = []
	for index in order:
		var rect: Rect2 = items[index]["rect"]
		var free := rect.has_area()
		for other in placed:
			if free and rect.grow(GAP / 2.0).intersects(other.grow(GAP / 2.0)):
				free = false
		shown[index] = free
		if free:
			placed.append(rect)
	return shown


## views: hedef görünümleri (GroundTargetView/DefenseView); focus: saldırılan hedef; from: uçağın yeri.
## hide_all: sinematik mod. Döner: gizlenen etiket sayısı.
static func arrange(camera: Camera3D, views: Array, focus: Node2D, from: Vector2, hide_all: bool) -> int:
	var items := []
	var labels: Array[Label3D] = []
	for view in views:
		var label: Label3D = view.get("label")
		if label == null or not view.visible:
			continue
		var target: Node2D = view.target
		var priority := 0.0 if target == focus else (2.0 if target.is_disabled else 1.0)
		priority += clampf(from.distance_to(target.position) / 1.0e6, 0.0, 0.5)
		items.append({"rect": screen_rect(camera, label), "priority": priority})
		labels.append(label)
	if hide_all:
		for label in labels:
			label.visible = false
		return labels.size()
	var shown := pick(items)
	var hidden := 0
	for i in labels.size():
		labels[i].visible = shown[i]
		hidden += 0 if shown[i] else 1
	return hidden
