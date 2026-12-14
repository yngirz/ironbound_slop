extends RefCounted

const Expansion = preload("res://scripts/expansion_catalog.gd")

const ZONES = ["Зелёные окраины", "Дозорный мост", "Морозная пустошь", "Ледяной перевал", "Песчаное море", "Погребённый храм", "Базальтовые глубины", "Пещера магмы", "Врата бездны", "Трон Пустого короля"]
const MOBS = ["Зелёный слизень", "Мостовой волк", "Морозный лучник", "Ледяной копейщик", "Песчаный скорпион", "Песчаный заклинатель", "Лавовый панцирник", "Огненный бес", "Обсидиановый рыцарь", "Огненный призрак"]
const BOSSES = ["Аметистовый слизень", "Трёхглазый вожак", "Ледяная виверна", "Король изморози", "Золотой скорпион", "Песчаный лич", "Магмовый исполин", "Крылатый изверг", "Обсидиановый маршал", "Пустой король"]
const MOB_PROFILES = [["melee",32.0,2.15],["rear",35.0,2.05],["ranged",89.0,2.55],["splash",39.0,2.50],["melee",35.0,2.10],["ranged",101.0,2.65],["splash",42.0,2.45],["rear",71.0,2.55],["splash",42.0,2.38],["ranged",108.0,2.65]]
const BOSS_PROFILES = [["splash",45.0,2.15,"КИСЛОТНАЯ ВОЛНА"],["rear",42.0,1.90,"ПРЫЖОК ВОЖАКА"],["ranged",106.0,2.35,"ЛЕДЯНОЕ ДЫХАНИЕ"],["splash",49.0,2.30,"ЛОМКА ЛЬДА"],["rear",50.0,2.17,"УКОЛ ЖАЛА"],["ranged",115.0,2.40,"ПЕСЧАНАЯ БУРЯ"],["splash",53.0,2.40,"ВЫБРОС МАГМЫ"],["rear",84.0,2.19,"ОГНЕННЫЙ ПИКЕ"],["melee",52.0,2.18,"УДАР МАРШАЛА"],["splash",58.0,2.27,"ПЛАМЯ ПУСТОТЫ"]]
const BOSS_HP = [420,950,1900,3800,7600,15000,29000,55000,105000,240000]
const BOSS_ATK = [42,78,130,220,360,600,980,1550,2500,4800]
const BALANCE_REVISION := 14
const MAX_PACK_SIZE := 4
const NORMAL_ROUTE := [20,20,25,30,35,35,40,45,50,50]
const HARD_ROUTE := [20,25,25,35,40,40,45,50,55,55]
const SHORT_NORMAL_ROUTE := [20,20,25,25,25,30,30,30,35,35]
const SHORT_HARD_ROUTE := [20,25,25,30,30,35,35,35,40,40]
const OLD_NORMAL_ROUTE := [40,125,190,325,410,470,530,600,660,720]
const OLD_HARD_ROUTE := [115,150,210,250,295,330,385,420,470,510]
const WHIP_MARK_SECONDS := 7.0
const WHIP_MARK_MULTIPLIER := 1.20
const CHARM_SECONDS := 60.0
const MOB_PRESSURE_BOOST := [1.06,1.10,1.15,1.22,1.28,1.33,1.38,1.45,1.51,1.55]
const BOSS_PRESSURE_BOOST := [1.10,1.15,1.20,1.27,1.35,1.40,1.46,1.53,1.59,1.65]
const CHARMED_DAMAGE_SCALE := 3.0
const ENEMY_DAMAGE_SCALE := 4.5
const NORMAL_MOB_HEALTH := [145,285,510,900,1600,2300,3200,4500,6200,8500]
const NORMAL_BOSS_HEALTH := [680,1650,3200,5400,7600,9800,13800,19800,28300,62500]
const NORMAL_MOB_ATTACK := [7,12,20,33,57,79,115,152,195,245]
const NORMAL_BOSS_ATTACK := [38,70,113,174,230,263,350,435,580,875]
const HARD_MOB_HEALTH := [10600,11700,13400,15300,17800,20900,24600,29300,34500,41500]
const HARD_BOSS_HEALTH := [33000,39000,45000,59000,75500,95000,118000,150000,190000,322000]
const HARD_MOB_ATTACK := [280,340,425,505,595,700,830,975,1140,1330]
const HARD_BOSS_ATTACK := [790,895,1040,1230,1480,1760,2070,2480,2960,4030]
const NORMAL_MOB_PRESSURE := [1.18,1.30,1.45,1.52,1.58,1.58,1.58,1.63,1.65,1.65]
const NORMAL_BOSS_PRESSURE := [1.12,1.30,1.52,1.62,1.68,1.64,1.60,1.56,1.53,1.62]
const BG = [0,1,1,0,1,0,1,2,2,2]

static func biome_region(stage: int, dimensions: Vector2) -> Rect2:
	var index := floori(stage/2.0)-1
	var half := dimensions*.5
	return Rect2(Vector2(index%2,floori(index/2.0))*half,half)

static func enemy_profile(species: int, boss: bool) -> Array:
	return BOSS_PROFILES[species] if boss else MOB_PROFILES[species]

static func hell_boss_attack_scale(stage: int) -> float:
	return 2.45 if stage == 6 else (2.64 if stage in [7,8] else 3.3)

static func campaign_boss_health_scale(stage: int, hardcore: bool, hell: bool) -> float:
	return .90 if (hell and stage == 6) or (not hardcore and stage == 9) else (.93 if hardcore and not hell and stage == 3 else 1.0)

static func campaign_boss_attack_scale(stage: int, hardcore: bool, hell: bool) -> float:
	return .90 if not hardcore and not hell and stage == 9 else (.88 if hardcore and not hell and stage == 3 else 1.0)
