-- Spell descriptions from Wowhead's WoW Forever database, one per client locale.
-- Values are what the in-game tooltip shows (Forever tooltips are already accurate).
--
-- expect: per kind ("heal" / "damage"), the values as the tooltip formats them:
--   perCast "%.0f", perSecond "%.1f", ratio FormatRatio ("x1.8"). A kind left out must not appear.
-- castTime is in milliseconds (0 = instant), mana is the mana cost. An instant spell's per second
-- divides by the 1.5 sec global cooldown.

return {
	{
		name = "Heal (Rank 1) - single target direct heal",
		spellID = 2054,
		url = "https://www.wowhead.com/forever/spell=2054/heal",
		castTime = 3000,
		mana = 155,
		expect = { heal = { perCast = "280", perSecond = "93.3", ratio = "x1.8" } },
		locales = {
			enUS = "Heal your target for 260 to 300.",
			frFR = "Soigne la cible de 260 à 300 points de vie.",
			esES = "Cura tu objetivo en 260 al 300 p.",
			deDE = "Euer Ziel um 260 bis 300 Punkt(e) heilen.",
			ptBR = "Cura 260 para 300 pontos de vida do seu alvo.",
			ruRU = "Исцеление цели на 260 в 300 ед.",
			koKR = "대상의 생명력을 260 에서 300만큼 회복시킵니다.",
			zhCN = "治疗目标，恢复260至300点生命值。",
		},
	},
	{
		name = "Renew (Rank 1) - single target heal over time",
		spellID = 139,
		url = "https://www.wowhead.com/forever/spell=139/renew",
		castTime = 0,
		mana = 30,
		expect = { heal = { perCast = "45", perSecond = "3.0", ratio = "x1.5" } },
		locales = {
			enUS = "Heals the target of 45 damage over 15 sec.",
			frFR = "Rend 45 points de vie à la cible en 15 sec.",
			esES = "Cura el objetivo en 45 p. de daño durante 15 s.",
			deDE = "Heilt das Ziel 15 Sek. lang um 45 Schadenspunkt(e).",
			ptBR = "Cura 45 pontos de vida do alvo ao longo de 15 s.",
			ruRU = "Излечение цели на 45 ед. в течение 15 сек.",
			koKR = "15초에 걸쳐 대상의 생명력을 총 45만큼 회복시킵니다.",
			zhCN = "治疗目标，在15秒内恢复总计45点生命值。",
		},
	},
	{
		name = "Power Word: Shield (Rank 1) - single target absorb, counted as healing",
		spellID = 17,
		url = "https://www.wowhead.com/forever/spell=17/power-word-shield",
		castTime = 0,
		mana = 45,
		expect = { heal = { perCast = "48", perSecond = "32.0", ratio = "x1.1" } },
		locales = {
			enUS = "Draws on the soul of the party member to shield them, absorbing 48 damage.  Lasts 30 sec.  While the shield holds, spellcasting will not be interrupted by damage.  Once shielded, the target cannot be shielded again for 15 sec.",
			frFR = "Puise dans l\226\128\153\195\162me du membre du groupe pour le prot\195\169ger et absorbe 48\194\160points de d\195\169g\195\162ts. Dure 30 sec. Tant que le bouclier est actif, les sorts ne sont pas interrompus par les d\195\169g\195\162ts subis. Apr\195\168s usage, la cible ne peut plus profiter de cette protection pendant 15 sec.",
			esES = "Atrae el alma de un miembro del grupo para protegerlo y absorbe 48 p. de daño. Dura 30 s. Mientras el escudo esté activo, los lanzamientos de hechizos no se interrumpirán al recibir daño. Una vez que haya sido protegido, el objetivo no puede recibir protección de nuevo durante 15 s.",
			deDE = "Nutzt die Seelenkraft des Gruppenmitglieds zum Abschirmen und absorbiert dabei 48 Punkt(e) Schaden. Hält 30 Sek. lang an. Solange der Schild hält, wird das Zauberwirken durch erlittenen Schaden nicht unterbrochen. Nachdem das Ziel einmal abgeschirmt wurde, kann es 15 Sek. lang nicht wieder abgeschirmt werden.",
			ptBR = "Recorre à alma do integrante do grupo para protegê-lo, absorvendo 48 de dano. Dura 30 s. Enquanto o escudo estiver ativo, receber dano não interrompe o lançamento de feitiços. Ao ser protegido, o alvo não pode ser protegido novamente por 15 s.",
			ruRU = "Вытягивает частичку души участника группы и создает из нее щит, поглощающий 48 ед. урона. Время действия – 30 сек. Пока персонаж защищен, применение заклинаний не может быть прервано получением урона. Повторно применить щит можно только через 15 сек.",
			koKR = "파티원의 영적인 힘을 이용하여 즉시 보호막을 생성하여 48의 피해를 흡수합니다. 30초 동안 지속됩니다. 보호막이 지속되는 동안은 피해에 의해 주문 시전이 방해받지 않습니다. 한 번 보호막을 사용한 대상에겐 15초 동안 다시 보호막을 사용할 수 없습니다.",
			zhCN = "汲取一名队伍成员的灵魂力量，为其施加护盾，吸收48点伤害。持续30秒。护盾存在期间，其施法不会因受到伤害而被打断。受到护盾保护后，该目标在15秒内无法再次受到护盾保护。",
		},
	},
	{
		name = "Shadow Ward (Rank 1) - self absorb of one school, counted as healing",
		spellID = 6229,
		url = "https://www.wowhead.com/forever/spell=6229/shadow-ward",
		castTime = 0,
		mana = 135,
		expect = { heal = { perCast = "290", perSecond = "193.3", ratio = "x2.1" } },
		locales = {
			enUS = "Absorbs 290 shadow damage.  Lasts 30 sec.",
			frFR = "Absorbe 290\194\160points de d\195\169g\195\162ts d'Ombre. Dure 30 sec.",
			esES = "Amortigua 290 p. de daño de las Sombras. Dura 30 s.",
			deDE = "Absorbiert 290 Punkt(e) Schattenschaden. Hält 30 Sek. lang an.",
			ptBR = "Absorve 290 de dano de Sombra. Dura 30 s.",
			ruRU = "Поглощает 290 ед. урона от темной магии. Время действия – 30 сек.",
			koKR = "290의 암흑 피해를 흡수합니다. 30초 동안 지속됩니다.",
			zhCN = "吸收290点暗影伤害，持续30秒。",
		},
	},
	{
		-- Channeled, per tick with no number before the interval: "each second" is 1 sec.
		-- From Wowhead Classic (26 per tick; Forever shows 25). koKR and zhCN pages refused (403).
		name = "Arcane Missiles (Rank 1) - channeled damage, each second for 3 sec",
		spellID = 5143,
		url = "https://www.wowhead.com/classic/spell=5143/arcane-missiles",
		castTime = 0,
		mana = 85,
		expect = { damage = { perCast = "78", perSecond = "26.0", ratio = "x0.92" } },
		locales = {
			enUS = "Launches Arcane Missiles at the enemy, causing 26 Arcane damage each second for 3 sec.",
			frFR = "Lance des projectiles des arcanes sur l'ennemi et inflige 26 points de d\195\169g\195\162ts des Arcanes toutes les secondes pendant 3 sec.",
			esES = "Lanza misiles Arcanos contra el enemigo y le causa 26 p. de daño Arcano cada segundo durante 3 s.",
			deDE = "Schleudert arkane Geschosse auf den Feind und verursacht 3 Sek. lang pro Sekunde 26 Punkt(e) Arkanschaden.",
			ptBR = "Dispara Mísseis Arcanos contra o inimigo, causando 26 de dano Arcano a cada segundo por 3 s.",
			ruRU = "Атака противника чародейскими снарядами, наносящими 26 ед. урона от тайной магии раз в секунду в течение 3 сек.",
		},
	},
}
