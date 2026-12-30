extends RefCounted
## The only source of deity dialogue. Inputs are checked facts or closed codes.
const Ui := preload("res://scripts/ui/Ui.gd")
const Contract := preload("res://scripts/spells/SpellContract.gd")
const Draft := preload("res://scripts/spells/UpgradeDraft.gd")
const Options := preload("res://scripts/spells/SpellOptions.gd")

static func say(en: String, ru: String) -> String:
	return Ui.lang(en,ru)

static func speak(spell: Dictionary, run_seed: int, visit: int) -> String:
	var pool := [
		["I have heard you. Read the terms before you bind.","Я слышу тебя. Прочти условия перед клятвой."],
		["A little moonlight, for a moment of your time.","Немного лунного света в обмен на мгновение твоего времени."]]
	if spell.bounds.links>0: pool.append(["Even distance can be bound.","Даже расстояние можно связать."])
	if spell.bounds.actors>0: pool.append(["You need not walk alone.","Тебе не придётся идти в одиночку."])
	if spell.trigger=="invoke": pool.append(["The moment to strike is yours.","Ты выбираешь миг удара."])
	if spell.style.fit=="approximate":
		return say("Some of your wish lies beyond my reach. Consider this part.","Часть твоей мечты мне недоступна. Рассмотри то, что возможно.")
	var n := Contract.fingerprint([run_seed,visit,spell.mechanics]).left(7).hex_to_int()%pool.size()
	return say(pool[n][0],pool[n][1])

static func question(axis: String) -> String:
	match axis:
		"trigger": return say("Shall I act on my own, at your command or after you take damage?","Действовать самой, по твоему приказу или после ранения?")
		"target": return say("Which foe should your spell seek first?","Кого заклинанию искать первым?")
		"trade": return say("What must survive if I cannot grant every part?","Что важнее всего сохранить, если я не смогу дать тебе всё?")
		"appearance": return say("What shape should your magic take?","Какую форму придать твоей магии?")
		"timing": return say("What should set the next effect in motion?","Что должно вызвать следующий эффект?")
		"history": return say("Which part of your last cast should I echo?","Что повторить из твоего последнего заклинания?")
	return ""

# Optional, editable player replies. Only a second, explicit Send submits one.
static func suggestion(axis: String) -> String:
	match axis:
		"trigger": return say("Let me cast it myself with the spell key.","Я хочу сам запускать его клавишей заклинания.")
		"target": return say("Go for the closest enemy first.","Сначала целься в ближайшего врага.")
		"trade": return say("Keep how it works. Lower the damage first if you need to.","Сохрани саму идею. Если придётся, снизь сначала урон.")
		"appearance": return say("Keep the shape I described. Choose simple, bright details so I can see it.","Сохрани мою задумку и добавь яркие детали, чтобы мне было хорошо видно.")
		"timing": return say("After the first effect, wait a short moment so I can see what happens next.","Немного подожди после первого эффекта, чтобы я увидел, что будет дальше.")
		"history": return say("Repeat the path of my previous cast if possible.","Если возможно, повтори путь моего прошлого заклинания.")
	return ""

static func greeting() -> String:
	return say("I’m listening.\nWhat magic do you wish for?",
		"Я слушаю.\nО какой магии ты мечтаешь?")

static func refuse(code: String) -> String:
	match code:
		"scope": return say("I answer only wishes for magic within this arena.","Здесь я исполняю лишь желания о магии на арене.")
		"unsupported": return say("I cannot weave that effect. Which part should I keep?","Я не могу создать такой эффект. Какую часть сохранить?")
		"unaffordable": return say("The price is too high. Ask for fewer targets or a gentler touch.","Цена слишком высока. Попроси меньше целей или более слабый удар.")
		"limited": return say("I can’t make that combination work. Start a new prayer or keep playing.","Это сочетание мне не под силу. Начни новую молитву или продолжай игру.")
	return ""

static func system_error(code: String) -> String:
	match code:
		"LENGTH": return say("Enter a wish within the character limit.","Введи желание в пределах лимита символов.")
		"PRIVATE": return say("Remove private credentials before sending.","Удали секретные данные перед отправкой.")
		"UNAUTHORIZED": return say("OpenAI did not authorize this connection. Check access outside the game.","OpenAI не разрешил подключение. Проверь доступ вне игры.")
		"TIMEOUT": return say("Luna timed out. Only a new submission will reconnect.","Время ожидания истекло. Для повтора отправь запрос снова.")
		"BUSY": return say("Luna is busy. Wait before submitting again.","Луна занята. Подожди перед повторной отправкой.")
		"CANCELLED": return say("Cancelled. A sent request may still incur charges.","Отменено. Отправленный запрос может подлежать оплате.")
		"NO_PROGRESS": return say("Luna repeated the same invalid choice. I stopped the requests. Revise your wish or keep playing.","Луна дважды повторила одну ошибку. Запросы остановлены. Измени просьбу или продолжай игру.")
		"RETRY_UNCHANGED": return say("Luna repeated a failed choice. I stopped requests and kept the tested draft. Retrying uses another call.","Луна повторила ошибку. Я остановил запросы и сохранил проверенный черновик. Повтор тратит вызов.")
		"DRAFT_SAVED": return say("I kept the tested draft. Retry asks for the same spell and uses another call. Choose New wish to change it.","Проверенный черновик сохранён. Повторный запрос той же магии тратит вызов. Для изменений начни новую просьбу.")
		"BAD_RESPONSE","INCOMPATIBLE": return say("Luna returned an unsupported response. No changes were applied.","Ответ Луны не поддерживается. Изменений нет.")
		"REFUSED": return say("Luna declined the request. Your spell is unchanged.","Луна отклонила запрос. Заклинание не изменилось.")
		"STALE": return say("This offer has expired. Your spell is unchanged.","Срок предложения истёк. Заклинание не изменилось.")
		"UNAFFORDABLE": return say("Not enough offerings. A previously sent request may still incur charges.","Недостаточно подношений. Отправленный запрос может подлежать оплате.")
		"ALLOWANCE": return say("This prayer reached its limit. Start a new prayer or keep playing.","Лимит этой молитвы исчерпан. Начни новую или продолжай игру.")
		"CANNOT_COMPLETE": return say("I couldn't connect those effects into a working spell. Start a new wish with the most important part or keep playing.","Не получилось соединить эффекты. Начни новую просьбу с самого важного или играй дальше.")
		"UNPROVEN": return say("The trial spell had no effect in battle. Try a wider reach or a different trigger.","В испытании заклинание не сработало. Попробуй увеличить дальность или изменить условие.")
		"TOO_EXPENSIVE": return say("That combination exceeds the spell limits. Try fewer targets or fewer repeats.","Такое сочетание превышает лимит. Попробуй меньше целей или повторов.")
	return say("Luna unavailable. Your spell is unchanged. You can play the next wave.","Луна недоступна. Заклинание не изменилось. Можно идти в следующую волну.")

const WORDS := {
	"visited":["upon reaching a defeat site","при прибытии к месту гибели врага"],
	"lap":["after one full turn","после полного оборота"],
	"reclaim":["when picked up","при подборе"],
	"rise":["rises from below","поднимается снизу"],"placed":["placed at aim","у цели"],"stationary":["holding its position","сохранение позиции"],
	"figure_eight":["figure eight","восьмёрка"],"ellipse":["oval loop","овал"],"alarm":["one approaching foe","приближение врага"],"surrounded":["three approaching foes","приближение трёх врагов"],"meet":["when two forms touch","при встрече двух форм"],"miss":["when a strike misses","при промахе"],"lob":["arcs to a landing","летит по дуге"],"fall":["drops from above","падает сверху"],
	"land":["landing","приземление"],"landing":["landing","приземление"],
	"wall":["at a wall","у стены"],"blocked":["when travel is blocked","при прерванном движении"],
	"slam":["when a displaced foe reaches a wall","когда враг врезается в стену"],
	"absorb":["on first absorption","при первом поглощении"],
	"destroyed":["on destruction","при уничтожении"],
	"shot":["Bolt","Снаряд"],"blade":["Blade","Клинок"],"link":["Thread","Нить"],
	"actor":["Familiar","Спутник"],"zone":["Field","Поле"],"point":["Pin","Узел"],
	"fixed":["stationary","покой"],"line":["straight","прямая"],"seek":["homing","наведение"],
	"with_owner":["follows you","следует за тобой"],"with_subject":["follows the target","следует за целью"],
	"anchored":["anchored","привязано"],
	"clockwise":["clockwise orbit","по часовой стрелке"],"counterclockwise":["counterclockwise orbit","против часовой стрелки"],
	"hit_to_hero":["hit then return to you","удар и возврат к тебе"],
	"hit_to_launch":["hit then return to launch","удар и возврат к месту запуска"],
	"to_launch":["return to launch","к месту запуска"],"sortie":["sortie","вылазка"],"orbit":["orbit","орбита"],"spiral":["spiral","спираль"],
	"rebound":["rebound","отскок"],"follow":["follow","следование"],"return":["return","возврат"],
	"swing":["swing","замах"],"thrust":["thrust","выпад"],"playback":["replayed path","повтор пути"],
	"disk":["disc","круг"],"annulus":["ring","кольцо"],"sector":["arc","дуга"],"strip":["trail","след"],
	"neutral":["aether","эфир"],"ember":["ember","искра"],"storm":["storm","буря"],
	"frost":["frost","лёд"],"venom":["venom","яд"],"water":["water","вода"],
	"ice":["ice blue","голубой"],"amber":["amber","янтарный"],"violet":["violet","фиолетовый"],"jade":["jade","зелёный"],
	"rose":["rose pink","розовый"],"gold":["gold","золотой"],"ash":["ash grey","пепельный"],"scarlet":["scarlet","алый"],
	"prism":["prismatic","переливчатый"],"linen":["cream","кремовый"],"copper":["copper","медный"],
	"shape":["shape","форма"],"motion":["movement","движение"],"effect":["effect","эффект"],
	"timing":["timing","время"],"scale":["magnitude","сила"],"history":["prior cast","прошлое заклинание"],
	"target":["target","цель"],"cast":["on cast","при запуске"],"spawn":["on creation","при появлении"],
	"timer":["at age","в возрасте"],"distance":["after travelling","пройдя"],"contact":["on contact","при касании"],
	"hit":["on a successful hit","при попадании"],"death":["on a kill","при убийстве"],"enter":["on entry","при входе"],
	"stay":["inside","внутри"],"exit":["on exit","при выходе"],"cross":["on crossing","при пересечении"],
	"threshold":["at threshold","при достижении порога"],"phase":["phase change","смена фазы"],
	"turn":["on turning","при развороте"],"release":["on release","при освобождении"],
	"transfer":["on transfer","при переносе"],"arrival":["on signal arrival","при получении сигнала"],
	"tick":["on pulse","при импульсе"],"expire":["on expiry","при исчезновении"],
	"arena_death":["on a nearby death","при гибели рядом"],"arena_birth":["when a foe appears","при появлении врага"],
	"coverage":["on overlap","при пересечении полей"],"catch":["on catching a hostile shot","при перехвате снаряда врага"],
	"self":["source","источник"],"owner":["you","ты"],"subject":["contact","объект"],"parent":["parent","создатель"],
	"carried":["captive","пленник"],"stored":["saved target","сохранённая цель"],"members":["group","группа"],
	"incident":["adjacent threads","соседние нити"],"partner":["partner","пара"],"endpoints":["ends","концы"],
	"connected":["linked targets","связанные цели"],"first":["oldest","старые"],"last":["newest","новые"],"nearest":["nearest","ближайшие"],"strongest":["strongest","сильнейшие"],"largest":["largest by size","наибольший размер"],"smallest":["smallest by size","наименьший размер"],
	"other":["different","другие"],"unvisited":["unvisited","новые"],"nonadjacent":["unlinked","несвязанные"],
	"free":["free","свободные"],"out":["outbound","туда"],"back":["inbound","обратно"],
	"world":["ground","земля"],"source":["source","источник"],"impact":["impact","точка удара"],
	"radial":["radial","по кругу"],"tangent":["along its path","по ходу движения"],
	"toward":["toward target","к цели"],"move":["your heading","по направлению движения"],"aim":["cursor","курсор"],
	"enemy":["enemy","враг"],"ordinary":["ordinary foes only","только обычные враги"],
	"store":["remember","запомнить"],"retire":["dismiss","отозвать"],"role":["role","роль"],
	"swap":["swap places","поменять местами"],"add":["gain","получить"],"consume":["spend","потратить"],
	"depart":["depart","отправиться"],"settle":["claim healing","получить лечение"],"anchor":["reanchor","перенос центра"],
	"leg":["leg","путь"],"mark":["marks","метки"],"amount":["charge","заряд"],"before":["before","до"],
	"credit":["credited to","источник удара"],"gun":["weapon","оружие"],"spell":["spell","заклинание"],
	"ally":["ally","союзник"],"any":["anyone","любой"],"exists":["live target","цель жива"],
	"generation":["generation","поколение"],"heal":["Healing","Лечение"],"hold":["Capture","Захват"],
	"stun":["Stun","Оглушение"],"burn":["Burn","Горение"],"streak":["Consecutive hits","Удары подряд"]
}