const KNIGHT := 0
const PRIEST := 1
const GUNNER := 2
const ASSASSIN := 3
const SUCCUBUS := 4
const RUNEMAGE := 5
const LINA := 6
const KLIN := 7
const ARCHER := 8
const SWORDSMAN := 9
const NOON := 10
const SAMURAI := 11
# New heroes only need role tags here; synergies are evaluated from tags, never hero IDs.
const HERO_ROLE_TAGS := [
	["tank"], ["support","magic"], ["ranged"], ["melee"],
	["tank"], ["support","magic"], ["support","magic"], ["tank"],
	["ranged"], ["melee"], ["ranged","magic"], ["melee"]
] + Expansion.ROLES
const SYNERGY_COLOR := Color("#f0a04e")
const SYNERGIES := [
	{"id":"steel_line","name":"Стальная линия","short":"СТАЛЬ","role":"tank","required":2,"desc":"+6% здоровья и +8% брони всему отряду."},
	{"id":"melee_duet","name":"Смертельный дуэт","short":"ДУЭТ","role":"melee","required":2,"desc":"+8% урона героям ближнего боя."},
	{"id":"ranged_volley","name":"Охотничий союз","short":"ЗАЛП","role":"ranged","required":2,"desc":"+8% скорости атак героям дальнего боя."},
	{"id":"field_medic","name":"Полевая поддержка","short":"ОПЕКА","role":"support","required":2,"desc":"+12% эффективности лечения отряда."},
	{"id":"arcane_resonance","name":"Магический резонанс","short":"РЕЗОНАНС","role":"magic","required":2,"desc":"+8% урона героям магической специализации."}
]
const RELIC_RED := Color("#e4515d")
const RELICS := [
	{"id":"titan_heart","name":"Сердце титана","icon":"relic_titan","unlock_stage":0,"unlock":"Победить первого босса кампании.","desc":"+10% максимального здоровья всему отряду."},
	{"id":"hunter_eye","name":"Око охотника","icon":"relic_eye","unlock_stage":2,"unlock":"Победить босса третьего этапа.","desc":"+6% критического шанса и +10% урона по боссам."},
	{"id":"blood_pact","name":"Кровавый договор","icon":"relic_blood","unlock_stage":4,"unlock":"Победить босса пятого этапа.","desc":"Попадания героев возвращают до 2,5% их максимального HP."},
	{"id":"eternal_hourglass","name":"Песочные часы вечности","icon":"relic_hourglass","unlock_stage":6,"unlock":"Победить босса седьмого этапа.","desc":"+8% скорости атак всему отряду."},
	{"id":"phoenix_ash","name":"Пепел феникса","icon":"relic_phoenix","unlock_stage":8,"unlock":"Победить босса девятого этапа.","desc":"Один раз за бой спасает первого героя от смертельного удара, возвращая 25% HP."},
	{"id":"void_mirror","name":"Зеркало пустоты","icon":"relic_void","unlock_stage":9,"unlock":"Победить финального босса кампании.","desc":"+10% сопротивления магии всему отряду."}
]
const PASSIVE_SKILLS := [35]

static func has_role(hero: int, role: String) -> bool:
	return hero >= 0 and hero < HERO_ROLE_TAGS.size() and role in HERO_ROLE_TAGS[hero]
