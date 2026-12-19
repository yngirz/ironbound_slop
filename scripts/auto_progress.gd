extends RefCounted

const C = preload("res://scripts/catalog.gd")
const Journal = preload("res://scripts/playtest_log.gd")
const LOG_PATH:= "user://ironbound_auto_progress.jsonl"
const DECISION_INTERVAL:= 5.0
const STALL_TIME:= 900.0
const STRATEGY_COOLDOWN:= 1200.0
const PARTY_CHANGE_COOLDOWN:= 600.0
const MODE_CAMPAIGN:= 0
const MODE_GOLD:= 1
const MODES:= ["Прохождение", "Фарм золота"]
const FARM_SAMPLE_SECONDS:= 120.0
const STRATEGIES:= ["Сбалансированный", "Выживание", "Быстрая зачистка", "Двойная поддержка"]
const TANKS:= [C.KNIGHT, C.KLIN, C.SUCCUBUS, C.Expansion.EXECUTIONER, C.Expansion.QUEEN,C.Expansion.MARTYR]
const SUPPORT:= [C.PRIEST, C.RUNEMAGE, C.LINA, C.Expansion.GUIDE, C.Expansion.MOTH,C.Expansion.MAID]
const DAMAGE:= [C.GUNNER, C.ARCHER, C.SWORDSMAN, C.ASSASSIN, C.NOON, C.SAMURAI, C.Expansion.WITCH, C.Expansion.ARCHIVIST, C.Expansion.HARLEQUIN,C.Expansion.GOLD]
const RECRUIT_ORDER:= [C.PRIEST, C.GUNNER, C.KLIN, C.ARCHER, C.RUNEMAGE, C.LINA, C.SWORDSMAN, C.SUCCUBUS, C.ASSASSIN, C.NOON, C.SAMURAI,
	C.Expansion.WITCH, C.Expansion.GUIDE, C.Expansion.ARCHIVIST, C.Expansion.EXECUTIONER, C.Expansion.HARLEQUIN, C.Expansion.QUEEN, C.Expansion.MOTH, C.Expansion.MARTYR, C.Expansion.MAID, C.Expansion.GOLD]
const STRATEGY_RECRUITS:= [[], [C.KLIN], [C.ARCHER, C.SWORDSMAN], [C.RUNEMAGE, C.LINA]]

var game
var enabled:= false
const NEW_TEAM := [C.Expansion.MARTYR,C.Expansion.MAID,C.Expansion.GOLD]
var prefer_new := true
const RUNE_RESERVE := [4,3,1]
var last_rune_drops := []
var auto_camp := true
var party_locked:= false
var mode:= MODE_CAMPAIGN
var journal:= Journal.new()
var recent:= PackedStringArray()
var log_error:= OK
var strategy:= 0
var elapsed:= 0.0
var route_key:= ""
var route_peak:= -1
var last_progress:= 0.0
var last_strategy:= 0.0
var last_market:= -900.0
var next_abyss:= 0.0
var recover_until_total:= -1
var observed_wipes:= 0
var baseline_wins:= 0
var baseline_wipes:= 0
var baseline_gold:= 0
var respec_pending:= false
var farm_pending:= false
var respecced:= {}
var last_cleanup:= -60.0
var farm_rates:= {}
var farm_sample_ends:= {}
var sample_stage:= -1
var sample_started:= 0.0
var sample_gold:= 0
var previous_farm_lock:= false
var owns_farm_lock:= false
var recruit_deadline:= 0.0
var trial:= {}
var trial_pending:= false
var trial_counts:= {}
var trial_performance:= {}
var next_trial:= 0.0
var sampled_event_hour:= -2
var manual_route:= ""
var route_wipes:= 0
var last_win_time:= 0.0
var observed_total:= 0
var boss_trials := {}
var last_party_change:= -600.0
var last_relic_change:= -600.0

func start(combat, log_path:= LOG_PATH) -> void :
	if enabled:
		return
	game = combat
	boss_trials.clear()
	last_rune_drops = game.rune_drops.duplicate()
	journal.start(log_path)
	enabled = true
	elapsed = DECISION_INTERVAL
	strategy = 2 if mode == MODE_GOLD else 0
	route_key = ""
	route_peak = -1
	recover_until_total = -1
	observed_wipes = int(game.s.friend_records.wipes)
	observed_total = int(game.s.total)
	route_wipes = 0
	last_win_time = float(game.s.activeTime)
	last_party_change = last_win_time - PARTY_CHANGE_COOLDOWN
	last_relic_change = float(game.s.activeTime) - 600.0
	next_abyss = 0.0
	last_progress = float(game.s.activeTime)
	last_market = last_progress - 900.0
	respec_pending = false
	farm_pending = false
	respecced.clear()
	last_cleanup = last_progress - 60.0
	recruit_deadline = last_progress
	trial.clear()
	trial_pending = false
	trial_counts.clear()
	trial_performance.clear()
	next_trial = last_progress + 90.0
	previous_farm_lock = game.s.farmLock
	owns_farm_lock = false
	reset_farm_samples()
	mark_baseline()
	manual_route = ""
	note("enabled", "Авто-прогресс включён", "Отряд закреплён игроком." if party_locked else "Начинаю с танка, поддержки и бойца урона.")

func stop(reason:= "Управление передано игроку.") -> void :
	if enabled:
		release_farm_lock()
		note("disabled", "Авто-прогресс остановлен", reason)
		enabled = false

func release_farm_lock() -> void :
	if owns_farm_lock:
		game.s.farmLock = previous_farm_lock
	owns_farm_lock = false

func set_mode(next: int) -> void :
	if next < 0 or next >= MODES.size() or next == mode:
		return
	mode = next
	manual_route = ""
	if enabled:
		release_farm_lock()
		reset_farm_samples()
		strategy = 2 if mode == MODE_GOLD else 0
		recover_until_total = -1
		farm_pending = false
		trial.clear()
		trial_pending = false
		respec_pending = false
		last_progress = float(game.s.activeTime)
		last_win_time = last_progress
		route_wipes = 0
		mark_baseline()
		note("mode", "Режим · " + MODES[mode], "Цель изменена игроком.")

