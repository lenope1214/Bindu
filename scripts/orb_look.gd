class_name OrbLook
## 구체 상태·피격 그림 (2026-12-14). 두 갈래:
## - still(): 구체 _draw 안에서 그리는 멈춘 그림 = 정보. 상태가 걸렸다는 모양 자체라 '효과 끄기'에도 보인다.
##   구체는 상태가 바뀔 때만 다시 그리므로(Orb._redraw_if_changed) 여기서 읽는 값은 서명에도 넣는다.
## - anim(): 전장 OrbFx 층에서 한 번에 그리는 움직이는 꾸밈(불씨·물방울·거품·연기·파문·바람줄).
##   한 프레임 최대 cap()마리, 배속이 높으면 줄이고 x8부터·효과 끄기면 안 그린다.

const SQUASH_T := 0.18  # 맞고 움찔하는 시간 (노드 크기만 바꿔 다시 그리지 않음)
const BIG_MAX := 2  # 큰 그림(불꽃·얼음 덩어리·덩굴·잔상·현혹 잔상)은 둘까지, 나머지는 머리 위 점
const ANIM_CAP := 60


## 움찔 세기: 맞은 직후 1 → 0, 살짝 되튐
static func squash_k(left: float) -> float:
	var u := 1.0 - clampf(left / SQUASH_T, 0.0, 1.0)
	return (1.0 - u) * cos(u * PI * 1.5)


## 한 프레임에 움직이는 꾸밈을 그릴 구체 수 (효과 끄기 0, 효과 줄이기 절반, x4 절반, x8부터 0)
static func cap(speed: float) -> int:
	if Meta.fx_off or speed >= 7.9:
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
	return chill_n(o) + vine_n(o) * 3 + int(o.soul_t > 0.0) * 9 + int(wet(o)) * 18 + 1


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


## 미리 만든 그림 (반지름 1 기준 삼각형 묶음 + 꼭짓점 색): 불꽃 셋(겉·속), 기절 별 셋. 한 번의 호출로 그린다
static var _burn_mesh: Array = []
static var _stun_mesh: Array = []
const _NONE: Array = []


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


static func _flame_poly(base: Vector2, h: float, w: float) -> PackedVector2Array:
	return PackedVector2Array([base + Vector2(-w, 0), base + Vector2(-w * 0.5, -h * 0.5), base + Vector2(0, -h), base + Vector2(w * 0.5, -h * 0.5), base + Vector2(w, 0)])


static func _star_poly(p: Vector2, s: float) -> PackedVector2Array:
	var st := PackedVector2Array()
	for j in 10:
		st.append(p + Vector2.from_angle(-PI / 2 + j * PI / 5.0) * (s if j % 2 == 0 else s * 0.45))
	return st


static func _build() -> void:
	var fl: Array = []
	for pass_i in 2:
		for i in 3:
			var x := (i - 1) * 0.48
			var h := (1.0 if i == 1 else 0.7) * (1.0 if pass_i == 0 else 0.5)
			var w := 0.26 if pass_i == 0 else 0.13
			fl.append([_flame_poly(Vector2(x, -0.55 + absf(x) * 0.35), h, w), Color(1.0, 0.36, 0.12, 0.92) if pass_i == 0 else Color(1.0, 0.85, 0.3)])
	_burn_mesh = _mesh(fl)
	var st: Array = []
	for i in 3:
		st.append([_star_poly(Vector2((i - 1) * 0.65, -1.3 + absf(i - 1) * 0.15 - (0.1 if i == 1 else 0.0)), 0.25 if i == 1 else 0.2), Color(1.0, 0.85, 0.35)])
	_stun_mesh = _mesh(st)


## 미리 만든 그림을 반지름 r로 그린다. k = 구체 등장 연출 크기 (그린 뒤 그 변환으로 되돌림)
static func _draw_mesh(ci: CanvasItem, m: Array, r: float, k: float) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * r * k)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), m[0], m[1], m[2])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)