const NOON_BEAM_DURATION := 1.90
const NOON_BEAM_WINDUP := .20
const NOON_BEAM_PULSES := [.26,.70,1.14,1.58]
const NOON_BURN_DURATION := 3.0
const NOON_FIREBALL_RADIUS := 44.0
const REN_DASH_DURATION := 1.25
const REN_DASH_WINDUP := .34
const REN_DASH_TRAVEL := .46
const REN_DASH_EDGE := 319.0
const PARTY_LIMIT := 3
const WEAPON_SLOTS := 2
const EQUIPMENT_SLOTS := 8
const HERO_IDS = ["knight","priest","gunner","assassin","succubus","runemage","lina","klin","archer","swordsman","noon","samurai"] + Expansion.IDS
const HEROES = ["Альдер — Рыцарь короны","Сера — Жрица света","Руби — Стрелок гвардии","Шейд — Ассасин теней","Лилит — Суккуб ночи","Каэль — Руновед башни","Лина — Ткачиха жизни","Клин — Белый бастион","Эйра — Лесная лучница","Вейн — Багряный клинок","Нун — Лисье пламя","Рэн — Синяя катана"] + Expansion.NAMES
const SHORT = ["Альдер","Сера","Руби","Шейд","Лилит","Каэль","Лина","Клин","Эйра","Вейн","Нун","Рэн"] + Expansion.SHORT
const HERO_CLASSES = ["Танк","Поддержка · целитель","Дальний бой · ДД","Ближний бой · ДД","Танк · контроль","Поддержка · руны","Поддержка · распределение HP","Танк · энергополе","Дальний бой · ДД","Ближний бой · ДД","Дальний бой · ДД","Ближний бой · ДД"] + Expansion.CLASSES
const HERO_COLORS = [Color("#65acff"),Color("#ffac59"),Color("#ef5e72"),Color("#be93ee"),Color("#e576b0"),Color("#63dadc"),Color("#ffe093"),Color("#86dfff"),Color("#a3dd76"),Color("#e57668"),Color("#ff8144"),Color("#69c8ff")] + Expansion.COLORS
const ATTACK_RANGES = [30.0,142.0,132.0,27.0,39.0,146.0,137.0,35.0,116.0,48.0,123.0,33.0] + Expansion.RANGES
const PORTRAITS = ["portrait","priest_portrait","gunner_portrait","assassin_portrait","succubus_portrait","runemage_portrait","lina_portrait","klin_portrait","archer_portrait","swordsman_portrait","noon_portrait","samurai_portrait"] + Expansion.PORTRAITS
const LEGENDARY := 3
const VOID := 6
const RARITY = ["Обычный","Редкий","Эпический","Легендарный","Божественный","Запредельный","Пустотный"]
const RARITY_COLORS = [Color("#b8c2c9"),Color("#62b9ff"),Color("#c594ff"),Color("#ffc45c"),Color("#53e5d3"),Color("#fcfcff"),Color("#b0a7be")]
const SLOTS = [["Меч","Щит"], ["Посох","Книга"], ["Пушка","Боеприпасы"],["Правый кинжал","Левый кинжал"],["Плеть","Печать"],["Жезл","Гримуар"],["Веретено","Катушка"],["Резонатор","Проектор"],["Лук","Колчан"],["Двуручник","Ножны"],["Жезл","Сфера"],["Катана","Ножны"]] + Expansion.SLOTS
const SHARED_SLOTS = ["Доспех","Шлем","Перчатки","Сапоги","Кольцо","Амулет"]
const WEAPONS = [
	[["Клинок","Меч стража","Клык дракона","Светоч зари"],["Щит","Щит дозора","Эгида тьмы","Бастион вечности"]],
	[["Посох послушницы","Посох провидицы","Святая ветвь","Светоч благодати"],["Молитвенник","Книга псалмов","Кодекс благодати","Евангелие света"]],
	[["Чугунная пушка","Громовой ствол","Осадный разрушитель","Чёрное солнце"],["Свинцовые заряды","Стальные снаряды","Рунные патроны","Боезапас титана"]],
	[["Ровный кинжал","Клык ночи","Осколок бездны","Последний шёпот"],["Парный кинжал","Лунная игла","Жало полумрака","Безмолвие"]],
	[["Кожаная плеть","Терновая плеть","Кровавая лоза","Глас бездны"],["Печать праха","Печать крови","Сигил соблазна","Клеймо Лилит"]],
	[["Жезл ученика","Рунный указатель","Жезл созвездий","Ось мироздания"],["Тетрадь рун","Гримуар печатей","Книга созвездий","Алфавит вечности"]],
	[["Латунное веретено","Веретено света","Кружево рассвета","Веретено судьбы"],["Льняная катушка","Катушка обета","Нить созвездий","Нить жизни"]],
	[["Стальной резонатор","Острая грань","Клин призмы","Световое лезвие"],["Полевой проектор","Искровой проектор","Ядро бастиона","Белая сверхновая"]],
	[["Лесной лук","Белый тис","Серебряная ветвь","Лук Лунной рощи"],["Колчан следопыта","Белое оперение","Стрелы вереска","Колчан рассвета"]],
	[["Длинный меч","Багряная сталь","Королевский двуручник","Клинок Алой короны"],["Кожаные ножны","Ножны стража","Алые ножны","Ножны королевского палача"]],
	[["Огненный жезл","Искра кузни","Хвост кометы","Сердце солнца"],["Угольная сфера","Пламенный глаз","Сфера феникса","Горящее небо"]],
	[["Синяя катана","Кромка реки","Тихая молния","Лунный водопад"],["Синие ножны","Лазурные ножны","Ножны ветра","Покой клинка"]]
] + Expansion.WEAPONS
const ARMOR = [
	["Латы","Доспех дозора","Панцирь бездны","Облачение короля"],["Шлем","Шлем дозора","Шлем бездны","Корона стража"],
	["Перчатки","Латные рукавицы","Руки пламени","Хватка титана"],["Сапоги","Сапоги стража","Шаг тени","Путь короля"],
	["Кольцо","Перстень дозора","Печать бездны","Кольцо вечности"],["Амулет","Талисман стража","Сердце тьмы","Свет зари"]
]
const TALENTS = [
	[["Рассечение","Каждый третий удар: +35% урона за ранг", "damage"],["Бастион","Каждый ранг уменьшает урон, который рыцарь получает после учёта брони, на 8% от этого урона. Два ранга дают снижение на 16%.","armor"],["Кровавый клинок","Обычный удар лечит на 2,5% фактического урона за ранг, до 3,5% макс. HP за удар","health"],["Возмездие","Каждый пятый удар: +55% урона за ранг","damage"],["Фортуна","За каждый ранг прибавляет 0,67% к базовому шансу добычи. Например, 18% → 18,67%.","res"],["Сокрушение","Баш: +12% урона и +0,15 сек. оглушения за ранг","damage"],["Пронзание","Натиск: +12% урона за ранг","damage"],["Несокрушимый","Щиты: +0,2 сек. неуязвимости за ранг","armor"]],
	[["Милосердие","Исцеление: +12% силы за ранг","health"],["Святая плоть","+6% максимального HP за ранг","health"],["Вера","+8% магической атаки за ранг","magic"],["Благодать","За каждый ранг усиливает бонус к урону автоатак от Благословения. Первый ранг повышает его с 25% до 28%.","damage"],["Молитва","Каждый ранг сокращает базовую перезарядку всех трёх навыков Жрицы на 4%.","speed"],["Чудо","Исцеление: ещё +10% силы за ранг","health"],["Свет надежды","Благословение: +0,6 сек. длительности за ранг","speed"],["Кара","Священный свет: +15% урона за ранг","magic"]],
	[["Калибр","+8% атаки за ранг","damage"],["Бронежилет","+6% здоровья за ранг","health"],["Меткость","За каждый ранг прибавляет 2% к шансу крита. Например, 8% → 10%.","crit"],["Перезарядка","Каждый ранг сокращает базовую перезарядку трёх боевых навыков Стрелка на 4%.","speed"],["Порох","+10% урона автоатаки за ранг","damage"],["Осадный залп","+15% урона залпа за ранг","damage"],["Шквал","+12% урона очереди за ранг","damage"],["Бронебой","+15% урона бронебойного за ранг","damage"]],
	[["Лёгкий шаг","За каждый ранг прибавляет 2% к постоянному шансу уклонения. Например, 12% → 14%.","dodge"],["Парные клинки","+7% физической атаки за ранг","damage"],["Холодный взгляд","За каждый ранг прибавляет 2% к шансу крита. Например, 12% → 14%.","crit"],["Танец теней","Уворот действует на 0,4 сек. дольше за ранг","dodge"],["Быстрые руки","Каждый ранг сокращает базовую перезарядку всех трёх навыков ассасина на 4%.","speed"],["Долгая тень","Шаг сквозь тень: +0,35 сек. за ранг","dodge"],["Двойная дуга","Круговой удар: +12% урона обеим целям за ранг","damage"],["Неуловимый","За каждый ранг прибавляет ещё 3% к шансу уклонения от Уворота. При первом ранге сам Уворот даёт +33% вместо +30%.","dodge"]],
	[["Адская плоть","+6% максимального HP за ранг","health"],["Железная воля","Каждый ранг уменьшает урон, который Лилит получает после учёта брони, на 5% от этого урона. Два ранга дают снижение на 10%.","armor"],["Терновый хлыст","+7% атаки за ранг","damage"],["Хватка","Каждый ранг продлевает оглушение от «Крюка плети» на 0,25 сек.","speed"],["Нетерпение","Каждый ранг сокращает базовую перезарядку всех трёх навыков Лилит на 4%.","speed"],["Покорность","За каждый ранг слуга сохраняет ещё 3% от своего исходного максимального здоровья. Первый ранг повышает долю с 30% до 33%.","health"],["Кровавая дуга","Каждый ранг увеличивает урон «Круга плети» на 12%.","damage"],["Клятва","За каждый ранг слуга сохраняет ещё 3% своего исходного урона. Первый ранг повышает долю с 25% до 28%.","damage"]],
	[["Учёность","+7% магической атаки за ранг","magic"],["Синий оберег","+6% максимального HP за ранг","health"],["Контуры","За каждый ранг прибавляет 2% к сопротивлению магии. Например, 10% → 12%.","res"],["Охота","За каждый ранг повышает бонус урона от Знака охоты. Первый ранг даёт +21% урона вместо +18%.","damage"],["Быстрое начертание","Каждый ранг сокращает базовую перезарядку всех трёх знаков Каэля на 4%.","speed"],["Защита","Щит поглощает ещё 3% макс. HP Каэля за ранг","armor"],["Кровь","За каждый ранг Знак крови возвращает ещё 2% нанесённого урона как здоровье. Первый ранг повышает долю с 14% до 16%.","health"],["Вечные чернила","Знаки охоты и крови держатся на 0,45 сек. дольше за ранг","magic"]],
	[["Длинная нить","Общая нить длится на 0,2 сек. дольше за ранг.","health"],["Льняной покров","+6% максимального HP за ранг.","health"],["Свет веретена","+7% магической атаки за ранг.","magic"],["Точный стежок","Обратный стежок возвращает ещё 4% потерянного HP за ранг.","health"],["Быстрые пальцы","Перезарядка всех навыков Лины уменьшается на 4% за ранг.","speed"],["Тихий обет","Пассивное исцеление сильнее на 15% за ранг.","health"],["Плотный узел","Замедление атаки врага длится на 0,35 сек. дольше за ранг.","speed"],["Светлая петля","Лимит Обратного стежка растёт на 3% максимального HP Лины за ранг.","health"]],
	[["Белая керамика","+6% максимального HP за ранг.","health"],["Ёмкость","Максимальный щит растёт на 4% максимального HP Клина за ранг.","armor"],["Резонанс","+7% силы атаки за ранг.","damage"],["Сомкнутый периметр","Восстановление от «Сомкнуть грани» растёт на 4% максимума поля за ранг.","armor"],["Холодный контур","Перезарядка всех навыков Клина уменьшается на 4% за ранг.","speed"],["Острая волна","Режущая волна наносит на 12% больше базового урона за ранг.","damage"],["Плотный каркас","Аварийный каркас защищает на 0,3 сек. дольше за ранг.","armor"],["Повторный запуск","Аварийный каркас возвращает ещё 3% максимума поля за ранг.","armor"]],
	[["Твёрдая рука","+7% физической атаки за ранг.","damage"],["Лёгкая броня","+6% максимального HP за ранг.","health"],["Ясный глаз","+2% к шансу критического удара за ранг.","crit"],["Острое перо","Сквозная стрела сильнее на 12% за ранг.","damage"],["Быстрая тетива","Перезарядка всех навыков Эйры короче на 4% за ранг.","speed"],["Плотный веер","Все стрелы веера сильнее на 10% за ранг.","damage"],["Верная метка","Сковывающий выстрел оглушает на 0,15 сек. дольше за ранг.","speed"],["Белый наконечник","Сковывающий выстрел сильнее на 12% за ранг.","damage"]],
	[["Вес клинка","+7% физической атаки за ранг.","damage"],["Выносливость","+6% максимального HP за ранг.","health"],["Прицел палача","+2% к шансу критического удара за ранг.","crit"],["Широкая дуга","Багряный размах сильнее на 11% за ранг.","damage"],["Привычный хват","Перезарядка всех навыков Вейна короче на 4% за ранг.","speed"],["Добивающий удар","Приговор сильнее на 12% за ранг.","damage"],["Закалённые чешуйки","Стальная стойка снижает получаемый урон ещё на 3% за ранг.","armor"],["Долгая стойка","Стальная стойка действует на 0,3 сек. дольше за ранг.","speed"]],
	[["Жар","+7% магической атаки за ранг.","magic"],["Очаг","+6% максимального HP за ранг.","health"],["Искры","+2% к шансу критического удара за ранг.","crit"],["Широкое пламя","Луч и горение наносят на 12% больше базового урона за ранг.","magic"],["Огненный ритм","Перезарядка навыков короче на 4% за ранг.","speed"],["Ядро пламени","Огненный шар сильнее на 12% за ранг.","magic"],["Лисья ярость","Бонус силы атаки от ярости растёт на 5% за ранг.","damage"],["Долгое горение","Ярость длится на 0,4 сек. дольше за ранг.","speed"]],
	[["Острая сталь","+7% физической атаки за ранг.","damage"],["Дыхание","+6% максимального HP за ранг.","health"],["Точный срез","+2% к шансу критического удара за ранг.","crit"],["Синий вихрь","Каждый удар Вихря сильнее на 12% за ранг.","damage"],["Быстрые ножны","Перезарядка двух активных навыков короче на 4% за ранг.","speed"],["Глубокий выпад","Лазурный выпад сильнее на 12% за ранг.","damage"],["Рваная рана","Кровотечение сильнее на 10% за ранг.","damage"],["Острая кромка","Максимум зарядов кровотечения растёт на один за ранг.","damage"]]
]
const TIERS = [[0,1,2],[3,4],[5,6,7],[8,9,10],[11,12,13]]
const BASE_TALENT_COUNT := 8
const TALENT_COUNT := 14
const TALENT_PRICES := [60,1050,9000,18000,32000]
const UPPER_TALENTS = [
	[["Крепкие латы","armor",.048],["Стойкость","health",.040],["Верный клинок","damage",.036],
	 ["Стальной заслон","res",.020],["Непреклонность","health",.052],["Ветеран","crit",.013]],
	[["Внутренний свет","damage",.036],["Живой обет","health",.042],["Чистая вера","res",.016],
	 ["Сила молитвы","damage",.048],["Оплот света","armor",.046],["Благодать зари","health",.055]],
	[["Жар ствола","damage",.041],["Быстрая лента","speed",.028],["Прицел","crit",.014],
	 ["Закалка","armor",.050],["Огневой шквал","speed",.034],["Тяжёлый калибр","damage",.052]],
	[["Шаг без звука","dodge",.014],["Точный прокол","crit",.014],["Резкий выпад","speed",.026],
	 ["Лезвие ночи","damage",.048],["В дыму","dodge",.018],["Второе дыхание","health",.049]],
	[["Тёмная воля","res",.018],["Кожа бездны","armor",.050],["Алый хлыст","damage",.037],
	 ["Кровь бездны","health",.059],["Терновый панцирь","armor",.060],["Гнев плети","speed",.030]],
	[["Чёткие руны","damage",.039],["Рунная стена","res",.018],["Стойкие знаки","health",.043],
	 ["Быстрый росчерк","speed",.031],["Замкнутый круг","armor",.052],["Печать мастера","damage",.050]],
	[["Светлая ткань","health",.044],["Ровное дыхание","res",.018],["Серебряная нить","damage",.039],["Рука мастера","speed",.031],["Долгий путь","health",.056],["Золотой шов","armor",.052]],
	[["Внешняя оболочка","armor",.050],["Ядро поля","health",.045],["Клинок призмы","damage",.038],["Второй слой","res",.020],["Сплошной корпус","health",.058],["Полевой отклик","armor",.064]],
	[["Дыхание леса","health",.045],["Дальний прицел","crit",.018],["Белая тетива","damage",.045],["Быстрый натяг","speed",.034],["Лист на ветру","dodge",.016],["Глаз совы","crit",.023]],
	[["Тяжёлая сталь","damage",.046],["Старинная закалка","armor",.048],["Вторая жизнь","health",.047],["Решимость","res",.018],["Молниеносный хват","speed",.033],["Алый приговор","damage",.054]],
	[["Живой уголь","damage",.042],["Вспышка","speed",.028],["Чуткие уши","dodge",.014],["Огнестойкость","res",.018],["Вулкан","damage",.055],["Яростное сердце","health",.055]],
	[["Тихий шаг","dodge",.014],["Прямая кромка","damage",.041],["Ритм ножен","speed",.029],["Стальной дух","res",.019],["Синий серп","damage",.052],["Чёрный взгляд","crit",.021]]
] + [Expansion.UPPER,Expansion.UPPER,Expansion.UPPER,Expansion.UPPER,Expansion.UPPER,Expansion.UPPER,Expansion.UPPER,Expansion.UPPER,Expansion.UPPER,Expansion.UPPER]
const UPPER_STAT_INFO = {
	"armor":["к броне","item3"],"health":["к максимальному здоровью","newtalent8"],"damage":["к урону атаки","newtalent6"],
	"res":["к сопротивлению магии","item7"],"crit":["к шансу критического удара","newtalent5"],
	"speed":["к скорости автоатак","skill4"],"dodge":["к уклонению","assassin_dodge"]
}
const PRIEST_HEAL_HEALTH_PERCENT := 15
const PRIEST_HEAL_ATTACK_PERCENT := 85
const GUNNER_SHOT_INTERVAL := 1.50
const GUNNER_AUTO_SCALE := .94