func set_party_locked(value: bool) -> void :
	party_locked = value
	trial.clear()
	trial_pending = false
	if enabled:
		note("party_lock", "Отряд закреплён" if value else "Отряд откреплён", "Состав выбирает игрок." if value else "Автоматический подбор восстановлен.")

func hold_manual_route() -> void :
	if enabled:
		owns_farm_lock = false
		manual_route = current_route()
		note("manual_farm", "Зацикливание изменено вручную", "Оставляю управление переходами на текущем этапе игроку.")

func current_route() -> String:
	return "%s:%d" % [game.difficulty_name(), game.s.stage]

func reset_farm_samples() -> void :
	farm_rates.clear()
	farm_sample_ends.clear()
	sample_stage = -1
	sampled_event_hour = -2

static func timer_stamp(seconds: float) -> String:
	var total:= maxi(0, floori(seconds))
	return "%02d:%02d:%02d" % [total / 3600, total / 60 % 60, total % 60]

func mark_baseline() -> void :
	last_strategy = float(game.s.activeTime)
	baseline_wins = int(game.s.total)
	baseline_wipes = int(game.s.friend_records.wipes)
	baseline_gold = int(game.s.gold)

func note(event: String, action: String, reason: String, details:= {}) -> void :
	var timer:= timer_stamp(game.s.abyssElapsed if game.s.abyss else game.s.activeTime)
	var row:= {"event": event, "action": action, "reason": reason, "details": details,
		"time": Time.get_datetime_string_from_system(true), "active_seconds": snappedf(game.s.activeTime, 0.1),
		"timer": timer, "mode": MODES[mode],
		"stage": int(game.s.stage) + 1, "difficulty": game.difficulty_name(), "profile": game.profile_level(),
		"strategy": STRATEGIES[strategy], "gold": game.s.gold, "party": game.s.partySlots.duplicate()}
	if game.s.debugModifiers != [1.0, 1.0, 1.0]:
		row.debug_modifiers = game.playtest_modifiers()
	journal.append(row)
	log_error = journal.flush()
	recent.append("%s · %s\n%s" % [timer, action, reason])
	if recent.size() > 40:
		recent.remove_at(0)

func tick(delta: float) -> bool:
	if not enabled or game.s.paused or game.s.campRemaining > 0.0:
		return false
	elapsed += delta
	if elapsed < DECISION_INTERVAL:
		return false
	elapsed = 0.0
	var runes_changed := manage_runes()
	return decide() or runes_changed

func manage_runes() -> bool:
	var inserted := 0
	var returned := 0
	var excess := 0
	# Recover only stones installed by this bot when a better item replaced it.
	for item: Dictionary in game.s.bag:
		if item.get("pinned",false) or not item.has("botRunes"):
			continue
		for k in item.botRunes.duplicate():
			if game.remove_rune(item.id,item.runes.find(k)):
				returned += 1
	var party: Array = game.s.partySlots.slice(0,game.party_capacity()).filter(game.available)
	# Give each role first pick of its primary stat before spending spare stones.
	for priority in 4:
		for hero: int in party:
			var roles: Array = C.HERO_ROLE_TAGS[hero]
			var order := [3,0,1,2] if "tank" in roles else ([0,3,1,2] if "support" in roles else [2,0,1,3])
			var kind := int(order[priority])
			for item in game.gear(hero):
				var code := kind+8
				while code >= 0 and (code >= game.s.runeStock.size() or game.s.runeStock[code] <= 0):
					code -= 4
				if code < 0:
					break
				if item == null or item.get("pinned",false) or game.sockets(item) <= item.get("runes",[]).size():
					continue
				if game.socket_rune(item.id,code):
					if not item.has("botRunes"):
						item.botRunes = []
					item.botRunes.append(code)
					inserted += 1
	for k in mini(last_rune_drops.size(),game.s.runeStock.size()):
		var found := maxi(0,game.rune_drops[k]-last_rune_drops[k])
		var spare := mini(found,maxi(0,game.s.runeStock[k]-RUNE_RESERVE[floori(k/4.0)]))
		game.s.runeStock[k] -= spare
		excess += spare
	last_rune_drops = game.rune_drops.duplicate()
	if excess:
		game.s.gold += excess*100
		game.changed()
	if inserted + returned + excess == 0:
		return false
	game.apply_inventory_sort()
	note("runes","Руны · вставлено %d, снято %d" % [inserted,returned],"Запас до 8 каждого вида. Продано лишних за %d золота." % (excess*100))
	return true

func decide() -> bool:
	var now:= float(game.s.activeTime)
	var safe: bool = game.s.enemy == null and not game.s.attempt
	if auto_camp and safe and not game.s.abyss and not game.s.done and game.s.rest <= 0.0 and game.profile_level() >= 3 and game.s.campBuff <= 0.0 and game.s.campRetry <= now and game.start_camp():
		note("camp","Отряд отдыхает","30 минут до возобновления похода. Отдых усиливает урон и золото за бой.")
		return true
	var changed:= observe(now)
	if safe and adapt_to_boss(): return true
	if not party_locked and safe and game.profile_access_level() >= 3 and ensure_frontline():
		return true
	if not party_locked and game.party_capacity() < C.PARTY_LIMIT:
		if game.profile_access_level() >= 3:
			if safe and game.hero_choices() > 0 and manage_party():
				return true
			if game.hero_choices() == 0 and game.legacy_price("slots", 0) >= 0 and game.s.gold >= game.legacy_price("slots", 0):
				if game.buy_legacy("slots", 0):
					note("legacy", "Приоритет · расширение отряда", "Сначала открываю трёх героев.")
					return true
		if equip_upgrades():
			return true
		if manage_bag(now):
			return true
		if safe and manual_route.is_empty() and game.s.retryZone < 0 and (manage_gold_route(now) if mode == MODE_GOLD else manage_route(now)):
			return true
		return changed
	if game.profile_access_level() >= 2 and manage_talents(safe):
		return true
	if manual_route != current_route():
		manual_route = ""
	if manual_route.is_empty() and safe and game.s.retryZone < 0 and (manage_gold_route(now) if mode == MODE_GOLD else manage_route(now)):
		return true
	if mode != MODE_GOLD and buy_seal():
		return true
	if safe and game.profile_access_level() >= 3 and manage_party():
		return true
	if game.profile_access_level() >= 3 and game.party_capacity() < C.PARTY_LIMIT and buy_legacy_rank("slots", 0):
		return true
	if manage_relics():
		return true
	if equip_upgrades():
		return true
	if manage_bag(now):
		return true
	if manage_workshop(now):
		return true
	if game.profile_access_level() >= 3 and upgrade_legacy():
		return true
	return changed

