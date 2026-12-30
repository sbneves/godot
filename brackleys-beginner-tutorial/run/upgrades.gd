class_name Upgrades
extends RefCounted
## The upgrades of a run (Run.has(id)). What each one does is where it happens:
## the numbers in Run.improve_spell(), the rest in the script named here. The numbers of all of them are here.

const ALL := {
	embers = {name = "Brasa viva", text = "A explosão do fogo deixa chamas no chão por 2 segundos"},  # run/embers.gd
	twin_fire = {name = "Fogo duplo", text = "O disparo rápido solta dois projéteis"},  # spell_caster.gd
	short_fuse = {name = "Pavio curto", text = "As cargas enchem 30% mais rápido"},
	big_blast = {name = "Explosão maior", text = "Raio do fogo 30% maior"},
	second_wind = {name = "Segundo sopro", text = "Dois empurrões de vento no ar, em vez de um"},  # player.gd
	gale = {name = "Vendaval", text = "Vento 30% mais longo"},
	impact = {name = "Impacto", text = "Inimigo arremessado fere quem está perto de onde ele bate"},  # enemy.gd
	wildfire = {name = "Vento em chamas", text = "O vento espalha o fogo de um inimigo queimado aos vizinhos"},  # enemy.gd
	payback = {name = "Devolução", text = "Projétil rebatido causa o dobro de dano"},  # bone_shot.gd
	landing = {name = "Aterrissagem", text = "Cair de alto empurra os inimigos próximos"},  # player.gd
	heart = {name = "Coração extra", text = "Mais 20 de vida máxima"},  # player.gd
	harvest = {name = "Colheita", text = "A cada 10 inimigos, recupera 20 de vida"},  # run.gd
}

## About health: not in the tab Upgrades of the Developer menu.
const LIFE := ["heart", "harvest"]

const CHARGE_TIME := 0.7  # x the time of a full charge
const BLAST_RADIUS := 1.3
const WIND_LENGTH := 1.3
const AIR_PUSHES := 2
const TWIN_DELAY := 0.12  # seconds between the two shots
const PAYBACK := 2
const HEART_HEALTH := 20
const HARVEST_HEALTH := 20
const HARVEST_KILLS := 10
const FLAME_DAMAGE := 17  # of "embers" and "wildfire", the same as a quick shot
const EMBERS_TIME := 2.0
const EMBERS_PERIOD := 0.9  # each enemy is burned once in this time, whatever the number of flames
const IMPACT_DAMAGE := 34
const IMPACT_RADIUS := 44.0
const IMPACT_PUSH := Vector2(120.0, -140.0)
const BURN_TIME := 4.0
const BURN_RADIUS := 60.0
const LANDING_HEIGHT := 56.0  # px fallen: more than a quick hop on flat ground
const LANDING_REACH := 48.0
const LANDING_PUSH := Vector2(190.0, -150.0)


static func names(ids: Array) -> String:
	return ", ".join(ids.map(func(id: String): return ALL[id].name))
