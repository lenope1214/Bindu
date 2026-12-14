class_name Vary
## 판마다 다른 흐름 (2026-10-31 사용자 요청 "최고점이 하나로 수렴하지 않게", 시험).
## 기획 docs/vary.md. 세 가지를 일반 판(랭크·도파민)에 얹는다. 멀티플레이·첫 판(튜토리얼)은 끔.
## 1) 봉인: 판 시작 때 속성·공격방식·연계 몇 개가 이번 판 선택지에 안 나온다. 25·50웨이브에 하나씩 풀린다.
##    2026-11-01 사용자 요청 "봉인을 기본 대신 모드로": 모드 "봉인"(Modes seal)을 켠 판에만. 흐름(vary_on)과 따로.
## 2) 웨이브 이벤트: 10웨이브마다 다음 10웨이브에 걸리는 사건 하나 (한 웨이브 전에 예고).
## (3) 적응 구체(피해 1위 속성·공격방식에 저항)는 2026-12-14 사용자 요청으로 뺐다: 1위 피해가 갑자기 꺾이는 구간이 생겼다.
## 수치는 온라인 패치 rules의 vary_* 키 (Rules.TUNE).

const EVENTS := {
	"eclipse": {"name": "일식", "desc": "빛 피해 -{m}%, 어둠 피해 +{p}%"},
	"white": {"name": "백야", "desc": "어둠 피해 -{m}%, 빛 피해 +{p}%"},
	"flow": {"name": "속성의 날", "desc": "{up} 피해 +{p}%, {down} 피해 -{m}%"},
	"form": {"name": "공격방식의 날", "desc": "{up} 피해 +{p}%, {down} 피해 -{m}%"},
	"gold": {"name": "황금 무리", "desc": "처치 점수 x2, 구체 속도 +15%"},
	"shell": {"name": "굳은 구체", "desc": "모든 구체가 굳셈(밀기·감속·기절·냉기 절반), 체력 -15%"},
	"swarm": {"name": "둘로 나뉘는 구체", "desc": "모든 구체가 죽으면 둘로 나뉨, 체력 -25%"},
}
const EVENT_IDS := ["eclipse", "white", "flow", "form", "gold", "shell", "swarm"]
const UNSEAL_WAVES := [25, 50]

static var on := false  # 이벤트·적응 (흐름)
static var seal_on := false  # 봉인 모드 (Modes "seal")
static var sealed := {"elem": [], "pat": [], "link": []}
static var event := {}  # 지금 걸린 이벤트 {"id", "el": {속성: 배율}, "pt": {공격방식: 배율}}
static var next_event := {}  # 예고된 다음 이벤트


## 새 판. use: 이 판에 켤지 (main이 멀티·튜토리얼을 거른다)
static func new_run(use: bool) -> void:
	on = use and Rules.t("vary_on") > 0.0 and OS.get_environment("VARY") != "0"
	seal_on = use and Modes.has("seal")
	sealed = {"elem": [], "pat": [], "link": []}
	event = {}
	next_event = {}
	if not seal_on:
		return
	# 맵 친화 카드(MapRule)는 봉인하지 않는다
	sealed["elem"] = _pick(_no_aff("elem", Elem.ALL), int(Rules.t("vary_seal_elem")))
	sealed["pat"] = _pick(_no_aff("pat", Pat.PATTERN_IDS.slice(1)), int(Rules.t("vary_seal_pat")))
	sealed["link"] = _pick(_no_aff("link", Pat.LINK_IDS), int(Rules.t("vary_seal_link")))


static func _no_aff(kind: String, arr: Array) -> Array:
	return arr.filter(func(x): return not MapRule.is_aff(kind, x))


static func _pick(arr: Array, n: int) -> Array:
	var a := arr.duplicate()
	a.shuffle()
	return a.slice(0, clampi(n, 0, a.size() - 1))  # 하나는 늘 남긴다


static func is_sealed(kind: String, id: Variant) -> bool:
	return sealed.has(kind) and id in sealed[kind]


