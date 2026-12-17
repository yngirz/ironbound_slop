extends RefCounted

const N = preload("res://scripts/expansion_catalog.gd")
const Rig = preload("res://scripts/expansion_rig.gd")

# Global provisional mechanics, kept together for playtest tuning.
const SUPPORT := [39,40,41,45,54,55,56, 57, 60, 61, 62, 63]
const MARK_LIMIT := 5
const LINK_SHARE := .30
const GUIDE_HASTE := 1.18
const GUIDE_HEALING := 1.20
const BONE_LIMIT := 100.0
const POLLEN_LIMIT := 8

var trio=preload("res://scripts/trio.gd").new()
var jobs: Array[Dictionary] = []
var hero_effects := {}
var enemy_effects := {}
var link: Array[int] = []
var link_until := 0.0
var guardian_until := 0.0
var guardian_pulse := 0.0
var blessing_until := 0.0
var life_saved := false
var echo := 0.0
var mana := 55.0
var rage := 0.0
var pain := 0.0
var iron_buffer := 0.0
var bones := 28.0
var fracture := 0.0
var iron_until := 0.0
var decoy := {}
var madness := 0
var throne := 0.0
var throne_until := 0.0
var pulse := 0.0

func ready(g, hero: int, slot: int) -> bool:
	if hero == N.SERAPH: return g.seraph.ready(g,slot)
	if hero>=19:return trio.ready(g,hero,slot)
	match hero:
		N.WITCH:
			return slot != 0 or g.s.enemies.size() >= 2 or g.s.enemy.b
		N.GUIDE:
			match slot:
				0: return g.living_party().size() > 1 and g.s.time >= link_until
				1: return g.s.time >= guardian_until
				2: return g.living_party().size() > 1 and (g.lowest_living_hp_ratio() < .9 or g.s.enemy.b)
		N.ARCHIVIST:
			if slot == 1:
				return cursed_targets(g).size() > 0
			if slot == 2:
				return mana >= 35 and cursed_targets(g).any(func(target): return _seal_count(int(foe(target).get("seals",0))) > 1 or target.b)
		N.EXECUTIONER:
			return (g.s[g.hp_key(hero)] < g.stats(hero).health*.86 or g.s.enemy.b) if slot == 0 else (rage >= (20 if slot == 1 else 45))
		N.HARLEQUIN:
			return slot != 0 or decoy.is_empty()
		N.QUEEN:
			return bones >= [18,20,45][slot]
		N.MOTH:
			if slot == 2:
				var stacks := 0
				for ally: int in g.living_party():
					stacks += int(friend(ally).get("pollen",0))
				return stacks >= 5 and g.lowest_living_hp_ratio() < .92
			return g.lowest_living_hp_ratio() < (.98 if slot == 0 else .78)
	return true

func friend(who: int) -> Dictionary:
	if not hero_effects.has(who):
		hero_effects[who] = {}
	return hero_effects[who]

func foe(target: Dictionary) -> Dictionary:
	var id := int(target.ordinal)
	if not enemy_effects.has(id):
		enemy_effects[id] = {}
	return enemy_effects[id]

func alive(g, hero: int) -> bool:
	return g.active(hero) and g.s[g.hp_key(hero)] > 0.0

