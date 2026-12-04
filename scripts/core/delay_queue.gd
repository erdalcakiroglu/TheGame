extends Node
## Gecikmeli çağrılar: ses ve patlama, mühimmatın görüntüde varışını bekler. Gerçek süreyle işler,
## oyun duraklatılınca bekler (görev sonu enkaz patlaması hariç). Oyun durumunu değiştirmez.

var run_while_paused := false

var _cues: Array = []     # {left, callback}
var _clock: RefCounted


func setup(clock: RefCounted) -> void:
	_clock = clock


## `delay` sonra çağırır; 0 gecikme hemen çağırır.
func after(delay: float, callback: Callable) -> void:
	if delay <= 0.0:
		callback.call()
		return
	_cues.append({"left": delay, "callback": callback})


func count() -> int:
	return _cues.size()


func _process(delta: float) -> void:
	if _cues.is_empty() or (_clock != null and _clock.multiplier == 0.0 and not run_while_paused):
		return
	advance(delta)


func advance(delta: float) -> void:
	for cue in _cues:
		cue["left"] -= delta
	var due := _cues.filter(func(c): return c["left"] <= 0.0)
	_cues = _cues.filter(func(c): return c["left"] > 0.0)
	for cue in due:
		cue["callback"].call()
