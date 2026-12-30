extends RefCounted

# A preparation time of zero selects the winning map's own countdown.
const OPTIONS := {
	"capacity": [2, 3, 4, 5, 6, 7],
	"preparation": [0, 15, 30, 45, 60, 90, 120, 180],
	"gold": [0, 50, 100, 150, 200, 300, 500, 1000, 2500, 5000],
	"wood": [0, 10, 25, 50, 100, 250, 500, 1000],
	"crystals": [0, 5, 10, 25, 50, 100, 250, 500],
	"troll_gold": [0, 100, 250, 500, 1000, 2500, 5000, 10000],
}
const DEFAULTS := {"capacity": 7, "preparation": 0, "gold": 100, "wood": 0, "crystals": 0, "troll_gold": 0}


static func valid(rules: Dictionary) -> bool:
	if rules.size() != OPTIONS.size():
		return false
	for key: String in OPTIONS:
		if not rules.get(key) is int or rules[key] not in OPTIONS[key]:
			return false
	return true