func cast(g, hero: int, slot: int) -> bool:
	var target: Dictionary = g.hero_target(hero)
	var targets: Array = g.s.enemies.duplicate()
	var base: float = g.stats(hero).damage
	var rank: int = g.rank(hero,[3,5,7][slot])
	var power := base*(1.0+.12*rank)
	var time: float = g.s.time
	if hero == N.SERAPH:
		g.seraph.start(g,slot,power if slot == 0 else base)
		return false
	g.new_action_fx(hero,hero*3+slot,g.enemy_x(target),.95)
	if hero>=19:
		queue(g,hero,slot,targets,Rig.CONTACT_TIMES[hero*3+slot-36],power)
		return false
	var ally: int = g.lowest_living_hero()
	if ally < 0:
		ally = hero
	match hero:
		N.WITCH:
			match slot:
				0:
					for hit in range(3):
						queue(g,hero,slot,targets,.34+hit*.33,power*.43)
				1: queue(g,hero,slot,[target],.55,power*2.35)
				2: queue(g,hero,slot,targets,.76,power*2.65)
		N.GUIDE:
			match slot:
				0:
					var partner := hero
					var score := -INF
					for candidate: int in g.living_party():
						if candidate == ally:
							continue
						var rating: float = (2.0 if g.C.has_role(candidate,"tank") else 0.0)+g.s[g.hp_key(candidate)]/g.stats(candidate).health
						if rating > score:
							partner = candidate
							score = rating
					link.assign([ally,partner])
					link_until = time+8.0+rank*.5
					effect(g,hero,slot,g.hero_x(ally),.8,"impact",ally)
				1:
					guardian_until = time+8.0+rank*.5
					guardian_pulse = time+.35
					effect(g,hero,slot,g.hero_x(ally),1.0,"impact",ally)
				2: queue(g,hero,slot,[],.52,0.0)
		N.ARCHIVIST:
			match slot:
				0: queue(g,hero,slot,targets,.40,power*.36)
				1: queue(g,hero,slot,cursed_targets(g),.48,power*1.14)
				2:
					mana -= 35
					for seal in range(3):
						queue(g,hero,slot,cursed_targets(g),.50+seal*.27,power*(1.03+seal*.19),seal)
		N.EXECUTIONER:
			match slot:
				0:
					iron_until = time+4.4+rank*.28
					effect(g,hero,slot,g.hero_x(hero),.72,"impact",hero)
				1:
					queue(g,hero,slot,targets,.47,power*(1.67+rage*.017))
					rage = maxf(0.0,rage-24)
				2:
					queue(g,hero,slot,targets,.64,power*(1.9+rage*.026),0,pain)
					rage = 0.0
					pain = 0.0
		N.HARLEQUIN:
			match slot:
				0:
					decoy = {"until":time+3.1+rank*.25,"x":g.enemy_x(target)-20.0,"power":power}
					effect(g,hero,slot,decoy.x,.8)
				1:
					for index in range(mini(6,targets.size()*3)):
						queue(g,hero,slot,[targets[index%targets.size()]],.27+index*.055,power*.43,index%3)
				2:
					for hit in range(3):
						queue(g,hero,slot,targets,.24+hit*.23,power*.72,hit)
		N.QUEEN:
			bones -= [18,20,45][slot]
			match slot:
				0:
					queue(g,hero,slot,targets.slice(0,3),.40,power*1.35)
				1: queue(g,hero,slot,targets.slice(0,3),.40,power)
				2:
					throne = g.stats(hero).health*(.60+rank*.055)
					throne_until = time+9.0
					effect(g,hero,slot,g.hero_x(hero)-12,.9)
		N.MOTH:
			match slot:
				0:
					for who: int in g.living_party():
						add_pollen(who,3+rank/2)
					effect(g,hero,slot,g.hero_x(hero),.8,"impact",hero)
				1:
					friend(ally).cocoon = time+4.8+.28*rank
					add_pollen(ally,4)
					effect(g,hero,slot,g.hero_x(ally),.9,"impact",ally)
				2: queue(g,hero,slot,[],.67,0.0)
	return false

func queue(g, hero: int, slot: int, targets: Array, delay: float, power: float, style := 0, stored := 0.0) -> void:
	var position: float = g.hero_x(hero) if targets.is_empty() else g.enemy_x(targets[0])
	if hero == N.HARLEQUIN and slot == 1 and not targets.is_empty():
		delay += shot(g,hero,targets[0],delay,style)
	elif slot != 2 or style == 0:
		effect(g,hero,slot,position,delay+.32,"charge",hero if targets.is_empty() else -1)
	jobs.append({"hero":hero,"slot":slot,"targets":targets,"at":g.s.time+delay,"power":power,"style":style,"stored":stored,"encounter":g.encounter_serial})

func effect(g, hero: int, slot: int, x: float, duration: float, phase := "impact", follow := -1) -> void:
	g.present({"kind":"expansion_fx","follow":follow,"hero":hero,"slot":slot,"x":x,"duration":duration,"phase":phase})

