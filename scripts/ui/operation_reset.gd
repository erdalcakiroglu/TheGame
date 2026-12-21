extends RefCounted
## "Harekâtı Sıfırla" komutu (KURALLAR §160): paket harekâtının kalıcı dünya kaydını siler ve kaydeder; harekât bir
## sonraki açılışta bütün hedef, gemi ve savunmalar sağlam, keşif kapalı başlar. Gün, kredi, filo ve öteki bölgeler
## değişmez. Ekran yalnız bu komutu çağırır.

const SaveService := preload("res://scripts/core/save_service.gd")
const MissionSaveService := preload("res://scripts/core/mission_save_service.gd")
const Texts := preload("res://scripts/core/texts.gd")


## Sıfırlanabilir harekât: içerik paketinden gelen ve kalıcı dünyası olan görev.
static func applies(catalog: RefCounted, mission_id: String) -> bool:
	return catalog.packages.missions.has(mission_id) and str(catalog.get_mission(mission_id).get("world_id", "")) != ""


## Sıfırlanacak kayıt var mı (harekâtta en az bir sorti yapılmış).
static func has_record(state: RefCounted, catalog: RefCounted, mission_id: String) -> bool:
	return applies(catalog, mission_id) and state.worlds.has(str(catalog.get_mission(mission_id)["world_id"]))


## Sıfırlama kapalıysa gerekçesi; açıksa boş. Askıdaki görev kaydı dünyayı taşıdığı için önce o kapatılır.
static func blocked_reason(state: RefCounted, catalog: RefCounted, mission_id: String) -> String:
	if MissionSaveService.exists():
		return Texts.t("save.blocked")
	return "" if has_record(state, catalog, mission_id) else Texts.t("mission_center.reset_nothing")


static func apply(state: RefCounted, catalog: RefCounted, mission_id: String) -> bool:
	if blocked_reason(state, catalog, mission_id) != "":
		return false
	state.worlds.erase(str(catalog.get_mission(mission_id)["world_id"]))
	return SaveService.save(state)
