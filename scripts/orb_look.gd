class_name OrbLook
## 구체 상태·피격 그림 (2026-12-14). 두 갈래:
## - still(): 구체 _draw 안에서 그리는 멈춘 그림 = 정보. 상태가 걸렸다는 모양 자체라 '효과 끄기'에도 보인다.
##   구체는 상태가 바뀔 때만 다시 그리므로(Orb._redraw_if_changed) 여기서 읽는 값은 서명에도 넣는다.
## - anim(): 전장 OrbFx 층에서 한 번에 그리는 움직이는 꾸밈(불씨·물방울·거품·연기·파문·바람줄).
##   한 프레임 최대 cap()마리, 배속이 높으면 줄이고 x8부터·효과 끄기면 안 그린다.

const SQUASH_T := 0.18  # 맞고 움찔하는 시간 (노드 크기만 바꿔 다시 그리지 않음)
const BIG_MAX := 2  # 큰 그림(불꽃·얼음 덩어리·덩굴·잔상·현혹 잔상)은 둘까지, 나머지는 머리 위 점
const ANIM_CAP := 60
## 간단 그림: 화면 구체가 lite_on 이상(또는 x8)이면 몸을 상태 색 조각으로만 나눠 칠함 (lite_off 이하로 줄면 돌아옴).
## 2026-12-14 Mac 측정: 상태 그림이 구체 하나 그리기를 1.3.0의 약 2.5배로 늘려 후반 프레임이 무거웠다
static var lite_on := 60
static var lite_off := 45
static var lite := false
static var _lite_n := false  # 구체 수로 켜진 것 (사이를 둬서 깜빡이지 않게)


## 매 프레임 구체 수·배속으로 간단 그림 켜고 끄기. x8부터는 구체 수와 상관없이 간단 그림 (빨리 지나가 색으로만 알아보게)
static func update_lite(n: int, speed := 1.0) -> void:
	if not _lite_n and n >= lite_on:
		_lite_n = true
	elif _lite_n and n <= lite_off:
		_lite_n = false
	lite = _lite_n or speed >= 7.9


## 간단 그림의 상태 색 (앞 것부터 위에서 시계 방향 조각, 최대 4개)
static func lite_dots(o: Orb) -> Array:
	var out: Array = []
	if o.burn_t > 0.0: out.append(Elem.COLORS[Elem.FIRE])
	if o.poison_t > 0.0: out.append(Elem.COLORS[Elem.POISON])
	if o.frozen_t > 0.0 or o.chill >= 1.0: out.append(Elem.COLORS[Elem.ICE])
	if vine_n(o) > 0: out.append(Elem.COLORS[Elem.WOOD])
	if o.vuln_t > 0.0: out.append(Elem.COLORS[Elem.DARK])
	if o.bleed_t > 0.0: out.append(Elem.COLORS[Elem.BLOOD])
	if o.confuse_t > 0.0: out.append(Elem.COLORS[Elem.ILLUSION])
	if wet(o): out.append(Elem.COLORS[Elem.WATER])
	if o.root_timer > 0.0 and o.frozen_t <= 0.0: out.append(Elem.COLORS[Elem.EARTH])
	if out.size() > 4:
		out.resize(4)
	return out


## 간단 그림: 오브젝트 몸처럼 위에서부터 상태 색을 같은 몫의 부채꼴로 나눠 칠함 (하나면 원 전체)
static func lite_pie(ci: CanvasItem, cs: Array, rad: float) -> void:
	var n := cs.size()
	if n == 1:
		ci.draw_circle(Vector2.ZERO, rad, cs[0])
		return
	var span := TAU / n
	var steps := maxi(3, 12 / n)
	for k in n:
		var a0 := -PI / 2.0 + span * k
		var pts := PackedVector2Array([Vector2.ZERO])
		for i in steps + 1:
			pts.append(Vector2.from_angle(a0 + span * i / steps) * rad)
		ci.draw_colored_polygon(pts, cs[k])