static func term(key: String) -> String:
	if not WORDS.has(key): return Ui.word(key)
	return WORDS[key][int(Ui.language=="ru")]

static func _motion(d: Dictionary, id: int) -> String:
	if d.bodies[id-1].has("home"):
		var home: Dictionary = d.bodies[id-1].home
		if home.turn=="paid_hit": return "hit_to_"+home.destination
		if home.destination=="launch": return "to_launch"
	if d.bodies[id-1].has("flight"): return d.bodies[id-1].flight
	if d.bodies[id-1].has("curve"): return d.bodies[id-1].curve
	var path: String = d.bodies[id-1].get("path",{}).get("kind","fixed")
	if path=="orbit": return "clockwise" if d.bodies[id-1].path.angular>0 else "counterclockwise"
	if path!="fixed": return path
	# Fixed motion is relative to the reference frame, which can move.
	var frames := {}
	for r in d.rules:
		for a in r.actions:
			if a.kind=="create" and a.body==id: frames[a.frame] = true
			if a.kind=="anchor" and r.source==id: frames[a.frame] = true
	if frames.size()>1: return "anchored"
	if frames.has("owner"): return "with_owner"
	if frames.has("subject") or frames.has("target"): return "with_subject"
	if frames.has("source"): return "anchored"
	return "fixed"

static func spell_name(s: Dictionary) -> String:
	var first: Dictionary = s.effective.bodies[0]
	var path := _motion(s.effective,1)
	var main: String = s.effective.payloads[0].element if not s.effective.payloads.is_empty() else s.art[0].palette
	return "%s  ·  %s  ·  %s" % [term(first.kind),term(path),term(main)]

static func _actions(d: Dictionary, slot := 0, body := 0) -> PackedStringArray:
	var actions := PackedStringArray()
	var packets := {}
	for r in d.rules:
		if r.get("branch",{}).get("slot",0)!=slot: continue
		if r.event=="catch" and (not body or body==r.source): actions.append(say("intercept shots","перехватывать снаряды"))
		for a in r.actions:
			if a.kind in ["create","convert"]:
				if body and body!=a.body: continue
				var b: Dictionary = d.bodies[a.body-1]
				if b.has("utility"): actions.append(_utility(b.utility))
			elif a.kind=="apply" and (not body or body==r.source):
				var axis: String = d.bodies[r.source-1].get("push_direction","") if r.source>0 and r.source<=d.bodies.size() else ""
				packets[[a.payload,axis]] = true
	var verbs := {
		"slow":say("slow foes","замедлять врагов"),"hold":say("capture foes","ловить врагов"),
		"stun":say("stun foes","оглушать врагов"),"burn":say("set foes alight","поджигать врагов"),
		"push":say("push foes back","отбрасывать врагов"),"pull":say("pull foes in","притягивать врагов"),
		"fear":say("drive foes away","обращать врагов в бегство"),"panic":say("scatter foes","рассеивать врагов"),
		"shrink":say("briefly shrink and disarm an ordinary foe","ненадолго уменьшить и обезоружить обычного врага"),
		"transfigure":say("briefly turn an ordinary foe into a harmless object","ненадолго превратить обычного врага в безобидный предмет"),
		"charm":say("briefly turn a foe into an ally","временно переманить врага"),
		"mark":say("mark foes","метить врагов"),"heal":say("restore health on return","лечить при возврате"),
		"damage":say("deal damage","наносить урон")}
	for key in packets:
		var p: Dictionary = d.payloads[key[0]-1]
		for e in p.effects:
			if not verbs.has(e.kind): continue
			var verb: String = verbs[e.kind]
			if e.kind=="slow" and p.element=="water": verb = say("soak and slow foes","намочить и замедлить врагов")
			if e.kind=="damage" and p.element=="storm": verb = say("deal electric damage","наносить урон током")
			if e.kind=="burn" and p.element=="venom": verb = say("poison foes over time","отравлять врагов")
			if e.kind=="push":
				match key[1]:
					"along_aim": verb = say("push in the launch direction","толкать по направлению запуска")
					"away_from_owner": verb = say("push foes away from you","отталкивать врагов от тебя")
					"scatter": verb = say("fling foes in random directions","разбрасывать врагов в разные стороны")
			if not actions.has(verb): actions.append(verb)
		if p.leech and not actions.has(verbs.heal): actions.append(verbs.heal)
		if p.share>0 and not actions.has(say("split damage","делить урон")):
			actions.append(say("split damage","делить урон"))
	return actions

static func _modes(s: Dictionary) -> String:
	var lead := say("One random mode per cast. It can repeat.","Каждый раз случайный вариант. Возможны повторы.")
	match s.choice.mode:
		"cycle_looks": lead = say("Cycles through %d looks.","Чередует %d облика.")%s.choice.count
		"sequence": lead = say("Cycles through %d modes.","Чередует %d режима.")%s.choice.count
		"manual": lead = say("%s switches A/B. Shared cooldown.","%s меняет A/B. Общая перезарядка.")%Ui.action("switch_spell")
	var modes := PackedStringArray()
	for i in s.choice.count:
		var actions := _actions(s.effective,i+1)
		var label := ", ".join(actions.slice(0,2))
		if actions.size()>2: label += "…"
		if label.is_empty(): label = say("see Details","см. подробности")
		modes.append("ABCD"[i]+" · "+label)
	return lead+"  "+" / ".join(modes)+"."

static func _axis_site(b: Dictionary) -> String:
	return say("halfway to the nearest enemy","на полпути к ближайшему врагу") if b.axis_site=="between_hero_and_nearest" else say("just past the nearest enemy if space allows","сразу за ближайшим врагом, если есть место")

# Fixed placement samples a target or the cursor only once, then remains
# at the resulting world coordinate. Describe the creating rule, not a
# guess from the visual form. Mixed creators get a neutral description.
static func _site_target(d: Dictionary, id: int) -> String:
	var b:Dictionary=d.bodies[id-1]
	if b.get("recipient", "")=="same_foe":return "same_foe"
	var headings:=PackedStringArray()
	for r in d.rules:
		for a in r.actions:
			if a.kind=="create" and a.body==id and not headings.has(a.heading): headings.append(a.heading)
	return headings[0] if headings.size()==1 else "mixed"

static func _fixed_site(d:Dictionary,id:int,detailed:bool) -> String:
	match _site_target(d,id):
		"aim":return say("fixed at the sampled aim point","остаётся в исходной точке прицела") if detailed else say("It stays where you aimed.","Оно остаётся в точке прицеливания.")
		"nearest":return say("fixed at the sampled placement toward the nearest foe","неподвижно в точке, выбранной у ближайшего врага") if detailed else say("It stays at the position chosen toward the nearest foe.","Оно остаётся в точке, выбранной у ближайшего врага.")
		"strongest":return say("fixed at the sampled placement toward the strongest foe","неподвижно в точке, выбранной у сильнейшего врага") if detailed else say("It stays at the position chosen toward the strongest foe.","Оно остаётся в точке, выбранной у сильнейшего врага.")
		"largest":return say("fixed at the sampled placement toward the largest foe","неподвижно в точке, выбранной у самого крупного врага") if detailed else say("It stays at the position chosen toward the largest foe.","Оно остаётся в точке, выбранной у самого крупного врага.")
		"smallest":return say("fixed at the sampled placement toward the smallest foe","неподвижно в точке, выбранной у самого маленького врага") if detailed else say("It stays at the position chosen toward the smallest foe.","Оно остаётся в точке, выбранной у самого маленького врага.")
		"same_foe":return say("fixed at the sampled placement toward the triggering foe","неподвижно в точке, выбранной у исходной цели") if detailed else say("It stays at the position chosen toward the triggering foe.","Оно остаётся в точке, выбранной у исходной цели.")
	return say("fixed at its sampled placement point","неподвижно в выбранной точке") if detailed else say("It stays at its selected placement point.","Оно остаётся в выбранной точке.")

static func _distinctive(b: Dictionary,d:Dictionary,id:int) -> String:
	if b.has("axis_site"):
		var result := say(" Placed "," Появляется ")+_axis_site(b)+"."
		if b.get("layout")=="span": result += say(" Foes can cross it."," Враги могут её пересечь.")
		return result
	if b.has("band"): return say(" The ring keeps a steady radius."," Радиус кольца сохраняется.")
	if b.has("hinge"): return say(" The blades close inward."," Клинки смыкаются.")
	if b.has("pair_center"): return say(" The field targets the chosen pair."," Поле выбирает пару врагов.")
	if b.get("path",{}).get("approach",0)>0 and b.path.kind=="orbit": return say(" Flies to the orbit first."," Сначала летит к орбите.")
	if b.get("path",{}).get("kind")=="orbit" and not b.has("curve") and not b.has("orbit_shift"):
		var degrees := floori(absi(b.path.angular)*b.life/60.0)
		if degrees<360: return say(" It sweeps up to %d°."," Дуга до %d°.")%degrees
	if b.has("handoff"): return say(" Seeks a new foe after each hit."," После попадания ищет новую цель.")
	if b.has("fetch"): return say(" It must reach each drop."," Оно должно добраться до каждого кристалла.")
	if b.has("visits"): return say(" It follows you and detours to up to two fallen foes."," Оно следует за тобой, посещая до двух мест гибели врагов.")
	if b.get("layout")=="span": return say(" Foes must touch the line between two posts. They can pass through."," Враг должен коснуться линии между столбами. Проход открыт.")
	if b.has("layout"):
		return say(" Side by side."," В шеренгу.") if b.layout=="row" else say(" In single file."," В колонну.")
	if b.has("orbit_shift"):
		return say(" Widens as you run."," Расширяется на ходу.") if b.orbit_shift=="out" else say(" Tightens as you run."," Сужается на ходу.")
	if b.has("at_center"): return say(" It stays in the arena center."," Оно остаётся в центре арены.")
	if b.has("fear_center"): return say(" Foes flee this object."," Враги убегают от этого предмета.")
	if b.has("at_site"): return " "+_fixed_site(d,id,false)
	if b.has("flight"): return say(" Contact starts on landing."," Касания после приземления.")
	if b.has("recoverable"): return say(" Walk back to pick it up."," Вернись и подбери.")
	match b.get("ramp",{}).get("on",""):
		"distance": return say(" Grows in flight."," Растёт в полёте.")
		"hit_streak": return say(" Hits extend reach until a miss."," Попадания увеличивают дальность до промаха.")
		"absorb": return say(" Expands after absorbing a hit."," Расширяется, поглощая удар.")
		"catch": return say(" Expands after a catch."," Расширяется при перехвате.")
		"block": return say(" Expands after absorbing a hit or catching a shot."," Расширяется после поглощения удара или перехвата выстрела.")
	return ""