## 몸 위 멈춘 그림. 큰 그림은 BIG_MAX개까지 그리고, 못 그린 상태의 색을 돌려준다(머리 위 점으로). k = 등장 연출 크기
static func still(ci: CanvasItem, o: Orb, r: float, k := 1.0) -> Array:
	if _burn_mesh.is_empty():
		_build()
	var nb := 0
	# 젖음: 반들반들(반사광) + 아래 맺힌 물방울
	if wet(o):
		var wc: Color = Elem.COLORS[Elem.WATER]
		ci.draw_arc(Vector2(-r * 0.15, -r * 0.15), r * 0.62, PI * 1.05, PI * 1.55, 6, Color(1, 1, 1, 0.75), 2.0)
		ci.draw_circle(Vector2(-r * 0.45, -r * 0.42), maxf(r * 0.1, 1.5), Color(1, 1, 1, 0.8))
		ci.draw_circle(Vector2(r * 0.3, r + 2.0), 2.2, wc.lightened(0.3))
	# 독: 몸에 초록 얼룩
	if o.poison_t > 0.0:
		var pc := Color(Elem.COLORS[Elem.POISON].darkened(0.35), 0.75)
		ci.draw_circle(Vector2(0.44, 0.24) * r, r * 0.1, pc)
		ci.draw_circle(Vector2(-0.43, -0.25) * r, r * 0.14, pc)
		ci.draw_circle(Vector2(0.18, -0.47) * r, r * 0.18, pc)
	# 어둠(받는 피해↑): 몸에 금
	if o.vuln_t > 0.0:
		var kc := Color(0.15, 0.05, 0.25, 0.9)
		ci.draw_polyline(PackedVector2Array([Vector2(-r * 0.2, -r * 0.9), Vector2(0, -r * 0.35), Vector2(-r * 0.15, 0), Vector2(r * 0.25, r * 0.4)]), kc, 2.0)
		ci.draw_line(Vector2(0, -r * 0.35), Vector2(r * 0.45, -r * 0.5), kc, 1.5)
	# 냉기: 쌓인 겹만큼 가장자리 서리 조각
	var cn := chill_n(o) if o.frozen_t <= 0.0 else 0
	for i in cn * 2:
		var d := Vector2.from_angle(-PI * 0.7 + i * 0.9)
		var q := d.orthogonal()
		ci.draw_colored_polygon(PackedVector2Array([d * (r - 4.0) + q * 3.5, d * (r + 5.0), d * (r - 4.0) - q * 3.5]), Color(0.88, 0.97, 1.0, 0.9))
	# 큰 그림 (얼음 덩어리 > 불꽃 > 덩굴 > 현혹 잔상 > 메아리 잔상)
	if o.frozen_t > 0.0:
		nb += 1
		var pts := PackedVector2Array()
		for i in 6:
			pts.append(Vector2.from_angle(TAU * i / 6.0 + 0.3) * (r + 6.0) * Vector2(1.0, 0.95 + 0.08 * (i % 2)))
		ci.draw_colored_polygon(pts, Color(0.7, 0.9, 1.0, 0.55))
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(0.95, 1.0, 1.0, 0.95), 2.0)
		ci.draw_line(Vector2(-r * 0.6, -r * 0.2), Vector2(-r * 0.1, -r * 0.75), Color(1, 1, 1, 0.9), 2.0)
	var over := false
	if o.burn_t > 0.0:
		if nb < BIG_MAX:
			nb += 1
			ci.draw_arc(Vector2.ZERO, r - 2.0, PI * 0.2, PI * 0.8, 8, Color(0.3, 0.08, 0.03, 0.6), maxf(r * 0.18, 2.5))
			_draw_mesh(ci, _burn_mesh, r, k)
		else:
			over = true
	var vn := vine_n(o)
	if vn > 0:
		if nb < BIG_MAX:
			nb += 1
			for kk in vn:
				var pts := PackedVector2Array()
				var y0 := (kk - (vn - 1) * 0.5) * r * 0.55
				for i in 7:
					var u := i / 6.0
					var x := lerpf(-r * 1.05, r * 1.05, u)
					pts.append(Vector2(x, y0 + sin(u * TAU * 1.5 + kk) * r * 0.18 + x * 0.25))
				ci.draw_polyline(pts, Color(0.12, 0.3, 0.12), 4.0)
				ci.draw_polyline(pts, Color(0.3, 0.68, 0.3), 2.2)
				ci.draw_circle(pts[2 + kk * 2], 2.5, Color(0.45, 0.85, 0.35))
		else:
			over = true
	if o.confuse_t > 0.0:
		var ic: Color = Elem.COLORS[Elem.ILLUSION]
		if nb < BIG_MAX:
			nb += 1
			ci.draw_arc(Vector2(3.0, 0), r, 0, TAU, 16, Color(0.3, 1.0, 1.0, 0.5), 2.0)
			ci.draw_arc(Vector2(-3.0, 0), r, 0, TAU, 16, Color(1.0, 0.3, 0.9, 0.5), 2.0)
		ci.draw_arc(Vector2(0, -r - 9.0), 4.0, 0.0, PI * 1.6, 8, ic, 2.0)
		ci.draw_arc(Vector2(0, -r - 9.0), 1.8, PI, PI * 2.4, 5, ic, 1.5)
	if o.echo_t > 0.0:
		var tc: Color = Elem.COLORS[Elem.TIME]
		if nb < BIG_MAX:
			nb += 1
			var back := (o.position - o.target).normalized()
			for i in 2:
				ci.draw_arc(back * (i + 1) * r * 0.55, r, 0, TAU, 14, Color(tc, 0.45 - i * 0.18), 1.5)
		ci.draw_line(Vector2.ZERO, Vector2.from_angle(-PI / 2 + o.echo_t * PI) * (r - 2.0), tc, 2.0)
	# 기절·묶임: 머리 위 별 셋 (얼어붙으면 얼음이 대신)
	if o.root_timer > 0.0 and o.frozen_t <= 0.0:
		ci.draw_arc(Vector2(0, -r - 5.0), r * 0.75, PI * 1.1, PI * 1.9, 8, Color(0.62, 0.45, 0.28, 0.6), 1.5)
		_draw_mesh(ci, _stun_mesh, r, k)
	# 멈칫(경직): 양옆 떨림선
	elif o.stagger_t > 0.0:
		var mc := Color(0.8, 0.82, 0.9, 0.85)
		ci.draw_arc(Vector2(r * 0.4, 0), r, -0.7, 0.7, 5, mc, 2.0)
		ci.draw_arc(Vector2(-r * 0.4, 0), r, PI - 0.7, PI + 0.7, 5, mc, 2.0)
	elif o.root_immune > 0.0:
		ci.draw_arc(Vector2.ZERO, r + 6.0, 0, TAU, 24, Color(1, 1, 1, 0.35), 1.5)
	# 피: 몸 아래 핏자국 + 맺힌 방울
	if o.bleed_t > 0.0:
		var bc: Color = Elem.COLORS[Elem.BLOOD]
		ci.draw_arc(Vector2.ZERO, r - 2.0, PI * 0.2, PI * 0.6, 5, Color(bc, 0.85), 3.0)
		_drop(ci, Vector2(0, r + 4.0), 3.0, bc)
	# 영혼: 머리 위 혼불 + 흐린 테두리
	if o.soul_t > 0.0:
		var sc: Color = Elem.COLORS[Elem.SOUL]
		ci.draw_arc(Vector2.ZERO, r + 2.0, 0, TAU, 20, Color(sc, 0.5), 2.0)
		var y := -r - (16.0 if o.root_timer > 0.0 or o.confuse_t > 0.0 else 9.0)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-4, y + 3), Vector2(0, y - 8), Vector2(4, y + 3), Vector2(0, y + 6)]), Color(sc, 0.75))
		ci.draw_circle(Vector2(0, y + 2.0), 3.5, Color(sc.lightened(0.4), 0.85))
	return dots(o) if over else _NONE


