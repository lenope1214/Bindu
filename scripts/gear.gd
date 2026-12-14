class_name Gear
## 톱니 (연계 카드, 2026-12-14 사용자 기획).
## - 톱니를 넣은 오브젝트에 작은 톱니가 줄줄이 붙는다. 톱니 Lv1·3·5가 될 때마다 그 오브젝트 속성 종류 수만큼 늘어난다 (최대 gear_max).
## - 거리 gear_r 안의 톱니 오브젝트끼리는 한 덩어리로 맞물린다. 속성 레벨 합이 가장 높은 오브젝트(같으면 먼저 놓은 것)가 부모.
## - 부모는 gear_t초마다 자기 속성을 넣은 순서대로 하나씩 내보낸다 (줄줄이). 내보낸 속성은 한 칸씩 물결처럼 퍼진다:
##   부모에서 d칸 떨어진 자리(맞물린 오브젝트는 덩어리 안 최단 칸 수, 작은 톱니는 자기 오브젝트 칸 + 순번)가 d번 전에 내보낸 속성을 든다.
## - 받은 속성 레벨은 부모 레벨의 절반(올림). 맞물린 오브젝트는 그 속성을 빈칸에만(3종 상한 안) 잠깐 갖고, 이미 있으면 레벨에 더한다. 겹침 대가 없음.
## - 작은 톱니는 든 속성 하나로 직선탄을 쏜다: 같은 공격방식 레벨 직선탄 x k_of(톱니 Lv, 속성 종류 수).
## 장판 없음. 온라인 패치: rules gear_t·gear_r·gear_k·gear_k_lv·gear_max
const HIST_MAX := 24
## 공격방식별 하나 과녁 세기 (직선탄 = 1). 작은 톱니 한 발은 직선탄 x 이 값이라, 공격방식이 무엇이든 자기 하나 과녁 피해/초의 같은 비율만큼 붙는다.
## 2026-12-14 tools/still_dps.gd (금속 Lv1, 공격방식 Lv4, 제자리 하나 과녁) 측정값 비율. 너무 작으면 톱니가 쓸모없어 0.15 아래로는 안 내린다.
static var REL := {"shot": 1.0, "spray": 0.45, "thorn": 0.51, "stream": 0.25, "chain": 0.2, "gust": 0.19, "shard": 0.66, "wall": 0.15,
	"vortex": 0.15, "laser": 0.23, "lob": 0.2, "iron": 0.17, "sonic": 0.3, "clock": 0.16, "wisp": 0.16}


static func rel(pat: String) -> float:
	return maxf(float(REL.get(pat, 0.3)), 0.15)


## 작은 톱니 수: Lv1·3·5 문턱마다 속성 종류 수만큼.
static func kids(lv: int, types: int) -> int:
	if lv <= 0:
		return 0
	var stages := 1 + (1 if lv >= 3 else 0) + (1 if lv >= 5 else 0)
	return mini(maxi(types, 1) * stages, int(Rules.t("gear_max")))


## 작은 톱니 한 발 피해 배율 (같은 레벨 직선탄 대비). 속성 종류 수로 나눠 개수가 늘어도 총량은 비슷하게.
static func k_of(lv: int, types: int) -> float:
	if lv <= 0:
		return 0.0
	return (Rules.t("gear_k") + Rules.t("gear_k_lv") * (lv - 1)) / maxi(types, 1)


## 매 계산: 덩어리를 다시 나누고, 부모는 gear_t초마다 다음 속성을 내보낸다.
static func tick(towers: Array, delta: float) -> void:
	var gs: Array = []
	for t in towers:
		if t.is_queued_for_deletion():
			continue
		if t.gear > 0:
			gs.append(t)
		else:
			t.gear_par = null
			t.gear_nb = []
	if gs.is_empty():
		return
	var r := Rules.t("gear_r")
	for t in gs:
		t.gear_nb = gs.filter(func(o): return o != t and o.position.distance_to(t.position) < r)
	var seen := {}
	for t in gs:
		if seen.has(t):
			continue
		# 덩어리 모으기
		var comp: Array = [t]
		seen[t] = true
		var qi := 0
		while qi < comp.size():
			for o in comp[qi].gear_nb:
				if not seen.has(o):
					seen[o] = true
					comp.append(o)
			qi += 1
		var par: Tower = comp[0]
		for o in comp:
			var a: int = o.total_level()
			var b: int = par.total_level()
			if a > b or (a == b and o.get_index() < par.get_index()):
				par = o
		# 부모에서 칸 수
		var dist := {par: 0}
		var q: Array = [par]
		qi = 0
		while qi < q.size():
			var c: Tower = q[qi]
			for o in c.gear_nb:
				if not dist.has(o):
					dist[o] = dist[c] + 1
					q.append(o)
			qi += 1
		for o in comp:
			o.gear_par = par
			o.gear_d = dist.get(o, 0)
		_advance(par, delta)


## 부모: gear_t초마다 다음 속성 하나를 내보낸다 (속성 넣은 순서대로 돌아가며).
static func _advance(par: Tower, delta: float) -> void:
	par.gear_acc += delta
	var iv := maxf(Rules.t("gear_t"), 0.2)
	if par.gear_hist.is_empty():
		par.gear_acc = iv  # 처음 톱니를 넣으면 바로 한 칸
	while par.gear_acc >= iv:
		par.gear_acc -= iv
		if par.order.is_empty():
			return
		var e: int = par.order[par.gear_i % par.order.size()]
		par.gear_i += 1
		par.gear_hist.push_front([e, ceili(par.lv(e) / 2.0)])
		if par.gear_hist.size() > HIST_MAX:
			par.gear_hist.resize(HIST_MAX)
