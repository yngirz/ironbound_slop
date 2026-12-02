extends RefCounted

const ZONES = ["Зелёные окраины", "Дозорный мост", "Морозная пустошь", "Ледяной перевал", "Песчаное море", "Погребённый храм", "Базальтовые глубины", "Пещера магмы", "Врата бездны", "Трон Пустого короля"]
const MOBS = ["Зелёный слизень", "Мостовой волк", "Морозный лучник", "Ледяной копейщик", "Песчаный скорпион", "Песчаный заклинатель", "Лавовый панцирник", "Огненный бес", "Обсидиановый рыцарь", "Огненный призрак"]
const BOSSES = ["Аметистовый слизень", "Трёхглазый вожак", "Ледяная виверна", "Король изморози", "Золотой скорпион", "Песчаный лич", "Магмовый исполин", "Крылатый изверг", "Обсидиановый маршал", "Пустой король"]
const MOB_PROFILES = [["melee",32.0,2.15],["rear",35.0,2.05],["ranged",89.0,2.55],["splash",39.0,2.50],["melee",35.0,2.10],["ranged",101.0,2.65],["splash",42.0,2.45],["rear",71.0,2.55],["splash",42.0,2.38],["ranged",108.0,2.65]]
const BOSS_PROFILES = [["splash",45.0,2.15,"КИСЛОТНАЯ ВОЛНА"],["rear",42.0,1.90,"ПРЫЖОК ВОЖАКА"],["ranged",106.0,2.35,"ЛЕДЯНОЕ ДЫХАНИЕ"],["splash",49.0,2.30,"ЛОМКА ЛЬДА"],["rear",50.0,2.17,"УКОЛ ЖАЛА"],["ranged",115.0,2.40,"ПЕСЧАНАЯ БУРЯ"],["splash",53.0,2.40,"ВЫБРОС МАГМЫ"],["rear",84.0,2.19,"ОГНЕННЫЙ ПИКЕ"],["melee",52.0,2.18,"УДАР МАРШАЛА"],["splash",58.0,2.27,"ПЛАМЯ ПУСТОТЫ"]]
const BOSS_HP = [420,950,1900,3800,7600,15000,29000,55000,105000,240000]
const BOSS_ATK = [42,78,130,220,360,600,980,1550,2500,4800]
const BALANCE_REVISION := 5
const NORMAL_MOB_HEALTH := [145,285,510,900,1600,2300,3200,4500,6200,8500]
const NORMAL_BOSS_HEALTH := [680,1650,3200,5600,8100,10500,14800,22400,32500,58000]
const NORMAL_MOB_ATTACK := [7,12,20,33,57,79,115,152,195,245]
const NORMAL_BOSS_ATTACK := [38,70,113,182,251,295,390,500,680,900]
const HARD_MOB_HEALTH := [9800,10700,12000,13600,15500,18000,21000,24500,28500,34000]
const HARD_BOSS_HEALTH := [30000,35500,40000,51000,64000,79000,98000,122000,153000,258000]
const HARD_MOB_ATTACK := [245,300,370,440,515,600,700,810,940,1080]
const HARD_BOSS_ATTACK := [730,810,925,1080,1290,1520,1770,2070,2420,3300]
const MAP_XY = [Vector2(.16,.76), Vector2(.25,.56), Vector2(.17,.39), Vector2(.39,.40), Vector2(.57,.57), Vector2(.40,.18), Vector2(.57,.20), Vector2(.65,.39), Vector2(.77,.42), Vector2(.87,.17)]
const BG = [0,1,1,0,1,0,1,2,2,2]

static func biome_region(stage: int, dimensions: Vector2) -> Rect2:
	var index := floori(stage/2.0)-1
	var half := dimensions*.5
	return Rect2(Vector2(index%2,floori(index/2.0))*half,half)

static func enemy_profile(species: int, boss: bool) -> Array:
	return BOSS_PROFILES[species] if boss else MOB_PROFILES[species]
