extends RefCounted
# Famous clubs and national teams, plus real 11-a-side formations for Kortna.

var TEAMS = [
	{"id": "sudan", "name": "السودان", "code": "SUD", "shirt": Color(0.78, 0.06, 0.08), "shorts": Color(0.95, 0.95, 0.95), "gk": Color(0.95, 0.78, 0.10)},
	{"id": "hilal", "name": "الهلال", "code": "HIL", "shirt": Color(0.06, 0.24, 0.66), "shorts": Color(0.95, 0.95, 0.97), "gk": Color(0.92, 0.78, 0.12)},
	{"id": "merrikh", "name": "المريخ", "code": "MRK", "shirt": Color(0.78, 0.06, 0.08), "shorts": Color(0.95, 0.80, 0.12), "gk": Color(0.10, 0.55, 0.25)},
	{"id": "real", "name": "ريال مدريد", "code": "RMA", "shirt": Color(0.95, 0.95, 0.97), "shorts": Color(0.92, 0.92, 0.96), "gk": Color(0.95, 0.78, 0.10)},
	{"id": "barca", "name": "برشلونة", "code": "BAR", "shirt": Color(0.52, 0.07, 0.20), "shorts": Color(0.05, 0.15, 0.42), "gk": Color(0.10, 0.55, 0.30)},
	{"id": "city", "name": "مانشستر سيتي", "code": "MCI", "shirt": Color(0.40, 0.70, 0.92), "shorts": Color(0.95, 0.95, 0.97), "gk": Color(0.92, 0.80, 0.20)},
	{"id": "liverpool", "name": "ليفربول", "code": "LIV", "shirt": Color(0.78, 0.05, 0.08), "shorts": Color(0.78, 0.05, 0.08), "gk": Color(0.95, 0.78, 0.10)},
	{"id": "bayern", "name": "بايرن ميونخ", "code": "BAY", "shirt": Color(0.80, 0.05, 0.10), "shorts": Color(0.80, 0.05, 0.10), "gk": Color(0.10, 0.55, 0.30)},
	{"id": "psg", "name": "باريس سان جيرمان", "code": "PSG", "shirt": Color(0.05, 0.09, 0.30), "shorts": Color(0.05, 0.09, 0.30), "gk": Color(0.95, 0.78, 0.10)},
	{"id": "argentina", "name": "الأرجنتين", "code": "ARG", "shirt": Color(0.55, 0.78, 0.95), "shorts": Color(0.95, 0.95, 0.97), "gk": Color(0.92, 0.80, 0.20)},
	{"id": "brazil", "name": "البرازيل", "code": "BRA", "shirt": Color(0.95, 0.80, 0.10), "shorts": Color(0.05, 0.15, 0.48), "gk": Color(0.10, 0.55, 0.30)},
	{"id": "france", "name": "فرنسا", "code": "FRA", "shirt": Color(0.08, 0.18, 0.55), "shorts": Color(0.95, 0.95, 0.97), "gk": Color(0.92, 0.80, 0.20)},
	{"id": "portugal", "name": "البرتغال", "code": "POR", "shirt": Color(0.60, 0.06, 0.10), "shorts": Color(0.05, 0.35, 0.15), "gk": Color(0.92, 0.80, 0.20)},
	{"id": "spain", "name": "إسبانيا", "code": "ESP", "shirt": Color(0.75, 0.05, 0.08), "shorts": Color(0.05, 0.10, 0.35), "gk": Color(0.10, 0.55, 0.30)}
]

var FORMATIONS = {
	"4-3-3": [
		["GK", -0.94, 0.0],
		["DEF", -0.60, -0.72], ["DEF", -0.60, -0.25], ["DEF", -0.60, 0.25], ["DEF", -0.60, 0.72],
		["MID", -0.27, -0.48], ["MID", -0.27, 0.0], ["MID", -0.27, 0.48],
		["FWD", 0.12, -0.60], ["FWD", 0.12, 0.0], ["FWD", 0.12, 0.60]
	],
	"4-4-2": [
		["GK", -0.94, 0.0],
		["DEF", -0.60, -0.72], ["DEF", -0.60, -0.25], ["DEF", -0.60, 0.25], ["DEF", -0.60, 0.72],
		["MID", -0.27, -0.72], ["MID", -0.27, -0.25], ["MID", -0.27, 0.25], ["MID", -0.27, 0.72],
		["FWD", 0.12, -0.28], ["FWD", 0.12, 0.28]
	],
	"3-5-2": [
		["GK", -0.94, 0.0],
		["DEF", -0.60, -0.48], ["DEF", -0.60, 0.0], ["DEF", -0.60, 0.48],
		["MID", -0.27, -0.80], ["MID", -0.27, -0.40], ["MID", -0.27, 0.0], ["MID", -0.27, 0.40], ["MID", -0.27, 0.80],
		["FWD", 0.12, -0.28], ["FWD", 0.12, 0.28]
	]
}

var FORMATION_NAMES = ["4-3-3", "4-4-2", "3-5-2"]

func team_by_id(id) -> Dictionary:
	for t in TEAMS:
		if String(t["id"]) == String(id):
			return t
	return TEAMS[0]

func slots_for(formation) -> Array:
	var key = String(formation)
	if FORMATIONS.has(key):
		return FORMATIONS[key]
	return FORMATIONS["4-3-3"]