func observe(now: float) -> bool:
	var recovering: bool = game.s.retryZone >= 0
	var target: int = game.s.retryZone if recovering else game.s.stage
	var key:= "%s:%d" % [game.difficulty_name(), target]
	var progress: int = game.s.abyssWave if game.s.abyss else (-1 if recovering else game.s.kills)
	var current_wipes:= int(game.s.friend_records.wipes)
	var current_total:= int(game.s.total)
	if current_total != observed_total:
		last_win_time = now
		observed_total = current_total
	if key != route_key:
		route_key = key
		route_peak = progress
		last_progress = now
		route_wipes = 0
	elif progress > route_peak:
		route_peak = progress
		last_progress = now
	var new_wipes:= maxi(0, current_wipes - observed_wipes)
	route_wipes += new_wipes
	if new_wipes > 0 and mode != MODE_GOLD and recover_until_total < 0 and not recovering:
		farm_pending = true
	observed_wipes = current_wipes


	if mode != MODE_CAMPAIGN or game.s.done or party_locked or not manual_route.is_empty() or game.s.abyss:
		return false
	if recovering or farm_pending or game.s.farmLock or int(game.s.total) < recover_until_total:
		return false
	if now - last_strategy < STRATEGY_COOLDOWN or not trial.is_empty():
		return false
	var stalled:= now - last_progress >= STALL_TIME and now - last_win_time >= STALL_TIME

	if route_wipes < 3 and not stalled:
		return false
	var previous:= strategy
	strategy = 1 if strategy != 1 else 3
	if previous == 1 and game.party_capacity() < 3:
		strategy = 1
	if previous == strategy:
		return false
	note("strategy", "Новая стратегия · " + STRATEGIES[strategy],
		"Повторные поражения на одном этапе." if route_wipes >= 3 else "Нет побед и продвижения 15 минут.",
		{"previous_strategy": STRATEGIES[previous], "wins": maxi(0, current_total - baseline_wins), "wipes": route_wipes, "seconds": now - last_strategy, "target_stage": target + 1})

	respec_pending = false
	trial_pending = not party_locked and route_wipes >= 3
	route_wipes = 0
	last_progress = now
	last_win_time = now
	mark_baseline()
	return true

func manage_gold_route(now: float) -> bool:
	if game.s.abyss:
		if game.set_difficulty(true):
			note("farm", "Выход из Бездны", "Для фарма золота нужны награды обычных боёв.")
			return true
		return false
	if game.s.rest > 0.0:
		return false
	var top:= mini(8, int(game.s.frontier))
	var begin:= maxi(0, top - 2)
	if sampled_event_hour != game.s.worldEventHour:
		reset_farm_samples()
		sampled_event_hour = game.s.worldEventHour
	var candidates:= range(begin, top + 1)
	var event_zone:= int(game.s.worldEventZone)
	if event_zone >= 0 and event_zone <= top and game.event_multiplier(0, event_zone, 1.75) > 1.0 and event_zone not in candidates:
		candidates.push_front(event_zone)
	if sample_stage not in candidates or (sample_stage >= 0 and game.s.stage != sample_stage):
		sample_stage = -1
	if sample_stage >= 0 and now - sample_started < FARM_SAMPLE_SECONDS:
		return false
	if sample_stage >= 0:
		var rate:= (int(game.earned_combat_gold) - sample_gold) * 60.0 / maxf(1.0, now - sample_started)
		farm_rates[sample_stage] = rate
		farm_sample_ends[sample_stage] = now
		note("farm_sample", "Этап %d · %d золота/мин" % [sample_stage + 1, roundi(rate)],
			"Считаю награды за бои без продаж и расходов.", {"gold_per_minute": rate, "sample_seconds": now - sample_started})
	var best: int = candidates.front()
	for zone: int in candidates:
		if not farm_rates.has(zone) or now - float(farm_sample_ends[zone]) >= 600.0:
			best = zone
			break
		if farm_rates[zone] > farm_rates.get(best, -1.0):
			best = zone
	if best != game.s.stage and not game.travel_to(best):
		return false
	game.s.farmLock = true
	owns_farm_lock = true
	sample_stage = best
	sample_started = now
	sample_gold = game.earned_combat_gold
	note("farm", "Фарм золота · этап %d" % (best + 1), "Выбираю следующий замер или этап с лучшим измеренным доходом.")
	return true