## 봉인 안 된 것만 (모두 봉인이면 원래 목록)
static func open(kind: String, arr: Array) -> Array:
	if count() == 0:
		return arr
	var out := arr.filter(func(x): return not x in sealed[kind])
	return out if not out.is_empty() else arr


static func count() -> int:
	return sealed["elem"].size() + sealed["pat"].size() + sealed["link"].size()


## 봉인 글: "불·물 · 혼불·벽 · 협공"
static func sealed_text() -> String:
	var parts := PackedStringArray()
	if not sealed["elem"].is_empty():
		parts.append("·".join(sealed["elem"].map(func(e): return Elem.NAMES[e])))
	if not sealed["pat"].is_empty():
		parts.append("·".join(sealed["pat"].map(func(p): return Pat.pname(p))))
	if not sealed["link"].is_empty():
		parts.append("·".join(sealed["link"].map(func(l): return Pat.LINKS[l]["name"])))
	return " / ".join(parts)


# ---------- 쉬는 시간 ----------

## 쉬는 시간 시작 (w: 방금 끝낸 웨이브). 알릴 글 목록을 돌려준다.
static func rest(w: int) -> Array:
	var msgs: Array = []
	if w in UNSEAL_WAVES and count() > 0:
		var kinds := sealed.keys().filter(func(k): return not sealed[k].is_empty())
		var k: String = kinds.pick_random()
		var id: Variant = sealed[k].pick_random()
		sealed[k].erase(id)
		msgs.append("봉인 풀림: %s" % _name(k, id))
	if not on:
		return msgs
	var every := maxi(2, int(Rules.t("vary_event_every")))
	if w >= every and w % every == 0:
		if next_event.is_empty():
			next_event = _roll_event()  # 예고 없이 시작한 판 (10웨이브 시작 등)
		event = next_event
		next_event = {}
		msgs.append("이벤트 %s (웨이브 %d~%d): %s" % [ename(event), w + 1, w + every, edesc(event)])
	if (w + 1) % every == 0 and next_event.is_empty():
		next_event = _roll_event()
		msgs.append("웨이브 %d 뒤 이벤트 %s: %s" % [w + 1, ename(next_event), edesc(next_event)])
	return msgs


static func _name(k: String, id: Variant) -> String:
	match k:
		"elem": return Elem.NAMES[id]
		"pat": return Pat.pname(id)
	return Pat.LINKS[id]["name"]


static func _k() -> float:
	return Rules.t("vary_event_k") * (1.5 if Rules.version == 3 else 1.0)  # 도파민 모드는 더 요란하게


static func _roll_event() -> Dictionary:
	var ids := EVENT_IDS.duplicate()
	if not event.is_empty():
		ids.erase(event["id"])  # 같은 이벤트 연달아 안 나옴
	var id: String = ids.pick_random()
	var k := _k()
	var ev := {"id": id, "el": {}, "pt": {}}
	match id:
		"eclipse":
			ev["el"] = {Elem.LIGHT: 1.0 - k, Elem.DARK: 1.0 + k}
		"white":
			ev["el"] = {Elem.DARK: 1.0 - k, Elem.LIGHT: 1.0 + k}
		"flow":
			var es := Elem.ALL.duplicate()
			es.shuffle()
			ev["el"] = {es[0]: 1.0 + k, es[1]: 1.0 + k, es[2]: 1.0 - k}
		"form":
			var ps: Array = Pat.PATTERN_IDS.duplicate()
			ps.shuffle()
			ev["pt"] = {ps[0]: 1.0 + k, ps[1]: 1.0 + k, ps[2]: 1.0 - k}
	return ev


static func ename(ev: Dictionary) -> String:
	return EVENTS[ev["id"]]["name"] if not ev.is_empty() else ""