static func brief(s: Dictionary) -> String:
	# Describe verified components, never the user's wish or a suggested name.
	var actions := _actions(s.effective)
	var guards := PackedStringArray()
	var divided := false
	for r in s.effective.rules:
		if not r.has("condition"): continue
		var prefix := "ABCD"[r.branch.slot-1]+" · " if r.has("branch") else ""
		var label := _entity(s.effective,r.source)+" · "+term(r.event)
		if r.actions[0].kind=="create":
			var a: Dictionary = r.actions[0]
			label = (str(a.count)+" × " if a.count>1 else "")+_entity(s.effective,a.body)
			if r.source==0 and r.event=="cast" and not r.has("branch"):
				var direct := _actions(s.effective,0,a.body)
				if not direct.is_empty(): label += " · "+", ".join(direct.slice(0,2))
				divided = true
		guards.append(prefix+label+say(" requires "," требует ")+_guard(r.condition)+".")
	var description := ""
	if not s.get("choice",{}).is_empty(): description = _modes(s)
	elif not actions.is_empty() and not divided:
		var last := actions[mini(2,actions.size()-1)]
		description = say("Can ","Может ")
		if actions.size()>1:
			description += ", ".join(actions.slice(0,mini(2,actions.size()-1)))+say(" and "," и ")
		description += last+"."
		if actions.size()>3: description += say(" +%d more in Details."," Ещё %d в описании.")%(actions.size()-3)
	if s.bounds.arrivals>0:
		description += say(" A pulse travels along the threads."," Импульс бежит по нитям.")
		for r in s.effective.rules:
			if r.select.get("order","") in ["first","last"] and r.actions.any(func(a):return a.kind=="travel"):
				var newest: bool = r.select.order=="last"
				description = description.trim_suffix(".")+say(", newest first." if newest else ", oldest first.",
					", начиная с новых." if newest else ", начиная со старых.")
				break
	elif s.copy_id=="" and s.get("choice",{}).is_empty():
		var crossing: bool = s.effective.rules.any(func(r):return r.event=="cross" and r.source>0 and r.source<=s.effective.bodies.size() and s.effective.bodies[r.source-1].kind=="link" and r.actions.any(func(a):return a.kind=="apply"))
		if guards.is_empty() and not crossing: description += _distinctive(s.effective.bodies[0],s.effective,1)
		if crossing:
			description += say(" Foes must cross the thread."," Враги должны пересечь нить.")
			if s.effective.bodies[0].has("axis_site"): description += say(" It forms "," Она возникает ")+_axis_site(s.effective.bodies[0])+"."
		description += _reaction(s.effective)
	if s.copy_id!="": description += say(" Echoes your last cast."," Повторяет прошлое заклинание.")
	if not guards.is_empty(): description += " "+" ".join(guards.slice(0,3))
	if guards.size()>3: description += say(" More conditions in Details."," Другие условия см. в подробностях.")
	return description.strip_edges()

# One memorable consequence from the admitted graph. The full ordered
# timeline, including all prerequisite conditions, stays under Details.
static func _reaction(d: Dictionary) -> String:
	var intercept: bool = d.rules.any(func(r):return r.event=="catch")
	for r in d.rules:
		for a in r.actions:
			if a.kind=="convert":
				return say(" A fallen foe can return as an ally."," Павший враг может стать союзником.")
			if a.kind!="create" or not r.source: continue
			var body: Dictionary = d.bodies[a.body-1]
			if body.get("path",{}).get("kind")=="playback":
				return say(" An echo retraces the path in reverse."," Эхо повторяет путь в обратном порядке.")
			var causes := {"visited":say("On reaching the site","По прибытии на место"),"lap":say("After a full circle","После полного круга"),"alarm":say("When a foe approaches","Когда враг приближается"),"surrounded":say("When three foes approach","Когда три врага приближаются"),"meet":say("When two forms touch","При встрече двух форм"),"miss":say("On a miss","При промахе"),"reclaim":say("When you pick it up","При подборе"),"land":say("On landing","При приземлении"),"contact":say("On contact","При касании"),"death":say("After a kill","После убийства"),
				"expire":say("On expiry","При исчезновении"),"return":say("On return","При возврате"),
				"wall":say("At a wall","У стены"),"blocked":say("On blocked movement","При прерванном движении"),
				"slam":say("When a foe is forced into a wall","При ударе врага о стену"),
				"absorb":say("When the shield first absorbs damage","Когда щит поглощает первый удар"),
				"destroyed":say("When destroyed","При уничтожении"),
				"release":say("On release","При освобождении")}
			if r.event=="lap" and a.at in ["source","impact"] and not a.offset:
				causes.lap = say("Once after a full turn from the moving body","Раз после оборота от движущегося тела") if a.at=="source" else say("Once after a full turn from the orbit center","Раз после оборота из центра орбиты")
				causes.lap += say(" (no breakup)"," (без распада)")
			if r.event=="spawn": causes.spawn = say("On creation","При появлении")
			if r.event=="hit": causes.hit = say("After each hit","После каждого попадания")
			if r.has("one_in"): causes.hit = say("50% chance after each hit","Шанс 50% после каждого попадания")
			if r.has("hit_number"):
				causes.hit = say("On hit %d","На ударе %d")%r.hit_number
			if r.event=="timer":
				causes.timer = say("After ","Через ")+Ui.seconds(r.at)
				if r.repeat>1: causes.timer += say(", up to %d times",", до %d раз")%r.repeat
			if r.event=="phase" and intercept and d.rules.any(func(rule):return rule.source==r.source and rule.event=="catch" \
					and rule.actions.any(func(act):return act.kind=="phase")):
				causes.phase = say("After a block","После перехвата")
			if not causes.has(r.event): continue
			var event: String = causes[r.event]
			if r.delay: event += say(" plus "," плюс ")+Ui.seconds(r.delay)
			if a.heading in ["nearest","strongest","largest","smallest"]:
				event += say(" if a valid foe is within %d px of launch"," при наличии подходящей цели в %d пикселях от точки запуска")%Contract.TARGET_RADIUS
			var object := term(body.kind)
			if body.get("shape",{}).get("kind")=="strip": object = say("Trail","След")
			if body.get("shape",{}).get("kind")=="annulus": object = say("Ring","Кольцо")
			return " "+event+" · "+str(a.count)+" × "+object.to_lower()+"."
	var first_cast := 0
	for r in d.rules:
		if r.has("condition") or r.has("branch") or r.has("one_in"): continue
		if r.source==0 and r.event=="cast" and not r.delay and r.tests.is_empty() and r.select.kind=="self":
			for a in r.actions:
				if a.kind=="create": first_cast += a.count
	if first_cast>1:
		return say(" Starts with %d at once."," В начале их сразу %d.")%first_cast
	return ""

static func cadence(s: Dictionary) -> String:
	var result := Ui.trigger(s.trigger)+"   ·   "+Ui.seconds(s.cooldown)+say(" cooldown"," перезарядки")
	if s.effective.cast.requires_target: result += say("   ·   Needs a nearby foe","   ·   Нужен враг рядом")
	return result

static func replacement(old: Dictionary) -> String:
	var text := say("Replaces %s for this run.","Заменит %s до конца игры.")%spell_name(old)
	if not old.upgrades.is_empty():
		text += say(" Its spell upgrades will be lost."," Его улучшения пропадут.")
	return text

static func _feature(key: String) -> String:
	if key.begins_with("form_"):
		return say("the requested type of spell","запрошенный вид заклинания")
	if key.ends_with("_source"):
		return say("activation ","срабатывание ")+term(key.trim_suffix("_source"))
	var special := {
		"slower_recharge":["the shorter cooldown","короткую перезарядку"],
		"appearance_only":["the full appearance","точный внешний вид"],"world_time":["a change to time of day","смену времени суток"],
		"terrain":["changes to the arena floor","изменение арены"],"new_controls":["new controls","новое управление"],
		"persistent_inventory":["new inventory items","новые предметы"],"unlimited_duration":["an unlimited duration","бесконечное действие"],
		"outside_actor":["that exact target","точно такую цель"],"unsupported_condition":["the requested trigger","нужное условие"],
		"unsupported_action":["the full effect","полный эффект"],"reduced_count":["the full number","полное количество"],
		"approximate_motion":["the exact motion","точное движение"],
		"same_lineage":["the full chain on one source","вся цепочка от одного источника"],
		"condition_on_and_off":["both sides of the condition","оба состояния условия"],
		"same_cast":["all effects within one cast","все эффекты за одно применение"],
		"same_event":["all effects from the same event","все эффекты от одного события"],
		"copies_2":["two forms at once","две формы одновременно"],"copies_3":["three forms at once","три формы одновременно"],
		"sites_3":["three different drop sites","три разные точки сброса"],"sites_5":["five different drop sites","пять разных точек сброса"],
		"delay_30":["half-second delay","задержка в полсекунды"],"delay_60":["one-second delay","задержка в секунду"],
		"hit_2":["the second hit","второй удар"],"hit_3":["the third hit","третий удар"],
		"against_movement":["firing backward","выстрел против хода"],"away_from_enemy":["moving away from the enemy","движение от врага"],
		"parent_direction":["the emitter’s direction","направление источника"],
		"ahead":["placement ahead","размещение впереди"],"missing_partner":["both forms meeting","встреча обеих форм"],
		"left_lobe":["left loop","левая петля"],"right_lobe":["right loop","правая петля"],
		"cross_center":["crossing the center","пересечение центра"],"long_axis":["long axis","длинная ось"],
		"short_axis":["short axis","короткая ось"],"holds_radius":["a fixed ring","кольцо постоянного размера"],
		"along_aim":["pushing along your aim","толчок в направлении прицела"],"scatter":["random ejection","случайный бросок"],
		"away_from_hero":["pushing away from you","толчок от тебя"],
		"direction_reversed":["consistent direction","постоянство направления"],
		"converge":["two foes touching","столкновение двух врагов"],
		"outward":["pushing outward","толчок наружу"],"inward":["pulling inward","притяжение к центру"],
		"hero_absorb":["a shield payment for you","поглощение урона за тебя"],
		"helper_absorb":["a shield payment for a companion","поглощение урона за спутника"],
		"grow_on_absorb":["growth from an absorbed hit","рост при поглощении удара"],
		"grow_on_catch":["growth from intercepting a shot","рост при перехвате"],
		"grow_on_hit":["growth after a hit","рост при попадании"],"grow_on_retrieve":["growth from pickups","рост при сборе"],
		"wall_gain":["speed from rebounds","ускорение при отскоке"],"reflection":["reflection","отражение"],
		"orbit_arc":["circling","вращение по орбите"],"strip_motion":["a moving trail","движущийся след"],
		"ring_expanded":["ring expansion","расширение кольца"],"still_phase":["a pause","пауза"],
		"widen_running":["a wider orbit while running","расширение на ходу"],"narrow_running":["a narrower orbit while running","сужение на ходу"],
		"spawned":["appearing in battle","появление в бою"],"has_subject":["the original target","первоначальная цель"],
		"follow_motion":["following","следование"],"world_frame":["a fixed location","закреплённая позиция"],
		"foe_frame":["tracking a foe","следование за врагом"],"hero_frame":["moving with you","движение рядом с тобой"],
		"parent_frame":["moving with the emitter","следование за источником"],"pursue":["pursuing the same foe","погоня за той же целью"],
		"repeat":["a repeat hit","повторный удар"],"distinct":["hitting different foes","удары по разным врагам"],
		"ranked_hit":["hitting the healthiest foe","попадание по самому здоровому врагу"],
		"smallest_hit":["hitting the smallest foe","попадание по самому мелкому врагу"],
		"largest_hit":["hitting the biggest foe","попадание по самому крупному врагу"],"close":["closing blades","смыкание лезвий"],
		"attach":["a handoff pause","пауза при передаче"],"has_hp":["durability","прочность"],"wound":["taking damage","получение урона"],
		"divert":["diverting pursuit","отвлечение внимания"],"ally_hit":["an ally attack","удар союзника"],
		"travel":["flight","полёт"],"forward":["forward flight","полёт вперёд"],
		"later":["a delayed action","задержанное действие"],"row":["a row","шеренга"],
		"spawn":["appearance in battle","появление в бою"],"custom_audio":["custom sound","свой звук"],
		"permanent":["permanent effects","постоянные эффекты"],"freehand":["freehand drawing","рисование от руки"],
		"world_change":["changing the world","изменение мира"],"inventory_change":["inventory changes","изменение инвентаря"],
		"other_effect":["a requested ability","запрошенная способность"],"homing":["homing","наведение"],
		"wall_bounce":["wall rebound","отскок от стены"],"enemy_bounce":["enemy rebound","отскок от врага"],
		"slam":["pushing a foe into a wall","удар врага о стену"],
		"grow":["growth","увеличение"],"accelerate":["gaining speed","ускорение"],"decelerate":["losing speed","замедление"],
		"hit_streak":["longer reach on a hit streak","увеличение дальности при серии попаданий"],
		"distance_gain":["gains during flight","усиление в полёте"],
		"moving_orbit":["orbit changes with movement","смена орбиты при движении"],
		"expand_moving":["a wider orbit while moving","расширение орбиты при движении"],
		"contract_moving":["a tighter orbit while moving","сужение орбиты при движении"],
		"from_emitter":["a visible source","видимый источник"],
		"on_pickup":["a reaction on pickup","действие при подборе"],
		"pull_pair":["drawing two foes together","стягивание двух врагов"],
		"close_inward":["closing blades","смыкание клинков"],
		"row_ahead":["a row in front","шеренга впереди"],
		"column":["single file","одна колонна"],
		"fall_from_above":["a drop from above","падение сверху"],
		"arc_to_aim":["an arcing flight","полёт по дуге"],
		"after_landing":["a reaction on landing","действие при приземлении"],
		"grow_in_flight":["growth during flight","рост в полёте"],
		"reach_until_miss":["increasing reach until a miss","увеличение дальности до промаха"],
		"grow_on_block":["growth after blocking","рост после блока"],
		"faster_on_return":["speed after returning","ускорение при возвращении"],
		"after_touch":["activation on contact","действие при касании"],
		"after_hit":["activation on hit","действие при попадании"],
		"after_final_hit":["activation on the last hit","действие при последнем попадании"],
		"after_kill":["activation on defeat","действие при убийстве"],
		"after_block":["activation on blocking","действие при блоке"],
		"after_break":["activation on destruction","действие при разрушении"],
		"after_return":["activation on return","действие при возвращении"],
		"emitted_along_path":["effects left along the path","эффекты вдоль пути"],
		"switch_with_movement":["different effects at rest and in motion","разные эффекты в покое и движении"],
		"highest_hp":["hitting the strongest foe","удар по сильнейшему врагу"],
		"wall_impact":["a wall impact","удар о стену"],"victim_only":["one locked target","одна закреплённая цель"],
		"same_foe":["hitting the original foe again","удар по той же цели"],
		"another_foe":["hitting a different foe","удар по другому врагу"],
		"handoff":["passing between foes","передача от врага к врагу"],
		"repeat_victim":["repeat hits on the same foe","повторные попадания по одной цели"],
		"follow_source":["following its maker","движение за источником"],"follow_owner":["following you","следование за тобой"],
		"follow_victim":["following a foe","следование за врагом"],"moving_field":["moving field","подвижное поле"],
		"trail":["a trail","след"],"destructible":["losing HP","получение урона"],"companion":["a familiar","спутник"],
		"pulse":["a travelling pulse","бегущий импульс"],"pierce":["piercing","пробивание"],
		"intercept":["shot interception","перехват снарядов"],"barrier":["shield absorption","поглощение щитом"],
		"refill":["recharging the shield with pickups","восстановление щита кристаллами"],
		"retrieve":["crystal collection","сбор кристаллов"],"exchange":["a position swap","обмен местами"],
		"evade":["escaping danger","уход от опасности"],"steer":["a speed boost","ускорение героя"],"grapple":["pulling you toward a foe","рывок к врагу"],
		"recoil":["recoil","отдача"],"glide":["gliding","полёт"],"dash":["a dash","рывок"],"backtrack":["retracing your steps","возврат по твоим следам"],
		"lure":["a real change of pursuit","погоня за приманкой"],
		"veil":["hiding from enemies","укрытие от врагов"],
		"shrink":["temporary shrinking","временное уменьшение"],
		"transfigure":["a temporary transformation","временное превращение"],
		"charm":["temporary allegiance","временный союз"],
		"panic":["panic","паника"],"fear":["fear","страх"],"capture":["capture","захват"],
		"manual_modes":["switchable modes","смена режима"],"sequence":["cycling modes","смена по очереди"],
		"share":["shared damage","распределение урона"],
		"random":["random choices","случайный выбор"],"conditional":["a condition","условие"],
		"defeat":["a kill trigger","эффект убийства"],"hit_count":["counted hits","счётчик ударов"],
		"dwell":["a pause","пауза"],"retrace":["retracing a path","повтор пути"],
		"delay":["a delay","задержка"],"split":["splitting","разделение"],"chain":["a chain reaction","цепная реакция"]}
	if special.has(key): return say(special[key][0],special[key][1])
	return term(key)