## 움찔 세기: 맞은 직후 1 → 0, 살짝 되튐
static func squash_k(left: float) -> float:
	var u := 1.0 - clampf(left / SQUASH_T, 0.0, 1.0)
	return (1.0 - u) * cos(u * PI * 1.5)


## 한 프레임에 움직이는 꾸밈을 그릴 구체 수 (효과 끄기 0, 효과 줄이기 절반, x4 절반, x8부터 0)
static func cap(speed: float) -> int:
	if Meta.fx_off or speed >= 7.9 or lite:
		return 0
	var n := ANIM_CAP
	if speed >= 3.9:
		n /= 2
	if Meta.fx_low:
		n /= 2
	return n


## 구체 쪽 젖음: 감속인데 덩굴·냉기 때문이 아닌 것
static func wet(o: Orb) -> bool:
	return o.slow_timer > 0.0 and o.vine < 0.5 and o.chill < 0.5 and o.frozen_t <= 0.0


static func vine_n(o: Orb) -> int:
	return clampi(int(o.vine + 0.5), 0, 2)


static func chill_n(o: Orb) -> int:
	return clampi(int(o.chill), 0, 2)


## 서명에 더할 값 (상태 그림이 바뀌는 것만)
static func sig(o: Orb) -> int:
	return chill_n(o) + vine_n(o) * 3 + int(o.soul_t > 0.0) * 9 + int(wet(o)) * 18 + int(lite) * 36 + 1


## 큰 그림 우선순위 (얼음 덩어리 > 불꽃 > 덩굴 > 현혹 잔상 > 메아리 잔상). 앞 BIG_MAX개만 크게 그린다
static func bigs(o: Orb) -> Array:
	var out: Array = []
	if o.frozen_t > 0.0: out.append("frozen")
	if o.burn_t > 0.0: out.append("burn")
	if vine_n(o) > 0: out.append("vine")
	if o.confuse_t > 0.0: out.append("confuse")
	if o.echo_t > 0.0: out.append("echo")
	return out


## 크게 못 그려 머리 위 점으로 보일 상태 색 (현혹·메아리는 작은 표시가 따로 있어 점 없음)
static func dots(o: Orb) -> Array:
	var out: Array = []
	var rest := bigs(o).slice(BIG_MAX)
	if rest.has("burn"): out.append(Elem.COLORS[Elem.FIRE])
	if rest.has("vine"): out.append(Elem.COLORS[Elem.WOOD])
	return out


## 멈춘 상태 그림이 하나라도 있나 (없으면 still을 건너뜀: 후반 구체 대부분)
static func any(o: Orb) -> bool:
	return o.slow_timer > 0.0 or o.poison_t > 0.0 or o.vuln_t > 0.0 or o.chill >= 1.0 or o.frozen_t > 0.0 or o.burn_t > 0.0 \
		or o.vine >= 0.5 or o.confuse_t > 0.0 or o.echo_t > 0.0 or o.root_timer > 0.0 or o.stagger_t > 0.0 or o.root_immune > 0.0 \
		or o.bleed_t > 0.0 or o.soul_t > 0.0


## 미리 만든 그림 (반지름 1 기준 삼각형 묶음 + 꼭짓점 색). 한 번의 호출로 그린다
static var _burn_mesh: Array = []  # 몸 윗둘레 뒤에서 솟는 불꽃 혀 다섯 (몸이 뿌리를 가림)
static var _stun_mesh: Array = []  # 기절 별 셋
static var _illu_mesh: Array = []  # 현혹 반짝이 셋 (네 꼭짓점)
static var _crack_lines := PackedVector2Array()  # 약화 금 (갈라지는 선분 쌍)
const _NONE: Array = []
const B_FROZEN := 1
const B_BURN := 2
const B_VINE := 4
const B_CONFUSE := 8
const B_ECHO := 16


