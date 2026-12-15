extends RefCounted
const N = preload("res://scripts/expansion_catalog.gd")
const A = N.MARTYR
const E = N.MAID
const G = N.GOLD
var cup := 0.0
var bond := 0.0
var stand := 0.0
var rescued := false
var debt := 0.0
var coins := 0
var lost := {}
var stolen := 0.0
const CHAIN_SPEED := 1.4
const CURSE_DURATION := 12.0
var curse := 0.0
var statue := 0.0
var vault := 0.0
var statue_x := 0.0
var model := 0
var boss := false
var ratio := 0.0
var last := false
var scrap := [0, 0, 0, 0]
var vacuum := 0.0
var caught := 0
var dirt := 0
var haste := 0.0
var copy := -1
var rebuild := 0.0
var shell := 0.0

var pending := []
var echo := false
var dot := 0.0

func reset_wave():
	bond = 0
	stand = 0
	rescued = false
	curse = 0
	statue = 0
	vacuum = 0
	copy = -1
	shell = 0
	last = false
	lost.clear()
	pending.clear()

func ready(g, h, k):
	match h*3+k:
		63: return curse <= g.s.time and g.living_party().size()>1
		57: return g.living_party().size()>1
		59: return cup >= 1 and stand == 0
		62: return total() >= 12
		65: return coins >= 6
	return true

func total()->int:
	return scrap[0]+scrap[1]+scrap[2]+scrap[3]

func collect(g, i):
	if total()<12 and g.expansion.alive(g, E):
		scrap[i] += 1
		g.expansion.effect(g, E, i, g.hero_x(E), .42, "collect", E)

func gain(g, count):
	if g.expansion.alive(g, G) and not is_copy(G):
		coins = mini(12, coins+count)

func hurt(g, h, loss, mx):
	if h == A:
		cup = minf(1, cup+loss/mx*(1.6+.12*g.rank(A, 6)))
	if h != G and not is_copy(h) and g.expansion.alive(g, G):
		var f = g.expansion.friend(h)
		var fraction = f.get("tribute", 0.0)+loss/mx
		gain(g, floori(fraction/.15))
		f.tribute = fmod(fraction, .15)

func death(g, h):
	if h == G: curse = 0
	if h==G:shatter(g)
	if is_copy(h):
		shell = -1
		return
	if h != E and copy<0 and g.expansion.alive(g, E):
		copy = h
		rebuild = g.s.time+4
	if h != G and not is_copy(G) and not lost.has(h) and g.expansion.alive(g, G):
		lost[h] = true
		gain(g, 5)
		if g.living_party().size() == 1 and not last:
			last = true
			for slot in [1, 2]:
				g.s.expansionCD[g.cooldown_slot(G*3+slot)] = 0

func is_copy(h):
	return shell>0 and copy == h

func dismiss(g):
	if is_copy(copy):
		g.s[g.hp_key(copy)] = 0
	shell = 0
	copy = -1

func modify(g, h, v):
	if is_copy(h):
		v.damage *= .60+.04*g.rank(E, 6)
		v.health *= .40
	if g.s.time<haste: v.speed *= 1.24
	if h == G:
		if curse>g.s.time:
			v.damage += stolen
			v.speed *= CHAIN_SPEED
			v.crit = minf(.95,v.crit+.20)
		v.damage *= 1+lost.size()*(.35+.03*g.rank(G, 6))
		v.speed *= 1+lost.size()*.2
		v.crit = minf(.95, v.crit+.15*lost.size())

func record(g, target, amount):
	if stand>0:
		debt -= amount
		if debt <= 0:
			stand = 0
			g.s.martyrHP = g.stats(A).health*.35
	if echo: return
	if statue>g.s.time: vault += amount*ratio
	if target.get("cross", 0)>g.s.time and g.s.enemies.size()>1:
		later(g, A, 4, .02, amount*.25/(g.s.enemies.size()-1), target.ordinal)

