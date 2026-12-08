extends RefCounted
## All slots share one release lock; direct controller calls use the same check.
var main_ref

func slots() -> Array:
	return [main_ref.ultimate,main_ref.secondary_ultimate,main_ref.fusion_ultimate]

func blocked(requester) -> bool:
	for slot in slots():
		if is_instance_valid(slot) and slot!=requester and slot.active:
			return true
	return false

func cast(index: int) -> bool:
	var list:=slots()
	return index>=0 and index<list.size() and is_instance_valid(list[index]) and list[index].cast()

func tick(delta: float) -> void:
	for slot in slots():
		if is_instance_valid(slot):
			slot.tick(delta)

func on_kill() -> void:
	for slot in slots():
		if is_instance_valid(slot):
			slot.on_kill()

func cancel() -> void:
	for slot in slots():
		if is_instance_valid(slot):
			slot.cancel()
