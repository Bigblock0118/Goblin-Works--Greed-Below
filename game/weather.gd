class_name Weather
## The weather of the whole valley: mostly grey and dry, with spells of rain, thick mist and clear sky.
## It follows from one clock, which the host keeps and sends to guests, so everybody has the same.

enum Kind { FAIR, CLEAR, MIST, RAIN }

const SPELL := 210.0  # Seconds that one kind of weather lasts, the change into it included.
const TURN := 55.0  # Seconds that it takes to change.
const DRIES := 150.0  # Seconds until the ground is dry after rain.

## Seconds of weather since this world began.
static var clock := 0.0
## True while choose() keeps the weather as it is.
static var held := false


## For testing: brings the next "fair", "clear", "mist" or "rain" and keeps it. "" lets the weather go on
## by itself. Only on the host, because guests follow its clock.
static func choose(title: String) -> void:
	held = Kind.has(title.to_upper())
	if not held:
		return
	var spell := floori(clock / SPELL)
	while kind_of(spell) != Kind[title.to_upper()]:
		spell += 1
	clock = (spell + 0.9) * SPELL


static func go_on(delta: float) -> void:
	if not held:
		clock += delta


## It starts fair, and never rains twice running.
static func kind_of(spell: int) -> Kind:
	if spell < 2:
		return Kind.FAIR
	var kind := _drawn(spell)
	return Kind.FAIR if kind != Kind.FAIR and kind == _drawn(spell - 1) else kind


static func _drawn(spell: int) -> Kind:
	var luck := Wilds.chance(spell, 91)
	if luck < 0.24:
		return Kind.RAIN
	if luck < 0.42:
		return Kind.MIST
	return Kind.CLEAR if luck < 0.62 else Kind.FAIR


## How much there is of a kind of weather, from 0 to 1.
static func much(kind: Kind, when := clock) -> float:
	var spell := floori(when / SPELL)
	var turned := smoothstep(0.0, TURN, when - spell * SPELL)
	return lerpf(float(kind_of(spell - 1) == kind), float(kind_of(spell) == kind), turned)


## How soaked the ground is. It gets wet faster than it dries.
static func soaked(when := clock) -> float:
	var most := 0.0
	for i in 11:
		var ago := i * DRIES / 10.0
		most = maxf(most, much(Kind.RAIN, maxf(when - ago, 0.0)) * (1.0 - ago / DRIES))
	return most