func manage_route(now: float) -> bool:
	if game.s.abyss:
		if not game.s.abyssActive and game.set_difficulty(true):
			next_abyss = now + 1200.0
			note("abyss_exit", "Выход из Бездны", "После поражения отряд 20 минут готовится в Хардкоре.")
			return true
		return false
	if game.s.rest > 0.0:
		return false
	if not game.s.hardcore and game.s.hardcoreUnlocked and game.profile_access_level() >= 8 and game.set_difficulty(true):
		note("difficulty", "Переход на Хардкор", "Обычная кампания завершена и достигнут уровень профиля 8.")
		return true
	if game.s.cleared[9]:
		if game.s.hardcore and not game.s.hell and game.set_difficulty(true, true):
			note("difficulty", "Переход в Ад", "Хардкор пройден. Начинаю следующую кампанию.")
			return true
		if game.s.hardcore and game.profile_access_level() >= 12 and now >= next_abyss and game.enter_abyss():
			note("abyss", "Вход в Бездну", "Хардкор пройден. Проверяю текущий состав на цепочке боссов.")
			return true
		if game.s.stage != 8 and game.travel_to(8):
			note("farm", "Фарм перед следующей целью", "Кампания завершена. Собираю опыт и экипировку на этапе 9.")
			return true
		return false
	if int(game.s.total) < recover_until_total:
		return false
	recover_until_total = -1
	if farm_pending:
		farm_pending = false
		var farm_zone:= recovery_zone()
		var farm_here: bool = farm_zone == game.s.stage
		if farm_here or game.travel_to(farm_zone):
			game.s.farmLock = true
			var quota: int = game.route_goal(farm_zone, game.s.hardcore)
			recover_until_total = int(game.s.total) + quota
			note("farm", "Подготовка на этапе %d" % (farm_zone + 1), "После поражения фармлю один круг и учитываю добычу и события.",
				{"drop_chance": game.equipment_drop_chance(false, farm_zone), "event": game.s.worldEventKind if game.s.worldEventZone == farm_zone else -1})
			return true
	if game.s.stage < game.s.frontier and (game.s.frontier < 9 or game.s.seals > 0) and game.travel_to(game.s.frontier):
		note("travel", "Попытка этапа %d" % (game.s.stage + 1), "Выбран последний открытый этап.")
		return true
	if game.s.farmLock:
		game.s.farmLock = false
		note("route", "Возобновлён поход", "После подготовки продолжаю зачистку и вызов босса.")
		return true
	if game.can_summon() and game.summon():
		note("boss", "Призван Пустой король", "Израсходована одна печать.")
		return true
	return false

func recovery_zone() -> int:
	var safest:= int(game.s.stage)
	var best:= safest
	var best_score:= - INF
	for zone in range(maxi(0, safest - 2), safest + 1):
		var odds: float = game.equipment_drop_chance(false, zone)
		var power: float = game.item_power_scale(zone, 1)
		var benefit: float = odds * sqrt(power) * game.event_multiplier(2, zone, 1.5)
		benefit *= game.event_multiplier(0, zone, 1.75)
		if benefit > best_score:
			best = zone
			best_score = benefit
	return best

func ensure_frontline() -> bool:
	var tanks: Array = TANKS.filter( func(h): return game.available(h))
	if not tanks.is_empty():
		if game.s.partySlots[0] in tanks:
			return false
		var chosen: int = NEW_TEAM[0] if prefer_new and game.available(NEW_TEAM[0]) else best_hero(TANKS, [])
		if chosen >= 0 and game.assign_party(0, chosen):
			note("party", "Танк · " + C.SHORT[chosen], "Танк защищает переднюю линию.")
			return true
		return false
	if game.hero_choices() > 0:
		for hero: int in ([NEW_TEAM[0]] + TANKS if prefer_new else TANKS):
			if game.recruit_hero(hero):
				note("recruit", "Открыт танк · " + C.SHORT[hero], "Приоритет передней линии.")
				return true
	elif game.party_capacity() == C.PARTY_LIMIT:
		var price: int = game.legacy_price("slots", 0)
		if price >= 0 and game.s.gold >= price and game.buy_legacy("slots", 0):
			note("legacy", "Выбор танка", "Открываю дополнительного героя для защиты отряда.")
			return true
	return false

func adapt_to_boss() -> bool:
	if party_locked or mode != MODE_CAMPAIGN or not manual_route.is_empty() or game.s.abyss or game.s.done:
		return false
	var report: Dictionary = game.boss_report
	if report.is_empty() or game.s.lossBoss != report.key or game.s.enemy != null or game.s.attempt or game.profile_access_level() < 3:
		return false
	var stage: int = game.s.retryZone if game.s.retryZone >= 0 else game.s.stage
	if game.boss_key(stage) != report.key or game.s.partySlots != report.party:
		return false
	if boss_trials.get("key",-1) != report.key or boss_trials.get("count",0) > report.count:
		boss_trials = {"key":report.key,"count":0,"seen":[],"best":1.1,"team":[]}
	if boss_trials.count == report.count: return false
	boss_trials.count = report.count
	var team: Array = report.party
	boss_trials.seen.append(team.duplicate())
	if report.remaining < boss_trials.best:
		boss_trials.best = report.remaining
		boss_trials.team = team.duplicate()
	if report.count < game.BOSS_LOSS_LIMIT or team.has(-1): return false
	var death: Dictionary = report.first
	var first := C.HERO_IDS.find(death.get("hero",""))
	var reason := "У босса осталось %d%% HP." % roundi(100*report.remaining)
	if first >= 0:
		reason += " Первым пал %s · %s." % [C.SHORT[first],death.attack]
	var base: Array = boss_trials.team.duplicate()
	var pool := DAMAGE.duplicate()
	pool.append(C.Expansion.SERAPH)
	var choices := []
	# Keep the best attempt as the baseline, changing one role at a time.
	if not base.any(func(h): return h in pool):
		choices.append([2,pool,"Добавляю бойца урона."])
	if first == base[0] and (report.duration < 35 or death.get("heavy",false)):
		choices.append([0,TANKS,"Меняю танка после пробоя первой линии."])
	if report.duration < 35 or first in base.slice(1):
		choices.append([1,SUPPORT,"Проверяю другую поддержку."])
		if report.duration < 25: choices.append([2,SUPPORT,"Пробую вторую поддержку."])
	choices.append_array([[2,pool,"Усиливаю урон."],[1,SUPPORT,"Меняю поддержку."],[0,TANKS,"Проверяю другого танка."]])
	var wanted := base.duplicate()
	var plan := "Возвращаю лучший состав."
	for choice in choices:
		var eligible := []
		for h in choice[1]:
			if not game.available(h) or h in base: continue
			var candidate := base.duplicate()
			candidate[choice[0]] = h
			if candidate not in boss_trials.seen: eligible.append(h)
		if eligible.is_empty(): continue
		var selected: Array[int] = []
		selected.assign(base)
		wanted[choice[0]] = best_hero(eligible,selected)
		plan = choice[2]
		break
	if wanted == team:
		note("boss_analysis","Разбор поражения",reason+" Оставляю лучший состав.")
		return false
	trial.clear()
	trial_pending = false
	for slot in wanted.size():
		var old: int = game.s.partySlots[slot]
		if old != wanted[slot] and game.assign_party(slot,wanted[slot]):
			reassign_gear(old,wanted[slot])
			note("boss_trial","%s → %s" % [C.SHORT[old],C.SHORT[wanted[slot]]],reason+" "+plan)
	last_party_change = game.s.activeTime
	boss_trials.chosen = wanted
	return true