const KNIGHT := 0
const PRIEST := 1
const GUNNER := 2
const ASSASSIN := 3
const PARTY_LIMIT := 3
const WEAPON_SLOTS := 2
const EQUIPMENT_SLOTS := 8
const HERO_IDS = ["knight","priest","gunner","assassin"]
const HEROES = ["Железный рыцарь", "Белая жрица", "Алая артиллеристка", "Теневой ассасин"]
const SHORT = ["Рыцарь", "Жрица", "Ганнер", "Ассасин"]
const HERO_CLASSES = ["Танк","Поддержка · целитель","Дальний бой · ДД","Ближний бой · ДД"]
const HERO_COLORS = [Color("#65acff"),Color("#ffac59"),Color("#ef5e72"),Color("#be93ee")]
const ATTACK_RANGES = [30.0,142.0,132.0,27.0]
const PORTRAITS = ["portrait","priest_portrait","gunner_portrait","assassin_portrait"]
const RARITY = ["Обычный","Редкий","Эпический","Легендарный"]
const RARITY_COLORS = [Color("#b8c2c9"), Color("#62b9ff"), Color("#c594ff"), Color("#ffc45c")]
const SLOTS = [["Меч","Щит"], ["Посох","Книга"], ["Пушка","Боеприпасы"],["Правый кинжал","Левый кинжал"]]
const SHARED_SLOTS = ["Доспех","Шлем","Перчатки","Сапоги","Кольцо","Амулет"]
const WEAPONS = [
	[["Клинок","Меч стража","Клык дракона","Светоч зари"],["Щит","Щит дозора","Эгида тьмы","Бастион вечности"]],
	[["Посох послушницы","Посох провидицы","Святая ветвь","Светоч благодати"],["Молитвенник","Книга псалмов","Кодекс благодати","Евангелие света"]],
	[["Чугунная пушка","Громовой ствол","Осадный разрушитель","Чёрное солнце"],["Свинцовые заряды","Стальные снаряды","Рунные патроны","Боезапас титана"]],
	[["Ровный кинжал","Клык ночи","Осколок бездны","Последний шёпот"],["Парный кинжал","Лунная игла","Жало полумрака","Безмолвие"]]
]
const ARMOR = [
	["Латы","Доспех дозора","Панцирь бездны","Облачение короля"],["Шлем","Шлем дозора","Шлем бездны","Корона стража"],
	["Перчатки","Латные рукавицы","Руки пламени","Хватка титана"],["Сапоги","Сапоги стража","Шаг тени","Путь короля"],
	["Кольцо","Перстень дозора","Печать бездны","Кольцо вечности"],["Амулет","Талисман стража","Сердце тьмы","Свет зари"]
]
const TALENTS = [
	[["Рассечение","Каждый третий удар: +35% урона за ранг", "damage"],["Бастион","−8% входящего урона за ранг","armor"],["Кровавый клинок","Обычный удар лечит на 2,5% фактического урона за ранг, до 3,5% макс. HP за удар","health"],["Возмездие","Каждый пятый удар: +55% урона за ранг","damage"],["Фортуна","+0,67 п.п. к базовому шансу предмета за ранг","res"],["Сокрушение","Баш: +12% урона и +0,15 сек. оглушения за ранг","damage"],["Пронзание","Натиск: +12% урона за ранг","damage"],["Несокрушимый","Щиты: +0,2 сек. неуязвимости за ранг","armor"]],
	[["Милосердие","Исцеление: +12% силы за ранг","health"],["Святая плоть","+6% максимального HP за ранг","health"],["Вера","+8% магической атаки за ранг","magic"],["Благодать","Благословение: +3 п.п. бонуса урона за ранг","damage"],["Молитва","−4% КД всех навыков жрицы за ранг","speed"],["Чудо","Исцеление: ещё +10% силы за ранг","health"],["Свет надежды","Благословение: +0,6 сек. длительности за ранг","speed"],["Кара","Священный свет: +15% урона за ранг","magic"]],
	[["Калибр","+8% атаки за ранг","damage"],["Бронежилет","+6% здоровья за ранг","health"],["Меткость","+2 п.п. крит. шанса за ранг","crit"],["Перезарядка","−4% КД навыков за ранг","speed"],["Порох","+10% урона автоатаки за ранг","damage"],["Осадный залп","+15% урона залпа за ранг","damage"],["Шквал","+12% урона очереди за ранг","damage"],["Бронебой","+15% урона бронебойного за ранг","damage"]],
	[["Лёгкий шаг","+2 п.п. постоянного уклонения за ранг","dodge"],["Парные клинки","+7% физической атаки за ранг","damage"],["Холодный взгляд","+2 п.п. критического шанса за ранг","crit"],["Танец теней","Уворот действует на 0,4 сек. дольше за ранг","dodge"],["Быстрые руки","−4% КД всех навыков ассасина за ранг","speed"],["Долгая тень","Шаг сквозь тень: +0,35 сек. за ранг","dodge"],["Двойная дуга","Круговой удар: +12% урона обеим целям за ранг","damage"],["Неуловимый","Уворот даёт ещё +3 п.п. уклонения за ранг","dodge"]]
]
const TIERS = [[0,1,2],[3,4],[5,6,7]]
const PRIEST_ICONS = ["newtalent8","newtalent9","newtalent10","newtalent11","talent_priest4","newtalent8","newtalent11","newtalent10"]
const ASSASSIN_ICONS = ["assassin_dodge","assassin_dagger0","assassin_backstab","assassin_dodge","assassin_dagger1","assassin_backstab","assassin_sweep","assassin_sweep"]
const ACTIVE = [
	["Баш","Урон и контроль · 135% физ. урона переднему врагу. Вся группа (до 3 целей) оглушена на 2 сек. КД 12 сек.","newtalent5","damage"],
	["Натиск","Урон по группе · 190% физ. урона переднему врагу, по 45% ещё двум. До 3 целей. КД 10 сек.","newtalent6","damage"],
	["Поднять щиты","Защита · 1 цель, рыцарь. Не получает урон 2 сек. КД 24 сек.","newtalent7","armor"],
	["Исцеление","Поддержка · 1 союзник с наименьшим % HP. Лечит на 14% макс. HP жрицы + 55% её атаки. КД 8 сек.","newtalent8","health"],
	["Благословение","Поддержка · 1 цель, первый выживший союзник в строю. +25% урона обычных атак на 6 сек. КД 18 сек.","newtalent11","damage"],
	["Священный свет","Магический урон · 160% атаки жрицы переднему врагу. 1 цель. КД 14 сек.","newtalent10","magic"],
	["Осадный залп","Урон по группе · 220% физ. урона переднему врагу, по 65% ещё двум. До 3 целей. КД 11 сек.","gunner_icon5","damage"],
	["Шквал","Урон · 270% физ. урона переднему врагу и 90% соседнему. До 2 целей. КД 16 сек.","gunner_icon6","damage"],
	["Бронебойный","Урон · 310% физ. урона переднему врагу, игнорирует броню. 1 цель. КД 24 сек.","gunner_icon7","damage"],
	["Уворот","Защита · ассасин получает +30 п.п. к уклонению на 4 сек. Уклонение полностью отменяет полученный удар. КД 12 сек.","assassin_dodge","dodge"],
	["Шаг сквозь тень","Ассасин исчезает, появляется за врагами и пронзает крайнюю цель на 235% атаки, игнорируя броню. На 4 сек. мобы теряют его из виду, а он бьёт с тыла. КД 20 сек.","assassin_backstab","damage"],
	["Круговой удар","Ближний бой · 145% физ. урона первой цели и 105% соседней. До 2 целей перед собой. КД 13 сек.","assassin_sweep","damage"]
]
const COOLDOWNS = [12,10,24,8,18,14,11,16,24,12,20,13]
const LEGACY = {
	"gold":["Золотая казна","+15% золота за ранг","+4% множителя золота за ранг",5,5,[180,420,900,1800,3600],"coin","#d7ad50"],
	"xp":["Мудрость","+12% опыта за ранг","+4% множителя опыта за ранг",5,5,[180,420,900,1800,3600],"skill4","#639cd1"],
	"luck":["Охотник за реликвиями","+0,67 п.п. к базовому шансу предмета и выше шанс редких вещей","+4% множителя добычи и редкости за ранг",5,5,[220,500,1100,2200,4400],"item7","#a678d5"],
	"bag":["Сумка","+7 ячеек за ранг","+7 ячеек за ранг",3,3,[120,300,700],"ui_map","#76b68a"],
	"slots":["Места отряда","До 3 мест. Ранг II открывает жрицу, III — ганнера, IV — ассасина.","+2% максимального здоровья рыцаря и жрицы за ранг",4,5,[0,350,1200,3500],"ui_heroes","#d76982"]
}
const LEGACY_HIGH_EFFECTS = {
	"gold":["+6% множителя золота за ранг","+8% множителя золота за ранг"],
	"xp":["+6% множителя опыта за ранг","+8% множителя опыта за ранг"],
	"luck":["+4% множителя добычи и редкости за ранг","+6% множителя добычи и редкости за ранг"],
	"bag":["Вкладка II · 21 / 45 / 70 ячеек. +8% за продажу за ранг.","Вкладка III · 21 / 45 / 70 ячеек. +12% за продажу за ранг."],
	"slots":["+3% максимального здоровья всех героев за ранг","+4% максимального здоровья всех героев за ранг"]
}

