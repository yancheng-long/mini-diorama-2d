extends RefCounted
## A reveal profile is a filter over a light that actually reached a surface.
## Recognising an object does not change its interaction or transaction rules.
const RANK:=["","green","blue","purple","gold","red"]
const PALETTE:={
	"ambient":Color("edbd72"), "loot":Color("fff4dc"), "container":Color("e9b56c"),
	"device":Color("91d7d1"), "furniture":Color("c8b9a1")
}


static func accepts(profile:Dictionary,kind:String,tokens:Array,rarity:String) -> bool:
	if profile.is_empty() or kind not in profile.get("categories",[]): return false
	if kind=="loot" and not profile.get("reveal_loot",false): return false
	var minimum:int=RANK.find(profile.get("min_rarity",""))
	if minimum<0 or RANK.find(rarity)<minimum: return false
	var includes:Array=profile.get("include",[])
	var match_any:=includes.is_empty()
	for token in tokens:
		if token in profile.get("exclude",[]): return false
		if token in includes: match_any=true
	return match_any


static func weight(probe:LightingProbe,light:Dictionary,profile:Dictionary,where:Vector2,z:float) -> float:
	if light.is_empty() or profile.is_empty(): return 0.
	var rel:Vector2=where-light.pos
	if rel.length()>float(profile.get("range",light.radius)): return 0.
	var angle:=float(profile.get("angle",360.))
	if angle<360. and rel.normalized().dot(light.dir)<cos(deg_to_rad(angle)*.5): return 0.
	var incident:=probe.light_weight(light,where,z)
	if incident<=.001: return 0.
	return lerpf(.35,.93,smoothstep(.0,.58,incident))


static func update(state:Dictionary,profile:Dictionary,dt:float,energy:float,rarity:String) -> void:
	if energy>0.:
		state.hold=float(profile.get("hold",.15))
		state.fade=maxf(.001,float(profile.get("fade",.35)))
		state.power=move_toward(state.power,energy,dt/maxf(.001,float(profile.get("rise",.08))))
		state.peak=state.power
		state.tint=profile.get("outline_color",PALETTE.loot)
		if profile.get("outline_mode")=="quality" and WorldData.RARITY_DEFS.has(rarity):
			state.tint=WorldData.RARITY_DEFS[rarity].col
	elif state.power>0.:
		state.hold-=dt
		if state.hold<0.:
			state.power=state.peak*(1.-smoothstep(0.,state.fade,-state.hold))