static func edesc(ev: Dictionary) -> String:
	if ev.is_empty():
		return ""
	var up := PackedStringArray()
	var down := PackedStringArray()
	var p := 0
	var m := 0
	for e in ev["el"]:
		(up if ev["el"][e] > 1.0 else down).append(Elem.NAMES[e])
	for id in ev["pt"]:
		(up if ev["pt"][id] > 1.0 else down).append(Pat.pname(id))
	for v in ev["el"].values() + ev["pt"].values():
		if v > 1.0:
			p = roundi((v - 1.0) * 100)
		else:
			m = roundi((1.0 - v) * 100)
	return EVENTS[ev["id"]]["desc"].format({"up": "·".join(up), "down": "·".join(down), "p": p, "m": m})


# ---------- 효과 ----------

static func ev_id() -> String:
	return event.get("id", "") if on else ""


static func hp_k() -> float:
	match ev_id():
		"shell": return 0.85
		"swarm": return 0.75
	return 1.0


static func spd_k() -> float:
	return 1.15 if ev_id() == "gold" else 1.0


static func score_k() -> float:
	return 2.0 if ev_id() == "gold" else 1.0


static func all_sturdy() -> bool:
	return ev_id() == "shell"


static func all_split() -> bool:
	return ev_id() == "swarm"


## 오브젝트 피해 배율: 이벤트(속성은 레벨 몫만큼).
static func tower_mul(els: Dictionary, pattern: String) -> float:
	if not on:
		return 1.0
	var L := 0
	for e in els:
		L += els[e]
	if L <= 0:
		return 1.0
	var f := 1.0
	if not event.is_empty():
		if not event["el"].is_empty():
			var s := 0.0
			for e in els:
				s += els[e] * event["el"].get(e, 1.0)
			f *= s / L
		f *= event["pt"].get(pattern, 1.0)
	return f


# ---------- 저장 ----------

static func save() -> Dictionary:
	return {"on": on, "seal": seal_on, "sealed": sealed, "event": _ev_out(event), "next": _ev_out(next_event)}


## 이어하기 저장·서버 기록용: 사전 키가 숫자(속성)면 JSON에서 글자가 되므로 [키, 값] 목록으로
static func _ev_out(ev: Dictionary) -> Dictionary:
	if ev.is_empty():
		return {}
	return {"id": ev["id"], "el": ev["el"].keys().map(func(k): return [k, ev["el"][k]]), "pt": ev["pt"]}


static func _ev_in(v: Variant) -> Dictionary:
	if not v is Dictionary or not EVENTS.has(v.get("id", "")):
		return {}
	var ev := {"id": v["id"], "el": {}, "pt": {}}
	for p in v.get("el", []):
		if p is Array and p.size() == 2 and int(p[0]) in Elem.ALL:
			ev["el"][int(p[0])] = float(p[1])
	var pt: Variant = v.get("pt", {})
	if pt is Dictionary:
		for id in pt:
			if id in Pat.PATTERN_IDS:
				ev["pt"][id] = float(pt[id])
	return ev


static func load_from(g: Variant) -> void:
	new_run(false)
	if not g is Dictionary:
		return
	# 봉인은 모드라 흐름과 따로 (0.6.x 저장은 흐름이 켜졌으면 봉인도 있었음)
	var s: Variant = g.get("sealed", {})
	if s is Dictionary:
		sealed["elem"] = Array(s.get("elem", [])).map(func(x): return int(x)).filter(func(x): return x in Elem.ALL)
		sealed["pat"] = Array(s.get("pat", [])).filter(func(x): return x in Pat.PATTERN_IDS)
		sealed["link"] = Array(s.get("link", [])).filter(func(x): return x in Pat.LINK_IDS)
	seal_on = g.get("seal", count() > 0)
	if not g.get("on", false):
		return
	on = true
	event = _ev_in(g.get("event"))
	next_event = _ev_in(g.get("next"))
	# 예전 저장의 적응 저항(ae·ap·hist)은 버린다 (적응 구체 제거, 2026-12-14)


## 서버 판 기록용 (detail.vary)
static func record() -> Dictionary:
	if not on and not seal_on:
		return {}
	return {"seal_e": sealed["elem"].map(func(e): return Patch.ELEM_KEYS[Elem.ALL.find(e)]), "seal_p": sealed["pat"], "seal_l": sealed["link"],
		"event": ev_id()}