func auto_attack(g, hero: int, target: Dictionary, power: float) -> bool:
	var chained: bool = hero == N.GOLD and trio.curse > g.s.time
	var targets := [target]
	if chained:
		targets = g.s.enemies.filter(func(enemy): return enemy.hp > 0)
		# Shuffle a snapshot, never the formation used for targeting.
		for i in range(targets.size()-1,0,-1):
			var other: int = g.rng.randi_range(0,i)
			var tmp = targets[i]
			targets[i] = targets[other]
			targets[other] = tmp
	for i in targets.size():
		var victim: Dictionary = targets[i]
		var delay := .20*float(g.new_action.get(hero,{}).get("duration",.72))/.72
		var arc := 0.0
		if chained:
			delay += i*.045
			arc = (10.0+12.0*i) * g.rng.randf_range(.85,1.15)
		if hero in Rig.SHOT_HEROES:
			delay += shot(g,hero,victim,delay,0,arc)
		jobs.append({"hero":hero,"slot":-1,"targets":[victim],"at":g.s.time+delay,"power":power,"style":0,"stored":0.0,"encounter":g.encounter_serial})
	return false

func shot(g, hero: int, target: Dictionary, delay: float, style: int, arc := 0.0) -> float:
	var origin := Rig.muzzle(hero,g.hero_x(hero))
	var contact := Vector2(g.enemy_x(target),70.0 if target.b else 77.0)
	var travel := Rig.flight(hero,origin,contact)
	if arc > 0:
		arc *= clampf(origin.distance_to(contact)/65.0,.15,1.0)
		travel += arc*.0018
	g.present({"kind":"expansion_shot","arc":arc,"hero":hero,"origin":origin,"contact":contact,
		"enemy":target,"windup":delay,"duration":travel,"style":style})
	return travel

func land_auto_attack(g, hero: int, target: Dictionary, power: float) -> bool:
	var state := foe(target)
	if hero == N.EXECUTIONER:
		power *= 1.0+rage*.006
	elif hero == N.HARLEQUIN:
		if state.get("trick",0.0) > g.s.time and g.rng.randf() < .24:
			power *= 1.7
		if madness >= 3:
			power *= 1.85
			madness -= 3
	elif hero == N.ARCHIVIST:
		seal_target(g,target,1)
		mana = minf(100.0,mana+5.0)
	elif hero == N.MOTH:
		var ally: int = g.lowest_living_hero()
		if ally >= 0:
			add_pollen(ally,1)
	if hero == N.SERAPH:
		g.seraph.eyes = mini(8,g.seraph.eyes+1)
		power *= 1.0+.06*g.seraph.eyes
	else:
		if hero>=19:power=trio.basic(g,hero,target,power)
		effect(g,hero,-1,g.enemy_x(target),.40)
	var dead: bool = g.hit_target(target,power,"magic" in g.C.HERO_ROLE_TAGS[hero],false,hero,0.0)
	if not dead and hero == N.WITCH:
		dead = add_marks(g,target,1)
	return g.finish_hits([target]) if dead else false

func cursed_targets(g) -> Array:
	return g.s.enemies.filter(func(e): return foe(e).get("seals",0) > 0 and foe(e).get("seal_until",0.0) > g.s.time)

func seal_target(g, target: Dictionary, bit: int) -> void:
	var state := foe(target)
	state.seals = (int(state.get("seals",0)) if state.get("seal_until",0.0) > g.s.time else 0) | (1 << bit)
	state.seal_until = g.s.time+12.0

func add_marks(g, target: Dictionary, count: int) -> bool:
	var state := foe(target)
	state.marks = int(state.get("marks",0))+count
	if state.marks < MARK_LIMIT:
		return false
	state.marks -= MARK_LIMIT
	effect(g,N.WITCH,1,g.enemy_x(target),.58)
	if not target.b:
		state.root = g.s.time+.65
	return g.hit_target(target,g.stats(N.WITCH).damage*(1.38+.10*g.rank(N.WITCH,6)),true,false,N.WITCH,0.0)

func add_pollen(hero: int, count: int) -> void:
	var state := friend(hero)
	state.pollen = mini(POLLEN_LIMIT,int(state.get("pollen",0))+count)

func shield_hero(g, hero: int, source: int, amount: float, copy_to_link := true) -> void:
	var state := friend(hero)
	var previous: float = state.get("shield",0.0) if state.get("shield_until",0.0) > g.s.time else 0.0
	state.shield = minf(g.stats(hero).health*.33,previous+amount)
	state.shield_until = g.s.time+6.0
	state.owner = source
	effect(g,source,1,g.hero_x(hero),.55,"blessing",hero)
	if copy_to_link and link_until > g.s.time and hero in link and alive(g,N.GUIDE):
		var other := link[1] if hero == link[0] else link[0]
		if alive(g,other):
			shield_hero(g,other,source,amount*.22,false)

