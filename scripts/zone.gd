class_name Zone
extends Node2D
## 바닥에 남는 효과(지나간 자리 장판, 블랙홀, 바위 벽, 물 흐름 물길). kind로 구분한다.
## 지나간 자리 장판(trail)은 탄 하나가 지나온 점들을 들고, 점마다 life만큼 남는다. sub: puddle(투척 장판).
## 물길(rill, 물 특징 흐름: 날아가는 공격이 지나간 길에만)의 세기는 amt.
## 오브젝트에서 고정된 거리(사거리 끝·착지 자리)에 생기는 장판은 만들지 않는다 (ELEM-10, Tower.FORM_ZONES).

var kind := "burn"
var level := 1
var radius := 55.0
var life := 4.0
var max_life := 4.0
var owner_tower: Tower
var t := 0.0
var tick := 0.0
var hp := 1.0  # 바위 벽
var dead := false
var src := ""  # 피해 출처 (Tower.src 키, 비면 직접 타격)
var amt := 1.0  # 물길 세기 (Share.k 물)
var rill_cd := {}  # 물길·핏자국: 구체 → 다시 효과를 줄 수 있는 남은 수명
var maker: Object = null  # 핏자국·묻은 장판을 남긴 구체 (자기 것은 밟지 않음)
var elem := -1  # smear: 묻은 속성 (Side.smear, 물·독·불)
var boost := 1.0  # 축적·삼연이 실린 장판·바위·블랙홀 (Tower.fire_boost)
var vel := Vector2.ZERO  # 움직이는 장판 (블랙홀, 물 흐름)
var dir := Vector2.RIGHT
var r0 := 0.0  # 블랙홀 처음 반지름
var shrink := 1.0  # 블랙홀이 줄어드는 정도 (자람·멀리로 덜 줄어듦)
var pull := 80.0  # 블랙홀 끌기 (초당)
var path_acc := 0.0
var eaten := 0  # 블랙홀 안에서 죽은 구체 수: 하나마다 더 작아지고 터질 때 세짐
var eaten_set := {}
var store := 0.0  # 중력 우물: 안 구체가 남에게 받은 피해에서 모은 양 (끝에 터질 때 나눠 넣음)
var absorb := 0.0  # 중력 우물: 모으는 비율
var sub := ""  # trail: puddle·burn
var pts := PackedVector2Array()  # trail: 지나온 점 (오래된 것부터)
var born := PackedFloat32Array()  # trail: 점이 생긴 시각 (t)
var pk := PackedFloat32Array()  # trail: 점마다 피해 몫 (투척 장판이 멀리 남긴 점은 약함, Tower.far_k)
var orb_k := {}  # trail: trail_orbs가 고른 구체마다 닿은 점 중 가장 센 몫
var feeding := true  # trail: 탄이 아직 날아가며 점을 더하는 중
var dps := 0.0  # trail: 안에 있는 구체에 초당 피해 (레벨 배율 전)
var pl := PackedFloat32Array()  # 핏자국: 점마다 남는 시간
var pid := PackedInt32Array()  # 핏자국: 점 번호 (구체마다 점별 0.5초 쿨)
var next_pid := 0
var pt_cd := {}  # 핏자국: 구체 → {점 번호: 다시 효과를 줄 수 있는 시각 t}
var hit_acc := 0.0  # 블랙홀: 피해를 묶어 주는 시간 (0.1초마다)
var redraw_acc := 0.0
const GORE_PTS := 80  # 핏자국 한 줄에 남는 점 최대
const WELL_HIT_DT := 0.1  # 블랙홀 피해·감속을 이만큼 모아 한 번에 (끌기는 매 프레임)