static func _interaction(need: Dictionary) -> String:
	var phrases := PackedStringArray()
	var forms := {"player":say("you","ты"),"companion":term("actor"),"projectile":term("shot"),
		"field":term("zone"),"melee":term("blade")}
	if forms.has(need.via): phrases.append(forms[need.via])
	var outcomes := {"move_player":say("moving you","перемещение героя"),
		"spawn_companion":say("summoning a familiar","призыв спутника"),
		"create_field":say("creating a field","создание поля"),"leave_trail":say("leaving a trail","след"),
		"fire_projectile":say("launching a bolt","запуск снаряда"),"melee":say("a blade strike","удар клинком"),
		"home":say("pursuit","наведение"),"link":say("linking","связь")}
	phrases.append(outcomes[need.outcome] if outcomes.has(need.outcome) else _feature(need.outcome))
	var conditions := {"pickup":term("reclaim"),"landing":term("land"),"cast":term("cast"),"hurt":say("after you take damage","после ранения"),
		"weapon_hit":Ui.trigger("weapon_hit"),
		"hit":say("after a hit","после попадания"),"chance_hit":say("a chance on hit","шанс при попадании"),
		"contact":term("contact"),"delay":say("after a delay","с задержкой"),
		"periodic":say("at intervals","периодически"),"return":say("on return","при возврате"),
		"expiry":term("expire"),"defeat":term("death"),"destroyed":term("destroyed"),
		"distance":say("as it travels","при полёте"),"hit_streak":say("on successive hits","при серии попаданий"),
		"block":say("after a block","после защиты"),"enemy_wall":term("slam"),"body_wall":term("wall")}
	if conditions.has(need.when): phrases.append(conditions[need.when])
	elif need.when!="any": phrases.append(_guard(need.when))
	return " · ".join(phrases)

static func change_note(reason: String) -> String:
	match reason:
		"ACTIVE_ROLE": return say("The extra form now guards you or slows foes on contact.","Дополнительная форма защищает тебя или замедляет врагов при касании.")
		"OVER_VEILS": return say("One distraction per cast.","Одна приманка за применение.")
		"SLOW_CONTACT": return say("One form remains. It slows foes it touches.","Остаётся одна форма. Она замедляет врагов при касании.")
		"GUARD_COUNT": return say("Two companions share a guard. It protects one at a time.","Два спутника делят одного стража. Он защищает одного из них за раз.")
		"INTEGER_FIT": return say("The full pattern fits at reduced strength.","Все действия сохранены, но их сила снижена.")
		"SPLIT_DOSE": return say("I halved the strength of one protective or healing effect.","Я уменьшил вдвое силу одного защитного или лечебного эффекта.")
		"REMOVE_HP": return say("One companion has no health bar of its own.","У одного спутника нет своей шкалы здоровья.")
		"FEWER_CONTACTS": return say("One form strikes fewer times.","Одна из форм наносит меньше ударов.")
		"FEWER_COPIES": return say("One form appears in fewer copies.","Одна из форм появляется в меньшем числе копий.")
		"PLANTED_GROWTH": return say("A ring spreads from the landing point instead of a blade strike.","От места приземления расходится кольцо вместо удара клинком.")
		"CHANGED_STAGE": return say("I added a different follow-up. The original effect is still unconfirmed.","Вторая стадия изменена. Изначальный эффект пока не подтверждён.")
		"SINGLE_ACTION": return say("I could keep just one action from that combination.","Из этого сочетания я могу сохранить только одно действие.")
		"OVER_HEAL10": return say("Each healing dose is smaller.","Каждая порция лечения уменьшена.")
		"OVER_BARRIER": return say("The guards share a smaller shield allowance.","Стражи делят меньший запас защиты.")
		"OVER_COLLECTORS","OVER_RETRIEVALS": return say("Fewer objects can gather loot.","Меньше объектов могут собирать добычу.")
		"CAST_INTERVAL": return say("The first cast now starts the count.","Первое заклинание начинает отсчёт.")
		"UNUSED_BODY","NO_PARENT": return say("The next form comes from its parent when it appears.","Следующая форма появится из первой при её создании.")
		"NO_FLIGHT": return say("It travels in an arc before the landing effect.","Сначала оно пролетит по дуге, затем сработает приземление.")
		"RECLAIM_SITE": return say("It stays where you leave it until you return or it fades.","Оно останется на месте до твоего возвращения или исчезновения.")
		"PAIR_CENTER": return say("The field stays between the two starting positions.","Поле останется посередине между двумя исходными позициями.")
		"NO_DAMAGE": return say("Any nearby defeat can trigger it, including another weapon’s kill.","Оно сработает при гибели врага рядом, в том числе от другого оружия.")
		"NO_TRIGGER_FOE","FOLLOWUP_TARGET","NEED_HITS": return say("Its response starts on first contact.","Ответ начнётся при первом касании.")
		"FIXED_GESTURE": return say("It uses the weapon’s own stroke.","Оружие выполнит привычный удар.")
		"TURN_CONFLICT": return say("It keeps its initial direction.","Оно сохранит начальное направление.")
		"CHOICE_COUNT": return say("These steps form one cast.","Все этапы входят в одно заклинание.")
		"OVER_POWER","OVER_OVERLAP": return say("I adjusted the time between casts.","Я изменил время между применениями.")
	return ""