func tick(g, delta: float) -> bool:
	var time: float = g.s.time
	if trio.tick(g):return true
	if not alive(g,N.GUIDE):
		link.clear()
		guardian_until = 0.0
		blessing_until = 0.0
	if not alive(g,N.QUEEN):
		throne = 0.0
	if not alive(g,N.HARLEQUIN):
		decoy.clear()
	if not decoy.is_empty() and time >= decoy.until:
		pop_decoy(g)
	if throne > 0.0 and time >= throne_until:
		throne = 0.0
		throne_burst(g)
	var due := jobs.filter(func(job): return job.at <= time)
	jobs = jobs.filter(func(job): return job.at > time and job.encounter == g.encounter_serial)
	for job: Dictionary in due:
		if job.encounter == g.encounter_serial and alive(g,job.hero) and resolve(g,job):
			return true
	if guardian_until > time and guardian_pulse <= time:
		guardian_pulse = time+2.0
		var ally: int = g.lowest_living_hero()
		if ally >= 0:
			shield_hero(g,ally,N.GUIDE,g.stats(N.GUIDE).health*(.075+.008*g.rank(N.GUIDE,5)))
	pulse += delta
	if pulse < 1.0:
		return false
	pulse -= 1.0
	if alive(g,N.ARCHIVIST):
		mana = minf(100.0,mana+3.0)
	if alive(g,N.QUEEN):
		bones = minf(BONE_LIMIT,bones+2.5)
	var fallen := []
	for target: Dictionary in g.s.enemies:
		var state := foe(target)
		var rot: bool = state.get("seal_until",0.0) > time and (int(state.get("seals",0)) & 1) != 0
		if rot and alive(g,N.ARCHIVIST) and g.hit_target(target,g.stats(N.ARCHIVIST).damage*(.31+.035*g.rank(N.ARCHIVIST,3)),true,false,N.ARCHIVIST,0.0):
			fallen.append(target)
		elif state.get("card_bleed",0.0) > time and alive(g,N.HARLEQUIN) and g.hit_target(target,g.stats(N.HARLEQUIN).damage*.24,false,true,N.HARLEQUIN,0.0):
			fallen.append(target)
	for hero in hero_effects.keys():
		var ally_state := friend(hero)
		if alive(g,N.MOTH) and alive(g,hero) and ally_state.get("pollen",0) > 0:
			var stacks := int(ally_state.pollen)
			ally_state.pollen = stacks-1
			heal_pollen(g,hero,(.010+.003*stacks)*(1+.08*g.rank(N.MOTH,3)))
	return g.finish_hits(fallen) if not fallen.is_empty() else false

func heal_pollen(g, hero: int, fraction: float) -> void:
	var maximum: float = g.stats(hero).health
	var before: float = g.s[g.hp_key(hero)]
	g.credit_heal(hero,maximum*fraction,maximum,N.MOTH)
	if g.s[g.hp_key(hero)] > before:
		var state := friend(hero)
		state.protection = int(state.get("protection",0))+1
		if state.protection >= maxi(2,4-g.rank(N.MOTH,6)/2):
			state.protection = 0
			shield_hero(g,hero,N.MOTH,maximum*.09)