## 효과 줄이기(설정)에서 옅게 그리는 장판: 물길·투척 장판. 블랙홀·바위 벽은 막거나 끌어서 그대로
const SOFT := ["trail", "rill", "gore", "smear"]
## 모양이 바뀌지 않고 옅어지기만 하는 장판: 한 번 그리고 self_modulate로 옅게 (물길이 100개 가까이 깔려 매 프레임 다시 그리던 것). 바위 벽은 아예 그대로
const STILL := ["rill"]
## 구체 자신이 지나간 길에 남는 장판 (피 핏자국, Share.gore). 오브젝트와 고정 거리가 아니다 (ELEM-10)
## 핏자국은 구체 하나에 장판 하나: 지나온 점을 들고 점마다 따로 사라진다 (예전엔 점마다 장판이라 수백 개가 쌓여 렉, 2026-11-06)
## smear: 섞인 보조 공격 장판 던지기 (Side.smear) — 던져 묻힌 구체가 지나간 길에만
const ORB_PATH := ["gore", "smear"]


func setup(k: String, l: int, tower: Tower) -> void:
	kind = k
	level = l
	owner_tower = tower
	match k:
		"vortex":
			radius = 100.0 + 10.0 * (l - 1); max_life = 3.0
		"rill":
			radius = 22.0; max_life = 1.0
		"gore":
			radius = 16.0; max_life = Share.GORE_T
		"smear":
			radius = 20.0; max_life = Side.SMEAR_LIFE
		"rock":
			radius = Rules.t("wall_r"); max_life = 12.0; hp = Rules.t("wall_hp") * l
			if is_instance_valid(tower):
				max_life *= tower.sz()  # 크기: 벽이 오래·단단하게 (반지름만 커지면 2개에 +3%였다, 2026-11-01)
				hp *= tower.sz()
	# 공격방식이 만든 장판은 크기 강화를 받는다
	if k in ["rock", "vortex"] and is_instance_valid(tower):
		radius *= tower.sz()
	life = max_life


## 지나간 자리 장판: s = puddle(투척 장판, 공격방식). 탄이 add_pt로 점을 더한다.
func trail(s: String) -> void:
	sub = s
	radius = Tower.lob_r(level); max_life = Tower.LOB_LIFE; dps = Tower.LOB_DPS
	if is_instance_valid(owner_tower):
		radius *= owner_tower.sz()
	max_life *= MapRule.trail_k()  # 회랑: 지나간 자리 장판이 오래 남는다
	life = max_life
	position = Vector2.ZERO


func add_pt(p: Vector2, k := 1.0) -> void:
	pts.append(p)
	born.append(t)
	pk.append(k)
	life = max_life


## 핏자국 줄: 구체 o가 남긴다 (Share.gore가 점을 더함)
func gore_path(o: Object) -> void:
	maker = o
	position = Vector2.ZERO
	feeding = true


func add_gore_pt(p: Vector2, k: float, lifetime: float) -> void:
	pts.append(p)
	born.append(t)
	pk.append(k)
	pl.append(lifetime)
	pid.append(next_pid)
	next_pid += 1
	if pts.size() > GORE_PTS:
		_drop_pts(pts.size() - GORE_PTS)
	queue_redraw()


func _drop_pts(n: int) -> void:
	pts = pts.slice(n)
	born = born.slice(n)
	pk = pk.slice(n)
	if kind in ORB_PATH:
		pl = pl.slice(n)
		pid = pid.slice(n)


## 점들이 걸친 격자 칸의 구체 중 점 하나에라도 닿은 구체 (핏자국)
func path_orbs(main) -> Array:
	var out: Array = []
	if pts.is_empty():
		return out
	var g: float = main.GRID
	var pad := radius + 32.0
	var cells := {}
	for p in pts:
		for x in range(floori((p.x - pad) / g), floori((p.x + pad) / g) + 1):
			for y in range(floori((p.y - pad) / g), floori((p.y + pad) / g) + 1):
				cells[Vector2i(x, y)] = true
	for key in cells:
		var cell = main.combat_system.grid.get(key)
		if not cell:
			continue
		for o in cell:
			if is_instance_valid(o) and not o.is_queued_for_deletion() and o != maker:
				out.append(o)
	return out


