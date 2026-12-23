extends RefCounted
## Kural testleri için sabit mühimmat değerleri: denge ayarı (data/munitions.json) değişse de
## isabet zarı ve hasar kuralı testleri aynı sayılarla çalışır. Gerçek değerler ayrıca doğrulanır.

const VALUES := {"light": [20, 80], "standard": [40, 70], "heavy": [70, 55]}   # [hasar, isabet]
const RANGES := {"light": 180, "standard": 250, "heavy": 320}


## Enerji kuralı testleri saniyede 1 enerjiyle çalışır (uçuş süresi ayarından bağımsız).
static func pin_energy(catalog: RefCounted) -> void:
	for id in ["uav_tb2", "uav_anka", "uav_akinci", "uav_anka3", "uav_kizilelma"]:
		catalog.get_aircraft(id)["game_stats"]["energy_per_second"] = 1.0


## Menzil kuralı testleri sabit mesafelerle çalışır (181 dışarıda, 300 savunma sınırı gibi).
static func pin_ranges(catalog: RefCounted) -> void:
	for id in RANGES:
		catalog.get_munition(id)["game_stats"]["range"] = RANGES[id]
		catalog.get_munition(id)["game_stats"]["min_range"] = 0
	pin_defenses(catalog, 300.0)


const DEFENSE_IDS := ["korkut", "sungur", "hisar_a", "hisar_o", "siper", "samp_t"]


## Savunma kuralı testleri katman ayarından bağımsız tek tip savunmayla çalışır (tavan sınırsız, radarlı).
static func pin_defenses(catalog: RefCounted, reach: float) -> void:
	for id in DEFENSE_IDS:
		var data: Dictionary = catalog.get_air_defense(id)
		data["max_hp"] = 80
		data["game_stats"].merge({"range": reach, "ceiling_m": 100000, "sensor": "radar", "fire_interval": 10.0,
			"hit_chance": 65, "damage_to_aircraft": 30, "lock_seconds": 3.0}, true)


static func apply(catalog: RefCounted) -> void:
	for id in VALUES:
		var stats: Dictionary = catalog.get_munition(id)["game_stats"]
		stats["damage"] = VALUES[id][0]
		stats["base_hit_chance"] = VALUES[id][1]


## Filo, kredi, depo ve görev listesi testleri eski başlangıçla çalışır (3 TB2, 1500 kredi, kısmi depo): başlangıç ayarı
## (KURALLAR §77) değişse de kimlikler (ac_1..ac_3) ve hesaplar aynı kalır. Gerçek başlangıç test_save'de doğrulanır.
const START_STOCK := {"light": 16, "standard": 8, "heavy": 4, "teber": 4, "tolun": 4, "cirit": 8, "lumtas": 4, "hellfire": 4,
	"brimstone": 2, "paveway4": 2, "gbu39": 4, "ba7": 4, "ft9": 4, "ft7": 2, "somj": 0}


const MAX_STOCK := {"light": 40, "standard": 24, "heavy": 16, "teber": 12, "tolun": 12, "cirit": 40, "lumtas": 24, "hellfire": 24,
	"brimstone": 16, "paveway4": 12, "gbu39": 12, "ba7": 24, "ft9": 24, "ft7": 8, "somj": 4}


static func pin_start(catalog: RefCounted) -> void:
	pin_scenarios(catalog)
	catalog.settings["fleet_settings"].erase("starting_aircraft_ids")
	catalog.settings["fleet_settings"].erase("emergency_aircraft_ids")   # eski tıkanma önlemi (§28); yenisi test_career'da
	catalog.settings.erase("career_levels")                               # bütün uçaklar açık (§86 öncesi)
	catalog.settings["economy_settings"]["starting_credits"] = 1500
	for id in START_STOCK:
		catalog.get_munition(id)["supply"]["starting_stock"] = START_STOCK[id]
		catalog.get_munition(id)["supply"]["max_stock"] = MAX_STOCK[id]


## Küçük sahne testleri gerçek kariyerden bağımsızdır. Bu örnekler yalnızca bellekte oluşturulur.
static func pin_scenarios(catalog: RefCounted) -> void:
	catalog.settings["mission_settings"] = {"available_categories": ["career"]}
	catalog.settings["start_mission_id"] = "sample_standard"
	for sample in SAMPLES:
		catalog._missions[sample["id"]] = sample.duplicate(true)
	var survey: Dictionary = catalog.get_mission("training_recon").duplicate(true)
	for key in ["requires", "steps"]:
		survey.erase(key)
	survey.merge({"id": "sample_survey", "category": "career", "display_name": "Örnek D", "grade": "hard"}, true)
	catalog._missions["sample_survey"] = survey


const SAMPLES := [
	{
		"id": "sample_basic",
		"map_id": "island_01",
		"objective": "strike",
		"grade": "easy",
		"time_limit_seconds": 900,
		"object_spawns": [{"id": "depot_01", "target_id": "depot", "position": [833, 1156]}, {"id": "radar_01", "target_id": "radar", "position": [1200, 1100]}],
		"air_defense_spawns": [],
		"fog_zones": [{"position": [1020, 1125], "radius": 320}],
		"display_name": "Örnek A",
		"description": "Arayüz ve kayıt testi",
		"category": "career"
	},
	{
		"id": "sample_standard",
		"map_id": "island_01",
		"objective": "strike",
		"grade": "medium",
		"time_limit_seconds": 900,
		"object_spawns": [{"id": "depot_01", "target_id": "depot", "position": [800, 1150]}, {"id": "command_01", "target_id": "command_center", "position": [1250, 800]}, {"id": "radar_01", "target_id": "radar", "position": [1350, 1200]}],
		"air_defense_spawns": [{"id": "defense_01", "defense_id": "sungur", "position": [1000, 1000]}, {"id": "defense_02", "defense_id": "hisar_a", "position": [1250, 720]}],
		"fog_zones": [{"position": [1070, 1050], "radius": 380}],
		"display_name": "Örnek B",
		"description": "Arayüz ve kayıt testi",
		"category": "career"
	},
	{
		"id": "sample_complex",
		"map_id": "island_01",
		"objective": "strike",
		"grade": "medium",
		"time_limit_seconds": 900,
		"object_spawns": [{"id": "command_01", "target_id": "command_center", "position": [1086, 712]}, {"id": "radar_01", "target_id": "radar", "position": [1350, 900]}, {"id": "depot_01", "target_id": "depot", "position": [750, 850]}],
		"air_defense_spawns": [{"id": "defense_01", "defense_id": "hisar_a", "position": [754, 900], "patrol": {"to": [554, 900], "speed": 8}}, {"id": "defense_02", "defense_id": "hisar_a", "position": [1300, 650], "activation_range": 560}, {"id": "defense_03", "defense_id": "sungur", "position": [1300, 940]}],
		"fog_zones": [{"position": [1060, 820], "radius": 420}],
		"display_name": "Örnek C",
		"description": "Arayüz ve kayıt testi",
		"category": "career"
	}
]
