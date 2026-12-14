class_name Gear
## 톱니 (연계 카드, 2026-12-14 사용자 기획, 같은 날 "붙여 놓아 망 넓히기"로 다시 기획).
## - 망이 없을 때 첫 톱니 카드는 오브젝트에 넣는다. 그 오브젝트(Tower.gear > 0)가 망의 시작점이 된다.
## - 망이 있으면 톱니 카드는 오브젝트에 넣지 않고, 이미 있는 톱니(시작 오브젝트·놓인 톱니·망에 닿은 오브젝트)에
##   붙여서 작은 톱니 gear_n개를 하나씩 놓는다 (session.gear_pts). 붙임 거리 gear_link 안이어야 맞물린다.
## - 놓인 톱니가 다른 오브젝트에 닿으면 그 오브젝트도 망에 들어온다 (톱니 카드를 안 넣어도).
## - 망 안 오브젝트 중 속성 레벨 합이 가장 높은 것(같으면 먼저 놓은 것)이 부모. 부모는 gear_t초마다
##   자기 속성을 넣은 순서대로 하나씩 내보내고, 그 속성은 톱니를 한 칸 gear_hop초씩 타고 퍼진다.
##   부모에서 d칸 떨어진 자리는 d x gear_hop초 전에 내보낸 것 중 가장 최근 것을 든다.
## - 받은 오브젝트는 부모 레벨의 절반(올림)을 빈칸에만(속성 종류 상한 안) 잠깐 갖고, 이미 있으면 레벨에 더한다. 대가 없음.
## 톱니는 공격하지 않고, 구체를 막지 않고, 장판도 없다. 온라인 패치: rules gear_t·gear_hop·gear_link·gear_n
const HIST_MAX := 24
const SIZE := 14.0  # 놓인 톱니 반지름 (그림·겹침 판정)
const TOWER_EXTRA := Tower.RADIUS - SIZE  # 오브젝트는 톱니보다 커서 그만큼 멀리서도 맞물린다


static func _extra(node: Variant) -> float:
	return TOWER_EXTRA if node is Tower else 0.0


static func _pos(node: Variant) -> Vector2:
	return node.position if node is Tower else node


## 두 마디가 맞물리는 중심 거리.
static func reach(a: Variant, b: Variant) -> float:
	return Rules.t("gear_link") + _extra(a) + _extra(b)


static func _towers(session: BinduSession) -> Array:
	var out: Array = []
	for t in session.towers.get_children():
		if not t.is_queued_for_deletion():
			out.append(t)
	return out


## 톱니 망이 있나 (톱니 카드를 넣은 오브젝트가 하나라도).
static func has_net(session: BinduSession) -> bool:
	return _towers(session).any(func(t): return t.gear > 0)


## 망 마디 모으기: 시작 오브젝트에서 맞물림을 따라 닿는 것 전부 (오브젝트·놓인 톱니 번호).
## 돌려주는 값: {"towers": [Tower], "pts": [int]}
static func net_nodes(session: BinduSession) -> Dictionary:
	var ts := _towers(session)
	var pts: Array = session.gear_pts
	var seen_t := {}
	var seen_p := {}
	var q: Array = []
	for t in ts:
		if t.gear > 0:
			seen_t[t] = true
			q.append(t)
	var qi := 0
	while qi < q.size():
		var c: Variant = q[qi]
		qi += 1
		var cp := _pos(c)
		for i in pts.size():
			if not seen_p.has(i) and cp.distance_to(pts[i]) < reach(c, pts[i]):
				seen_p[i] = true
				q.append(pts[i])
		for t in ts:
			if not seen_t.has(t) and cp.distance_to(t.position) < reach(c, t):
				seen_t[t] = true
				q.append(t)
	return {"towers": seen_t.keys(), "pts": seen_p.keys()}


## 놓을 자리 맞추기: p에서 가장 가까운 망 마디에 붙는 자리. 붙일 수 없으면 Vector2.INF.
static func snap(session: BinduSession, p: Vector2) -> Vector2:
	var net := net_nodes(session)
	var nodes: Array = []
	nodes.append_array(net["towers"])
	for i in net["pts"]:
		nodes.append(session.gear_pts[i])
	if nodes.is_empty():
		return Vector2.INF
	var best: Variant = null
	var bd := INF
	for n in nodes:
		var d := _pos(n).distance_to(p) - _extra(n)
		if d < bd:
			bd = d
			best = n
	var bp := _pos(best)
	var far := Rules.t("gear_link") + _extra(best) - 4.0
	var near := SIZE * 2.0 + 2.0 + _extra(best)
	var dist := bp.distance_to(p)
	if dist > far + 45.0:
		return Vector2.INF  # 너무 멀리 누름
	var u := (p - bp).normalized() if dist > 0.5 else Vector2.RIGHT
	var at := bp + u * clampf(dist, near, far)
	return at if spot_ok(session, at) else Vector2.INF


## 이 자리에 톱니를 놓을 수 있나 (전장 안, 중앙·오브젝트·다른 톱니와 겹치지 않음).
static func spot_ok(session: BinduSession, at: Vector2) -> bool:
	var fr: Rect2 = session.combat_system.field_rect().grow(-SIZE)
	if not fr.has_point(at) or at.distance_to(session.viewport_system.core()) < 50.0:
		return false
	for t in _towers(session):
		if at.distance_to(t.position) < Tower.RADIUS + SIZE + 2.0:
			return false
	for q in session.gear_pts:
		if at.distance_to(q) < SIZE * 2.0 - 1.0:
			return false
	return true