static func legacy_limit(key: String,tier: int) -> int:
	return int(LEGACY[key][3+tier]) if tier < 2 else 3

static func legacy_effect(key: String,tier: int) -> String:
	return LEGACY[key][1+tier] if tier < 2 else LEGACY_HIGH_EFFECTS[key][tier-2]
const COLORS = {"damage":Color("#ff8586"),"magic":Color("#83bfff"),"health":Color("#8ee7aa"),"armor":Color("#bec8d5"),"crit":Color("#ffb275"),"speed":Color("#79d9e8"),"res":Color("#d0a6ff"),"dodge":Color("#cf9cf8"),"gold":Color("#f8ce79")}

static func slot_name(hero: int, slot: int) -> String:
	return SLOTS[hero][slot] if slot < 2 else SHARED_SLOTS[slot - 2]

static func item_icon(hero: int, slot: int) -> String:
	if hero == 1 and slot < 2:
		return ["item_staff","item_book"][slot]
	if hero == 2 and slot < 2:
		return "gunner_icon%d" % slot
	if hero == ASSASSIN and slot < 2:
		return "assassin_dagger%d" % slot
	return "item%d" % slot

static func item_name(hero: int, slot: int, quality: int) -> String:
	return WEAPONS[hero][slot][quality] if slot < 2 else ARMOR[slot - 2][quality]