static func talent_price(index: int) -> int:
	for level in range(TIERS.size()):
		if index in TIERS[level]:
			return TALENT_PRICES[level]
	return 0

static func talent(hero: int, index: int) -> Array:
	if index < BASE_TALENT_COUNT:
		return Expansion.talent(hero,index) if hero >= Expansion.FIRST else TALENTS[hero][index]
	var upgrade: Array = UPPER_TALENTS[hero][index-BASE_TALENT_COUNT]
	var stat: String = upgrade[1]
	var relative := stat in ["health","damage","armor","speed"]
	var increase: float = upgrade[2]*100
	var description := "+%s%% %s за ранг" % [format_percent(increase),UPPER_STAT_INFO[stat][0]]
	if not relative:
		description += " (например, 10%% → %s%%)" % format_percent(10+increase)
	return [upgrade[0],description,"magic" if stat == "damage" and hero in [PRIEST,RUNEMAGE,LINA,NOON] else stat]

static func format_percent(number: float) -> String:
	return ("%.1f" % number).trim_suffix(".0").replace(".",",")

static func talent_icon(hero: int, index: int) -> String:
	if hero >= Expansion.FIRST and index < BASE_TALENT_COUNT:
		return "exp%d_%d" % [hero,index+5]
	if hero == RUNEMAGE:
		return "talent_duo_%d" % [0,2,2,1,1,2,3,0,0,2,2,1,2,3][index]
	if hero == SUCCUBUS:
		var replacement: int = [7,7,-1,6,-1,5,4,5,7,6,4,7,6,4][index]
		if replacement >= 0:
			return "talent_duo_%d" % replacement
	if index >= BASE_TALENT_COUNT:
		var stat: String = UPPER_TALENTS[hero][index-BASE_TALENT_COUNT][1]
		return UPPER_STAT_INFO[stat][1]
	return NEW_TALENT_ICONS[hero-SUCCUBUS][index] if hero >= SUCCUBUS else ["newtalent%d" % index,PRIEST_ICONS[index],"gunner_icon%d" % index,ASSASSIN_ICONS[index]][hero]