func resolve(g, job: Dictionary) -> bool:
	var hero: int = job.hero
	var slot: int = job.slot
	if g.chained(hero) and not (hero==N.QUEEN and slot==2):return false
	if hero>=19 and slot>=0:return trio.cast(g,hero,slot,job.power)
	if slot == -1:
		var target: Dictionary = job.targets[0]
		return land_auto_attack(g,hero,target,job.power) if target in g.s.enemies and target.hp > 0 else false
	if hero == N.GUIDE:
		blessing_until = g.s.time+7.0+.45*g.rank(hero,7)
		life_saved = false
		for ally: int in g.living_party():
			effect(g,hero,slot,g.hero_x(ally),.7,"impact",ally)
		return false
	if hero == N.MOTH:
		for ally: int in g.living_party():
			var state := friend(ally)
			var pollen := int(state.get("pollen",0))
			state.pollen = 0
			if pollen > 0:
				heal_pollen(g,ally,pollen*(.027+.003*g.rank(hero,7)))
			state.erase("wound")
			effect(g,hero,slot,g.hero_x(ally),.8,"impact",ally)
		return false
	if hero == N.EXECUTIONER and slot == 2:
		var maximum: float = g.stats(hero).health
		g.credit_heal(hero,minf(maximum*.38,job.stored*.44),maximum,hero)
	var fallen := []
	var targets: Array = job.targets.filter(func(target): return target in g.s.enemies and target.hp > 0.0)
	if hero == N.QUEEN and slot == 0 and not targets.is_empty():
		var ally: int = g.lowest_living_hero()
		if ally >= 0:
			shield_hero(g,ally,hero,g.stats(hero).health*.06*targets.size())
	for target: Dictionary in targets:
		var state := foe(target)
		var power: float = job.power
		match hero:
			N.WITCH:
				if slot == 1:
					if target.b:
						power *= 1.37
					else:
						state.root = g.s.time+1.6
			N.ARCHIVIST:
				if slot == 0:
					seal_target(g,target,0)
				elif slot == 1:
					seal_target(g,target,2)
					mana = minf(100.0,mana+6.0)
				else:
					var bit: int = job.style
					if (int(state.get("seals",0)) & (1 << bit)) == 0 or state.get("seal_until",0.0) < g.s.time:
						continue
					power *= 1.0+.13*_seal_count(int(state.seals))
					state.seals = int(state.seals) & ~(1 << bit)
					if g.rng.randf() < .32+.05*g.rank(hero,6):
						var neighbor := nearest_other(g,target)
						if not neighbor.is_empty():
							seal_target(g,neighbor,bit)
			N.HARLEQUIN:
				if slot == 1:
					state.trick = g.s.time+5.0
					match job.style:
						0: state.card_bleed = g.s.time+4.0
						1:
							if not target.b:
								target.stun = maxf(target.stun,.75)
						2: state.exposed = g.s.time+4.5
				elif slot == 2:
					state.trick = g.s.time+3.0
			N.QUEEN:
				if slot == 1:
					if target.b:
						state.slow = g.s.time+3.2
					else:
						state.root = g.s.time+1.55
		if hero == N.ARCHIVIST and targets.size() > 1:
			if target == targets[0]:
				var middle: float = (g.enemy_x(targets[0])+g.enemy_x(targets[-1]))*.5
				effect(g,hero,slot,middle,.72)
		else:
			effect(g,hero,slot,g.enemy_x(target),.48 if slot != 2 else .65)
		var magic := hero in [N.WITCH,N.ARCHIVIST,N.QUEEN] or (hero == N.HARLEQUIN and slot == 0)
		var dead: bool = g.hit_target(target,power,magic,false,hero,0.0)
		if not dead and hero == N.WITCH:
			var count := (2 if slot > 0 else 1)+int(targets.size() >= 3)+int(targets.size() >= 2 and g.rank(hero,6) >= 3)
			dead = add_marks(g,target,count)
		if dead:
			fallen.append(target)
	return g.finish_hits(fallen) if not fallen.is_empty() else false

func _seal_count(bits: int) -> int:
	return int((bits & 1) != 0)+int((bits & 2) != 0)+int((bits & 4) != 0)

func nearest_other(g, source: Dictionary) -> Dictionary:
	var nearest := {}
	var distance := INF
	for target: Dictionary in g.s.enemies:
		var gap: float = absf(g.enemy_x(target)-g.enemy_x(source))
		if target != source and target.hp > 0.0 and gap < distance:
			nearest = target
			distance = gap
	return nearest

func pop_decoy(g) -> void:
	var at: float = decoy.x
	var targets: Array = g.s.enemies.filter(func(target): return absf(g.enemy_x(target)-at) < 44.0)
	effect(g,N.HARLEQUIN,0,at,.62)
	jobs.append({"hero":N.HARLEQUIN,"slot":0,"targets":targets,"at":g.s.time+.08,"power":decoy.power*1.38,"style":0,"stored":0.0,"encounter":g.encounter_serial})
	decoy.clear()

func divert(g, attacker: Dictionary) -> bool:
	if decoy.is_empty() or attacker.b or not alive(g,N.HARLEQUIN) or absf(g.enemy_x(attacker)-float(decoy.x)) > g.enemy_range(attacker)+12.0:
		return false
	madness = mini(6,madness+1)
	foe(attacker).trick = g.s.time+5.0
	attacker.aimX = decoy.x
	attacker.pose = .42
	pop_decoy(g)
	return true

func throne_burst(g) -> void:
	if not g.s.enemies.is_empty() and alive(g,N.QUEEN):
		queue(g,N.QUEEN,2,g.s.enemies.duplicate(),.12,g.stats(N.QUEEN).damage*1.42)

