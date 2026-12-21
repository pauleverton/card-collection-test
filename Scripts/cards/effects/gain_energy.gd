## Gain energy when it's played (Retain +1, Draw a foul +2, Check back +5). Capped if a boss
## limits your energy.
@tool
class_name GainEnergy
extends CardEffect

@export_range(0, 10) var amount: int = 1

func order() -> int:
	return 40

func apply(m: MatchRules, _card: ActionCard, play: Dictionary, _events: Array) -> void:
	var before := m.energy
	m.energy = mini(m.energy + amount, StackingRules.max_energy(m))
	play["boost_event"] = true
	play["boost"] = play.get("boost", 0) + amount
	play["energy"] = play.get("energy", 0) + m.energy - before

func needs_next_card() -> bool:
	return true

func energy_given() -> int:
	return amount

func summary() -> Dictionary:
	return {"Energy boost": amount}