func manage_party() -> bool:
	if party_locked:
		return false
	if game.hero_choices() > 0:
		var priorities: Array = RECRUIT_ORDER
		if not TANKS.any( func(h): return game.available(h)):
			priorities = TANKS + RECRUIT_ORDER
		if game.party_capacity() == C.PARTY_LIMIT and TANKS.any( func(h): return game.available(h)):
			priorities = STRATEGY_RECRUITS[strategy] + RECRUIT_ORDER
		if prefer_new:
			priorities = NEW_TEAM + priorities
		for hero: int in priorities:
			if not game.available(hero) and game.recruit_hero(hero):
				note("recruit", "Открыт герой · " + C.SHORT[hero], "Расширяю выбор героев для текущей стратегии.", {"hero": C.HERO_IDS[hero]})
				if not game.active(hero):
					next_trial = minf(next_trial, float(game.s.activeTime))
				return true
	if trial_pending and mode == MODE_CAMPAIGN and game.hero_choices() == 0 and game.s.heroUnlocked.count(true) <= game.party_capacity() and game.s.heroUnlocked.count(false) > 0 and float(game.s.activeTime) >= recruit_deadline:
		var price: int = game.legacy_price("slots", 0)
		if price >= 0 and price <= game.s.gold and buy_legacy_rank("slots", 0):
			recruit_deadline = float(game.s.activeTime) + 120.0
			return true
	var wanted: Array[int] = []
	var roles: Array = [TANKS, SUPPORT, SUPPORT if strategy == 3 else DAMAGE]
	if strategy == 2 and mode == MODE_GOLD:
		roles = [TANKS, DAMAGE, DAMAGE]
	var now:= float(game.s.activeTime)
	var complete: bool = game.s.partySlots.slice(0, game.party_capacity()).all( func(h): return game.available(h))
	if complete and (game.s.retryZone >= 0 or game.s.farmLock or int(game.s.total) < recover_until_total):
		return false
	if mode == MODE_CAMPAIGN and not game.s.abyss and game.boss_key(game.s.stage) == game.s.lossBoss and game.s.lossBoss == boss_trials.get("key",-2) and game.s.partySlots == boss_trials.get("chosen",[]):
		return false
	var missing_priority := false
	if prefer_new:
		for slot in range(game.party_capacity()):
			if game.available(NEW_TEAM[slot]) and game.s.partySlots[slot] != NEW_TEAM[slot]:
				missing_priority = true
	if complete and not missing_priority and now - last_party_change < PARTY_CHANGE_COOLDOWN and trial.is_empty():
		return false
	if prefer_new and not trial.is_empty() and game.available(NEW_TEAM[trial.slot]):
		trial.clear()
	update_trial(roles)
	for position in range(game.party_capacity()):
		var reserved: int = trial.get("hero", -1)
		var excluded:= wanted.duplicate()
		if reserved >= 0 and position != trial.slot:
			excluded.append(reserved)
		if prefer_new:
			for later in range(position+1,game.party_capacity()):
				if game.available(NEW_TEAM[later]):
					excluded.append(NEW_TEAM[later])
		var pool: Array = roles[position].duplicate()
		if reserved < 0 or position != trial.slot:
			for candidate in range(C.HERO_IDS.size()):
				if game.available(candidate) and candidate not in excluded and synergy_candidate_bonus(candidate, wanted) > 0.0:
					if candidate not in pool:
						pool.append(candidate)
		var hero:= reserved if reserved >= 0 and position == trial.slot else best_hero(pool, excluded)
		if prefer_new and game.available(NEW_TEAM[position]):
			hero = NEW_TEAM[position]
		elif hero < 0:
			hero = best_hero(pool,wanted)
		if hero < 0:
			break
		wanted.append(hero)
		var previous: int = game.s.partySlots[position]
		if previous != hero and game.assign_party(position, hero):
			last_party_change = now
			note("party", "Линия %d · %s" % [position + 1, C.SHORT[hero]],
				"Даём резервисту время набрать уровни и показать себя в бою." if hero == reserved else "Подбираю героев по роли, характеристикам и стратегии.",
				{"hero": C.HERO_IDS[hero], "slot": position + 1})
			if previous >= 0 and not game.active(previous):
				reassign_gear(previous, hero)
			return true
	return false