## 매 계산: 망을 다시 잇고, 부모를 정하고, 부모는 gear_t초마다 다음 속성을 내보낸다.
## 놓인 톱니마다 [부모, 칸 수]를 session.gear_ph에 둔다 (그림용).
static func tick(session: BinduSession, delta: float) -> void:
	var ts := _towers(session)
	for t in ts:
		t.gear_par = null
		t.gear_d = 0
	session.gear_ph = []
	session.gear_ph.resize(session.gear_pts.size())
	session.gear_edges = []
	if not ts.any(func(t): return t.gear > 0):
		return
	# 마디: 오브젝트 + 놓인 톱니. 맞물림으로 덩어리를 나누되 시작 오브젝트가 있는 덩어리만 돈다.
	var nodes: Array = []
	nodes.append_array(ts)
	nodes.append_array(session.gear_pts)
	var n := nodes.size()
	var nb: Array = []
	for i in n:
		nb.append([])
	for i in n:
		for j in range(i + 1, n):
			if _pos(nodes[i]).distance_to(_pos(nodes[j])) < reach(nodes[i], nodes[j]):
				nb[i].append(j)
				nb[j].append(i)
	var comp_of := PackedInt32Array()
	comp_of.resize(n)
	comp_of.fill(-1)
	var nt := ts.size()
	for s in nt:
		if comp_of[s] >= 0 or ts[s].gear <= 0:
			continue
		var comp: Array = [s]
		comp_of[s] = s
		var qi := 0
		while qi < comp.size():
			for j in nb[comp[qi]]:
				if comp_of[j] < 0:
					comp_of[j] = s
					comp.append(j)
			qi += 1
		var par: Tower = null
		for k in comp:
			if k >= nt:
				continue
			var o: Tower = ts[k]
			if par == null or o.total_level() > par.total_level() or (o.total_level() == par.total_level() and o.get_index() < par.get_index()):
				par = o
		var pi := ts.find(par)
		var dist := {pi: 0}
		var q: Array = [pi]
		qi = 0
		while qi < q.size():
			var c: int = q[qi]
			for j in nb[c]:
				if not dist.has(j):
					dist[j] = dist[c] + 1
					q.append(j)
			qi += 1
		for k in comp:
			for j in nb[k]:
				if j > k:
					session.gear_edges.append([_pos(nodes[k]), _pos(nodes[j]), _extra(nodes[k]), _extra(nodes[j])])
			if k < nt:
				ts[k].gear_par = par
				ts[k].gear_d = dist.get(k, 0)
			else:
				session.gear_ph[k - nt] = [par, dist.get(k, 0)]
		_advance(par, delta)


## 부모: 내보낸 속성은 나이를 먹고, gear_t초마다 다음 속성 하나를 내보낸다 (속성 넣은 순서대로 돌아가며).
static func _advance(par: Tower, delta: float) -> void:
	for h in par.gear_hist:
		h[2] += delta
	par.gear_acc += delta
	var iv := maxf(Rules.t("gear_t"), 0.2)
	if par.gear_hist.is_empty():
		par.gear_acc = iv  # 처음이면 바로 하나
	while par.gear_acc >= iv:
		par.gear_acc -= iv
		if par.order.is_empty():
			return
		var e: int = par.order[par.gear_i % par.order.size()]
		par.gear_i += 1
		par.gear_hist.push_front([e, ceili(par.lv(e) / 2.0), 0.0])
		if par.gear_hist.size() > HIST_MAX:
			par.gear_hist.resize(HIST_MAX)


## 놓인 톱니·망 그림 (전장 바닥, 오브젝트 아래). 든 속성 색으로 채우고 이웃 톱니와 반대로 돈다.
static func draw_net(session: BinduSession) -> void:
	var pts: Array = session.gear_pts
	if pts.is_empty():
		return
	var spin := Time.get_ticks_msec() / 1000.0 * 0.9
	for e in session.gear_edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var u := (b - a).normalized()
		var s0: float = SIZE + float(e[2]) + 3.0
		var s1: float = SIZE + float(e[3]) + 3.0
		if a.distance_to(b) > s0 + s1:
			session.draw_line(a + u * s0, b - u * s1, Color(Tower.GEAR_COL, 0.5), 3.0)  # 맞물림 축
	for i in pts.size():
		var p: Vector2 = pts[i]
		var ph: Variant = session.gear_ph[i] if i < session.gear_ph.size() else null
		var on: bool = ph != null and is_instance_valid(ph[0])
		var fill := Color(0.22, 0.22, 0.27)
		if on:
			var h: Array = ph[0].gear_at(ph[1])
			if not h.is_empty():
				fill = Elem.COLORS[h[0]]
		var dir := 1.0 if (int(ph[1]) % 2 == 0 if on else true) else -1.0
		session.draw_circle(p, SIZE * 0.62, Color(fill, 0.9 if on else 0.5))
		session.draw_polyline(Tower.gear_poly(p, SIZE, 8, spin * dir if on else 0.0), Color(Tower.GEAR_COL, 0.95 if on else 0.35), 2.0)