func later(g, h, k, wait, p, value = 0):
	pending.append([g.s.time+wait, h, k, p, value])

func basic(g, h, t, p):
	var f = g.expansion.friend(h)
	f.combo = f.get("combo", 0)+1
	if h == A and f.combo%3 == 0:
		t.brand = g.s.time+3
		t.heat = p*.36
		g.expansion.effect(g, A, 0, g.enemy_x(t), 2.9, "brand")
	if h == E and f.combo%4 == 0:
		for other in g.s.enemies:
			if other != t:
				g.expansion.shot(g, E, other, 0, 1)
				later(g, E, 5, .16, p*.8, other.ordinal)
	if h == G:
		t.crack = t.get("crack", 0)+1
		if t.crack >= 3:
			t.crack = 0
			g.expansion.effect(g, G, 1, g.enemy_x(t), .55)
			return p*2.35
	return p

func cast(g, h, k, p):
	var now = g.s.time
	var x = g.expansion
	var allies = g.living_party()
	var enemies = g.s.enemies
	if enemies.is_empty():return false
	var t = enemies[0]
	var amp = 1+.12*g.rank(h, [3, 5, 7][k])
	match h*3+k:
		57:
			bond = now+5+.3*g.rank(A, 3)
		58:
			for m in enemies:
				if m.atk>t.atk: t = m
			t.cross = now+3
			x.foe(t)["slow" if t.b else "root"] = now+3
			x.effect(g, A, 1, g.enemy_x(t), 3)
			return damage(g, h, [t], p*1.6)
		59:
			cup = 0
			for i in 7: later(g, A, 2, .4*i, p*1.45, i)
		60:
			vacuum = now+2
			caught = 0
			dirt = 0
			for a in allies:
				if x.friend(a).get("wound", 0)>now:
					x.friend(a).wound = 0
					dirt += 1
			later(g, E, 0, 2, p)
		61:
			for a in allies:
				var mx = g.stats(a).health
				var f = x.friend(a)
				if f.get("wound", 0)>now: f.wound = 0
				elif f.get("broken", false):
					x.shield_hero(g, a, E, mx*.20*amp)
					f.broken = false
				elif g.s[g.hp_key(a)]<mx: g.credit_heal(a, mx*.22*amp, mx, E)
				else:
					for j in range(a*3, a*3+3):
						var bank = g.cooldown_bank(j)
						var slot = g.cooldown_slot(j)
						bank[slot] = maxf(0, bank[slot]-3*amp)
				x.effect(g, E, 1, g.hero_x(a), 1, "tea", a)
		62:
			var all_four = not scrap.has(0)
			var mode = scrap.find(scrap.max())
			scrap.fill(0)
			var strength = .65 if all_four else 1.0
			if all_four or mode == 2:
				for m in enemies: m.fragile = now+6*strength*amp
			if all_four or mode == 3: haste = now+6*strength*amp
			for a in allies:
				var mx = g.stats(a).health
				if all_four or mode == 1: x.shield_hero(g, a, E, mx*.30*strength*amp)
				if all_four or mode == 3: g.credit_heal(a, mx*.33*strength*amp, mx, E)
			if all_four or mode == 0: return damage(g, E, enemies, p*6*strength)
		63:
			stolen = 0
			for a in allies:
				if a == G: continue
				var key = g.hp_key(a)
				var loss = minf(g.s[key]*.18, maxf(0, g.s[key]-1))
				g.s[key] -= loss
				hurt(g, a, loss, g.stats(a).health)
				stolen += g.stats(a).damage*amp
				if not is_copy(a):gain(g, 1)
				collect(g, 2)
				x.effect(g, G, 0, g.hero_x(a), 1, "chains", a)
			curse = now+CURSE_DURATION
			g.bind_allies()
		64:
			for m in enemies:
				if m.hp>t.hp: t = m
			statue_x = g.enemy_x(t)
			model = t.get("species",g.s.stage)
			boss = t.b
			statue = now+5
			ratio = (.4+.02*coins)*amp
			vault = 0
			later(g, G, 1, 5, 0)
		65:
			for i in coins:
				var victim=enemies[i%enemies.size()]
				g.present({"kind":"expansion_fx","hero":G,"slot":2,"x":g.enemy_x(victim),"duration":.16*i+.94,"phase":"blade","wait":.16*i,"ordinal":victim.ordinal,"lane":i%3})
				later(g,G,2,.16*i+.26,p*1.5,victim.ordinal)
			later(g, G, 3, .16*coins+.42, p*5, coins)
			coins = 0
	x.effect(g, h, k, g.hero_x(h), 1, "cast", h)
	return false