const PRIEST_ICONS = ["newtalent8","newtalent9","newtalent10","newtalent11","talent_priest4","newtalent8","newtalent11","newtalent10"]
const ASSASSIN_ICONS = ["assassin_dodge","assassin_dagger0","assassin_backstab","assassin_dodge","assassin_dagger1","assassin_backstab","assassin_sweep","assassin_sweep"]
const NEW_TALENT_ICONS = [
	["succubus_seal","newtalent7","succubus_whip","succubus_whip","skill4","succubus_heart","succubus_whip","succubus_heart"],
	["runemage_wand","item_book","item7","runemage_hunt","skill4","runemage_guard","runemage_blood","runemage_book"],
	["lina_thread","newtalent8","lina_spindle","lina_echo","skill4","lina_spool","lina_knot","lina_echo"],
	["item2","klin_field","klin_blade","klin_projector","skill4","klin_wave","klin_frame","klin_field"],
	["archer_bow","item2","newtalent5","archer_pierce","skill4","archer_fan","archer_pin","archer_quiver"],
	["swordsman_sword","newtalent8","newtalent5","swordsman_sweep","skill4","swordsman_execute","swordsman_guard","swordsman_scabbard"],
	["noon_ball","newtalent8","newtalent5","noon_beam","skill4","noon_ball","noon_rage","noon_rage"],
	["samurai_katana","newtalent8","newtalent5","samurai_flurry","skill4","samurai_dash","samurai_bleed","samurai_bleed"]
]
const ACTIVE = [
	["Баш","Бьёт ближайшего врага на 135% силы атаки рыцаря. Все враги в пределах досягаемости рыцаря оглушены на 2 сек.","newtalent5","damage"],
	["Натиск","Наносит ближайшему врагу 190% силы атаки рыцаря и ещё максимум двум врагам рядом по 45%.","newtalent6","damage"],
	["Поднять щиты","Рыцарь становится неуязвимым на 2 сек.","newtalent7","armor"],
	["Исцеление","Лечит живого героя с наименьшей долей здоровья. Восстанавливает %d%% максимального здоровья Жрицы плюс %d%% её силы атаки." % [PRIEST_HEAL_HEALTH_PERCENT,PRIEST_HEAL_ATTACK_PERCENT],"newtalent8","health"],
	["Благословение","Усиливает автоатаки живого героя на самой передней занятой линии. Жрица может усилить себя. Бонус к урону автоатак 25% на 6 сек.","newtalent11","damage"],
	["Священный свет","Наносит ближайшему врагу магический урон в размере 160% силы атаки Жрицы.","newtalent10","magic"],
	["Осадный залп","Наносит ближайшему врагу 220% силы атаки Стрелка и ещё максимум двум врагам в зоне залпа по 65%.","gunner_icon5","damage"],
	["Шквал","Наносит ближайшему врагу 270% силы атаки Стрелка. Второй враг в зоне обстрела получает 90%.","gunner_icon6","damage"],
	["Бронебойный","Наносит ближайшему врагу 310% силы атаки Стрелка и игнорирует броню.","gunner_icon7","damage"],
	["Уворот","На 4 сек. увеличивает шанс уклонения. Например, 12% → 42%. При уклонении от тяжёлого удара босса остаётся 30% исходного урона.","assassin_dodge","dodge"],
	["Шаг сквозь тень","Ассасин перемещается за спины врагов и бьёт ближайшего оттуда на 235% силы атаки, игнорируя броню. В течение 4 сек. враги не выбирают ассасина целью.","assassin_backstab","damage"],
	["Круговой удар","Наносит ближайшему врагу 145% силы атаки ассасина. Второй враг в зоне удара получает 105%.","assassin_sweep","damage"],
	["Крюк плети","Бьёт на 105% силы атаки, предпочитая дальних врагов. Притягивает и оглушает обычную цель на 1,4 сек. Любая цель, включая босса, получает на 20% больше урона в течение 7 сек.","lilith_skill_hook","damage"],
	["Поцелуй подчинения","Переманивает одного обычного врага на 60 сек. или до его гибели. Слуга держится чуть впереди Лилит, сражается рядом и перехватывает удары только у подошедших вплотную врагов. Сохраняет 30% исходного максимального здоровья и 25% урона.","lilith_skill_charm","health"],
	["Круг плети","Наносит ближайшему врагу 155% силы атаки Лилит и ещё максимум двум врагам рядом по 105%. Слуга наносит на 20% больше урона в течение 5 сек.","lilith_skill_whirl","damage"],
	["Знак охоты","Помечает ближайшего врага на 7 сек. Попадание по нему наносит на 18% больше урона. Бонус срабатывает не чаще раза в 0,6 сек. на всех атакующих.","runemage_hunt","magic"],
	["Знак защиты","Даёт щит на 6 сек. живому герою с наименьшей долей здоровья. Щит поглощает урон в размере 22% максимального здоровья Каэля плюс 50% его силы атаки.","runemage_guard","armor"],
	["Знак крови","Помечает ближайшего врага на 6 сек. Атакующий восстанавливает 14% нанесённого урона, до 3% собственного максимального здоровья за попадание.","runemage_blood","health"],
	["Общая нить","На 5 сек. связывает живых героев. Урон по HP делится поровну между ними и уменьшается на 20% за каждого дополнительного связанного героя. Нужны хотя бы двое.","lina_thread","health"],
	["Обратный стежок","Помечает самого раненого живого героя. Через 2 сек. возвращает ему 35% здоровья, потерянного за это время, в пределах лимита навыка.","lina_echo","health"],
	["Слабое место","На 4 сек. замедляет накопление следующей атаки ближайшего врага на 32%.","lina_knot","speed"],
	["Сомкнуть грани","Восстанавливает 48% максимума собственного щита. На 2 сек. поле получает на 30% меньше урона.","klin_field","armor"],
	["Режущая волна","Бьёт ближайшего врага на 165% силы атаки и ещё одного рядом на 95%. Добавляет бонус от поглощённого щитом урона, ограниченный силой атаки.","klin_wave","damage"],
	["Аварийный каркас","Срабатывает при пробитии поля. На 2,4 сек. корпус получает на 32% меньше урона. Затем возвращается 22% максимума щита.","klin_frame","armor"],
	["Сквозная стрела","Бьёт ближайшего врага на 225% силы атаки и игнорирует броню.","archer_pierce","damage"],
	["Веер стрел","Выпускает стрелы по максимум трём врагам в зоне досягаемости. Первая цель получает 150%, остальные по 100% силы атаки.","archer_fan","damage"],
	["Сковывающий выстрел","Бьёт одну цель на 130% силы атаки. Оглушает обычного врага на 2,1 сек., босса на 0,7 сек.","archer_pin","speed"],
	["Багряный размах","Рассечение по максимум трём врагам. Первая цель получает 175%, остальные по 120% силы атаки.","swordsman_sweep","damage"],
	["Приговор","Бьёт ближайшего врага на 230% силы атаки. Если у цели меньше 35% здоровья, наносит 360%.","swordsman_execute","damage"],
	["Стальная стойка","На 4 сек. снижает получаемый после брони урон на 34%.","swordsman_guard","armor"],
	["Лисье пламя","Нун выпускает горизонтальный луч на 1,7 сек. Четыре тика наносят по 42,5% силы атаки всем врагам. Горение длится 3 сек. и наносит по 12% силы атаки в секунду.","noon_beam","magic"],
	["Огненный шар","Взрывается у ближайшего врага. Цель получает 220% силы атаки магическим уроном, остальные враги в радиусе 44 ед. получают по 105%.","noon_ball","magic"],
	["Ярость","На 6 сек. повышает силу атаки на 35% и скорость автоатак на 65%.","noon_rage","magic"],
	["Синий вихрь","Рэн исчезает и последовательно атакует каждого врага дважды по 65% силы атаки. Затем возвращается на свою позицию.","samurai_flurry","damage"],
	["Лазурный выпад","Рэн готовится, прорезает весь строй рывком и возвращается в дыму. Каждая цель на пути получает 150% силы атаки.","samurai_dash","damage"],
	["Открытая рана","Пассивно. Каждый удар Рэна накладывает заряд кровотечения на 5 сек., до 5 зарядов. Каждый заряд наносит 7% силы атаки в секунду.","samurai_bleed","damage"]
] + Expansion.ACTIVE
const COOLDOWNS = [12,10,24,8,18,14,11,16,24,12,20,13,12,23,10,13,12,17,16,11,12,10,9,20,10,15,18,11,17,20,16,7,22,18,12,0] + Expansion.COOLDOWNS