## 지나간 자리 장판 안의 구체. 점들이 걸친 격자 칸을 한 번씩만 모아 그 안의 구체를 점과 비교한다.
func trail_orbs(main) -> Array:
	var out: Array = []
	orb_k.clear()
	if pts.is_empty():
		return out
	var g: float = main.GRID
	var pad := radius + 32.0
	var cells := {}
	for p in pts:
		for x in range(floori((p.x - pad) / g), floori((p.x + pad) / g) + 1):
			for y in range(floori((p.y - pad) / g), floori((p.y + pad) / g) + 1):
				cells[Vector2i(x, y)] = true
	for key in cells:
		var cell = main.combat_system.grid.get(key)
		if not cell:
			continue
		for o in cell:
			if not is_instance_valid(o) or o.is_queued_for_deletion():
				continue
			var rr: float = radius + o.radius()
			rr *= rr
			var best := -1.0
			for i in pts.size():
				if pk[i] > best and o.position.distance_squared_to(pts[i]) < rr:
					best = pk[i]
					if best >= 1.0:
						break
			if best >= 0.0:
				out.append(o)
				orb_k[o] = best
	return out


## 중력 우물 (블랙홀 공격방식, 2026-11-01): 그 자리에 머물며 가운데로 끌고, 남의 피해를 모았다가 끝에 터진다.

func well() -> void:
	var tw := owner_tower
	r0 = radius
	pull = Rules.t("well_pull")
	max_life = Rules.t("well_life")
	life = max_life
	absorb = Rules.t("well_absorb") + Rules.t("well_absorb_lv") * (level - 1)
	tw.main.wells = tw.main.wells.filter(func(w): return is_instance_valid(w) and not w.dead)  # 웨이브 끝에 그냥 지워진 우물
	tw.main.wells.append(self)


## 블랙홀(예전 이동형): 방향 d로 날아간다. 바람(멀리)은 빠르고 멀리, 나무(자람)·바람은 덜 줄고, 어둠(그림자)은 안에 든 구체에 표식.
func launch(d: Vector2) -> void:
	dir = d
	var tw := owner_tower
	vel = d * Rules.t("vortex_speed") * Rules.t("range_vortex")  # 사거리 배율은 속도로 (지속 시간은 그대로)
	shrink = 1.0
	pull = 80.0
	r0 = radius


func _p() -> float:
	return Tower.pw(level)


## 구체들에 효과를 준다. main이 웨이브 중 매 프레임 호출한다.
func affect(orbs: Array, delta: float) -> void:
	t += delta
	tick -= delta
	if kind in ORB_PATH:
		_gore_affect(orbs)
		return
	var well_dt := 0.0
	if kind == "vortex":
		hit_acc += delta
		if hit_acc >= WELL_HIT_DT:
			well_dt = hit_acc
			hit_acc = 0.0
	for o in orbs:
		# 지나간 자리 장판(trail)은 trail_orbs가 이미 골랐다. 나머지는 모두 원 안의 구체에만 듣는다:
		# 원 밖이면 match까지 가지 않는다 (불씨·물길이 한 번에 100개 가까이 깔려 장판 계산의 절반이던 것)
		if kind != "trail":
			var rr: float = radius + o.radius()
			if o.position.distance_squared_to(position) >= rr * rr:
				continue
		match kind:
			"trail":
				# 오브젝트 하나의 띠가 겹쳐도 한 구체는 한 조각에 한 번만
				if not is_instance_valid(owner_tower) or owner_tower.trail_hit.get(o, -1) == owner_tower.main.sim_id:
					continue
				if owner_tower.trail_hit.size() > 300:
					owner_tower.trail_hit.clear()  # 죽은 구체가 쌓이지 않게 (한 조각의 중복만 막으면 됨)
				owner_tower.trail_hit[o] = owner_tower.main.sim_id
				_hit(o, dps * _p() * delta * _rapid() * orb_k.get(o, 1.0), delta * 3.0)
			"vortex":
				# 중력 우물: 가운데로 끈다 (안에서 죽은 구체마다 +10%, 최대 +50%), 가운데 둘레는 느리게
				var v: Vector2 = position - o.position
				o.push(v.limit_length(pull * (1.0 + minf(0.1 * eaten, 0.5)) * delta))
				if well_dt <= 0.0:
					continue  # 피해·감속은 0.1초마다 모아서 (구체 100개 넘게 매 프레임 피해 계산 전체를 돌던 것)
				if v.length() < Rules.t("well_core"):
					o.slow(0.5, 0.2)
				_hit(o, Rules.t("vortex_dmg") * _p() * well_dt, well_dt * 3.0)
				if o.hp <= 0.0 and not eaten_set.has(o):
					eaten_set[o] = true
					eaten += 1
			"rill":
				# 물 흐름: 지나간 길 물길을 밟은 구체에 오브젝트 효과 (같은 구체는 0.5초에 한 번)
				if is_instance_valid(owner_tower) and (not rill_cd.has(o) or life <= rill_cd[o]):
					rill_cd[o] = life - 0.5
					o.slow(Share.RILL_SLOW, Share.RILL_T)  # 효과와 따로 늘 느려짐 (제어 회복 2026-11-04)
					Share.carry(owner_tower, o, Share.WATER_F * amt, "share:water", position, 1.0 - life / maxf(max_life, 0.01))
			"rock":
				var away: Vector2 = (o.position - position).normalized()
				o.position = position + away * (radius + o.radius())
				o.root(0.1, false)
				o.amp["hold"] = [Rules.t("wall_hold"), Rules.t("wall_hold_t"), owner_tower, "pat:wall"]  # 붙잡기: 막힌 구체는 받는 피해 +
				# 속사는 바위를 다시 세우는 속도에만 (2026-12-14 사용자: 재건·피해 둘 다 곱해 속사 벽만 너무 셌다)
				_hit(o, Rules.t("wall_dmg") * Tower.pw(level) * delta, delta * 3.0)
				hp -= Rules.t("wall_drain") * (3.0 if o.kind == Orb.Kind.BOSS else 1.0) * delta
	if kind == "rock" and hp <= 0.0:
		life = 0.0


