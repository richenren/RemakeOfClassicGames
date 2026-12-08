extends RefCounted
## Registered names are design data, not playable implementations.
const ELEMENTS := ["metal","wood","water","fire","earth","thunder"]
const RECIPES := {
	"metal_wood":["青龙御剑","根系囚笼生出金刃，向内收割。"],
	"metal_water":["沧海剑域","水路载剑，沿流动路径连续切割。"],
	"metal_fire":["焚天剑狱","火焰熔铸赤金飞剑。"],
	"metal_earth":["镇岳剑碑","巨型石剑降临分裂，岩刃重斩。"],
	"metal_thunder":["天劫剑阵","剑作为独立雷极连接电流。"],
	"wood_water":["万木回春","灵雨催生古木，持续释放生机。"],
	"wood_fire":["焚林劫火","火势沿已生长的枝干逐级传播。"],
	"wood_earth":["神木镇岳","巨木根系撬动岩层，形成根岩壁垒。"],
	"wood_thunder":["雷木天罚","古木承雷，地下根系传播。"],
	"water_fire":["沧溟蒸灭","水火相冲，蒸汽高压爆轰。"],
	"water_earth":["山海倾覆","泥石洪流裹挟碎岩推撞。"],
	"water_thunder":["沧海雷劫","雷电沿自然流动水路传导。"],
	"fire_earth":["九幽炼狱","地裂后岩浆间歇喷发。"],
	"fire_thunder":["雷火天劫","雷电引爆敌人火种，连锁爆炸。"],
	"earth_thunder":["天崩地劫","天雷能量沿地下断层传播，依次震爆。"]
}

static func pair_id(a: String,b: String) -> String:
	var x:=ELEMENTS.find(a)
	var y:=ELEMENTS.find(b)
	if x<0 or y<0 or x==y:
		return ""
	return ELEMENTS[mini(x,y)]+"_"+ELEMENTS[maxi(x,y)]

static func definition(id: String) -> Dictionary:
	if not RECIPES.has(id):
		return {}
	return {"name":RECIPES[id][0],"detail":RECIPES[id][1],"color":Color("#e6c17b")}