static func _tradeoff(item: Dictionary) -> String:
	# Closed, game-authored language only. Do not echo submitted words or
	# suggest that a measured side effect established an unrelated action.
	if item.state=="visual":
		return say("Judge the shape in the preview.","Проверь форму в окне просмотра.")
	if item.get("acted",false):
		# The actual missing measurement takes priority over a broader
		# description of the actor. Avoid denying an effect that did work.
		var missing: Array = item.get("missing",[])
		if item.state=="seen" and item.get("judgment","")=="not_testable": return say("Try this version to see how closely it fits.","Попробуй этот вариант и оцени его.")
		if item.state=="seen": return say("This part is a variation on your request.","Эта часть отличается от просьбы.")
		if item.state=="unassigned": return say("One requested part is missing.","Одной из запрошенных частей нет.")
		if "at_landing_site" in missing: return say("I couldn’t verify the landing site.","Не удалось проверить место приземления.")
		if "distance_gain" in missing: return say("Growth with distance is unconfirmed.","Рост по мере движения не подтверждён.")
		if "form_thrust" in missing: return say("It doesn’t use the requested thrust.","Заданного колющего удара нет.")
		if "form_sweep" in missing: return say("It doesn’t use the requested sweep.","Заданного взмаха нет.")
		if "foreign_followup" in missing or "same_recipient_later" in missing or "same_foe" in missing:
			return say("A follow-up on the original enemy is unproven.","Повтор по той же цели не подтверждён.")
		if "previous_actor" in missing or missing.any(func(k):return k.ends_with("_source")):
			return say("I couldn’t confirm what sets off the next part.","Не удалось подтвердить условие для следующего шага.")
		if "opposite_trigger" in missing or missing.any(func(k):return k.ends_with("_cast")):
			return say("I couldn’t confirm the requested trigger.","Не удалось подтвердить нужное условие.")
		if "reversed_direction" in missing or "direction_reversed" in missing:
			return say("It can move the wrong way.","Движение может пойти в обратную сторону.")
		if "between_hero_and_nearest" in missing or "beyond_nearest" in missing:
			return say("I couldn’t confirm the placement relative to the nearest foe.","Расположение относительно ближайшего врага не подтверждено.")
		if missing.any(func(k):return k.begins_with("guard_")):
			return say("I couldn’t confirm when it should stay idle.","Не удалось проверить, когда оно должно бездействовать.")
		if "undersize" in missing or "oversize" in missing or missing.any(func(k):return k.begins_with("copies_")):
			return say("The size or count may differ.","Размер или количество могут отличаться.")
		if "clockwise" in missing or "counterclockwise" in missing:
			return say("I couldn’t confirm the direction of rotation.","Не удалось подтвердить направление вращения.")
		return say("One part didn’t show its full effect in practice.","На тренировке один из эффектов проявился не полностью.")
	if item.action=="gain_energy": return say("There’s no energy pool to refill.","Запаса энергии для пополнения нет.")
	if item.when=="after_drop": return say("Dropping an item cannot trigger magic.","Брошенный предмет не вызывает магию.")
	if item.when=="every_few_kills": return say("This won’t count defeats across casts.","Между заклинаниями победы не считаются.")
	if item.extent=="permanent": return say("The effect is temporary.","Эффект временный.")
	if item.action=="sound": return say("I can give you a visual cue, but no custom sound.","Я могу показать знак, но новый звук недоступен.")
	if item.state=="unavailable": return say("Part of that change is beyond this magic.","Часть этого изменения недоступна этой магии.")
	var phrase := ""
	match item.reference:
		"placed_in_front": phrase = say("placement in front of you","размещение впереди тебя")
		"placed_behind": phrase = say("placement behind you","размещение позади тебя")
		"only_behind_player": phrase = say("hitting only foes behind you","действие только на врагов позади")
		"only_in_front": phrase = say("hitting only foes in front of you","действие только на врагов впереди")
		"arena_middle": phrase = say("placement at arena center","размещение в центре арены")
		"original_victim": phrase = say("keeping the first target","удержание первой цели")
		"new_victim": phrase = say("a different target","смену цели")
		"created_object":
			if item.action=="flee": phrase = say("flight from the summoned object","бегство от призванного объекта")
		"hero":
			if item.action=="flee": phrase = say("flight from you","бегство от тебя")
	match item.when:
		"inside": phrase = say("healing only after staying inside","лечение только после пребывания внутри") if item.action=="heal" else say("affecting foes inside the field","действие на врагов внутри поля")
		"on_block": phrase = say("the response to blocking a hit","реакцию на блок удара")
		"hit_streak_until_miss": phrase = say("growth that resets on a miss","сброс роста при промахе")
		"after_full_turn": phrase = say("waiting for a full turn","ожидание полного оборота")
		"when_my_weapon_hits": phrase = say("waiting for another prayer to hit an enemy","ожидание попадания другой молитвы по врагу") if GameManager.fidelity_mode else say("waiting for your weapon to hit an enemy","ожидание попадания оружием по врагу")
		"when_hurt": phrase = say("waiting until you lose health","ожидание потери здоровья")
		"if_survives": phrase = say("a change only if the creature survives","изменение только при выживании существа")
		"after_arrival": phrase = say("waiting until the destination is reached","ожидание прибытия к цели")
		"after_landing": phrase = say("waiting for a ground impact","ожидание удара о землю")
		"after_handoffs": phrase = say("the effect on the last holder","действие на последнего носителя")
		"after_previous": phrase = say("that exact sequence","точную последовательность")
		"while_running","while_still": phrase = say("the change when you start or stop","смену при начале или остановке движения")
		"every_third_step","every_fifth_step": phrase = say("the exact walking cadence","нужный ритм шагов")
		"every_second_cast","every_third_cast","every_fourth_cast": phrase = say("the requested cast interval","нужный интервал заклинаний")
	for gap in item.get("missing",[]):
		if gap=="carried_live": phrase = say("moving the same captive with its carrier","перенос одного и того же пленника вместе с носителем")
		if gap=="next_swing_reset": phrase = say("the shorter reach after a miss","сокращение дальности после промаха")
		if gap=="replacement": phrase = say("a new shape and action","смену облика и действия")
		if gap=="fetched": phrase = say("physically reaching the drops","движение к кристаллам")
		if gap=="form_familiar": phrase = say("a separate helper","отдельного помощника")
		if gap=="form_projectile": phrase = say("a flying projectile","летящий снаряд")
		if gap=="full_turn": phrase = say("a complete orbit","полный оборот")
		if gap=="stationary": phrase = say("staying where placed","остановку на месте появления")
		if gap in ["between_hero_and_nearest","beyond_nearest"]: phrase = _axis_site({"axis_site":gap})
		if gap in ["same_recipient_later","foreign_followup"]: phrase = say("the follow-up on the same foe","повторное действие по тому же врагу")
		if gap=="opposite_trigger": phrase = say("the right hit to set this off","правильное попадание для запуска")
		if gap in ["clockwise","counterclockwise"]: phrase = term(gap)
		if gap=="connected_pair": phrase = say("a connection between two anchors","соединение двух точек")
	if item.extent=="full_circle": phrase = say("a complete orbit","полный оборот")
	if item.extent=="one_second": phrase = say("a full second","полную секунду")
	if phrase=="" and item.extent!="any": phrase = say("the exact scale or count","точный размер или количество")
	if phrase=="":
		match item.action:
			"shatter": phrase = say("splitting into flying fragments","раскол на летящие осколки")
			"evade": phrase = say("a safer landing spot","безопасное место приземления")
			"visit": phrase = say("a visit to a fallen foe","посещение места гибели врага")
			"extend": phrase = say("a longer reach","увеличение дальности")
			"poison": phrase = say("poison over time","постепенное отравление")
			"burn": phrase = say("burning over time","постепенное горение")
			"take_damage": phrase = say("damage to the intended target","урон нужной цели")
			"guard": phrase = say("a hit absorbed for you","поглощение урона за тебя")
			"catch": phrase = say("protection from the requested threat","защиту от указанной угрозы")
			"heal": phrase = say("the healing you asked for","нужное лечение")
			"stop","slow": phrase = say("stopping or slowing the foe as asked","остановку или замедление врага")
			"be_pulled","be_pushed","move","return","circle","follow","pursue","pass_on","fly": phrase = say("the requested movement and direction","нужное движение и направление")
			"change_form": phrase = say("a change of form","смену формы")
			"collect": phrase = say("collecting what you asked for","нужный сбор")
			"grow","shrink": phrase = say("the change in size","изменение размера")
			_: phrase = say("the exact effect you described","точно описанный эффект")
	return say("I can’t promise ","Не могу обещать ")+phrase+"."

static func caution(report: Dictionary, detailed := false) -> String:
	var missing := PackedStringArray()
	var limits: Array = report.get("limits",[])
	for key in report.get("missing",[]):
		if key=="world_change" and "near_wall" in limits: continue
		if key=="inventory_change" and "path_only" in limits: continue
		missing.append(_feature(key))
	var unconfirmed := PackedStringArray()
	for item in report.get("not_confirmed",[]):
		var subject := _feature(item[1])
		if detailed:
			var source := say("form","форма") if item[0]>0 else say("effect","эффект")
			subject = "%s %d · %s"%[source,absi(item[0]),subject]
		if not unconfirmed.has(subject): unconfirmed.append(subject)
	var parts := PackedStringArray()
	for item in report.get("tradeoffs",[]):
		var line := _tradeoff(item)
		if line not in parts: parts.append(line)
		if not detailed and parts.size()==2: break
	if report.has("revised_anchor"):
		parts.insert(0,say("It starts attached to the nearest foe. There’s no approach flight.","Сразу цепляется за ближайшего врага, без подлёта."))
	if report.has("adjusted_by"): parts.append(change_note(report.adjusted_by))
	if report.has("reduction"):
		var fit: Dictionary = report.reduction
		var travel: Array = fit.get("travel",[])
		var deltas: Array = travel+fit.changes+fit.support
		for d in deltas:
			var group := say("Form","Форма") if d in fit.support or d in travel else say("Effect","Эффект")
			var label := term(d[1])
			if d[1]=="burn" and d[0] in fit.get("poison",[]): label = say("Poison","Яд")
			if d in fit.support: label = term("heal") if d[1] in ["mend","restore","sanctuary"] else say("Shield","Щит")
			if d in travel: label = say("Travel","Дальность")
			var units := say(" px"," пкс") if d in travel else ""
			parts.append("%s %d · %s %d → %d%s"%[group,d[0],label,d[2],d[3],units])
			if not detailed and deltas.size()>1:
				parts.append(say("More changes in Details.","Остальные изменения в подробностях."))
				break
	if "no_boss" in limits:
		parts.append(say("Boss-only effects won’t trigger next wave.","В следующей волне нет босса, эффекты против него не сработают."))
	if "no_shots" in limits:
		parts.append(say("No enemy shots to catch next wave.","В следующей волне нет вражеских выстрелов для перехвата."))
	if "near_wall" in limits:
		parts.append(say("A wall within 96 px can wake this magic. It cannot change terrain or sense darkness.",
			"Эта магия чувствует стену в радиусе 96 пкс. Она не меняет местность и не распознаёт тьму."))
	if "path_only" in limits:
		parts.append(say("You can retrace your steps. Health, time and inventory won’t rewind.",
			"Можешь пройти свой путь назад. Здоровье, время и вещи не вернутся."))
	for need in report.get("unmatched",[]):
		parts.append(say("I couldn’t confirm ","Мне не удалось подтвердить ")+_interaction(need)+".")
	if missing.size(): parts.append(say("Can't grant ","Не могу дать ")+", ".join(missing)+".")
	if unconfirmed.size():
		var tail := say(" and more in Details"," и другое в подробностях") if not detailed and unconfirmed.size()>2 else ""
		if not detailed: unconfirmed = unconfirmed.slice(0,2)
		parts.append(say("Unconfirmed in trials — ","Не подтверждено в испытаниях — ")+", ".join(unconfirmed)+tail+".")
	return " ".join(parts)

static func omission(s: Dictionary, display_omissions: Variant = null) -> String:
	if s.style.fit=="direct": return ""
	var omissions: Array = s.style.omissions if display_omissions==null else display_omissions
	if omissions.is_empty(): return ""
	var labels := PackedStringArray()
	for k in omissions: labels.append(term(k))
	return say("Partial offer. Missing or changed — ","Частичное предложение. Пропущено или изменено — ")+", ".join(labels)

static func when(s: Dictionary) -> String:
	var result := Ui.trigger(s.trigger)+"   /   "+Ui.word("cadence")+"  "+Ui.seconds(s.cooldown)
	if s.effective.cast.requires_target: result += say("   /   foe within 480 px","   /   враг в радиусе 480")
	return result

# The resolver uses the same payment for a storm hit and the same timer
# for fire and venom. Describe the visible hit and the actual status.
static func _effect_name(p: Dictionary, effect: Dictionary) -> String:
	if effect.kind=="burn" and p.element=="venom": return say("Poison","Яд")
	if effect.kind=="damage" and p.element=="storm":
		return say("Damage with an electric flash","Урон с электрической вспышкой")
	return term(effect.kind)

static func summary(s: Dictionary) -> String:
	var entities := PackedStringArray()
	var effects := PackedStringArray()
	for i in s.effective.bodies.size():
		var b: Dictionary = s.effective.bodies[i]
		var item := term(b.kind)
		if b.has("region"): item = _region(b)
		var path := _motion(s.effective,i+1)
		if b.has("path") and path!="fixed": item += " ("+term(path)+")"
		if not entities.has(item): entities.append(item)
		if b.has("utility"):
			var action := _utility(b.utility)
			if action!="" and not effects.has(action): effects.append(action)
	if s.copy_id!="": entities.append(say("echo of last cast","эхо прошлого заклинания"))
	if not s.get("choice",{}).is_empty():
		return ", ".join(entities)+"   →   "+_modes(s)
	for p in s.effective.payloads:
		for e in p.effects:
			var item := _effect_name(p,e).to_lower()
			if not effects.has(item): effects.append(item)
		if p.leech and not effects.has(term("settle")): effects.append(term("settle"))
	if s.bounds.catches: effects.append(say("shot interception","перехват снарядов"))
	if s.bounds.arrivals: effects.append(say("chain signals","цепная реакция"))
	if effects.is_empty(): return ", ".join(entities)
	return ", ".join(entities)+"   →   "+", ".join(effects)

