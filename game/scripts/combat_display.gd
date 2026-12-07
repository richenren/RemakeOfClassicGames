extends RefCounted
## UI denomination only: all displayed absolute HP and damage use a common
## 10x unit. Combat simulation, modifiers, fractional DoT and balance stay exact.
const SCALE := 10.0

static func amount(value: float) -> int:
	return roundi(maxf(0.0,value)*SCALE)

static func health(value: float) -> int:
	# A living actor never displays zero HP due to rounding.
	return maxi(1,ceili(value*SCALE-0.000001)) if value>0.0 else 0