static func skill_description(index: int) -> String:
	if index in PASSIVE_SKILLS:
		return ACTIVE[index][1]
	return "%s\nБазовая перезарядка · %d сек." % [ACTIVE[index][1],COOLDOWNS[index]]
const LEGACY = {
	"gold":["Золотая казна","+15% золота за ранг","+4% множителя золота за ранг",5,5,[180,420,900,1800,3600],"legacy_gold","#d7ad50"],
	"xp":["Мудрость","+12% опыта за ранг","+4% множителя опыта за ранг",5,5,[180,420,900,1800,3600],"legacy_xp","#639cd1"],
	"luck":["Охотник за реликвиями","За каждый ранг прибавляет 0,67% к базовому шансу добычи. Например, 18% → 18,67%. Также повышает шанс получить более редкий предмет.","+4% множителя добычи и редкости за ранг",5,5,[220,500,1100,2200,4400],"legacy_loot","#a678d5"],
	"bag":["Сумка","+7 ячеек за ранг","+7 ячеек за ранг",3,3,[120,300,700],2,"#76b68a"],
	"slots":["Выбор героя","Каждый новый ранг даёт одно очко выбора. Потрать его во вкладке «Герои» на любого закрытого героя. В бою до трёх героев.","+2% максимального здоровья рыцаря и жрицы за ранг",12,5,[0,350,1200,3500,18000,26000,32000,40000,52000,68000,84000,104000],4,"#d76982"],
	"travel":["Скорость отряда","+4% к скорости движения за ранг. Действует на переходах и при сближении в бою.","+3% к скорости движения за ранг",5,5,[240,550,1200,2400,4800],"item5","#7fc6c9"]
}
const LEGACY_HIGH_EFFECTS = {
	"gold":["+6% множителя золота за ранг","+8% множителя золота за ранг"],
	"xp":["+6% множителя опыта за ранг","+8% множителя опыта за ранг"],
	"luck":["+4% множителя добычи и редкости за ранг","+6% множителя добычи и редкости за ранг"],
	"bag":["Вкладка II · 21 / 45 / 70 ячеек. +8% за продажу за ранг.","Вкладка III · 21 / 45 / 70 ячеек. +12% за продажу за ранг."],
	"slots":["+3% максимального здоровья всех героев за ранг","+4% максимального здоровья всех героев за ранг"],
	"travel":["+3% к скорости движения за ранг","+4% к скорости движения за ранг"]
}