# Show one verified graph delivery in the compact normal offer. This
# describes where the actual object is created, not how it was wished or
# illustrated. Timer repeats are upper limits, never guaranteed hits.
static func compact_delivery(s:Dictionary)->String:
	var d:Dictionary=s.effective
	var rows:Array=[]
	for rule in d.rules:
		for a in rule.actions:
			if a.kind!="create":continue
			var form:Dictionary=d.bodies[a.body-1]
			if form.kind not in ["shot","zone"] or form.has("pair_center") or form.has("axis_site") or form.has("at_site") or form.has("flight"):continue
			var origin:=""
			var parent:=false
			if a.at=="owner" or (rule.source==0 and a.at=="impact" and rule.event=="cast"):
				origin=say("From you","От тебя")
			elif rule.source>0 and rule.source<=d.bodies.size() and a.at=="impact" and rule.event in ["timer","spawn","distance"]:
				parent=true
				origin=say("From familiar","От спутника") if d.bodies[rule.source-1].kind=="actor" else say("From parent","От источника")
			elif a.at=="impact" and rule.event in ["contact","hit","death"]:
				origin=say("At impact","При попадании")
			else:continue
			var direction:=""
			if form.kind=="shot":
				if a.heading=="nearest" and a.angle==0:direction=say("nearest foe","ближайший враг")
				elif a.heading=="nearest" and a.angle==8:direction=say("away from nearest foe","от ближайшего врага")
				elif a.heading=="move" and a.angle==0:direction=say("movement direction","по ходу движения")
				elif a.heading=="move" and a.angle==8:direction=say("opposite movement","против хода")
				elif a.heading=="radial" and a.count==1:
					direction={0:say("right","вправо"),4:say("down","вниз"),8:say("left","влево"),12:say("up","вверх")}.get(a.angle,"")
				elif a.heading=="radial" and a.count>1:direction=say("radial fan","по кругу")
			var item:=say("shot","снаряд") if form.kind=="shot" else say("field","поле")
			var quantity:=say("%d × %s","%d × %s")%[a.count,item]
			var timing:=""
			if rule.event=="timer":
				timing=say("up to %d bursts every %s","до %d серий каждые %s")%[rule.repeat,Ui.seconds(rule.gap)] if rule.repeat>1 and rule.gap>0 else say("after %s","через %s")%Ui.seconds(rule.at+rule.delay)
			elif rule.event=="spawn":timing=say("on appearance","при появлении")
			elif rule.event=="distance":timing=say("along its path","по его пути")
			var bits:=PackedStringArray([origin+" → "+quantity])
			if timing!="":bits.append(timing)
			if direction!="":bits.append(direction)
			rows.append({"parent":parent,"text":" · ".join(bits)})
	if rows.is_empty():return ""
	# A descendant source is more informative than a plain cast line.
	for row in rows:
		if row.parent:return row.text
	return rows.front().text

# A normal campaign offer shows real compiled effect units at the actual
# triggering event, not an unconditional damage promise or the wish text.
static func compact_effects(s:Dictionary)->String:
	var d:Dictionary=s.effective
	var lines:=PackedStringArray()
	var seen:={}
	for rule in d.rules:
		for action in rule.actions:
			if action.kind!="apply" or action.payload<1 or action.payload>d.payloads.size():continue
			var key:=[rule.event,action.payload,rule.get("branch",{}).get("slot",0),rule.get("condition",""),rule.tests]
			if seen.has(key):continue
			seen[key]=true
			var trigger:=term(rule.event)
			var slot:int=rule.get("branch",{}).get("slot",0)
			if slot>0:trigger="ABCD"[slot-1]+" · "+trigger
			if rule.has("condition"):trigger+=" · "+_guard(rule.condition)
			var parts:=_effects(d.payloads[action.payload-1],d.get("channels",[]))
			if not parts.is_empty():lines.append(trigger+": "+parts)
	if lines.is_empty():return summary(s)
	if lines.size()>2:return "\n".join(lines.slice(0,2))+"\n"+say("More in Details.","Подробнее в описании.")
	return "\n".join(lines)

static func limits(s: Dictionary) -> String:
	var b: Dictionary = s.bounds
	var text := say("Power %d/%d. Up to %d damage in %d effect applications. Ends within %s.",
		"Сила %d/%d. До %d урона за %d применений. Завершение за %s.") % [b.power,b.budget,b.damage,b.applications,Ui.seconds(b.last)]
	if b.catches:
		text += say(" Needs incoming fire. Up to %d catches."," Нужен обстрел. До %d перехватов.") % b.catches
	if b.control:
		text += say(" Bosses resist capture, stun, fear, panic and charm."," Боссы неуязвимы для захвата, оглушения, страха, паники и чар.")
	if b.heal10:
		if s.effective.bodies.any(func(item):return item.get("utility",{}).get("kind") in ["restore","sanctuary","mend"]):
			text += say(" You and your allies share 8 HP of spell healing per rolling 3 seconds."," Вы и союзники делите 8 HP лечения заклинаниями за любые 3 секунды.")
			var plan: Dictionary = b.get("recovery",{})
			if plan.get("only",false):
				text += say(" Healing waits when the pool is empty."," Если запас пуст, лечение ждёт его пополнения.")
			if plan.has("wait_ticks") and s.trigger=="invoke":
				text += say(" For sustained healing, space casts 3 seconds apart."," Для непрерывного лечения делайте паузу в 3 секунды.")
			elif plan.has("wait_ticks"):
				text += say(" Doses can overlap the shared healing limit."," Часть лечения может не пройти из-за общего лимита.")
		else: text += say(" Healing needs a successful return."," Для лечения нужен успешный возврат.")
	if b.get("barrier",0)>0: text += say(" Unused protection fades with its source."," Защита исчезает вместе с источником.")
	if b.get("travel",0)>0: text += say(" Movement does not prevent damage."," Во время движения ты уязвим.")
	if b.get("retrievals",0)>0: text += say(" Only loose crystals can be collected."," Можно собрать только выпавшие кристаллы.")
	if s.copy_id!="":
		text += say(" Uses your previous launch."," Использует предыдущий запуск.")
	return text

static func change_value(field: String, amount: int) -> String:
	match field:
		"cadence","life","hop","slow_time","stun","hold","fear","panic","charm","shrink","transfigure",\
		"windup","gap","window","sense","rehit","conceal","outbound": return Ui.seconds(amount)+" (%d "%amount+say("ticks)","т.)")
		"push","pull","reach","radius","width","outer","burst","acquire","proximity","seek_range","orbit",\
		"span","travel","utility_range": return str(amount)+say(" px"," пкс")
		"sweep": return str(amount)+"°"
		"seek_turn","angular": return str(amount)+say("°/s","°/с")
		"speed_up","growth","speed": return str(amount)+say(" px/s"," пкс/с")
		"heal","ward","recovery","vitality","catch_limit": return str(amount)+" HP"
		"wall_gain": return "+"+str(amount)+"%"
		"slow","attack_speed_pct": return str(amount)+"%"
	return str(amount)

static func _rate_note(intervals) -> String:
	if intervals==null: return say("Gun timing depends on your loadout","Интервал зависит от оружия")
	if intervals.is_empty(): return say("Applies when you equip or borrow a gun","После покупки или получения оружия")
	var parts := PackedStringArray()
	var changed := false
	for item in intervals:
		var label := Ui.word(item[0])+" "+str(item[1])
		if item[1]!=item[2]:
			label += "→"+str(item[2])
			changed = true
		if not parts.has(label): parts.append(label)
	var line := say("Ticks between shots","Тактов между выстрелами") if changed else say("Same interval in ticks for now","Интервал в тактах пока прежний")
	return line+" · "+", ".join(parts)

static func delta(card: Dictionary, stats: Dictionary, intervals = null) -> String:
	var c: Dictionary = card.change
	var field: String = c.field
	var before: int
	var after: int
	if c.id<0:
		before = roundi(stats[field]*(100 if field=="attack_speed_pct" else 1))
		after = before+card.delta
	else:
		before = card.before
		after = card.after
	if field in ["cadence","life","hop"]: return Ui.seconds(before)+"   →   "+Ui.seconds(after)
	var text := change_value(field,before)+"   →   "+change_value(field,after)
	if field=="attack_speed_pct": text += "   ·   "+_rate_note(intervals)
	return text

static func _form(d: Dictionary, id: int) -> String:
	if id>0 and id<=d.bodies.size() and d.bodies[id-1].get("shape",{}).get("kind")=="strip":
		return say("Trail ","След ")+str(id)
	return _entity(d,id)

static func _mode_label(r: Dictionary) -> String:
	if not r.has("branch"): return ""
	var slot: String = "ABCD"[r.branch.slot-1]
	match r.branch.mode:
		"manual": return say("Mode ","Режим ")+slot
		"seeded": return say("Random ","Случайный ")+slot
		"sequence": return say("Turn ","Ход ")+slot
	return say("All looks","Все облики")

static func upgrade_name(c: Dictionary, spell) -> String:
	if spell==null or c.id<=0: return Ui.word(c.field)
	if c.field=="radius":
		var b: Dictionary = spell.data.effective.bodies[c.id-1]
		if b.get("utility",{}).get("kind") in ["sanctuary","mend"] and b.kind=="zone":
			return say("Healing radius","Радиус лечения")
		return say("Contact radius","Радиус касания")
	if c.field=="pulse":
		var r: Dictionary = spell.data.effective.rules[c.id-1]
		if r.actions.any(func(a):return a.kind=="create" and spell.data.effective.bodies[a.body-1].kind=="shot"):
			return say("Firing pulses","Залпы")
	return Ui.word(c.field)

static func _utility_scope(utility: Dictionary) -> String:
	match utility.get("kind",""):
		"restore","sanctuary": return say("heals you","лечит тебя")
		"mend": return say("heals a companion","лечит спутника")
		"guard_helper": return say("protects a companion","защищает спутника")
		"barrier","refill_barrier": return say("protects you","защищает тебя")
		"retrieve": return say("collects crystals","сбор кристаллов")
		"exchange": return say("swap","обмен местами")
		"lure": return say("decoy","приманка")
		"veil": return say("concealment","скрытность")
		"evade","dash","glide","recoil","grapple","steer","backtrack": return _feature(utility.kind)
	return ""

static func scope(c: Dictionary, spell) -> String:
	if c.field=="attack_speed_pct": return say("Guns only","Только оружие")
	if c.id<0: return Ui.sentence("run")
	if spell==null: return Ui.sentence("magic")
	var d: Dictionary = spell.data.effective
	if c.field=="cadence": return Ui.sentence("magic")+" · "+Ui.trigger(spell.data.trigger)
	var parts := PackedStringArray()
	var body := Draft.Edits.part(c.field)=="bodies"
	var rule := Draft.Edits.part(c.field)=="rules"
	var rules := []
	for index in d.rules.size():
		var r: Dictionary = d.rules[index]
		if (rule and c.id==index+1) or (not rule and r.actions.any(func(a):return a.get("body" if body else "payload")==c.id)):
			rules.append(r)
	if rules.is_empty(): return Ui.sentence("magic")
	var first: Dictionary = rules[0]
	var branch := _mode_label(first)
	if branch!="": parts.append(branch)
	if body:
		parts.append(_form(d,c.id))
		var utility: Dictionary = d.bodies[c.id-1].get("utility",{})
		var operation := _utility_scope(utility)
		if operation!="": parts.append(operation)
		if c.field=="windup": parts.append(say("longer recovery","дольше отдых"))
		if c.field=="sweep": parts.append(say("+1 hit limit","+1 к лимиту ударов"))
		if c.field=="outbound": parts.append(say("more time to return","дольше на возврат"))
	elif rule:
		var carrier := Draft.Edits.binding(spell.data,c)
		parts.append(_form(d,carrier.body))
		if c.field in ["hop","relay"]: parts.append(say("Chain reaction","Цепная реакция"))
		else: parts.append(term(first.event))
		if first.select.kind=="near": parts.append(term(first.select.order))
		if c.field=="targets" and first.select.kind=="near": parts.append(say("per search","за поиск"))
		if c.field=="pulse": parts.append(say("if active","пока действует"))
		if c.field=="threshold": parts.append(say("paid together","расход за раз"))
	else:
		var p: Dictionary = d.payloads[c.id-1]
		if rules.size()>1:
			parts.append(_entity(d,-c.id)+" · "+say("all uses","все применения"))
		else:
			parts.append(_form(d,first.source)+" "+term(first.event))
			# An actor can pay several separate packets on the same event.
			if d.payloads.size()>1: parts.append(_entity(d,-c.id))
			var target: String = first.select.kind
			if target=="near": parts.append(term(first.select.order))
			elif target!="subject": parts.append(term(target))
		if c.field in ["burn","burn_ticks"]:
			var dose := Draft.Graph.named(p.effects,"burn")
			parts.append(_effect_name(p,dose)+(" ×"+str(dose.ticks) if c.field=="burn" else " · "+str(dose.amount)+" HP"))
		if c.field=="damage":
			if p.share: parts.append(say("total · %d%% shared","всего · %d%% делится")%p.share)
			var spent := Draft.Graph.named(p.effects,"consume")
			if not spent.is_empty(): parts.append(say("spends %d marks","тратит меток %d")%spent.amount)
		if c.field=="slow": parts.append(say("half on bosses","на боссах вдвое слабее"))
		if c.field in ["pull","push"]+Draft.Edits.DURATIONS: parts.append(term("ordinary"))
	if rules.size()==1:
		if first.has("condition"): parts.append(_guard(first.condition))
		if first.tests.any(func(test):return test.kind=="ordinary") and term("ordinary") not in parts: parts.append(term("ordinary"))
	if spell.data.trigger=="weapon_hit": parts.append(Ui.trigger("weapon_hit"))
	return " · ".join(parts)