## 핏자국: 점마다 같은 구체는 0.5초에 한 번 (예전 점마다 장판일 때와 같음), 남긴 구체는 빼고
func _gore_affect(orbs: Array) -> void:
	if not is_instance_valid(owner_tower):
		return
	if pt_cd.size() > 300:
		pt_cd.clear()  # 죽은 구체가 쌓이지 않게
	for o in orbs:
		if o == maker or o.hp <= 0.0:
			continue
		var rr: float = radius + o.radius()
		rr *= rr
		for i in pts.size():
			if o.position.distance_squared_to(pts[i]) >= rr:
				continue
			var cd: Dictionary = pt_cd.get(o, {})
			if cd.get(pid[i], -1.0) > t:
				continue
			if cd.size() > 24:
				for key in cd.keys():
					if key < pid[0]:
						cd.erase(key)
			cd[pid[i]] = t + 0.5
			pt_cd[o] = cd
			var stg := clampf((t - born[i]) / maxf(pl[i], 0.01), 0.0, 1.0)
			if kind == "smear":
				Side.smear_step(owner_tower, o, elem, pts[i], stg)
			else:
				Share.gore_step(owner_tower, o, pk[i], pts[i], stg)
			if o.hp <= 0.0:
				break


## main이 웨이브 중 호출한다(배속이면 한 프레임에 여러 번).
func step(delta: float) -> void:
	if kind in ORB_PATH:
		t += delta
		var drop := 0
		while drop < pts.size() and t - born[drop] >= pl[drop]:
			drop += 1
		if drop > 0:
			_drop_pts(drop)
			queue_redraw()
		if kind == "smear":
			feeding = is_instance_valid(maker) and not maker.is_queued_for_deletion() and maker.hp > 0.0 and maker.smear_t > 0.0 and maker.smear_zone == self
		else:
			feeding = is_instance_valid(maker) and not maker.is_queued_for_deletion() and maker.hp > 0.0 and maker.gore_t > 0.0 and maker.gore_zone == self
		if pts.is_empty() and not feeding:
			queue_free()
			return
		redraw_acc += delta
		if redraw_acc >= 0.15:  # 옅어지는 것만: 자주 다시 그리지 않는다
			redraw_acc = 0.0
			queue_redraw()
		return
	if kind == "trail":
		t += delta
		# 다 사라진 앞쪽 점은 버린다
		var drop := 0
		while drop < pts.size() and t - born[drop] >= max_life:
			drop += 1
		if drop > 0:
			pts = pts.slice(drop)
			born = born.slice(drop)
			pk = pk.slice(drop)
		if pts.is_empty() and not feeding:
			queue_free()
		queue_redraw()
		return
	life -= delta
	if vel != Vector2.ZERO:
		position += vel * delta
		if kind == "vortex" and r0 > 0.0:
			radius = r0 * (1.0 - 0.6 * shrink * (1.0 - life / max_life) - 0.06 * eaten)
			if radius <= r0 * 0.3:
				life = 0.0  # 많이 먹으면 그 자리에서 터진다
			path_acc += vel.length() * delta
			if path_acc >= 70.0 and is_instance_valid(owner_tower):
				path_acc -= 70.0
				owner_tower.form_path(position)
	if life <= 0.0:
		_end()
		queue_free()
	if kind in STILL:
		self_modulate.a = clampf(life / max_life, 0.0, 1.0)  # 모양은 그대로, 옅어지기만: 다시 그리지 않는다
	elif kind != "rock":
		queue_redraw()