static func _mesh(polys: Array) -> Array:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for pc in polys:
		var poly: PackedVector2Array = pc[0]
		var tri := Geometry2D.triangulate_polygon(poly)
		for i in tri:
			idx.append(pts.size() + i)
		for q in poly:
			pts.append(q)
			cols.append(pc[1])
	return [idx, pts, cols]


## 둘레 각 a에서 바깥으로 솟는 불꽃 혀 (뿌리는 몸 안쪽 0.7, 끝은 위쪽으로 휨)
static func _tongue(a: float, ln: float, w: float) -> PackedVector2Array:
	var tip_a := lerp_angle(a, -PI / 2, 0.35)
	var offs := [-1.0, -0.8, -0.4, 0.0, 0.4, 0.8, 1.0]
	var rads := [0.7, 1.0, 1.0 + ln * 0.6, 1.0 + ln, 1.0 + ln * 0.6, 1.0, 0.7]
	var pts := PackedVector2Array()
	for j in 7:
		var u := absf(offs[j])
		var ang: float = lerp_angle(a, tip_a, 1.0 - u) + offs[j] * w
		pts.append(Vector2.from_angle(ang) * rads[j])
	return pts


static func _star_poly(p: Vector2, s: float, n := 5, inner := 0.45) -> PackedVector2Array:
	var st := PackedVector2Array()
	for j in n * 2:
		st.append(p + Vector2.from_angle(-PI / 2 + j * PI / n) * (s if j % 2 == 0 else s * inner))
	return st


static func _build() -> void:
	var fl: Array = []
	var angs := [-PI * 0.82, -PI * 0.66, -PI * 0.5, -PI * 0.34, -PI * 0.18]
	var lns := [0.4, 0.7, 1.0, 0.7, 0.4]
	for k in 2:
		for i in 5:
			var ln: float = lns[i] * (1.0 if k == 0 else 0.55)
			fl.append([_tongue(angs[i], ln, 0.24 if k == 0 else 0.11), Color(1.0, 0.42, 0.12) if k == 0 else Color(1.0, 0.86, 0.35)])
	_burn_mesh = _mesh(fl)
	var st: Array = []
	for i in 3:
		st.append([_star_poly(Vector2((i - 1) * 0.65, -1.3 + absf(i - 1) * 0.15 - (0.1 if i == 1 else 0.0)), 0.25 if i == 1 else 0.2), Color(1.0, 0.85, 0.35)])
	_stun_mesh = _mesh(st)
	var il: Array = []
	var ic: Color = Elem.COLORS[Elem.ILLUSION]
	var pk := Color(1.0, 0.55, 0.95)
	il.append([_star_poly(Vector2(-0.55, -1.32), 0.2, 4, 0.3), ic])
	il.append([_star_poly(Vector2(0.05, -1.55), 0.26, 4, 0.3), pk])
	il.append([_star_poly(Vector2(0.6, -1.3), 0.17, 4, 0.3), ic])
	_illu_mesh = _mesh(il)
	# 금: 위 가장자리에서 시작해 아래로 지그재그로 갈라짐 (갈래 둘·잔가지 셋)
	var main_l := [Vector2(0.15, -0.95), Vector2(0.05, -0.6), Vector2(0.2, -0.35), Vector2(-0.05, -0.05), Vector2(0.1, 0.3)]
	var br1 := [Vector2(0.2, -0.35), Vector2(0.45, -0.2), Vector2(0.55, 0.1)]
	var br2 := [Vector2(-0.05, -0.05), Vector2(-0.35, 0.1), Vector2(-0.45, 0.4)]
	var tw := [[Vector2(0.05, -0.6), Vector2(-0.18, -0.68)], [Vector2(0.45, -0.2), Vector2(0.58, -0.38)], [Vector2(-0.35, 0.1), Vector2(-0.5, -0.05)]]
	for l in [main_l, br1, br2]:
		for i in l.size() - 1:
			_crack_lines.append_array([l[i], l[i + 1]])
	for t2 in tw:
		_crack_lines.append_array(t2)