static func encounter_health(stage: int, boss: bool, hardcore: bool) -> float:
	if hardcore:
		return HARD_BOSS_HEALTH[stage] if boss else HARD_MOB_HEALTH[stage]
	return NORMAL_BOSS_HEALTH[stage] if boss else NORMAL_MOB_HEALTH[stage]

static func encounter_attack(stage: int, boss: bool, hardcore: bool) -> float:
	if hardcore:
		return HARD_BOSS_ATTACK[stage] if boss else HARD_MOB_ATTACK[stage]
	return NORMAL_BOSS_ATTACK[stage] if boss else NORMAL_MOB_ATTACK[stage]

static func previous_health(stage: int, boss: bool, hardcore: bool, old_hardcore: bool) -> float:
	var base: float = BOSS_HP[stage]*lerpf(2.85,1.4,stage/9.0) if boss else 325.0*pow(1.69,stage)
	if not hardcore:
		return base
	return base*1.75 if old_hardcore else base*(7.5 if boss else 5.0)+(32000.0 if boss else 9500.0)*pow(1.37,stage)

static func previous_attack(stage: int, boss: bool, hardcore: bool, old_hardcore: bool) -> float:
	var base: float = BOSS_ATK[stage]*1.30 if boss else 10.0*pow(1.56,stage)
	if not hardcore:
		return base
	return base*1.55 if old_hardcore else base*2.15+(280.0 if boss else 110.0)*pow(1.25,stage)

static func encounter_armor(stage: int, boss: bool, hardcore: bool) -> float:
	var base := minf(.27,.12+stage*.014) if boss else stage*.009
	return base+((.10 if boss else .12) if hardcore else 0.0)