const SPECIAL = {
	"gold":["Дань","+20% золота за победу над боссом за ранг."],
	"xp":["Урок боя","+15% опыта за победу над боссом за ранг."],
	"luck":["Огранка","+8% к множителю редкости предметов за ранг."],
	"bag":["Торг","+15% к цене продажи снаряжения за ранг."],
	"slots":["Привал","+5% урона отряда за ранг, пока действует бонус отдыха."],
	"travel":["Галоп","+1% к скорости отряда за ранг."]
}

static func legacy_parent(tier: int) -> int:
	return 1 if tier == 4 else tier-1

static func legacy_limit(key: String,tier: int) -> int:
	if key == "travel" and tier in [4,5,6]:
		return 10
	if tier >= 4:
		return 0 if tier > 4 and key != "travel" else 3
	return HERO_IDS.size() if key == "slots" and tier == 0 else (int(LEGACY[key][3+tier]) if tier < 2 else 3)

static func legacy_required(key: String,tier: int) -> int:
	return 4 if key == "slots" and tier == 1 else legacy_limit(key,legacy_parent(tier))

static func legacy_effect(key: String,tier: int) -> String:
	if tier >= 4:
		return SPECIAL[key][1] if tier == 4 else ("+2% к скорости отряда за ранг." if tier == 5 else "+3% к скорости отряда за ранг.")
	return LEGACY[key][1+tier] if tier < 2 else LEGACY_HIGH_EFFECTS[key][tier-2]