func incoming(g, hero: int, amount: float, maximum: float) -> float:
	var time: float = g.s.time
	var state: Dictionary = hero_effects.get(hero,{})
	if hero!=21 and trio.curse>time:amount*=1.35
	if state.get("cocoon",0.0) > time:
		amount *= .67
	if hero == N.EXECUTIONER:
		if g.s[g.hp_key(hero)] < .32*maximum:
			amount *= .83-.015*g.rank(hero,6)
		if iron_until > time:
			amount *= .51
		var braced := minf(iron_buffer,amount*.14)
		iron_buffer -= braced
		amount -= braced
	if throne > 0.0 and throne_until > time and alive(g,N.QUEEN):
		var absorbed := minf(throne,amount*.42)
		throne -= absorbed
		amount -= absorbed
		bone_absorbed(g,hero,absorbed)
		if throne <= 0.0:
			throne_burst(g)
	if state.get("shield_until",0.0) > time and state.get("shield",0.0) > 0.0:
		var absorbed := minf(amount,state.shield)
		amount -= absorbed
		state.shield -= absorbed
		if state.shield<=0:
			state.broken=true
			trio.collect(g,1)
		g.fight_reports.add(g.C.HERO_IDS[hero],"shield_absorbed",absorbed)
	return amount

func bone_absorbed(g, hero: int, amount: float) -> void:
	g.fight_reports.add(g.C.HERO_IDS[hero],"shield_absorbed",amount)
	fracture += amount
	var maximum: float = g.stats(N.QUEEN).health
	var threshold: float = maximum*(.22-.012*g.rank(N.QUEEN,6))
	if fracture >= threshold:
		fracture -= threshold
		var nearest := -1
		var distance := INF
		for ally: int in g.living_party():
			var gap: float = absf(g.hero_x(ally)-g.hero_x(N.QUEEN))
			if ally != N.QUEEN and gap < distance:
				distance = gap
				nearest = ally
		if nearest >= 0:
			shield_hero(g,nearest,N.QUEEN,maximum*.11)

func took_damage(g, hero: int, loss: float, maximum: float) -> void:
	if loss <= 0.0:
		return
	if hero == N.EXECUTIONER:
		rage = minf(100.0,rage+loss/maximum*(125.0+10*g.rank(hero,6)))
		pain = minf(maximum,pain+loss)
		iron_buffer = minf(maximum*.15,iron_buffer+loss*.10)
	elif hero == N.QUEEN:
		bones = minf(BONE_LIMIT,bones+loss/maximum*(104.0+9*g.rank(hero,6)))

func save_life(g, hero: int) -> bool:
	if life_saved or blessing_until <= g.s.time or not alive(g,N.GUIDE) and hero != N.GUIDE:
		return false
	life_saved = true
	effect(g,N.GUIDE,2,g.hero_x(hero),.72,"impact",hero)
	return true

func share_heal(g, hero: int, effective: float, healer: int) -> void:
	if effective <= 0.0 or link_until <= g.s.time or hero not in link or not alive(g,N.GUIDE):
		return
	var other := link[1] if hero == link[0] else link[0]
	if not alive(g,other):
		return
	var maximum: float = g.stats(N.GUIDE).health
	echo += effective
	g.credit_heal(other,effective*LINK_SHARE,g.stats(other).health,healer,false)
	if echo >= maximum*.20:
		echo -= maximum*.20
		var ally: int = g.lowest_living_hero()
		if ally >= 0:
			shield_hero(g,ally,N.GUIDE,maximum*(.12+.012*g.rank(N.GUIDE,6)))

func armor_factor(target: Dictionary, time: float) -> float:
	var state: Dictionary = enemy_effects.get(int(target.ordinal),{})
	return .74 if state.get("seal_until",0.0) > time and (int(state.get("seals",0)) & 1) != 0 else 1.0

func vulnerability(target: Dictionary, time: float) -> float:
	if target.get("cross",0)>time:return 1.35
	if target.get("fragile",0)>time:return 1.3
	return 1.18 if enemy_effects.get(int(target.ordinal),{}).get("exposed",0.0) > time else 1.0

func rooted(target: Dictionary, time: float) -> bool:
	return not target.b and enemy_effects.get(int(target.ordinal),{}).get("root",0.0) > time

func enemy_speed(target: Dictionary, time: float) -> float:
	return .76 if enemy_effects.get(int(target.ordinal),{}).get("slow",0.0) > time else 1.0