static func differences(s: Dictionary, prior, replacing := true) -> String:
	if prior==null: return say("Uses this visit’s free binding. Your weapons stay equipped.",
		"Использует бесплатную привязку этого визита. Оружие останется.")
	var old: Dictionary = prior.data
	var lines := PackedStringArray()
	if replacing: lines.append(say("Replaces ","Заменит ")+spell_name(old)+". "+summary(old).trim_suffix(".")+".")
	if old.trigger!=s.trigger: lines.append(Ui.trigger(old.trigger)+" → "+Ui.trigger(s.trigger))
	if old.cooldown!=s.cooldown: lines.append(Ui.word("cadence")+" "+Ui.seconds(old.cooldown)+" → "+Ui.seconds(s.cooldown))
	if old.bounds.damage!=s.bounds.damage:
		lines.append(say("Damage cap ","Предел урона ")+str(old.bounds.damage)+" → "+str(s.bounds.damage))
	if replacing and not old.upgrades.is_empty():
		for u in old.upgrades:
			var step := Draft.value(old,u)
			var base: int = old.source.cast.cooldown if u.field=="cadence" else Draft.value({"effective":old.source},u)
			var removed := say("Lost bonus","Потеря бонуса")+" · "+scope(u,prior)+" · "+upgrade_name(u,prior)+" "+change_value(u.field,base)+" → "+change_value(u.field,step)
			if not lines.has(removed): lines.append(removed)
	if not replacing:
		var older := timeline(old)
		var newer := timeline(s)
		for row in older:
			if row not in newer: lines.append("−  "+row)
		for row in newer:
			if row not in older: lines.append("+  "+row)
		if old.art!=s.art: lines.append(say("Appearance changed.","Вид изменён."))
		if old.mechanics!=s.mechanics and older==newer and old.trigger==s.trigger and old.cooldown==s.cooldown:
			lines.append(say("Combat rules changed. Check the details before binding.","Правила боя изменились. Проверь подробности перед привязкой."))
	if lines.is_empty(): return say("Same mechanics.","Механика та же.")
	return "\n".join(lines)

static func _effect(p: Dictionary, e: Dictionary) -> String:
	var kind: String = e.kind
	match kind:
		"damage":
			var paid := Draft.Graph.direct_units(p)
			return "%d "%paid+_effect_name(p,e).to_lower()
		"slow": return term(kind)+" %d%% · "%e.amount+Ui.seconds(e.duration)
		"stun","hold": return term(kind)+" "+Ui.seconds(e.duration)
		"fear": return say("Flee for ","Бегство на ")+Ui.seconds(e.duration)
		"panic": return say("Run erratically for ","Паника на ")+Ui.seconds(e.duration)
		"shrink": return say("Half size and speed, no attacks for %s","Вдвое меньше и медленнее, без атак на %s")%Ui.seconds(e.duration)
		"transfigure": return say("Take the striking form’s appearance, stay still and harmless for %s","Облик ударившей формы, неподвижность и безвредность на %s")%Ui.seconds(e.duration)
		"charm": return say("Join your side for %s, up to one 6 HP strike","Союзник на %s, один удар до 6 HP")%Ui.seconds(e.duration)
		"burn": return _effect_name(p,e)+" %d × %d / "%[e.ticks,e.amount]+Ui.seconds(e.interval)
		"streak": return term(kind)+" × %d"%e.threshold
		"mark","consume": return term(kind)+"  %d"%e.amount
		"heal": return say("Heal up to %d HP","Восстановить до %d HP") % e.amount
		"push","pull": return term(kind)+"  "+change_value(kind,e.amount)
	return term(kind)

static func _effects(p: Dictionary, channels := []) -> String:
	var pieces := PackedStringArray()
	for e in p.effects:
		var label := _effect(p,e)
		# Isolated effect summaries can omit the compiled status channel.
		if e.kind=="burn" and e.get("channel",0)>0 and e.channel<=channels.size():
			label += say(" per foe and source"," на цель и источник") if channels[e.channel-1].stack=="source" else say(" per foe"," на цель")
			label += say(" · repeat hits refresh expiry only"," · повтор продлевает срок без новых доз")
		pieces.append(label)
	if p.share: pieces.append(say("split %d%% with up to %d others","раздать %d%% ещё максимум %d целям") % [p.share,p.neighbors])
	if p.leech: pieces.append(say("save %d%% of actual HP loss","сохранить %d%% снятого HP") % p.leech)
	return ", ".join(pieces)

static func _entity(d: Dictionary, index: int) -> String:
	if index==0: return say("Spell","Заклинание")
	if index==100: return say("Echo","Эхо")
	if index<0: return say("Effect %d","Эффект %d")%(-index)
	return term(d.bodies[index-1].kind)+" "+str(index)

static func _action(d: Dictionary, a: Dictionary) -> String:
	match a.kind:
		"create":
			var loc: String = term(a.at)
			if a.at.begins_with("out") or a.at.begins_with("slot"): loc = say("saved position","сохранённое место")
			var heading := term(a.heading)
			if a.heading=="radial" and a.angle in [4,8,12]:
				heading = {4:say("down","вниз"),8:say("left","влево"),12:say("up","вверх")}[a.angle]
			elif a.angle==8 and a.heading=="nearest": heading = say("away from nearest foe","от ближайшего врага")
			elif a.angle==8 and a.heading=="move": heading = say("backward","назад")
			elif a.angle: heading += " +%s°"%str(a.angle*22.5)
			if a.offset: heading += say(" · start %d px out"," · отступ %d пкс")%a.offset
			var form: Dictionary = d.bodies[a.body-1]
			if a.count>1 and form.get("path",{}).get("approach",0)>0:
				heading += say(" · contact begins in orbit"," · контакт после выхода на орбиту")
			if form.has("hinge"): heading += say(" · closing towards the middle"," · смыкаются к центру")
			elif form.has("pair_center"): heading = say("midpoint of two nearby ordinary foes","между двумя ближайшими обычными врагами")
			elif form.get("layout","")=="span":
				heading += say(" · two anchors up to 160 px apart"," · две опоры на расстоянии до 160 пкс")
			elif form.has("layout"):
				heading += say(" · row, 44 px apart"," · шеренга, шаг 44 пкс") if form.layout=="row" else say(" · column, 44 px apart"," · колонна, шаг 44 пкс")
			elif form.has("flight"):
				if a.count>1: heading += say(" · spread 16 px"," · шаг 16 пкс")
			elif a.count>1: heading += " · %d°"%(a.spread if a.spread else 360)
			return "%d × "%a.count+_entity(d,a.body)+" · "+loc+" · "+heading
		"convert": return say("raise an ally","вызвать союзника")+" · "+_entity(d,a.body)
		"link": return say("connect","связать")+" · "+_entity(d,a.body)
		"apply": return _entity(d,-a.payload)+" · "+_effects(d.payloads[a.payload-1],d.channels)
		"travel":
			return say("signal every %s, up to %d hops / %d visits","сигнал через %s, до %d переходов / %d касаний") % [Ui.seconds(a.delay),a.hops,a.visits]
		"add","consume": return term(a.kind)+" "+str(a.amount)
		"phase","role": return term(a.kind)+" "+str(a.value)
		"anchor": return term(a.kind)+" · "+term(a.frame)
		"transfer": return say("move to other gate","перейти в другие врата")
	return term(a.kind)

static func _guard(test: String) -> String:
	var words := {
		"ordinary":["a non-boss foe","обычный враг"],"boss":["a boss","босс"],
		"foe_moving":["a moving foe","движущийся враг"],"foe_still":["a stationary foe","неподвижный враг"],
		"wounded":["a wounded foe","раненый враг"],"ahead":["a foe ahead","враг впереди"],
		"behind":["a foe behind","враг позади"],"close":["a foe within 128 px","враг в радиусе 128 пкс"],
		"distant":["a foe beyond 128 px","враг дальше 128 пкс"],"injured":["missing health","потеря здоровья"],
		"half_hp":["half health or less","половина здоровья или меньше"],"healthy":["full health","полное здоровье"],
		"still":["standing still for 0.3s","стоять 0,3 с"],"moving":["movement","движение"],
		"approaching":["moving toward the nearest foe","движение к ближайшему врагу"],
		"every_third_step":["every third 48 px stride when ready","каждый третий шаг по 48 пкс, когда готово"],
		"every_fifth_step":["every fifth 48 px stride when ready","каждый пятый шаг по 48 пкс, когда готово"],
		"every_second_cast":["every second cast","каждое второе применение"],
		"every_third_cast":["every third cast","каждое третье применение"],
		"every_fourth_cast":["every fourth cast","каждое четвёртое применение"],
		"retreating":["moving away from the nearest foe","движение от ближайшего врага"],
		"walked":["a recent path to retrace","недавний путь для возврата"],
		"near_wall":["a wall within 96 px","стена ближе 96 пкс"],"crowded":["3+ foes within 128 px","3+ врага в радиусе 128 пкс"],
		"source_clear":["no foes within 96 px of the source","нет врагов в радиусе 96 пкс от источника"],
		"source_near":["a foe within 96 px of the source","враг в радиусе 96 пкс от источника"],
		"isolated":["at most 1 foe within 128 px","не более 1 врага в радиусе 128 пкс"],
		"foe_near":["a foe within 128 px","враг в радиусе 128 пкс"],
		# Existing runtime unavailable reasons, not spell schema additions.
		"no_route":["a safe escape route from nearby danger","безопасный путь от ближайшей опасности"],
		"crowd_limit":["fewer nearby hazards","меньше опасностей рядом"],
		"recovery_window":["a fresh recovery window","время для нового восстановления"]}
	return say(words[test][0],words[test][1])

static func _condition(f: Dictionary) -> String:
	match f.kind:
		"shot": return say("shot up to %d damage","снаряд до %d урона")%f.max_hp
		"phase","role": return term(f.kind)+" "+str(f.value)
		"leg","credit": return term(f.kind)+" · "+term(f.value)
		"mark","amount": return term(f.kind)+" ≥ "+str(f.min)
		"generation": return term(f.kind)+" ≤ "+str(f.max)
		"distance": return say("within %d px","в радиусе %d пкс") % f.reach
		"coverage": return term(f.kind)+" × %d / "%f.count+Ui.seconds(f.rearm)
		"before": return term(f.kind)+" "+Ui.seconds(f.age)
	return term(f.kind)

