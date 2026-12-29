extends RefCounted
## Pure, authored campaign anchor layouts. Coordinates are local to the
## existing (640,390) arena center. All floor paths are decorative only;
## no obstacles, collision, spawn, timing, rewards, or hazard rules change.
## Keep canonical MapRules metadata intact; choose exactly once per run.
const COUNT:=3
const SALTS:={"cloister":0,"foundry":1,"observatory":2}
const VARIANTS:={
	"cloister":[
		{"layout_id":"cloister_1","layout_name":"Broken cloister","shrines":[Vector2(-360,-230),Vector2(350,-140),Vector2(-50,390)],"altars":[Vector2(0,-160),Vector2(-340,225),Vector2(310,220)],"secret":Vector2(-470,360),"layout_paths":[[Vector2(-600,0),Vector2(600,0)],[Vector2(0,-600),Vector2(0,600)],[Vector2(-330,-600),Vector2(-330,600)],[Vector2(330,-600),Vector2(330,600)],[Vector2(-330,-230),Vector2(-360,-230)],[Vector2(330,-140),Vector2(350,-140)],[Vector2(0,390),Vector2(-50,390)]]},
		{"layout_id":"cloister_2","layout_name":"Pilgrims' crossroads","shrines":[Vector2(-330,-310),Vector2(320,140),Vector2(-160,420)],"altars":[Vector2(0,-160),Vector2(260,-320),Vector2(-370,170)],"secret":Vector2(480,-170),"layout_paths":[[Vector2(-600,-440),Vector2(-330,-310),Vector2(0,-160),Vector2(260,-320),Vector2(600,-320)],[Vector2(-600,170),Vector2(-370,170),Vector2(0,0),Vector2(320,140),Vector2(600,140)],[Vector2(0,-160),Vector2(0,0),Vector2(-160,420),Vector2(-160,600)]]},
		{"layout_id":"cloister_3","layout_name":"Three apses","shrines":[Vector2(-430,140),Vector2(-70,-440),Vector2(430,-220)],"altars":[Vector2(0,-160),Vector2(330,250),Vector2(-150,400)],"secret":Vector2(465,460),"layout_paths":[[Vector2(-600,140),Vector2(-430,140),Vector2(-150,0),Vector2(-70,-440),Vector2(-70,-600)],[Vector2(0,-160),Vector2(-150,0),Vector2(330,250),Vector2(465,460),Vector2(465,600)],[Vector2(600,-220),Vector2(430,-220),Vector2(330,250),Vector2(-150,400),Vector2(-150,600)]]},
	],
	"foundry":[
		{"layout_id":"foundry_1","layout_name":"Cinder galleries","shrines":[Vector2(-415,70),Vector2(380,-275),Vector2(390,330)],"altars":[Vector2(0,-155),Vector2(-390,340),Vector2(60,-420)],"secret":Vector2(80,480),"layout_paths":[[Vector2(-610,70),Vector2(610,70)],[Vector2(-610,330),Vector2(610,330)],[Vector2(-610,-275),Vector2(610,-275)]]},
		{"layout_id":"foundry_2","layout_name":"Outer furnace halls","shrines":[Vector2(-430,-210),Vector2(65,330),Vector2(425,220)],"altars":[Vector2(0,-155),Vector2(-440,270),Vector2(60,-420)],"secret":Vector2(475,-420),"layout_paths":[[Vector2(-610,-210),Vector2(610,-210)],[Vector2(-610,220),Vector2(610,220)],[Vector2(-610,330),Vector2(610,330)]]},
		{"layout_id":"foundry_3","layout_name":"Twin ash galleries","shrines":[Vector2(-435,260),Vector2(0,-430),Vector2(430,-70)],"altars":[Vector2(0,-155),Vector2(435,340),Vector2(-435,-100)],"secret":Vector2(440,-430),"layout_paths":[[Vector2(-610,-70),Vector2(610,-70)],[Vector2(-610,260),Vector2(610,260)],[Vector2(-610,-430),Vector2(610,-430)]]},
	],
	"observatory":[
		{"layout_id":"observatory_1","layout_name":"Triangular heavens","shrines":[Vector2(-380,-235),Vector2(355,-200),Vector2(30,405)],"altars":[Vector2(0,-150),Vector2(340,100),Vector2(-440,260)],"secret":Vector2(415,390),"layout_paths":[[Vector2(-380,-235),Vector2(355,-200),Vector2(30,405),Vector2(-380,-235)]]},
		{"layout_id":"observatory_2","layout_name":"Sickle orbit","shrines":[Vector2(-455,-100),Vector2(60,-430),Vector2(400,250)],"altars":[Vector2(0,-150),Vector2(-350,320),Vector2(390,-330)],"secret":Vector2(-170,485),"layout_paths":[[Vector2(-455,-100),Vector2(60,-430),Vector2(400,250),Vector2(-455,-100)]]},
		{"layout_id":"observatory_3","layout_name":"Crown orbit","shrines":[Vector2(-360,390),Vector2(0,-465),Vector2(420,-100)],"altars":[Vector2(0,-150),Vector2(-435,-230),Vector2(240,340)],"secret":Vector2(480,420),"layout_paths":[[Vector2(-360,390),Vector2(0,-465),Vector2(420,-100),Vector2(-360,390)]]},
	],
}

## Independent arithmetic seed selection: no global or encounter RNG calls.
## Reduce the input before addition, even for signed extreme seeds.
static func variant_index(id:String,run_seed:int)->int:
	return posmod(posmod(run_seed,COUNT)+int(SALTS.get(id,0)),COUNT)

static func resolve(base:Dictionary,run_seed:int)->Dictionary:
	# Return an independent deep copy, even for an unknown future realm.
	var result:=base.duplicate(true)
	var id:String=String(base.get("id",""))
	if not VARIANTS.has(id):return result
	var chosen:Dictionary=VARIANTS[id][variant_index(id,run_seed)]
	for key in chosen:
		var value=chosen[key]
		result[key]=value.duplicate(true) if value is Array or value is Dictionary else value
	return result