const COLORS = {"damage":Color("#ff8586"),"magic":Color("#83bfff"),"health":Color("#8ee7aa"),"armor":Color("#bec8d5"),"crit":Color("#ffb275"),"speed":Color("#79d9e8"),"res":Color("#d0a6ff"),"dodge":Color("#cf9cf8"),"gold":Color("#f8ce79")}

static func slot_name(hero: int, slot: int) -> String:
	return SLOTS[hero][slot] if slot < 2 else SHARED_SLOTS[slot - 2]

static func item_icon(hero: int, slot: int) -> String:
	if hero >= Expansion.FIRST and slot < WEAPON_SLOTS:
		return "exp%d_%d" % [hero,slot+19]
	if hero == 1 and slot < 2:
		return ["item_staff","item_book"][slot]
	if hero == 2 and slot < 2:
		return "gunner_icon%d" % slot
	if hero == ASSASSIN and slot < 2:
		return "assassin_dagger%d" % slot
	if hero >= SUCCUBUS and slot < 2:
		return [["succubus_whip","succubus_seal"],["runemage_wand","runemage_book"],
			["lina_spindle","lina_spool"],["klin_blade","klin_projector"],["archer_bow","archer_quiver"],
			["swordsman_sword","swordsman_scabbard"],["noon_wand","noon_orb"],["samurai_katana","samurai_sheath"]][hero-SUCCUBUS][slot]
	return "item%d" % slot

static func item_name(hero: int, slot: int, quality: int) -> String:
	var base := mini(quality,LEGENDARY)
	var names: Array = WEAPONS[hero][slot] if slot < WEAPON_SLOTS else ARMOR[slot - WEAPON_SLOTS]
	return "%s · %s" % [names[base],RARITY[quality]] if quality > LEGENDARY else names[base]

static func encounter_health(stage: int, boss: bool, hardcore: bool) -> float:
	var multiplier := lerpf(1.38,1.70,stage/9.0) if hardcore and boss else (
		lerpf(1.14,1.28,stage/9.0) if hardcore else (lerpf(1.10,1.57,stage/9.0) if boss else lerpf(1.05,1.19,stage/9.0)))
	return base_encounter_health(stage,boss,hardcore)*multiplier

static func base_encounter_health(stage: int, boss: bool, hardcore: bool) -> float:
	if hardcore:
		return HARD_BOSS_HEALTH[stage] if boss else HARD_MOB_HEALTH[stage]
	return NORMAL_BOSS_HEALTH[stage] if boss else NORMAL_MOB_HEALTH[stage]

static func encounter_attack(stage: int, boss: bool, hardcore: bool) -> float:
	var multiplier: float = (lerpf(1.70,2.18,stage/9.0) if boss else lerpf(1.56,1.87,stage/9.0)) if hardcore else (
		NORMAL_BOSS_PRESSURE[stage] if boss else NORMAL_MOB_PRESSURE[stage])
	return base_encounter_attack(stage,boss,hardcore)*multiplier*attack_boost(stage,boss)

static func attack_boost(stage: int, boss: bool) -> float:
	return BOSS_PRESSURE_BOOST[stage] if boss else MOB_PRESSURE_BOOST[stage]

static func route_goal(stage: int, hardcore: bool) -> int:
	return (HARD_ROUTE if hardcore else NORMAL_ROUTE)[stage]

static func previous_route_goal(stage: int, hardcore: bool) -> int:
	return (OLD_HARD_ROUTE if hardcore else OLD_NORMAL_ROUTE)[stage]

static func combat_gold_multiplier(stage: int) -> float:
	return 3.0 if stage >= 4 else 1.0

static func base_encounter_attack(stage: int, boss: bool, hardcore: bool) -> float:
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