func update_trial(roles: Array) -> void :
	var now:= float(game.s.activeTime)
	if not trial.is_empty():
		var defeats:= int(game.s.friend_records.wipes) - int(trial.wipes)
		if now < float(trial.until) and defeats < 2:
			return
		var wins:= maxi(0, int(game.s.total) - int(trial.wins))
		var minutes:= maxf(1.0, (now - float(trial.started)) / 60.0)
		var pace:= wins / minutes
		var promising:= defeats == 0 and wins >= 3 and pace >= float(trial.old_pace) * 0.82
		trial_performance[trial.hero] = 1.33 if promising else (0.86 if defeats >= 2 else 1.0)
		note("trial_result", "Испытание · " + C.SHORT[trial.hero],
			"Темп сохранён: кандидат получает приоритет." if promising else "Пока нет устойчивого результата: возвращаюсь к обычной оценке состава.",
			{"hero": C.HERO_IDS[trial.hero], "seconds": now - trial.started, "levels": game.hero_level(trial.hero) - trial.level,
			"wins": wins, "wipes": defeats, "wins_per_minute": pace, "previous_wins_per_minute": trial.old_pace})
		trial.clear()
		next_trial = now + 1200.0
	if not trial_pending or mode != MODE_CAMPAIGN or game.s.abyss or game.party_capacity() < 3 or now < next_trial:
		return
	var hero:= -1
	var position:= -1
	var priority:= - INF
	for slot in range(3):
		if prefer_new and game.available(NEW_TEAM[slot]):
			continue
		var candidates: Array = roles[slot] if slot < 2 else DAMAGE + SUPPORT
		if slot == 0:
			candidates = TANKS
		for candidate: int in candidates:
			if not game.available(candidate) or game.active(candidate) or (prefer_new and candidate in NEW_TEAM):
				continue
			var potential:= 20.0 - float(trial_counts.get(candidate, 0)) * 5.0 + (0.8 if slot > 0 else 0.0)
			if candidate in roles[slot]:
				potential += 1.4
			if potential > priority:
				hero = candidate
				position = slot
				priority = potential
	if hero < 0:
		return
	trial_counts[hero] = int(trial_counts.get(hero, 0)) + 1
	trial_pending = false
	var old_pace:= maxi(0, int(game.s.total) - baseline_wins) * 60.0 / maxf(60.0, now - last_strategy)
	trial = {"hero": hero, "slot": position, "until": now + 240.0, "started": now, "level": game.hero_level(hero),
		"wins": game.s.total, "wipes": game.s.friend_records.wipes, "old_pace": old_pace}
	note("trial", "Пробуем героя · " + C.SHORT[hero], "Подходит по роли. Низкий уровень не исключает пробу в бою.",
		{"hero": C.HERO_IDS[hero], "slot": position + 1, "level": trial.level, "duration": 240})

func best_hero(role: Array, selected: Array[int]) -> int:
	var best:= -1
	var best_score:= - INF
	var preferred_available:= role.any( func(hero): return game.available(hero) and hero not in selected)
	for hero in range(C.HERO_IDS.size()):
		if not game.available(hero) or hero in selected or (preferred_available and hero not in role):
			continue
		var stats: Dictionary = game.stats(hero)
		var effective_hp:= float(stats.health) * (1.0 + float(stats.armor) / 120.0) * (1.0 + float(stats.get("dr", 0.0)) + float(stats.dodge))
		var dps:= float(stats.damage) * float(stats.speed) * (1.0 + float(stats.crit) * 0.65)
		var old_slot:= 1.3 if game.active(hero) else 1.0
		var score:= (effective_hp / 35.0 + dps * 0.35) if hero in TANKS else (dps + effective_hp / 180.0)
		if hero in SUPPORT:
			score = dps * 0.75 + effective_hp / 120.0
			if hero == C.PRIEST:
				score *= 1.65
		score *= old_slot * float(trial_performance.get(hero, 1.0)) * (1.0 + synergy_candidate_bonus(hero, selected))
		if score > best_score:
			best = hero
			best_score = score
	return best

func reassign_gear(source: int, target: int) -> void :
	var slots:= []
	for slot in range(C.EQUIPMENT_SLOTS):
		if game.transfer_upgrade(source, target, slot):
			slots.append(slot)
	if not slots.is_empty():
		note("transfer", "%s → %s · экипировка" % [C.SHORT[source], C.SHORT[target]],
			"Передаю совместимые улучшения из резерва активному герою.", {"from": C.HERO_IDS[source], "to": C.HERO_IDS[target], "slots": slots})

func synergy_candidate_bonus(hero: int, selected: Array) -> float:
	var best := 0.0
	for synergy: Dictionary in C.SYNERGIES:
		if not C.has_role(hero, str(synergy.role)):
			continue
		var count := 0
		for other: int in selected:
			if C.has_role(other, str(synergy.role)):
				count += 1
		if count == 1:
			best = maxf(best, .14)
	return best

func relic_score(id: int) -> float:
	var boss: bool = (game.s.enemy != null and game.s.enemy.b) or game.s.attempt
	if game.s.stage < 9 and game.s.kills >= game.route_goal(game.s.stage, game.s.hardcore):
		boss = true
	var dangerous: bool = game.s.hardcore or game.s.hell or game.s.abyss
	var wounded := false
	for hero: int in game.living_party():
		var ratio: float = game.s[game.hp_key(hero)] / maxf(1.0, game.stats(hero).health)
		if ratio < .78:
			wounded = true
			break
	match id:
		0: return 6.0 + (3.0 if dangerous else 0.0) + (2.0 if wounded else 0.0)
		1: return 5.0 + (4.0 if boss else 0.0)
		2: return 5.0 + (4.0 if wounded else 0.0)
		3: return 6.0 + (3.0 if not boss or mode == MODE_GOLD else 0.0)
		4: return 5.0 + (5.0 if dangerous else 0.0) + (2.0 if int(game.s.friend_records.wipes) > 0 else 0.0)
		5: return 4.0 + (4.0 if game.s.abyss or (game.s.enemy != null and game.s.enemy.magic) else 0.0)
	return 0.0

func manage_relics() -> bool:
	var candidates := []
	for id in range(C.RELICS.size()):
		if game.relic_unlocked(id):
			candidates.append(id)
	candidates.sort_custom(func(a, b): return relic_score(a) > relic_score(b))
	var wanted := [-1, -1]
	for slot in range(mini(2, candidates.size())):
		wanted[slot] = candidates[slot]
	if game.s.relicSlots == wanted:
		return false
	var now := float(game.s.activeTime)
	if game.s.relicSlots.count(-1) < 2 and now - last_relic_change < 600.0:
		return false
	var old_score := 0.0
	var new_score := 0.0
	for id in game.s.relicSlots:
		if id >= 0 and game.relic_unlocked(id):
			old_score += relic_score(id)
	for id in wanted:
		if id >= 0:
			new_score += relic_score(id)
	if old_score > 0.0 and new_score < old_score * 1.12:
		return false
	if game.set_relic_loadout(wanted):
		last_relic_change = now
		note("relics", "Реликвии отряда обновлены", "Подбираю два уникальных артефакта под сложность, здоровье отряда и ближайшего босса.",
			{"slots": wanted.duplicate(), "relics": wanted.filter(func(id): return id >= 0).map(func(id): return C.RELICS[id].id)})
		return true
	return false

