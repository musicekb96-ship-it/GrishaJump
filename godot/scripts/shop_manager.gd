extends Node
class_name GrishaShopManager

const MAX_LEVEL := 10
const UPGRADES := {
	"jump_level": {"title": "СИЛА ПРЫЖКА", "base_cost": 80, "step": 65},
	"jetpack_level": {"title": "ДЛИТЕЛЬНОСТЬ РАНЦА", "base_cost": 110, "step": 85},
	"coin_level": {"title": "МНОЖИТЕЛЬ МОНЕТ", "base_cost": 140, "step": 100}
}

signal purchase_completed(upgrade_id: String)
signal purchase_rejected(reason: String)

func get_cost(upgrade_id: String, current_level: int) -> int:
	if not UPGRADES.has(upgrade_id) or current_level >= MAX_LEVEL:
		return -1
	var item: Dictionary = UPGRADES[upgrade_id]
	return int(item.base_cost) + current_level * int(item.step)

func purchase(upgrade_id: String, save_manager: GrishaSaveManager) -> bool:
	if not UPGRADES.has(upgrade_id):
		purchase_rejected.emit("Неизвестное улучшение")
		return false
	var level := int(save_manager.get_value(upgrade_id, 0))
	if level >= MAX_LEVEL:
		purchase_rejected.emit("Максимальный уровень")
		return false
	var cost := get_cost(upgrade_id, level)
	var wallet := int(save_manager.get_value("wallet", 0))
	if wallet < cost:
		purchase_rejected.emit("Недостаточно монет")
		return false
	save_manager.set_value("wallet", wallet - cost)
	save_manager.set_value(upgrade_id, level + 1)
	save_manager.save_progress()
	purchase_completed.emit(upgrade_id)
	return true

func get_level(save_manager: GrishaSaveManager, upgrade_id: String) -> int:
	return int(save_manager.get_value(upgrade_id, 0))

func get_coin_multiplier(save_manager: GrishaSaveManager) -> int:
	return 1 + get_level(save_manager, "coin_level")

func get_jetpack_duration(save_manager: GrishaSaveManager) -> float:
	return 4.5 + float(get_level(save_manager, "jetpack_level")) * 0.55