static func _utility(u: Dictionary) -> String:
	match u.kind:
		"guard_helper":
			if u.order=="nearest":
				return say("absorb up to %d total damage for the companion nearest you in this cast","поглотить до %d урона за ближайшего к вам спутника этого призыва")%u.hp
			return say("absorb up to %d total damage for the companion farthest from you in this cast","поглотить до %d урона за самого далёкого от вас спутника этого призыва")%u.hp
		"barrier": return say("absorb up to %d damage for you","поглотить до %d урона за тебя")%u.hp
		"refill_barrier":
			return say("shield %d HP and refill up to 4 HP per crystal (%d within %d px)",
				"сохранить щит на %d ед., до 4 ед. за кристалл (%d в радиусе %d пкс)")%[u.hp,u.limit,u.radius]
		"mend": return say("heal one other wounded companion up to %d HP after 0.2 s nearby","лечить другого раненого спутника на %d ОЗ после 0,2 с рядом")%u.hp
		"sanctuary": return say("restore up to %d HP once after standing inside for 0.2 s","один раз восстановить до %d ОЗ после 0,2 с внутри")%u.hp
		"restore": return say("restore up to %d HP","восстановить до %d HP")%u.hp
		"recoil": return say("push you back up to %d px opposite the attack","оттолкнуть тебя назад до %d пкс")%u.distance
		"glide": return say("carry you up to %d px over 0.8s","пронести тебя до %d пкс за 0,8 с")%u.distance
		"steer": return say("boost your movement by up to %d px over 0.8s while you steer","ускорить тебя в выбранном направлении, до %d пкс за 0,8 с")%u.distance
		"evade": return say("move you up to %d px when there is more space away from enemies","увести тебя от врагов на расстояние до %d пкс, если есть место")%u.distance
		"grapple": return say("pull you toward the struck foe by up to %d px","подтянуть тебя к задетому врагу на расстояние до %d пкс")%u.distance
		"lure": return say("lure up to %d ordinary foes for %s while the decoy lasts, contact still hurts","отвлечь до %d обычных врагов на %s, пока есть приманка, контакт опасен")%[u.limit,Ui.seconds(u.ticks)]
		"veil": return say("hide you from up to %d ordinary foes for %s while inside, contact still hurts","скрыть тебя в поле от обычных врагов (до %d) на %s, касание опасно")%[u.limit,Ui.seconds(u.ticks)]
		"dash": return say("dash up to %d px","сделать рывок до %d пкс")%u.distance
		"backtrack": return say("retrace up to %d px of your last second of movement","пройти обратно до %d пкс своего пути за секунду")%u.distance
		"exchange": return say("swap with a non-boss within %d px","поменяться местами с обычным врагом в %d пкс")%u.reach
		"retrieve": return say("collect up to %d materials within %d px","собрать до %d кристаллов в %d пкс")%[u.limit,u.radius]
	return ""

static func _region(b: Dictionary) -> String:
	if b.region=="outside":
		return say("foes beyond %d px up to %d px","враги дальше %d пкс и до %d пкс")%[Options.boundary(b),b.shape.radius]
	return say("foes within %d px","враги в радиусе %d пкс")%b.shape.radius

static func _body(d: Dictionary, id: int) -> String:
	var b: Dictionary = d.bodies[id-1]
	var parts := PackedStringArray([_entity(d,id),Ui.seconds(b.life)])
	if b.has("region"): parts.append(_region(b))
	if b.has("push_direction"):
		parts.append({"along_aim":say("push along the launch direction","толчок по направлению запуска"),
			"away_from_owner":say("push away from you","толчок от тебя"),"scatter":say("fling in a random direction","бросок в случайном направлении")}[b.push_direction])
	if b.has("visits"): parts.append(say("visits up to %d ordinary defeat sites within 480 px in order, while alive","по очереди посещает до %d мест гибели обычных врагов в радиусе 480 пкс, пока жив")%b.visits)
	if b.has("recoverable"): parts.append(say("walk over 44 px away, then within 24 px to recover","отойди дальше 44 пкс и вернись в радиус 24 пкс для подбора"))
	if b.has("hinge"): parts.append(say("blades close together","клинки смыкаются"))
	if b.has("axis_site"): parts.append(_axis_site(b))
	if b.kind=="actor" and b.get("utility",{}).get("kind") in ["mend","sanctuary"]: parts.append(say("healing reach 84 px","радиус лечения 84 пкс"))
	if b.has("at_center"): parts.append(say("fixed at the middle of the arena","в центре арены"))
	if b.has("fear_center"): parts.append(say("fear follows this source, then its last position","враги бегут от источника или места его исчезновения"))
	if b.has("at_site"): parts.append(_fixed_site(d,id,true))
	if b.has("pair_center"): parts.append(say("only the chosen pair","только выбранная пара"))
	if b.has("utility"): parts.append(_utility(b.utility))
	if b.has("fetch"): parts.append(say("must approach within 14 px to collect","подбирает с расстояния 14 пкс"))
	if b.has("recipient"):
		parts.append(say("only the triggering foe","только исходная цель") if b.recipient=="same_foe" else
			say("excludes the triggering foe","исключает исходную цель"))
	if b.has("handoff"):
		parts.append(say("rests 0.2s then passes to a new foe","через 0,2 с передаётся новому врагу"))
	if b.has("ramp"):
		var change := say("+15% base speed","скорость +15% от базовой")
		if b.ramp.stat=="slowdown": change = say("−15% base speed","скорость −15% от базовой")
		if b.ramp.stat=="radius":
			change = say("+%d px radius","радиус +%d пкс")%(18 if b.kind=="zone" else 10)
		if b.ramp.stat=="reach": change = say("+12 px reach next strike","дальность следующего удара +12 пкс")
		var cause: String = {"hero_hurt":say("each hit you survive while it lives","потери здоровья, пока объект жив"),
			"absorb":say("each absorbed hit","поглощения удара"),
			"block":say("each absorption or interception","поглощения удара или перехвата"),
			"hit_streak":say("a successful strike","удачного удара"),"distance":say("72 px of travel","каждых 72 пкс пути"),
			"catch":say("each interception","перехвата"),"return":say("each return","возвращения"),
			"retrieve":say("each pickup","подбора"),"hit":say("each hit","попадания")}[b.ramp.on]
		if b.ramp.stat=="reach": cause = say("a successful strike","удачного удара")
		parts.append(change+say(" after %s, up to %d levels"," после %s, до %d уровней")%[cause,b.ramp.levels])
		if b.ramp.on=="hit_streak": parts.append(say("a miss resets reach","промах сбрасывает дальность"))
		if b.ramp.on=="distance": parts.append(say("starts fresh each flight","заново при запуске"))
		if b.ramp.on=="return": parts.append(say("automatic return powers later flights","автовозврат усиливает следующие полёты"))
	if b.has("orbit_shift"):
		parts.append(say("widens as you move","расширяется при движении") if b.orbit_shift=="out" else say("narrows as you move","сужается при движении"))
	if b.has("vitality"): parts.append(say("%d HP · vulnerable to contact and shots ≤ 16","%d HP · уязвим при контакте и для выстрелов ≤ 16")%b.vitality)
	if b.kind=="link":
		parts.append(say("span ≤ %d px, contact radius %d px","длина ≤ %d пкс, радиус касания %d пкс") % [b.span,b.width])
		if b.sense_until>0: parts.append(say("senses until ","ощущает до ")+Ui.seconds(b.sense_until))
	if b.has("path"):
		var path: Dictionary = b.path
		var shape: Dictionary = b.shape
		parts.append(term(_motion(d,id)))
		if b.get("only_victim",false): parts.append(say("only the attached foe","только выбранный враг"))
		if b.has("guidance") and b.get("recipient")!="same_foe":
			var order := {"nearest":term("nearest"),"largest":term("largest"),"smallest":term("smallest"),"strongest":say("highest HP","больше всего HP"),
				"weakest":say("lowest HP","меньше всего HP"),"farthest":say("farthest","самый дальний")}
			parts.append(say("when pursuit starts · ","при начале погони · ")+order[b.guidance.order])
			if b.guidance.contact=="locked": parts.append(say("hits only its chosen foe","бьёт только выбранную цель"))
		for step in b.get("steps",[]):
			var label: String = {"dwell":say("pause","пауза"),"straight":term("line"),
				"homing":term("seek"),"return":term("return")}[step.motion]
			parts.append(Ui.seconds(step.age)+" → "+label)
		if b.has("flight"):
			var ticks := clampi(51-roundi(path.speed/25.0),24,42)
			parts.append(say("lands in %s within 480 px, then touches foes","приземление через %s в пределах 480 пкс, затем касания")%Ui.seconds(ticks))
		elif path.has("speed"): parts.append(say("%d px/s","%d пкс/с")%path.speed)
		if path.kind=="follow": parts.append(say("%d px behind","позади на %d пкс")%path.distance)
		if path.has("angular"): parts.append(say("%d°/s","%d°/с")%path.angular)
		if path.kind=="orbit" and not b.has("curve") and not b.has("orbit_shift"):
			parts.append(say("up to %d°","до %d°")%floori(absi(path.angular)*b.life/60.0))
		if path.has("legs"): parts.append(say("up to %d legs","до %d отрезков")%path.legs)
		if b.has("walls"):
			parts.append(say("wall reflections ≤ %d","отражения от стен ≤ %d")%b.walls.bounces)
			if b.walls.gain:
				parts.append(say("+%d%% per wall, up to 900 px/s","+%d%% за стену, до 900 пкс/с")%b.walls.gain)
				if b.walls.reset=="hit": parts.append(say("resets on hit","сброс при попадании"))
		if path.has("age"): parts.append(say("turn at ","возврат через ")+Ui.seconds(path.age))
		match shape.kind:
			"disk": parts.append(say("radius %d px","радиус %d пкс")%shape.radius)
			"annulus": parts.append(say("ring radius %d px","радиус кольца %d пкс")%shape.start if b.has("band") else say("ring %d → %d px","кольцо %d → %d пкс")%[shape.start,shape.end])
			"strip": parts.append(say("trail %d px wide","ширина следа %d пкс")%shape.width)
			"sector":
				parts.append(say("reach %d px · %d°","размах %d пкс · %d°")%[shape.reach,shape.angle])
				parts.append(say("windup %s / hit %s / recover %s","замах %s / удар %s / отдых %s") % [
					Ui.seconds(shape.windup),Ui.seconds(shape.active),Ui.seconds(shape.recovery)])
	return " · ".join(parts)

static func timeline(s: Dictionary) -> PackedStringArray:
	var d: Dictionary = s.effective
	var rows := PackedStringArray()
	for i in d.bodies.size(): rows.append(_body(d,i+1))
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		var cue := _entity(d,r.source)+" · "+term(r.event)
		if r.has("branch"): cue = "ABCD"[r.branch.slot-1]+" · "+cue
		if r.has("condition"): cue += " · "+_guard(r.condition)
		if r.has("hit_number"): cue += " #"+str(r.hit_number)
		if r.has("one_in"): cue += say(" · 50% per hit"," · 50% за попадание")
		if r.event=="timer": cue += " "+Ui.seconds(r.at)
		if r.event=="distance": cue += " "+change_value("reach",r.at)
		for f in r.tests: cue += ", "+_condition(f)
		var target := term(r.select.kind)
		if r.select.kind=="members": target = term(r.select.order)+" · "+_entity(d,r.select.body)
		if r.select.kind=="near":
			target = term(r.select.order)+" · "+change_value("reach",r.select.radius)
		if r.select.has("limit"): target += say(" · up to %d targets"," · до %d целей")%r.select.limit
		if r.select.kind!="self": cue += " / "+target
		if r.delay>0: cue += " +"+Ui.seconds(r.delay)
		if r.repeat>1: cue += " × %d / "%r.repeat+Ui.seconds(r.gap)
		if r.rehit>0: cue += say(" · rehit after "," · повтор через ")+Ui.seconds(r.rehit)
		var ops := PackedStringArray()
		for a in r.actions: ops.append(_action(d,a))
		var usage: Dictionary = s.bounds.rules[i]
		# Safety reservations may exceed what the emitting actors can deliver.
		var q: int = usage.priced if r.source<0 else usage.quota
		cue += "   →   "+"  +  ".join(ops)
		cue += say("  (up to %d per cast)","  (до %d за запуск)") % q
		rows.append(cue)
		if not d.copy.is_empty() and d.copy.rule==i+1:
			rows.append(say("Echo previous launch after ","Повторить прошлый запуск через ")+Ui.seconds(d.copy.delay))
	return rows