func equip_upgrades() -> bool:
	if game.s.bag.is_empty():
		return false
	var old_items:= equipped_ids()
	game.auto_equip(true)
	var new_items:= equipped_ids().filter( func(id): return id not in old_items)
	if new_items.is_empty():
		return false
	note("equipment", "Обновлено снаряжение · %d" % new_items.size(), "Распределяю вещи из сумки, когда они сильнее надетых.", {"items": new_items})
	return true

func equipped_ids() -> Array:
	var ids:= []
	for hero: int in game.s.partySlots:
		if game.available(hero):
			for item in game.gear(hero):
				if item != null:
					ids.append(item.id)
	return ids

func manage_talents(_safe: bool) -> bool:

	respec_pending = false
	return spend_talents(12)

func spend_talents(limit: int, only_hero:= -1) -> bool:
	var purchases:= []
	for _rank in range(limit):
		var best:= best_talent(int(game.s.gold), only_hero)
		if best.x < 0 or not game.buy_talent(best.x, best.y):
			break
		purchases.append({"hero": C.HERO_IDS[best.x], "talent": C.talent(best.x, best.y)[0],
			"rank": game.rank(best.x, best.y), "spent": game.talent_price(best.x, best.y)})
	if purchases.is_empty():
		return false
	note("talent", "Улучшено талантов · %d" % purchases.size(),
		"Сразу распределяю доступные очки под роль героя и стратегию.", {"purchases": purchases})
	return true

func best_talent(budget: int, only_hero: int) -> Vector2i:
	var best:= Vector2i(-1, -1)
	var best_score:= 0.0
	for hero: int in game.s.partySlots:
		if not game.available(hero) or (only_hero >= 0 and hero != only_hero):
			continue
		for index in range(C.TALENT_COUNT):
			var cost: int = game.talent_price(hero, index)
			if cost > budget or not game.can_rank(hero, index):
				continue
			var branch: String = C.talent(hero, index)[2] if index < C.BASE_TALENT_COUNT else C.UPPER_TALENTS[hero][index - C.BASE_TALENT_COUNT][1]
			var defense:= branch in ["armor", "health", "res", "dodge"]
			var prefers_defense:= hero in TANKS or strategy == 1
			var clears_faster:= branch in ["damage", "magic", "speed", "crit"]
			var score:= 2.4 if (defense and prefers_defense) or (clears_faster and not prefers_defense) else 1.1
			if hero in SUPPORT and (branch == "health" or branch == "speed"):
				score += 1.8
			if (hero == C.KNIGHT and index == 1 and strategy != 2) or (hero == C.PRIEST and index == 0):
				score += 2.0
			score /= pow(1.0 + float(cost) / 1200.0, 0.38) * (1.0 + 0.12 * game.rank(hero, index))
			if score > best_score:
				best_score = score
				best = Vector2i(hero, index)
	return best

func reset_talents(hero: int, reason: String) -> bool:
	if not game.available(hero) or game.spent_talent_points(hero) < 5:
		return false
	var now:= float(game.s.activeTime)
	if now - float(respecced.get(hero, -900.0)) < 900.0:
		return false
	var refund: int = game.talent_refund(hero)
	if not game.respec(hero):
		return false
	respecced[hero] = now
	note("respec", "Пересобраны таланты · " + C.SHORT[hero], reason, {"hero": C.HERO_IDS[hero], "refunded_gold": refund})
	return true

func gold_after_talents() -> int:
	if game.profile_access_level() < 2:
		return int(game.s.gold)
	var reserve:= -1
	for hero: int in game.s.partySlots:
		if not game.active(hero) or game.points(hero) == 0:
			continue
		for index in range(C.TALENT_COUNT):
			if game.can_rank(hero, index):
				var cost: int = game.talent_price(hero, index)
				reserve = cost if reserve < 0 else mini(reserve, cost)
	return maxi(0, int(game.s.gold) - maxi(0, reserve))

func upgrade_legacy() -> bool:
	var order:= ["slots", "xp", "gold", "luck", "bag", "travel"] if game.party_capacity() < C.PARTY_LIMIT else ["gold", "xp", "luck", "travel", "slots", "bag"]
	if game.used() >= game.capacity() - 3:
		order.push_front("bag")
	var branch:= ""
	var tier:= -1
	var best:= 0.0
	var gold:= gold_after_talents()
	for index in range(order.size()):
		var key: String = order[index]
		for level in range(5):
			var price: int = game.legacy_price(key, level)
			if price < 0 or price > gold:
				continue
			var score:= (6.0 - index) / (1.0 + float(price) / maxf(400.0, float(game.s.gold) * 0.25))
			if score > best:
				best = score
				branch = key
				tier = level
	return tier >= 0 and buy_legacy_rank(branch, tier)

func buy_legacy_rank(branch: String, tier: int) -> bool:
	if game.legacy_price(branch, tier) > gold_after_talents():
		return false
	if game.buy_legacy(branch, tier):
		note("legacy", "Наследие · " + C.LEGACY[branch][0], "Сравниваю цену ранга с пользой для найма, дохода, опыта и сумки.", {"branch": branch, "tier": tier + 1, "rank": game.legacy_rank(branch, tier)})
		return true
	return false