## 사라질 때: 블랙홀 붕괴, 바위 벽 무너짐.
func _end() -> void:
	if dead or not is_instance_valid(owner_tower):
		return
	dead = true
	var tw := owner_tower
	match kind:
		"vortex":
			if r0 <= 0.0:
				return
			tw.main.wells.erase(self)
			var inside: Array = []
			for o in tw._combat_port.near(position, radius + 30.0):
				if o.hp > 0.0 and o.position.distance_to(position) < radius + o.radius():
					inside.append(o)
			# 모은 피해는 안에 있는 구체에 나눠 넣는다 (이미 배율이 다 곱해진 피해라 그대로)
			var share := store / inside.size() if not inside.is_empty() else 0.0
			for o in inside:
				tw.hit(o, Rules.t("vortex_end") * _p() * (1.0 + minf(0.1 * eaten, 0.5)) * boost)
				if share > 0.0 and o.hp > 0.0:
					_hurt(o, share)
			tw._spawning_port.burst(position, Elem.COLORS[Elem.DARK], 10, 120.0)
		"rock":
			# 무너지거나 사라질 때 둘레 구체에 돌 파편 피해 (2026-11-01 사용자 "벽 대폭 상향")
			if Rules.t("wall_break") > 0.0:
				for o in tw._combat_port.near(position, radius + 60.0):
					if o.hp > 0.0 and o.position.distance_to(position) < radius + 40.0 + o.radius():
						_hit(o, Rules.t("wall_break") * _p(), 1.0)
				tw._spawning_port.burst(position, Elem.COLORS[Elem.EARTH], 8, 100.0)


func _draw() -> void:
	var a := 1.0 if kind in STILL else clampf(life / max_life, 0.0, 1.0)
	match kind:
		"trail":
			_draw_trail()
		"vortex":
			draw_circle(Vector2.ZERO, radius, Color(Elem.COLORS[Elem.DARK], 0.12 * a))
			for i in 4:
				var pts := PackedVector2Array()
				for s in 16:
					var r := radius * (1.0 - s / 16.0)
					var ang := -t * 4.0 + i * TAU / 4 + s * 0.35
					pts.append(Vector2(cos(ang), sin(ang)) * r)
				draw_polyline(pts, Color(Elem.COLORS[Elem.DARK], 0.8 * a), 2.0)
			draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0))
		"rill":
			_ground(Elem.COLORS[Elem.WATER], a, 0.25)
		"gore":
			# 핏자국: 점마다 작은 핏방울 셋 (테두리 없이), 오래된 점일수록 옅게
			var bc: Color = Elem.COLORS[Elem.BLOOD]
			for i in pts.size():
				var pa := clampf(1.0 - (t - born[i]) / maxf(pl[i], 0.01), 0.0, 1.0)
				var q := pts[i]
				draw_circle(q, radius * 0.75, Color(bc, 0.45 * pa))
				draw_circle(q + Vector2(radius * 0.6, radius * 0.35), radius * 0.35, Color(bc, 0.4 * pa))
				draw_circle(q + Vector2(-radius * 0.5, -radius * 0.45), radius * 0.25, Color(bc, 0.4 * pa))
		"smear":
			# 묻은 장판: 점마다 그 속성 색 웅덩이, 오래된 점일수록 옅게
			var sc: Color = Elem.COLORS[elem] if elem >= 0 else Color(0.7, 0.8, 1.0)
			for i in pts.size():
				var pa := clampf(1.0 - (t - born[i]) / maxf(pl[i], 0.01), 0.0, 1.0)
				draw_circle(pts[i], radius * 0.9, Color(sc, 0.28 * pa))
				draw_circle(pts[i] + Vector2(radius * 0.4, -radius * 0.3), radius * 0.4, Color(sc, 0.35 * pa))
		"rock":
			var pts := PackedVector2Array()
			for i in 7:
				var ang := TAU * i / 7
				pts.append(Vector2(cos(ang), sin(ang)) * radius * (0.85 + 0.15 * sin(i * 3.7)))
			draw_colored_polygon(pts, Elem.COLORS[Elem.EARTH])
			pts.append(pts[0])
			draw_polyline(pts, Color(0.35, 0.25, 0.15), 2.0)


