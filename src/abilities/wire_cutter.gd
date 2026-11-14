class_name WireCutter
extends Ability
## Cutters for barbed wire. Whoever has them can cut a WireFence where it is marked; the cutting
## itself is F at the place (see CutPoint), and this is what lets them. Never runs out.


func _init(t: AbilityTuning = null) -> void:
	super(t)
	id = &"wirecutter"


## True beside wire that can be cut.
func can_use(user: Specialist, _target: Variant) -> bool:
	if not _user_ready(user):
		return false
	var near := Interactable.nearest(user.get_tree(), user) as CutPoint
	return near != null and near.needs_ability == String(id)


func use(user: Specialist, target: Variant) -> void:
	if can_use(user, target):
		Interactable.nearest(user.get_tree(), user).interact(user)
