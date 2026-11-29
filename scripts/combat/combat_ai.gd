class_name CombatAI
extends RefCounted
## Deterministic, readable enemy decision-making. Kept separate from the engine
## so bosses can later receive scripted phase AIs without touching combat math.

const HEAL_THRESHOLD := 0.62


static func choose(engine: CombatEngine, actor_index: int) -> Dictionary:
	var actor: Combatant = engine.combatants[actor_index]
	var enemies := engine.living(1 - actor.team)
	var allies := engine.living(actor.team)
	if enemies.is_empty():
		return { "skill_id": "", "targets": [] }

	var best: Dictionary = { "skill_id": "", "targets": [], "score": -INF }
	var lowest_ally := _lowest_health(allies)
	var lowest_enemy := _lowest_health(enemies)
	var bond_id := engine.bond_for(actor)
	if engine.bond_ready(actor, bond_id):
		# Offensive bond is useful immediately; defensive bond waits for a wounded ally.
		if bond_id == "eternal_eclipse" or (lowest_ally != null and lowest_ally.hp_ratio() <= 0.75):
			return {"skill_id":bond_id,"targets":[],"score":2000.0}

	# Village Gerald is a restrained Titan, not a support-buff loop.
	# Prioritize the charged ultimate, otherwise use his authored flame strike.
	if actor.def_id == "gerald_boss" and actor.ultimate == "gerald_village_earthquake":
		var chosen := actor.ultimate if actor.ultimate_ready() and not actor.is_skill_on_cooldown(actor.ultimate) else "gerald_village_flame"
		if not actor.is_skill_on_cooldown(chosen):
			return {"skill_id": chosen, "targets": [lowest_enemy.combat_index], "score": 1000.0}

	if actor.def_id == "revienna_boss" and actor.ultimate == "ravienna_eclipse" and actor.ultimate_ready() and not actor.is_skill_on_cooldown(actor.ultimate):
		return {"skill_id": actor.ultimate, "targets": _indices_of(enemies), "score": 1000.0}

	# Cassien tests the party's resolve: alternate distinct strikes, then spend a full charge.
	# No turn counters are mutated by AI queries (intent previews call choose too).
	if actor.def_id == "cassien_boss" and actor.ultimate == "cassien_crimson_requiem":
		if actor.ultimate_ready() and not actor.is_skill_on_cooldown(actor.ultimate):
			return {"skill_id": actor.ultimate, "targets": [lowest_enemy.combat_index], "score": 1000.0}
		var rotation := ["cassien_sword_slash", "cassien_heavy_cleave", "cassien_crimson_crescent", "cassien_crimson_crescent"]
		for offset in range(rotation.size()):
			var chosen: String = rotation[(engine.round_number - 1 + offset) % rotation.size()]
			if chosen in actor.skills and not actor.is_skill_on_cooldown(chosen):
				return {"skill_id": chosen, "targets": [lowest_enemy.combat_index], "score": 1000.0}

	if actor.def_id == "fairy_spar" and engine.round_number == 2 and "spar_crystal_bind" in actor.skills and not actor.is_skill_on_cooldown("spar_crystal_bind") and lowest_enemy != null:
		return {"skill_id":"spar_crystal_bind","targets":[lowest_enemy.combat_index],"score":1000.0}

	var candidates: Array = actor.skills.duplicate()
	if actor.ultimate_ready() and not actor.ultimate.is_empty():
		candidates.append(actor.ultimate)

	for skill_id in candidates:
		var skill: SkillDef = ContentDB.get_skill(skill_id)
		if skill == null:
			continue
		if actor.is_skill_on_cooldown(skill.id):
			continue
		if skill.ultimate and not actor.ultimate_ready():
			continue
		var option := _evaluate(engine, actor, skill, enemies, allies, lowest_ally, lowest_enemy)
		if float(option.score) > float(best.score):
			best = option
	return best


static func _evaluate(
	engine: CombatEngine,
	actor: Combatant,
	skill: SkillDef,
	enemies: Array,
	allies: Array,
	lowest_ally: Combatant,
	lowest_enemy: Combatant
) -> Dictionary:
	var score := 0.0
	var targets: Array = []

	if skill.kind == "heal" or skill.kind == "shield":
		var missing := 1.0 - (lowest_ally.hp_ratio() if lowest_ally != null else 1.0)
		score = 40.0 + missing * 300.0
		if lowest_ally != null and lowest_ally.hp_ratio() < HEAL_THRESHOLD:
			score += 500.0
		if skill.target == "all_allies":
			for ally in allies:
				score += (1.0 - ally.hp_ratio()) * 60.0
			targets = _indices_of(allies)
		else:
			targets = [lowest_ally.combat_index] if lowest_ally != null else []
		if skill.ultimate:
			score += 200.0
	elif skill.kind == "buff":
		score = 60.0
		for status_data in skill.statuses:
			var status_id := str(status_data.get("id", ""))
			if actor.has_status(status_id):
				score -= 45.0
		if skill.target == "all_allies":
			targets = _indices_of(allies)
		else:
			targets = [actor.combat_index]
		if skill.ultimate:
			score += 200.0
	else:
		var target: Combatant = lowest_enemy
		if skill.target == "all_enemies":
			targets = _indices_of(enemies)
			for enemy in enemies:
				score += _damage_score(engine, actor, skill, enemy)
			score = score / maxf(1.0, float(enemies.size())) + float(enemies.size()) * 18.0
		else:
			if target != null:
				targets = [target.combat_index]
				score = _damage_score(engine, actor, skill, target)
		if skill.ultimate:
			score += 400.0

	return { "skill_id": skill.id, "targets": targets, "score": score }


static func _damage_score(engine: CombatEngine, actor: Combatant, skill: SkillDef, target: Combatant) -> float:
	if target == null:
		return 0.0
	var element := ElementTable.multiplier(skill.element, target.element)
	var scaling_value := CombatSkillResolver.effective_scaling_value(actor, skill.scaling_stat)
	var defense := engine.unit_defense(target)
	var estimate := skill.power * actor.skill_power_multiplier(skill.id) * (scaling_value / (scaling_value + defense)) * element
	estimate *= 1.0 + (1.0 - target.hp_ratio()) * 0.3
	# Prefer finishing blows.
	if estimate >= target.hp:
		estimate += 120.0
	return estimate


static func _lowest_health(units: Array) -> Combatant:
	var best: Combatant = null
	for unit in units:
		if best == null or unit.hp_ratio() < best.hp_ratio():
			best = unit
	return best


static func _indices_of(units: Array) -> Array:
	var result: Array = []
	for unit in units:
		result.append(unit.combat_index)
	return result