func manage_bag(now:= 0.0) -> bool:
	var crowded: bool = game.used() >= game.capacity() - 4
	if not crowded and now - last_cleanup < 35.0:
		return false
	last_cleanup = now
	var reserve:= {}
	for item: Dictionary in game.s.bag:
		for hero in range(C.HERO_IDS.size()):
			if game.active(hero) or not game.compatible(item, hero):
				continue
			if not game.available(hero) and int(item.slot) >= C.WEAPON_SLOTS:
				continue
			var worn: Variant = game.gear(hero)[item.slot]
			var group:= "%s:%d" % [item.get("owner", "shared"), item.slot]
			if (worn == null or item.power > worn.power) and ( not reserve.has(group) or reserve[group].power < item.power):
				reserve[group] = item
	var keep:= reserve.values().map( func(item): return item.id)
	var sale:= []
	var salvage:= []
	var fragments: Array = game.s.fragments.duplicate()
	var zone: int = game.workshop_zone()
	var useful_epic:= false
	if game.profile_access_level() >= 4:
		var epic_power: Vector2i = game.item_power_bounds(zone, 2)
		useful_epic = gear_target(epic_power.x).x >= 0
	for item: Dictionary in game.s.bag:
		if game.item_pinned(item) or int(item.q) >= 3 or item.id in keep or is_active_upgrade(item):
			continue
		var quality:= int(item.q)
		var goal: int = game.FRAGMENTS_TO_CRAFT[quality]
		if quality == 2:
			goal = goal * 2 if useful_epic else 0
		if mode != MODE_GOLD and game.profile_access_level() >= 4 and fragments[quality] < goal and salvage.size() < 6:
			salvage.append(item.id)
			fragments[quality] += game.FRAGMENTS_FROM_ITEM[quality]
		elif quality < 2 or crowded or (quality == 2 and not useful_epic):
			sale.append(item.id)
	if not salvage.is_empty():
		var quote: Dictionary = game.salvage_quote(salvage)
		if quote.gold <= gold_after_talents() * 0.25 and game.salvage_equipment(quote):
			note("salvage", "Разобрано вещей · %d" % salvage.size(), "Собираю недостающие осколки из лишних вещей.", {"items": salvage, "spent": quote.gold, "fragments": quote.fragments})
			return true
	sale.append_array(salvage.filter( func(id): return game.bag_item_by_id(id).q < 2))
	if not sale.is_empty():
		sale = sale.slice(0, 8)
		var before:= int(game.s.gold)
		var sold: int = game.sell_bag(sale)
		if sold > 0:
			note("sell", "Продано вещей · %d" % sold, "Избыточное снаряжение не улучшает отряд и пока не нужно для рецепта.", {"items": sale, "earned": int(game.s.gold) - before})
			return true
	return false

func is_active_upgrade(item: Dictionary) -> bool:
	for hero: int in game.s.partySlots:
		if game.active(hero) and game.compatible(item, hero):
			var equipped: Variant = game.gear(hero)[item.slot]
			if equipped == null or item.power > equipped.power:
				return true
	return false

func buy_seal() -> bool:
	var final_ready: bool = game.s.stage == 9 or (game.s.stage == 8 and game.s.frontier == 9 and not game.s.cleared[9])
	if final_ready and game.profile_access_level() >= 5 and not game.s.abyss and not game.s.done and game.s.seals == 0 and not game.s.attempt:
		var price: int = game.workshop_price("seal")
		if price <= gold_after_talents() and game.market_buy_supply("seal", 0, price):
			note("shop", "Куплена печать призыва", "Для финального босса нужна печать.", {"spent": price})
			return true
	return false

func manage_workshop(now: float) -> bool:
	if game.profile_access_level() < 5 or now - last_market < 90.0:
		return false
	var zone: int = game.workshop_zone()
	if game.profile_access_level() >= 6 and order_upgrade(now, zone, "craft"):
		return true
	return order_upgrade(now, zone, "gear")

func order_upgrade(now: float, zone: int, kind: String) -> bool:
	var crafting:= kind == "craft"
	var spendable:= float(gold_after_talents())
	for quality in range(3, -1, -1):
		if crafting and game.s.fragments[quality] < game.FRAGMENTS_TO_CRAFT[quality]:
			continue
		var bound: Vector2i = game.item_power_bounds(zone, quality)
		var target:= gear_target(bound.x)
		if target.x < 0:
			continue
		var price: int = game.workshop_price(kind, quality)
		var catalyst: int = game.workshop_price("catalyst", quality) if crafting and game.s.catalysts[quality] == 0 else 0
		var budget:= spendable * (0.06 if mode == MODE_GOLD else 0.2)
		if crafting:
			budget = spendable * 0.18 if mode == MODE_GOLD else spendable - maxi(180, roundi((price + catalyst) * 0.1))
		if price + catalyst > budget:
			continue
		if catalyst > 0:
			if game.used() >= game.capacity() or not game.market_buy_supply("catalyst", quality, catalyst):
				continue
			note("shop", "Куплен катализатор · " + C.RARITY[quality], "Осколков хватает, а рецепт гарантирует прирост силы выбранной ячейки.", {"spent": catalyst, "quality": quality})
		var item: Dictionary = game.workshop_equipment(kind, target.x, target.y, quality, price, zone)
		if not item.is_empty():
			last_market = now
			note(kind, "Снаряжение · " + item.name, "Даже минимальная сила новой вещи выше силы снаряжения в выбранной ячейке.",
				{"item": item.id, "hero": C.HERO_IDS[target.x], "slot": target.y, "spent": price})
			return true
		if catalyst > 0:
			last_market = now
			return true
	return false

func gear_target(minimum_power: int) -> Vector2i:
	var best:= Vector2i(-1, -1)
	var highest_gain:= 0.0
	for hero: int in game.s.partySlots:
		if not game.active(hero):
			continue
		for slot in range(C.EQUIPMENT_SLOTS):
			var item: Variant = game.gear(hero)[slot]
			var power:= 0 if item == null else int(item.power)
			var gain:= float(minimum_power - power)
			if slot == 0:
				gain *= 1.4
			elif hero in TANKS and slot in [1, 2, 3]:
				gain *= 1.2
			if gain > highest_gain:
				highest_gain = gain
				best = Vector2i(hero, slot)
	return best