func damage(g, h, targets, p):
	var dead = []
	for m in targets:
		if m.hp>0 and g.hit_target(m, p, h != E, false, h, 0.0):dead.append(m)
	return not dead.is_empty() and g.finish_hits(dead)

func shatter(g):
	if statue<=0:return
	statue=0
	g.present({"kind":"expansion_fx","hero":G,"slot":1,"x":statue_x,"duration":.82,"phase":"shatter","boss":boss,"model":model})

func tick(g):
	var now = g.s.time
	var x = g.expansion
	var enemies = g.s.enemies
	if enemies.is_empty():return false
	if stand>0 and now >= stand:
		stand = 0
		g.apply_health_hit(A, g.s.martyrHP, 1, true, false, enemies[0], false)
	# Reuse the fallen slot so targeting, animations and the first skill stay native.
	if copy >= 0 and shell == 0 and x.alive(g, E) and now >= rebuild:
		if g.s[g.hp_key(copy)] <= 0:
			shell = 1
			g.s[g.hp_key(copy)] = g.stats(copy).health
			g.cooldown_bank(copy*3)[g.cooldown_slot(copy*3)] = 0
			x.effect(g, E, 3, g.hero_x(copy), 1, "rebuild", copy)
		else: shell = -1
	if now >= dot:
		dot = now+.65
		for m in enemies.duplicate():
			if m.get("brand", 0)>now and x.alive(g, A) and damage(g, A, [m], m.heat):return true
	for job in pending.duplicate():
		if job[0]>now: continue
		pending.erase(job)
		var h = job[1]
		if not x.alive(g, h) or enemies.is_empty():continue
		if g.chained(h) and job[2] != 4:continue
		var p = job[3]
		var i = job[4]
		var t = enemies[int(i)%enemies.size()]
		var targets = [t]
		match [h, job[2]]:
			[19, 2]:
				var mx = g.stats(A).health
				g.credit_heal(A, .04*mx, mx, A)
				if i == 6:
					targets = enemies
					for a in g.living_party():x.shield_hero(g, a, A, mx*.13)
			[19, 4]:
				targets = enemies.filter(func(m):return m.ordinal != i)
			[20, 0]:
				p *= 1.8+caught*.85+dirt*.75
				targets = enemies
				if dirt>0:
					for m in enemies: x.foe(m).exposed = now+4
			[20, 5]:
				targets = enemies.filter(func(m):return m.ordinal == i)
			[21, 1]:
				shatter(g)
				p = vault/enemies.size()
				targets = enemies
				vault = 0
			[21, 2]:
				for m in enemies:
					if m.ordinal==i:targets=[m]
			[21, 3]:
				targets = enemies
				if i == 12:
					g.s.aureliaHP = g.stats(G).health
					for m in enemies: m.fragile = now+5
		echo = job[2] == 4 or (h == G and job[2] == 1)
		if h!=G or job[2]==3:
			for m in targets: x.effect(g, h, job[2], g.enemy_x(m), .56)
		var ended = damage(g, h, targets, p)
		echo = false
		if ended: return true
	return false
