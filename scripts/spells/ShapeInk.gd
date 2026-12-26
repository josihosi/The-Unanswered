extends RefCounted
## Part-local masks and material seams. Coordinates are normalized within
## a validated joint. The result is transparent or one of four palette inks.
## These shapes have no access to spells, names, combat, files or RNG.
# Geometric contours do not opt into a material or override the base shape.
const OUTLINES := ["wave","curl","cross","frame"]
const PARTS := ["open_bars","courses","facets","lobes","segments","splayed","flared","crossbar","rimmed"]

static func _lobe(u: float, v: float) -> int:
	var best := 2.0
	var second := 2.0
	# Asymmetric overlapping cells, with a crease at each overlap.
	for c in [Vector2(-0.43,-0.28),Vector2(0.07,-0.52),Vector2(0.51,-0.12),
			Vector2(0.34,0.37),Vector2(-0.20,0.51),Vector2(-0.53,0.20),Vector2.ZERO]:
		var distance: float = (u-c.x)*(u-c.x)+(v-c.y)*(v-c.y)
		if distance<best:
			second = best
			best = distance
		elif distance<second: second = distance
	if best>0.197: return 0
	if second-best<0.038 and best>0.056: return 2
	if best<0.055 and v<0.28: return 4
	return 3 if best<0.147 else 2

static func _ribs(u: float,v: float) -> int:
	# Joined beads, progressively larger toward the front.
	var id := clampi(floori((u+1)*2.0),0,3)
	var x := (u+0.75-0.5*id)/0.318
	var y := (v+0.09*(id%2))/(0.64+0.082*id)
	if x*x+y*y>1.0: return 0
	if absf(x)>0.65: return 1
	if y< -0.24: return 4
	return 2+id%2

static func paint(key: String, u: float, v: float, fallback: int) -> int:
	if absf(u)>=1 or absf(v)>=1: return 0
	var x := absf(u)
	var y := absf(v)
	match key:
		"open_bars":
			var top := -0.96+0.23*x
			if v<top: return 0
			if v<top+0.18 or v>0.76: return 3 if v<0 else 2
			if x>0.84 or absf(x-0.32)<0.09: return fallback
			return 0
		"courses":
			# Stagger mortar lines and break the upper edge.
			var row := floori((v+1.0)*1.5)
			if row==0 and v< -0.63 and absf(u-0.54)<0.20: return 0
			if row==0 and v< -0.71 and absf(u+0.54)<0.20: return 0
			var dx := fposmod((u+1.0)*1.46+0.5*(row%2),1.0)
			var dy := fposmod((v+1.0)*1.5,1.0)
			if dx<0.13 or dy<0.18: return 1
			if dy<0.34: return 3
			return 2
		"facets":
			# Arched perimeter around individually colored diamond panes.
			var cut := -0.97+0.63*x*x
			if v<cut: return 0
			if x>0.9 or v>0.86 or v<cut+0.1: return 1
			var a := (u+v)*1.45+0.50
			var b := (u-v)*1.45+0.50
			if fposmod(a,1.0)<0.20 or fposmod(b,1.0)<0.20: return 1
			return 2+posmod(floori(a)+2*floori(b),3)
		"lobes": return _lobe(u,v)
		"segments": return _ribs(u,v)
		"splayed":
			# A fan of four unequal tines, with one lateral extension.
			if v> -0.08 and ((x<0.54 and v<0.68) or x<0.35): return fallback
			if u< -0.36 and u> -0.96 and absf(v-0.28-u*0.56)<0.22: return 3
			for i in 4:
				var tip := -0.98+0.12*absf(i-1.7)
				if v<tip or v>0.15: continue
				if absf(u-(i-1.5)*(0.27-0.18*v))<0.13: return 3 if v<tip+0.18 else fallback
			return 0
		"flared":
			var edge := 0.52+0.34*pow((v+0.42)/1.15,2)
			if v< -0.44: edge = 0.53*sqrt(maxf(0,1.0-pow((v+0.44)/0.56,2)))
			if v>0.56 and v<0.81: return 3
			if v>=0.81: return fallback if x<0.19 else 0
			if x>edge: return 0
			return 4 if absf(u+0.24)<0.10 and v<0.25 else fallback
		"crossbar":
			if x<0.13: return fallback
			if absf(v+0.27)<0.12: return 3
			if v> -0.32 and v<0.43 and x<0.41-0.22*v: return fallback
			return 0
		"rimmed":
			if x>0.88 and y>0.76: return 0
			if x>0.86 or y>0.75: return 3
			if absf(v+0.24)<0.09 or absf(x-0.57)<0.08: return 1
			return fallback
	return 0