static func flame(ci: CanvasItem, base: Vector2, h: float, w: float, c: Color, sw := 0.0) -> void:
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(-w * 0.5, -h * 0.5), base + Vector2(sw, -h), base + Vector2(w * 0.5, -h * 0.5), base + Vector2(w, 0)]), c)


static func _drop(ci: CanvasItem, p: Vector2, s: float, c: Color) -> void:
	ci.draw_circle(p, s, c)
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
		# 가운데 불꽃이 일렁이고 불씨가 위로
		var h := r * (0.55 + 0.3 * sin(t * 13.0))
		flame(ci, p + Vector2(0, -r * 0.55), h, r * 0.16, Color(1.0, 0.95, 0.55, 0.9), sin(t * 11.0) * r * 0.12)
		for i in 2:
			var u := fmod(t * 0.9 + i * 0.5, 1.0)
			ci.draw_circle(p + Vector2(sin(i * 4.0 + t * 3.0) * r * 0.5, -r * 1.1 - u * r * 1.2), 1.6, Color(1.0, 0.7, 0.2, 1.0 - u))
	if wet(o):
		var wc: Color = Elem.COLORS[Elem.WATER].lightened(0.3)
		for i in 2:
			var u := fmod(t * 1.4 + i * 0.5, 1.0)
			_drop(ci, p + Vector2((i * 2 - 1) * r * 0.35, r * 0.85 + u * u * r * 1.3), 2.0, Color(wc, 1.0 - u))
	if o.poison_t > 0.0:
		var pc: Color = Elem.COLORS[Elem.POISON]
		for i in 2:
			var u := fmod(t * 0.9 + i * 0.5, 1.0)
			var q := p + Vector2(sin(i * 3.1) * r * 0.55 + sin(t * 4.0 + i) * 2.0, -r * 0.5 - u * r * 1.1)
			if u < 0.85:
				ci.draw_arc(q, 2.0 + u * 3.5, 0, TAU, 8, Color(pc.lightened(0.2), 0.95), 1.5)
	if o.vuln_t > 0.0:
		var dc: Color = Elem.COLORS[Elem.DARK]
		for i in 3:
			var u := fmod(t * 0.7 + i * 0.33, 1.0)
			ci.draw_circle(p + Vector2(sin(i * 2.7 + u * 3.0) * r * 0.6, -r * 0.6 - u * r * 1.3), 2.5 + u * 3.5, Color(dc, 0.5 * (1.0 - u)))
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