## 지나간 자리 장판: 점을 잇는 굵은 띠 (오래된 쪽일수록 옅게). 불은 작은 불꽃, 투척 장판은 거품.
func _draw_trail() -> void:
	if pts.size() == 0:
		return
	var c: Color = owner_tower.color() if is_instance_valid(owner_tower) else Color(0.7, 0.9, 0.3)
	var fill := 0.25
	var cols := PackedColorArray()
	for i in pts.size():
		cols.append(Color(c, fill * clampf(1.0 - (t - born[i]) / max_life, 0.0, 1.0)))
	if pts.size() == 1:
		draw_circle(pts[0], radius, cols[0])
	else:
		draw_polyline_colors(pts, cols, radius * 2.0)
		draw_circle(pts[0], radius, cols[0])
		draw_circle(pts[pts.size() - 1], radius, cols[pts.size() - 1])
	for i in range(0, pts.size(), 2):
		var a := clampf(1.0 - (t - born[i]) / max_life, 0.0, 1.0)
		var f := fmod(t * 0.9 + i * 0.37, 1.0)
		var p := pts[i] + Vector2(cos(i * 2.3), sin(i * 2.3)) * radius * fmod(i * 0.61, 0.7)
		draw_arc(p, 2.0 + f * 6.0, 0, TAU, 10, Color(c.lightened(0.3), a * (1.0 - f)), 1.5)


func _ground(c: Color, a: float, fill := 0.18) -> void:
	draw_circle(Vector2.ZERO, radius, Color(c, fill * a))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(c, 0.6 * a), 2.0)


## 공격방식 장판: 주인 오브젝트의 속성 부가효과까지 붙는다.
## 속사: 벽·투척 장판은 다시 세우거나 던지는 속도만 빨라지면 상한·겹침 때문에 거의 놀아서, 닿은 피해 속도에도 건다 (2026-11-01)
func _rapid() -> float:
	return 1.0 + Rules.rapid_k * owner_tower.mf("rapid") if is_instance_valid(owner_tower) else 1.0


func _hit(o: Orb, amount: float, k: float) -> void:
	if is_instance_valid(owner_tower):
		owner_tower.tag = src
		owner_tower.in_zone = true
		owner_tower.no_size = src.begins_with("share:")  # 특징이 만든 장판(물길·핏자국)은 크기 피해 없음
		owner_tower.hit(o, amount * boost, k, {}, false)
		owner_tower.no_size = false
		owner_tower.in_zone = false
		owner_tower.tag = ""
	else:
		o.hurt(amount)


func _hurt(o: Orb, amount: float) -> void:
	amount = o.hurt(amount, false, owner_tower)
	o.last_rx = src.begins_with("share:")
	if is_instance_valid(owner_tower):
		owner_tower.credit(amount, src if src != "" else "hit")