## 미리 만든 그림을 반지름 r로 그린다. k = 구체 등장 연출 크기 (그린 뒤 그 변환으로 되돌림)
static func _draw_mesh(ci: CanvasItem, m: Array, r: float, k: float) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * r * k)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), m[0], m[1], m[2])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)


## 크게 그릴 상태 (BIG_MAX개까지, 비트)
static func _shown(o: Orb) -> int:
	var m := 0
	var n := 0
	for b in [[B_FROZEN, o.frozen_t > 0.0], [B_BURN, o.burn_t > 0.0], [B_VINE, vine_n(o) > 0], [B_CONFUSE, o.confuse_t > 0.0], [B_ECHO, o.echo_t > 0.0]]:
		if b[1] and n < BIG_MAX:
			m |= b[0]
			n += 1
	return m


## 덩굴 한 줄: 비스듬히 기운 타원. front = 몸 앞쪽 반 (뒤쪽 반은 under에서 몸 뒤에)
static func _vine_pts(r: float, tilt: float, front: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 9:
		var t := PI * i / 8.0 + (0.0 if front else PI)
		pts.append(Vector2(cos(t) * r * 1.04, sin(t) * r * 0.38).rotated(tilt))
	return pts


## 몸 뒤에 그리는 것 (몸이 앞을 가림): 화상 빛무리·불꽃 혀, 덩굴 뒤쪽 반, 메아리 잔상
static func under(ci: CanvasItem, o: Orb, r: float, k := 1.0) -> void:
	if _burn_mesh.is_empty():
		_build()
	var sh := _shown(o)
	if sh & B_BURN:
		ci.draw_circle(Vector2(0, -r * 0.1), r + 5.0, Color(1.0, 0.45, 0.1, 0.22), true, -1.0, true)
		_draw_mesh(ci, _burn_mesh, r, k)
	if sh & B_VINE:
		for kk in vine_n(o):
			ci.draw_polyline(_vine_pts(r, -0.45 + kk * 0.85, false), Color(0.1, 0.25, 0.1, 0.9), 3.0, true)
	if sh & B_ECHO:
		var back := (o.position - o.target).normalized()
		var tc: Color = Elem.COLORS[Elem.TIME]
		ci.draw_circle(back * r * 0.75, r, Color(tc, 0.18), true, -1.0, true)
		ci.draw_arc(back * r * 0.75, r, 0, TAU, 20, Color(tc, 0.4), 1.5, true)


## 몸 위 멈춘 그림. 큰 그림은 BIG_MAX개까지 그리고, 못 그린 상태의 색을 돌려준다(머리 위 점으로). k = 등장 연출 크기
static func still(ci: CanvasItem, o: Orb, r: float, k := 1.0) -> Array:
	if _burn_mesh.is_empty():
		_build()
	var sh := _shown(o)
	# 젖음: 반들반들(반사광) + 아래 맺힌 물방울
	if wet(o):
		var wc: Color = Elem.COLORS[Elem.WATER]
		ci.draw_arc(Vector2(-r * 0.15, -r * 0.15), r * 0.62, PI * 1.05, PI * 1.55, 6, Color(1, 1, 1, 0.75), 2.0, true)
		ci.draw_circle(Vector2(-r * 0.45, -r * 0.42), maxf(r * 0.1, 1.5), Color(1, 1, 1, 0.8), true, -1.0, true)
		_drop(ci, Vector2(r * 0.3, r + 1.0), 2.2, wc.lightened(0.3))
	# 화상: 몸 윗둘레가 달아올라 밝은 테 (불꽃 혀·빛무리는 under)
	if sh & B_BURN:
		ci.draw_arc(Vector2.ZERO, r - 1.0, -PI * 0.92, -PI * 0.08, 12, Color(1.0, 0.8, 0.4, 0.9), 2.0, true)
	# 독: 몸에 작은 초록 얼룩 여럿
	if o.poison_t > 0.0:
		var pc := Color(Elem.COLORS[Elem.POISON].darkened(0.3), 0.8)
		for q in [Vector3(0.42, 0.28, 0.13), Vector3(-0.35, -0.38, 0.09), Vector3(0.1, -0.15, 0.07), Vector3(-0.15, 0.5, 0.11), Vector3(0.5, -0.4, 0.06), Vector3(-0.6, 0.1, 0.07), Vector3(0.62, 0.05, 0.05)]:
			ci.draw_circle(Vector2(q.x, q.y) * r, r * q.z, pc, true, -1.0, true)
	# 어둠(받는 피해↑): 몸에 여러 갈래로 퍼진 금
	if o.vuln_t > 0.0:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * r * k)
		ci.draw_multiline(_crack_lines, Color(0.2, 0.08, 0.32, 0.9), 1.6 / r)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
	# 냉기: 테두리 서리 띠 + 작은 눈꽃 (겹만큼)
	var cn := chill_n(o) if o.frozen_t <= 0.0 else 0
	if cn > 0:
		var fc := Color(0.88, 0.97, 1.0, 0.85)
		ci.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.5 - PI * 0.5 * cn, -PI * 0.5 + PI * 0.5 * cn, 8 * cn, fc, 3.0, true)
		for i in cn * 2:
			var c := Vector2.from_angle(-PI * 0.5 + (i - cn + 0.5) * 0.95) * (r - 1.0)
			for j in 3:
				var d := Vector2.from_angle(j * PI / 3.0) * 3.5
				ci.draw_line(c - d, c + d, Color(1, 1, 1, 0.95), 1.5, true)
	# 큰 그림
	if sh & B_FROZEN:
		var pts := PackedVector2Array()
		for i in 6:
			pts.append(Vector2.from_angle(TAU * i / 6.0 + 0.3) * (r + 6.0) * Vector2(1.0, 0.95 + 0.08 * (i % 2)))
		ci.draw_colored_polygon(pts, Color(0.7, 0.9, 1.0, 0.55))
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(0.95, 1.0, 1.0, 0.95), 2.0, true)
		ci.draw_line(Vector2(-r * 0.6, -r * 0.2), Vector2(-r * 0.1, -r * 0.75), Color(1, 1, 1, 0.9), 2.0, true)
	if sh & B_VINE:
		for kk in vine_n(o):
			var pts := _vine_pts(r, -0.45 + kk * 0.85, true)
			ci.draw_polyline(pts, Color(0.12, 0.3, 0.12), 4.0, true)
			ci.draw_polyline(pts, Color(0.35, 0.72, 0.32), 2.2, true)
			for li in [2, 6]:
				var p: Vector2 = pts[li]
				var d: Vector2 = (pts[li + 1] - pts[li - 1]).normalized()
				var n := d.orthogonal() * (1.0 if li == 2 else -1.0)
				ci.draw_colored_polygon(PackedVector2Array([p, p + d * 2.5 + n * 4.5, p + d * 6.0 + n * 2.0]), Color(0.5, 0.88, 0.38))
	if o.confuse_t > 0.0:
		if sh & B_CONFUSE:
			ci.draw_arc(Vector2(2.5, 0), r, 0, TAU, 16, Color(0.3, 1.0, 1.0, 0.45), 2.0, true)
			ci.draw_arc(Vector2(-2.5, 0), r, 0, TAU, 16, Color(1.0, 0.3, 0.9, 0.45), 2.0, true)
		_draw_mesh(ci, _illu_mesh, r, k)
	if o.echo_t > 0.0:
		var tc: Color = Elem.COLORS[Elem.TIME]
		ci.draw_line(Vector2.ZERO, Vector2.from_angle(-PI / 2 + o.echo_t * PI) * (r - 2.0), tc, 2.0, true)
		ci.draw_circle(Vector2.ZERO, 2.0, tc, true, -1.0, true)
	# 기절·묶임: 머리 위 별 셋 (얼어붙으면 얼음이 대신)
	if o.root_timer > 0.0 and o.frozen_t <= 0.0:
		ci.draw_arc(Vector2(0, -r - 5.0), r * 0.75, PI * 1.1, PI * 1.9, 8, Color(0.62, 0.45, 0.28, 0.6), 1.5, true)
		_draw_mesh(ci, _stun_mesh, r, k)
	# 멈칫(경직): 양옆 떨림선
	elif o.stagger_t > 0.0:
		var mc := Color(0.8, 0.82, 0.9, 0.85)
		ci.draw_arc(Vector2(r * 0.4, 0), r, -0.7, 0.7, 5, mc, 2.0, true)
		ci.draw_arc(Vector2(-r * 0.4, 0), r, PI - 0.7, PI + 0.7, 5, mc, 2.0, true)
	elif o.root_immune > 0.0:
		ci.draw_arc(Vector2.ZERO, r + 6.0, 0, TAU, 24, Color(1, 1, 1, 0.35), 1.5)
	# 피: 몸 아래쪽 핏자국 얼룩 + 흘러내린 줄기와 방울
	if o.bleed_t > 0.0:
		var bc: Color = Elem.COLORS[Elem.BLOOD]
		var dk := Color(bc.darkened(0.25), 0.9)
		ci.draw_circle(Vector2(-r * 0.3, r * 0.5), r * 0.2, dk, true, -1.0, true)
		ci.draw_circle(Vector2(-r * 0.05, r * 0.62), r * 0.15, dk, true, -1.0, true)
		ci.draw_circle(Vector2(-r * 0.45, r * 0.25), r * 0.1, dk, true, -1.0, true)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.12, r * 0.6), Vector2(r * 0.08, r * 0.62), Vector2(-r * 0.0, r + 2.0)]), bc)
		_drop(ci, Vector2(0, r + 4.5), 2.4, bc)
	# 영혼: 머리 위 혼불 + 흐린 테두리
	if o.soul_t > 0.0:
		var sc: Color = Elem.COLORS[Elem.SOUL]
		ci.draw_arc(Vector2.ZERO, r + 2.0, 0, TAU, 20, Color(sc, 0.5), 2.0, true)
		var y := -r - (16.0 if o.root_timer > 0.0 or o.confuse_t > 0.0 else 9.0)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-4, y + 3), Vector2(0, y - 8), Vector2(4, y + 3), Vector2(0, y + 6)]), Color(sc, 0.75))
		ci.draw_circle(Vector2(0, y + 2.0), 3.5, Color(sc.lightened(0.4), 0.85), true, -1.0, true)
	return dots(o) if (o.burn_t > 0.0 and not sh & B_BURN) or (vine_n(o) > 0 and not sh & B_VINE) else _NONE


