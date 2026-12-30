extends RefCounted

const OPTIONS := {
	"skin": ["Тёплый", "Фарфоровый", "Бронзовый", "Оливковый", "Тёмный"],
	"eyes": ["Янтарные", "Изумрудные", "Голубые", "Лиловые", "Серые"],
	"outfit": ["Туника путника", "Лесной жилет", "Парадный камзол", "Латы мастера"],
	"cloth": ["Оливковый", "Бордовый", "Индиго", "Охра", "Угольный", "Льняной", "Изумруд", "Сапфир", "Слива", "Алый"],
	"shirt": ["Небелёный лён", "Белый шёлк", "Табачный", "Графит", "Серо-синий", "Винный"],
	"leather": ["Орех", "Тёмный шоколад", "Рыжая кожа", "Вороной", "Красное дерево", "Дымчатый"],
	"metal": ["Латунь", "Серебро", "Медь", "Воронёная сталь", "Светлое золото"],
	"cape": ["Короткий", "Длинный", "Накидка", "Без плаща"],
	"cape_color": ["Цвет игрока", "Бирюзовый", "Вишнёвый", "Серебристый", "Чёрный", "Королевский синий", "Хвойный", "Аметист", "В цвет ткани"],
	"hair": ["Распущенные", "Хвост", "Короткие"],
	"hair_color": ["Каштановые", "Светлые", "Медные", "Седые", "Чёрные"],
}

const LABELS := {
	"skin": "Кожа", "eyes": "Глаза", "outfit": "Одежда", "cloth": "Цвет ткани",
	"cape": "Плащ", "cape_color": "Цвет плаща", "hair": "Причёска", "hair_color": "Цвет волос",
	"shirt":"Рукава", "leather":"Ремни и сапоги", "metal":"Отделка",
}

const COLORS := {
	"skin": [Color("#d8b293"), Color("#f0cbb2"), Color("#ab7552"), Color("#b59976"), Color("#704b42")],
	"eyes": [Color("#d9a64a"), Color("#44b480"), Color("#68c3fa"), Color("#c38be8"), Color("#8a9ca9")],
	"cloth": [Color("#657954"), Color("#a12942"), Color("#414a94"), Color("#b2782d"), Color("#343444"), Color("#d0bfa1"), Color("#147862"), Color("#1c56aa"), Color("#793f88"), Color("#c32d28")],
	"shirt": [Color("#edd3b6"), Color("#f5f4ed"), Color("#aa774b"), Color("#393744"), Color("#637796"), Color("#802f45")],
	"leather": [Color("#825035"), Color("#4c3227"), Color("#ac5524"), Color("#302c33"), Color("#75352c"), Color("#68666c")],
	"metal": [Color("#e5a44f"), Color("#becbda"), Color("#d27a4e"), Color("#55647a"), Color("#f4cd70")],
	"cape_color": [Color("#75dd9d"), Color("#217c87"), Color("#a12c43"), Color("#a5adb0"), Color("#252537"), Color("#244890"), Color("#23563c"), Color("#673885"), Color.WHITE],
	"hair_color": [Color("#664331"), Color("#d2b88a"), Color("#a65738"), Color("#c6c7cb"), Color("#302f39")],
}

# Presets change only the wardrobe. Existing saves and LAN choices retain their indices.
const WARDROBES := [
	{"outfit":0,"cloth":9,"shirt":0,"leather":0,"metal":0,"cape":0,"cape_color":8},
	{"outfit":1,"cloth":6,"shirt":2,"leather":1,"metal":2,"cape":2,"cape_color":6},
	{"outfit":2,"cloth":7,"shirt":1,"leather":4,"metal":4,"cape":1,"cape_color":5},
	{"outfit":3,"cloth":1,"shirt":3,"leather":3,"metal":1,"cape":1,"cape_color":2},
]


static func cape_dye(look: Dictionary, team: Color) -> Color:
	match look.cape_color:
		0: return team
		8: return color("cloth", look.cloth)
		_: return color("cape_color", look.cape_color)


static func normalize(value: Dictionary) -> Dictionary:
	var result := {}
	for key: String in OPTIONS:
		var pick: Variant = value.get(key, 0)
		result[key] = clampi(pick, 0, OPTIONS[key].size() - 1) if pick is int else 0
	return result


static func color(key: String, index: int) -> Color:
	return COLORS[key][index]
