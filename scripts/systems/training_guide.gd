extends RefCounted
## Eğitim görevinin görev içi adımları (KURALLAR §79). Her adımın bir koşulu vardır; koşul bir kez sağlanınca adım
## tamam sayılır ve öyle kalır. Yalnızca okur: oyun durumunu değiştirmez, görevin başarı koşulunu etkilemez.
## Koşulların o anki doğruluğunu (`facts`) görev sahnesi verir; arayüz `done` listesini gösterir.

signal task_completed(index: int)

## Görev verisinde (`missions.json` › `tasks`) kullanılabilen koşullar.
const CONDITIONS := ["airborne", "moved", "altitude_changed", "any_spotted", "all_spotted", "defense_spotted",
	"target_inspected", "shot_fired", "any_disabled", "all_disabled", "aircraft_swapped", "returned"]

var conditions: Array = []
var done: Array = []


func _init(condition_ids: Array) -> void:
	conditions = condition_ids.duplicate()
	for id in conditions:
		done.append(false)


## `facts`: koşul kimliği -> şu an doğru mu. Eksik koşul yanlış sayılır.
func update(facts: Dictionary) -> void:
	for i in conditions.size():
		if not done[i] and bool(facts.get(conditions[i], false)):
			done[i] = true
			task_completed.emit(i)


## Sıradaki (ilk tamamlanmamış) adımın sırası; hepsi tamamsa -1.
func current() -> int:
	return done.find(false)