static func flame(ci: CanvasItem, base: Vector2, h: float, w: float, c: Color, sw := 0.0) -> void:
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(-w * 0.5, -h * 0.5), base + Vector2(sw, -h), base + Vector2(w * 0.5, -h * 0.5), base + Vector2(w, 0)]), c)


static func _drop(ci: CanvasItem, p: Vector2, s: float, c: Color) -> void:
	ci.draw_circle(p, s, c, true, -1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.9, -s * 0.3), p + Vector2(0, -s * 2.2), p + Vector2(s * 0.9, -s * 0.3)]), c)


## 움직이는 꾸밈이 있는 상태인가
static func animated(o: Orb) -> bool:
	return o.burn_t > 0.0 or o.poison_t > 0.0 or o.vuln_t > 0.0 or o.bleed_t > 0.0 or o.tune_t > 0.0 or o.wind_t > 0.0 or wet(o)


## 움직이는 꾸밈 (전장 좌표, t = 실제 시간 초). 구체마다 위상을 달리해 한꺼번에 깜빡이지 않게
static func anim(ci: CanvasItem, o: Orb, t: float) -> void:
	var p := o.position
	var r := o.radius()
	var ph := float(o.get_instance_id() % 997) * 0.37
	t += ph
	if o.burn_t > 0.0:
		# 꼭대기 불꽃 끝이 일렁이고 불씨가 위로
		var h := r * (0.35 + 0.25 * sin(t * 13.0))
		var top := p + Vector2(sin(t * 9.0) * r * 0.06, -r * 1.25)
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-r * 0.12, 0), top + Vector2(sin(t * 11.0) * r * 0.1, -h), top + Vector2(r * 0.12, 0)]), Color(1.0, 0.9, 0.45, 0.85))
		for i in 2:
			var u := fmod(t * 0.9 + i * 0.5, 1.0)
			ci.draw_circle(p + Vector2(sin(i * 4.0 + t * 3.0) * r * 0.5, -r * 1.3 - u * r * 1.2), 1.6, Color(1.0, 0.7, 0.2, 1.0 - u), true, -1.0, true)
	if wet(o):
		var wc: Color = Elem.COLORS[Elem.WATER].lightened(0.3)
		for i in 2:
			var u := fmod(t * 1.4 + i * 0.5, 1.0)
			_drop(ci, p + Vector2((i * 2 - 1) * r * 0.35, r * 0.85 + u * u * r * 1.3), 2.0, Color(wc, 1.0 - u))
	if o.poison_t > 0.0:
		# 속이 찬 초록 방울이 올라오다 터짐
		var pc: Color = Elem.COLORS[Elem.POISON]
		for i in 2:
			var u := fmod(t * 0.9 + i * 0.5, 1.0)
			if u < 0.85:
				var q := p + Vector2(sin(i * 3.1) * r * 0.55 + sin(t * 4.0 + i) * 2.0, -r * 0.6 - u * r * 1.1)
				var br := 2.0 + u * 2.5
				ci.draw_circle(q, br, Color(pc, 0.55), true, -1.0, true)
				ci.draw_arc(q, br, 0, TAU, 10, Color(pc.lightened(0.3), 0.9), 1.0, true)
				ci.draw_circle(q + Vector2(-br * 0.35, -br * 0.35), br * 0.3, Color(1, 1, 1, 0.8), true, -1.0, true)
	if o.vuln_t > 0.0:
		# 옅은 보라 연기 띠가 피어오름
		var dc := Color(0.78, 0.6, 1.0)
		for i in 2:
			var u := fmod(t * 0.6 + i * 0.5, 1.0)
			var c := p + Vector2(sin(i * 2.7 + t * 1.5) * r * 0.35, -r * 0.8 - u * r * 1.3)
			ci.draw_arc(c, 3.0 + u * 5.0, PI * 0.9, PI * 2.1, 8, Color(dc, 0.45 * (1.0 - u)), 2.0, true)
	if o.bleed_t > 0.0:
		var u := fmod(t * 1.6, 1.0)
		_drop(ci, p + Vector2(r * 0.25, r + u * u * r * 0.9), 2.2, Color(Elem.COLORS[Elem.BLOOD], 1.0 - u * 0.5))
	if o.tune_t > 0.0:
		var u := fmod(t * 1.5, 1.0)
		ci.draw_arc(p, r + 2.0 + u * 16.0, 0, TAU, 20, Color(Elem.COLORS[Elem.SOUND], 0.7 * (1.0 - u)), 2.0)
	if o.wind_t > 0.0 and o.wind_dir != Vector2.ZERO:
		# 밀리는 반대쪽으로 바람줄
		var a := clampf(o.wind_t / 0.35, 0.0, 1.0)
		var d := o.wind_dir
		var n := d.orthogonal()
		for i in 3:
			var s := p - d * (r + 4.0 + (1.0 - a) * 16.0) + n * (i - 1) * r * 0.55
			ci.draw_line(s, s - d * r * (1.1 - absf(i - 1) * 0.35), Color(0.85, 1.0, 0.95, a * 0.85), 2.0)
