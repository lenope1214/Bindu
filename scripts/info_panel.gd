class_name InfoPanel
extends Control
## 설명창(카드 도크 오른쪽/왼쪽 위)의 그림 부분: 오브젝트 정보·카드 미리보기를 글 대신 그림·움직임·숫자 타일로.
## card_dock이 show_tower/show_card로 내용을 넣고, 높이(custom_minimum_size.y)는 넣을 때 정해진다.

const DIM := Color(1, 1, 1, 0.55)
const GOLD := Color(1, 0.9, 0.5)
const BLUE := Color(0.6, 0.9, 1.0)
const GREEN := Color(0.55, 0.9, 0.55)
const ORB := Color(0.95, 0.4, 0.5)
## 미리보기 모양 묶음
const LINE_PATS := ["shot", "thorn", "gust", "shard", "iron", "chain", "wisp"]

var game
var attack_preview: AttackPreview
var font: Font
var mode := ""  # "" · "tower" · "card"
var tower: Tower
var detail := false
var share := -1.0  # 이번(지난) 웨이브 피해 몫 0~1, 모르면 -1
var share_label := ""
var card := {}
var head := {}
var take := 0
var react := 0
var partners: Array = []
var new_read_time := 0.0
var new_read_keys := ""
var t := 0.0
var _w := 300.0
var preview_visible := false  # 공격 예시는 명시적으로 펼칠 때만 실행한다.
var preview_height_limit := -1.0
var _src_cache: Array = []  # 피해 출처 묶음 (src_groups), 0.5초마다 다시 계산
var _src_total := 0.0
var _src_at := -1000
var _src_of: Tower = null


func _init(main) -> void:
	game = main
	attack_preview = AttackPreview.new()
	add_child(attack_preview)
	attack_preview.hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _process(delta: float) -> void:
	if not is_visible_in_tree() or mode == "":
		return
	if mode == "tower" and is_instance_valid(tower) and not tower.new_reactions.is_empty():
		var keys := str(tower.new_reactions.keys())
		if keys != new_read_keys:
			new_read_keys = keys
			new_read_time = 0.0
		new_read_time += delta
		if new_read_time >= 6.0:
			tower.new_reactions.clear()
			new_read_keys = ""
	t = fmod(t + delta, 2.0)
	queue_redraw()


func clear() -> void:
	mode = ""
	attack_preview.hide()
	tower = null
	card = {}
	custom_minimum_size = Vector2.ZERO
	hide()


func show_tower(tw: Tower, more: bool, part: float, label: String, w: float, max_preview_height := -1.0) -> void:
	if tower != tw: new_read_time = 0.0
	mode = "tower"
	tower = tw
	attack_preview.configure(tw)
	_w = w
	preview_height_limit = max_preview_height
	var preview_size := _preview_size()
	attack_preview.position = Vector2((w - preview_size.x) / 2.0, tower_header_h() + 8.0 + 142.0 + support_h())
	attack_preview.size = preview_size
	attack_preview.visible = preview_visible
	detail = more
	share = part
	share_label = label
	_w = w
	custom_minimum_size = Vector2(0, tower_h())
	show()


func set_preview_visible(on: bool) -> void:
	preview_visible = on
	if mode == "tower" and is_instance_valid(tower):
		show_tower(tower, detail, share, share_label, _w, preview_height_limit)
	queue_redraw()


func _preview_size() -> Vector2:
	var natural := Vector2(_w, AttackPreview.height_for_width(_w))
	var limit := floorf(preview_height_limit) - 1.0  # 정수 스크롤 위치와 소수점 크기 사이 1단위 여유.
	return natural * minf(1.0, limit / natural.y) if limit > 0.0 else natural


## 카드 도크가 짧은 요약을 따로 보여줄 때 재사용하는 실제 계산값.
func summary_lines(tw: Tower) -> PackedStringArray:
	var hc: Dictionary = tw.hit_calc()
	var one: float = hc["one"] + hc["metal"]
	var iv: float = tw.attack_iv()
	var shots: float = hc["shots"] if tw.pattern != "wall" else 1.0
	var dps: float = one * shots * (1.0 / iv if iv > 0.0 else 1.0)
	return PackedStringArray(["기본 공격 계산 %s/초 · %s" % [Tower.tip_num(dps), ("초당 %s번" % Tower.tip_num(1.0 / iv)) if iv > 0.0 else "계속 공격"], tw.range_text(), targeting_summary(tw)])


func targeting_summary(tw: Tower) -> String:
	if tw.auto_aim():
		return "위험 우선 · 비슷하면 앞쪽 구체"
	if tw.pattern == "wisp":
		return "혼불: 범위 안 위험한 구체부터 추적"
	if tw.pattern == "vortex":
		return "블랙홀: 구체가 모인 곳"
	if tw.pattern == "eclipse":
		return "일식: 화면의 모든 구체"
	return "정한 방향으로 공격"


func support_h() -> float:
	return 22.0 if is_instance_valid(tower) and game.hud_system.support_summary(tower) != "" else 0.0


# ---------------- 피해 출처 (속성별 몫) ----------------

const SRC_COLS := {"pat": Color(0.92, 0.94, 1.0), "mod": Color(1, 0.85, 0.45), "rx": Color(1, 0.62, 0.32),
		"link": Color(0.55, 0.85, 1.0), "trig": Color(1, 0.6, 0.85), "etc": Color(0.7, 0.72, 0.78)}
const SRC_NAMES := {"pat": "기본 공격", "mod": "강화", "rx": "반응", "link": "연계", "trig": "발동", "etc": "기타"}
const SRC_BASIC_H := 44.0  # 기본: 색 막대 + 칩 한 줄
const SRC_ROW_H := 22.0  # 자세히: 묶음 한 줄
const SRC_KID_H := 18.0  # 자세히: 묶음 안 항목 한 줄
const SRC_MIN := 0.001  # 전체의 0.1% 아래는 빼고 그림


## 출처 키 → 묶음 [묶음 id, 이름, 그림 id, 색, 항목 이름]. 속성 피해·속성 특징은 그 속성 묶음,
## 강화·반응·연계·발동은 종류별 묶음(안에 하나하나), 기본 공격(공격방식 몫)은 따로.
static func src_group_of(key: String) -> Array:
	var p := key.split(":")
	var kind := p[0] if p.size() == 2 else "etc"
	var id := p[1] if p.size() == 2 else key
	var item: String = BinduSession.src_name(key)
	if kind in ["elem", "share", "trait"]:
		var i := Patch.ELEM_KEYS.find(id)
		if i >= 0:
			var e: int = Elem.ALL[i]
			return ["e:%d" % e, Elem.NAMES[e], "e:%d" % e, Elem.COLORS[e], "속성 피해" if kind == "elem" else item]
		kind = "etc"
	if kind == "pat":
		return ["pat", SRC_NAMES["pat"], "p:" + id, SRC_COLS["pat"], item]
	if not SRC_COLS.has(kind):
		kind = "etc"
	return [kind, SRC_NAMES[kind], "k:" + ("perk" if kind == "etc" else kind), SRC_COLS[kind], item]


## 출처별 피해(Tower.breakdown·all_src 모양) → 묶음 목록, 큰 것부터.
## 묶음: {id, name, icon, col, val, kids: [[항목 이름, 피해]...] (큰 것부터)}
static func src_groups(b: Dictionary) -> Array:
	var total := 0.0
	for k in b:
		total += maxf(float(b[k]), 0.0)
	if total <= 0.0:
		return []
	var by := {}
	for k in b:
		var v := float(b[k])
		if v <= total * SRC_MIN:
			continue
		var g := src_group_of(str(k))
		if not by.has(g[0]):
			by[g[0]] = {"id": g[0], "name": g[1], "icon": g[2], "col": g[3], "val": 0.0, "kids": []}
		by[g[0]]["val"] += v
		var kids: Array = by[g[0]]["kids"]
		var found := false
		for kd in kids:
			if kd[0] == g[4]:
				kd[1] += v
				found = true
		if not found:
			kids.append([g[4], v])
	var out := by.values()
	for g in out:
		g["kids"].sort_custom(func(a, c): return a[1] > c[1])
	out.sort_custom(func(a, c): return a["val"] > c["val"])
	return out


## 묶음 안 항목을 따로 줄로 펼칠지: 둘 이상일 때 (하나면 묶음 줄 이름에 붙인다: "강화 · 분열").
static func src_kids_shown(g: Dictionary) -> bool:
	return g["kids"].size() > 1


## 묶음 줄 이름. 속성·기본 공격 말고 항목이 하나면 "강화 · 분열"처럼 무엇인지 붙인다.
static func src_row_name(g: Dictionary) -> String:
	var kids: Array = g["kids"]
	if kids.size() == 1 and g["id"] == "etc":
		return kids[0][0]
	if kids.size() == 1 and g["id"] != "pat" and not str(g["id"]).begins_with("e:"):
		return "%s · %s" % [g["name"], kids[0][0]]
	return g["name"]


## 큰 피해 숫자를 짧게 (12,345 → 1.2만).
static func src_num(v: float) -> String:
	if v >= 1.0e8:
		return "%s억" % ("%.1f" % (v / 1.0e8)).trim_suffix(".0")
	if v >= 1.0e4:
		return "%s만" % ("%.1f" % (v / 1.0e4)).trim_suffix(".0")
	return BinduSession.num(roundi(v)) if v >= 10.0 else Tower.tip_num(v)


static func src_pct(part: float, total: float) -> String:
	var r := part / total * 100.0 if total > 0.0 else 0.0
	return "<1%" if r < 1.0 else "%d%%" % roundi(r)


## 이 오브젝트가 이번 판에 준 피해를 묶음으로 (0.5초마다 다시 계산, 오브젝트가 바뀌면 바로).
func src_data() -> Array:
	if not is_instance_valid(tower):
		return []
	var now := Time.get_ticks_msec()
	if tower != _src_of or now - _src_at > 500:
		_src_of = tower
		_src_at = now
		_src_cache = src_groups(tower.all_src())
		_src_total = 0.0
		for g in _src_cache:
			_src_total += g["val"]
	return _src_cache


func src_basic_h() -> float:
	return SRC_BASIC_H if not src_data().is_empty() else 0.0


func src_detail_h() -> float:
	var gs := src_data()
	if gs.is_empty():
		return 0.0
	var h := 20.0 + 6.0
	for g in gs:
		h += SRC_ROW_H
		if src_kids_shown(g):
			h += SRC_KID_H * g["kids"].size()
	return h


func show_card(c: Dictionary, hd: Dictionary, n_take: int, n_react: int, els: Array, w: float) -> void:
	mode = "card"
	attack_preview.hide()
	card = c
	head = hd
	take = n_take
	react = n_react
	partners = els
	_w = w
	custom_minimum_size = Vector2(0, card_h())
	show()


# ---------------- 높이 ----------------

## 제목과 줄바꿈한 모든 속성 칩의 합계 높이. 수치와 순서를 바꿔도 전체 높이는 유지한다.
func tower_header_h() -> float:
	var x := 0.0
	var rows := 1
	if not is_instance_valid(tower): return 62.0
	for e in tower.order:
		var width := 34.0 + _tw("%s %d" % [Elem.NAMES[e], tower.lv(e)], 13)
		if x > 0 and x + width > _w:
			rows += 1
			x = 0.0
		x += width + 4.0
	return 34.0 + rows * 28.0


## 제목 바로 아래 핵심 수치 네 개. 속성 칩·공격 예시·상세 길이와 무관하다.
func primary_metrics_rect() -> Rect2:
	return Rect2(0, 34, size.x, 112)


func tower_h() -> float:
	var h := tower_header_h() + 8.0 + 142.0 + support_h()  # 제목·수치·조준·지원 역할을 먼저 읽는다.
	if preview_visible:
		h += _preview_size().y + 8.0
	if share >= 0.0:
		h += 22.0
	h += src_basic_h()
	h += detail_btn_h() + 10.0  # [자세히]/[간단히] 버튼 줄
	if detail:
		h += 10.0  # 버튼 아래 구분선 여백
		h += src_detail_h()
	if detail and is_instance_valid(tower):
		var df: Dictionary = tower.dmg_factors()
		h += 20.0 + _chain_rows(df["chain"]) * 46.0 + 4.0
		h += 20.0 * (_mul_rows(df).size()) + 8.0
		var sp: Array = tower.spd_parts()
		h += 20.0 + 20.0 * sp.size() + (34.0 if tower.attack_iv() > 0.0 else 0.0) + 8.0
		h += 22.0 * tower.reactions().size()
		if tower.extras_text() != "":
			h += 24.0
	return h


## 기본 정보(제목·수치·속성·조준·지원·예시·몫)가 끝나는 높이: 그 바로 아래에 [자세히] 버튼.
func basic_end_y() -> float:
	var y := tower_header_h() + 8.0 + 142.0 + support_h()
	if preview_visible:
		y += _preview_size().y + 8.0
	if share >= 0.0:
		y += 22.0
	y += src_basic_h()
	return y


func detail_btn_h() -> float:
	return 36.0 if game.touch_ui else 28.0


## [자세히]/[간단히] 버튼 자리 (InfoPanel 안 좌표). 버튼은 card_dock이 매 프레임 여기에 맞춘다.
func detail_btn_rect() -> Rect2:
	var bw := 112.0 if game.touch_ui else 96.0
	return Rect2(0, basic_end_y() + 4.0, bw, detail_btn_h())


func card_h() -> float:
	var h := 30.0 + 8.0 + 90.0 + 8.0 + 50.0 + 10.0 + 22.0
	if not partners.is_empty():
		h += 24.0
	return h


# ---------------- 그리기 도구 ----------------

func _txt(p: Vector2, s: String, fs: float, col := Color("d9e5f5"), w := -1.0) -> void:
	if fs < 13.0 and Meta.phone():
		fs = 13.0  # 폰: 아주 작은 설명 글(10~12)이 읽히지 않았다
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, int(fs), col)


## _txt가 실제로 쓰는 글자 크기 (폰은 13 아래를 13으로).
func _efs(fs: float) -> float:
	return 13.0 if fs < 13.0 and Meta.phone() else fs


func _tw(s: String, fs: float) -> float:
	if font == null:
		font = game.ui_font
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x


func _box(r: Rect2, bg: Color, border := Color(1, 1, 1, 0.1), rad := 6.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(rad))
	draw_style_box(sb, r)


## 그림 id: "e:<속성>", "k:<카드 종류>", "i:<Icons>", "p:<공격방식>", 그 밖은 Glyph.ui
func _icon(id: String, c: Vector2, s: float, col: Color) -> void:
	if id.begins_with("e:"):
		Glyph.elem(self, int(id.substr(2)), c, s)
	elif id.begins_with("k:"):
		Glyph.kind(self, id.substr(2), c, s, col)
	elif id.begins_with("i:"):
		Icons.draw(self, id.substr(2), c, s, col)
	elif id.begins_with("p:"):
		Glyph.pat(self, id.substr(2), c, s, col)
	else:
		Glyph.ui(self, id, c, s, col)


func _chip(p: Vector2, icon: String, label: String, col: Color) -> float:
	var w := 26.0 + _tw(label, 13) + 8.0
	_box(Rect2(p, Vector2(w, 24)), Color(col, 0.12), Color(col, 0.35), 12)
	_icon(icon, p + Vector2(13, 12), 7, col)
	_txt(p + Vector2(24, 17), label, 13, col.lightened(0.3))
	return w


func _tile(r: Rect2, icon: String, icol: Color, big: String, small: String) -> void:
	_box(r, Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.07))
	_icon(icon, r.position + Vector2(18, r.size.y / 2), 8, icol)
	var fs := 21.0
	while fs > 13.0 and _tw(big, fs) > r.size.x - 42:
		fs -= 1.0
	_txt(r.position + Vector2(34, r.size.y / 2 + 2), big, fs, Color.WHITE)
	_txt(r.position + Vector2(8, r.size.y - 7), small, 11, DIM, r.size.x - 16)


# ---------------- 미리보기 ----------------

## 공격방식 미리보기: 오브젝트가 공격 간격마다 공격, 세게 맞는 거리는 진하게·그 너머는 옅게.
func _pat_preview(r: Rect2, pat: String, e: int, iv: float, far: bool, dmg: String, range_txt: String) -> void:
	_box(r, Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.08))
	var col: Color = Elem.COLORS[e] if e >= 0 else Color(0.8, 0.85, 0.95)
	var o := r.position + Vector2(24, r.size.y * 0.42)
	var endx := r.end.x - 10.0
	var full := r.position.x + r.size.x * (0.62 if far else 0.86)
	# 거리 띠
	var by := r.end.y - 16.0
	draw_rect(Rect2(o.x, by, full - o.x, 5), Color(GREEN, 0.8))
	if far:
		for i in 12:
			var x0 := full + (endx - full) * i / 12.0
			draw_rect(Rect2(x0, by, (endx - full) / 12.0 + 0.5, 5), Color(GREEN, 0.8 * (1.0 - i / 12.0) + 0.1))
		_txt(Vector2(endx - _tw("끝까지", 10), by - 3), "끝까지", 10, Color(0.7, 1, 0.7, 0.5))
	var rl := range_txt
	_txt(Vector2(minf(full - _tw(rl, 10) / 2.0, endx - _tw(rl, 10) - (40 if far else 0)), by - 3), rl, 10, Color(0.7, 1, 0.7, 0.85))
	var orbs := [o.x + (full - o.x) * 0.5, minf(full + 18.0, endx - 30), endx - 18.0] if far else [o.x + (full - o.x) * 0.45, o.x + (full - o.x) * 0.8]
	var period := clampf(iv, 0.25, 1.0) if iv > 0.0 else 0.0
	match pat:
		"spray", "stream", "sonic", "clock", "vortex", "lob", "wall", "laser", "eclipse":
			_area_anim(o, full, endx, pat, col, period, orbs, dmg)
		_:
			_shot_anim(o, full, endx, col, period, orbs, dmg, far)
	for ox in orbs:
		draw_circle(Vector2(ox, o.y), 8, Color(ORB, 0.9))
	draw_circle(o, 12, col)
	Glyph.pat(self, pat, o, 6, Color(0.05, 0.06, 0.1))


func _shot_anim(o: Vector2, full: float, endx: float, col: Color, period: float, orbs: Array, dmg: String, far: bool) -> void:
	var p := maxf(period, 0.25)
	var spd := (endx - o.x) / 0.9
	var n := ceili(1.0 / p) + 1
	for k in n:
		var age := fmod(t + 2.0 - k * p, 2.0)
		if age > 0.9:
			continue
		var x := o.x + spd * age
		var a := 1.0 if (x < full or not far) else lerpf(1.0, 0.3, (x - full) / maxf(1.0, endx - full))
		draw_line(Vector2(x - 20, o.y), Vector2(x, o.y), Color(col, 0.5 * a), 3)
		draw_circle(Vector2(x, o.y), 4.5, Color(col.lightened(0.4), a))
		for ox in orbs:
			var dx: float = x - ox
			if dx > 0.0 and dx < 36.0:
				var up := dx / 36.0
				var weak: bool = far and ox > full
				_txt(Vector2(ox - 8, o.y - 12 - up * 14), "약" if weak else dmg, 11, Color(GOLD, (1.0 - up) * (0.6 if weak else 1.0)))


func _area_anim(o: Vector2, full: float, endx: float, pat: String, col: Color, period: float, orbs: Array, dmg: String) -> void:
	var ph := fmod(t, maxf(period, 0.5)) / maxf(period, 0.5) if period > 0.0 else fmod(t, 0.5) / 0.5
	var reach := full - o.x
	match pat:
		"spray":
			var pts := PackedVector2Array([o, o + Vector2(reach, -26), o + Vector2(reach, 26)])
			draw_colored_polygon(pts, Color(col, 0.18 + 0.12 * sin(t * 12.0)))
		"stream", "laser":
			var w := 6.0 if pat == "stream" else 3.0 + 4.0 * (1.0 - ph)
			draw_line(o, Vector2(endx if pat == "laser" else full, o.y), Color(col, 0.35 + 0.4 * (1.0 - ph)), w)
		"sonic", "clock", "vortex":
			draw_arc(o, reach * ph, -0.5, 0.5, 18, Color(col, 1.0 - ph), 3)
		"lob":
			var x := o.x + reach * 0.8 * ph
			var y := o.y - sin(ph * PI) * 26.0
			draw_circle(Vector2(x, y), 5, col)
			draw_rect(Rect2(o.x + 6, o.y + 8, (x - o.x), 4), Color(col, 0.25))
		"wall":
			draw_rect(Rect2(o.x + reach * 0.35, o.y - 22, 6, 44), Color(col, 0.6 + 0.3 * sin(t * 6.0)))
		"eclipse":
			# 충전 고리가 차오르다 터지면 모든 구체에 고리가 한꺼번에
			if ph < 0.35:
				for ox in orbs:
					draw_arc(Vector2(ox, o.y), 10.0 + 14.0 * (1.0 - ph / 0.35), 0, TAU, 20, Color(col, 1.0 - ph / 0.35), 2.5)
			else:
				draw_arc(o, 17, -PI / 2.0, -PI / 2.0 + TAU * (ph - 0.35) / 0.65, 24, Color(col, 0.8), 3)
	if ph < 0.35:
		for ox in orbs:
			_txt(Vector2(ox - 8, o.y - 14 - ph * 30), dmg, 11, Color(GOLD, 1.0 - ph * 2.5))


## 속성 카드 미리보기: 탄이 구체를 맞히고 그 속성 효과가 붙는 모습 (불·독은 틱 피해, 물·얼음은 느려짐).
func _elem_preview(r: Rect2, e: int) -> void:
	_box(r, Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.08))
	var col: Color = Elem.COLORS[e]
	var o := r.position + Vector2(24, r.size.y * 0.45)
	var orb0 := r.position + Vector2(r.size.x * 0.62, r.size.y * 0.45)
	var hit_t := 0.35
	var slow := e in [Elem.WATER, Elem.ICE, Elem.EARTH, Elem.TIME]
	var drift := t * 14.0 if t < hit_t else hit_t * 14.0 + (t - hit_t) * (3.0 if slow else 14.0)
	if e == Elem.ILLUSION and t >= hit_t:
		drift = hit_t * 14.0 - minf(t - hit_t, 0.8) * 8.0 + maxf(t - hit_t - 0.8, 0.0) * 14.0  # 현혹: 잠깐 되돌아 걸음
	var orb := orb0 - Vector2(drift, 0)
	if t < hit_t:
		draw_circle(Vector2(lerpf(o.x, orb.x, t / hit_t), o.y), 4, col)
	draw_circle(orb, 10, ORB)
	var on := t >= hit_t and t < 1.85
	if on:
		var since := t - hit_t
		for i in 3:
			var p := t * 7.0 + i * 2.1
			Glyph.elem(self, e, orb + Vector2((i - 1) * 8, -14 - sin(p) * 2), 4.0 + sin(p))
		if e in [Elem.FIRE, Elem.POISON, Elem.DARK]:
			for n in 4:
				var age := since - n * 0.35
				if age > 0.0 and age < 0.5:
					_txt(orb + Vector2(14, -6 - age * 30), "-", 13, Color(col.lightened(0.3), 1.0 - age * 2))
	var by := r.end.y - 16.0
	var x0 := r.position.x + 14.0
	var w := r.size.x - 28.0
	draw_rect(Rect2(x0, by, w, 5), Color(1, 1, 1, 0.08))
	if t >= hit_t:
		draw_rect(Rect2(x0, by, w * clampf((t - hit_t) / 1.5, 0, 1), 5), Color(col, 0.8))
	_txt(Vector2(x0, by - 4), "느려짐" if slow else "맞은 구체에 효과", 10, Color(col.lightened(0.3), 0.85))
	draw_circle(o, 11, Color(0.45, 0.5, 0.6))
	Glyph.pat(self, "shot", o, 5, Color(0.05, 0.06, 0.1))


## 그 밖의 카드(강화·연계·발동): 카드 그림이 오브젝트 위에서 맥박치며 들어간다.
func _kind_preview(r: Rect2) -> void:
	_box(r, Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.08))
	var c := r.get_center()
	var ph := fmod(t, 1.0)
	draw_circle(c + Vector2(0, 8), 14, Color(0.45, 0.5, 0.6))
	draw_arc(c + Vector2(0, 8), 18.0 + ph * 16.0, 0, TAU, 32, Color(1, 0.85, 0.45, 1.0 - ph), 2)
	var y := lerpf(r.position.y + 14, c.y + 8, minf(ph * 2.0, 1.0))
	Glyph.kind(self, str(head.get("kind", "mod")), Vector2(c.x, y), 9, Color(1, 0.85, 0.45))


# ---------------- 내용 ----------------

func _chain_rows(chain: Array) -> int:
	var x := 0.0
	var rows := 1
	for c in chain:
		var cw := _tw(c[0], 15) + 14.0
		if x > 0.0 and x + cw > _w:
			rows += 1
			x = 0.0
		x += cw + 6.0
	return rows


func _mul_rows(df: Dictionary) -> Array:
	var rows: Array = df["mul"].duplicate()
	var prod := 1.0
	for m in rows:
		prod *= m[1]
	var rest: float = df["f"] / maxf(prod, 0.001)
	if absf(rest - 1.0) > 0.01:
		rows.append(["공명·강화·패치", rest, "k:mod"])
	return rows


func _draw() -> void:
	font = game.ui_font
	_w = size.x
	if mode == "tower" and is_instance_valid(tower):
		_draw_tower()
	elif mode == "card":
		_draw_card()


func _draw_tower() -> void:
	var tw := tower
	var x := 0.0
	var y := 0.0
	var w := size.x
	var els: Dictionary = tw.eff if not tw.eff.is_empty() else tw.elements
	# 제목 → 핵심 수치 → 속성 칩. 속성이 많아져도 수치를 밀어내지 않는다.
	var pname := Pat.pname(tw.pattern) + ("" if tw.plv == 1 else " Lv%d" % tw.plv)
	Glyph.pat(self, tw.pattern, Vector2(10, 14), 9, Color.WHITE)
	_txt(Vector2(26, 21), pname, 18, Color.WHITE)
	y = primary_metrics_rect().position.y
	var hc := tw.hit_calc()
	var one: float = hc["one"] + hc["metal"]
	var iv := tw.attack_iv()
	var rt := tw.range_text()
	var far := rt.begins_with("화면 끝까지")
	var rnum := rt
	var match_num := RegEx.create_from_string("\\d+").search(rt)
	if match_num: rnum = match_num.get_string()
	# 숫자 타일 2x2
	var tw2 := (w - 8.0) / 2.0
	var shots: float = hc["shots"] if tw.pattern != "wall" else 1.0
	var cont := tw.pattern in ["spray", "stream"]
	var dmg_big := Tower.tip_num(one) + (" ×%s" % Tower.tip_num(shots) if shots > 1.0 else "")
	_tile(Rect2(0, y, tw2, 52), "dmg", GOLD, dmg_big, "초당 피해 (계속)" if cont else "한 발 피해")
	var rate := ("%s번" % Tower.tip_num(1.0 / iv)) if iv > 0.0 else "계속"
	var pc := roundi((tw.pspd() - 1.0) * 100.0)
	_tile(Rect2(tw2 + 8, y, tw2, 52), "rate", BLUE, rate, "1초에" + ("  (%s%d%%)" % ["+" if pc > 0 else "", pc] if pc != 0 else ""))
	var dps := one * shots * (1.0 / iv if iv > 0.0 else 1.0)
	_tile(Rect2(0, y + 60, tw2, 52), "kill", Color(1, 0.6, 0.4), Tower.tip_num(dps), "기본 공격 계산/초")
	var ci := tw.crit_info()
	if ci[0] > 0.0:
		_tile(Rect2(tw2 + 8, y + 60, tw2, 52), "e:%d" % Elem.LIGHT, Color.WHITE, "%d%%" % roundi(ci[0] * 100.0), "치명타 ×%s" % ci[1])
	else:
		_tile(Rect2(tw2 + 8, y + 60, tw2, 52), "range", GREEN, "끝까지" if far else rnum, ("%s부터 약해짐" % rnum) if far else "사거리")
	var cx := 0.0
	var cy := primary_metrics_rect().end.y + 8.0
	for e in tw.order:
		var label := "%s %d" % [Elem.NAMES[e], tw.lv(e)]
		var cw := 34.0 + _tw(label, 13)
		if cx > 0 and cx + cw > w:
			cx = 0.0
			cy += 28.0
		cx += _chip(Vector2(cx, cy), "e:%d" % e, label, Elem.COLORS[e]) + 4.0
	y = tower_header_h() + 8.0 + 120.0
	_txt(Vector2(0, y + 14), targeting_summary(tw), 12, BLUE, w)
	y += 22.0
	var support: String = game.hud_system.support_summary(tw)
	if support != "":
		_txt(Vector2(0, y + 14), support, 12, GREEN, w)
		y += 22.0
	if preview_visible:
		var preview_size := _preview_size()
		_box(Rect2(Vector2((w - preview_size.x) / 2.0, y), preview_size), Color(0, 0, 0, 0.3))
		y += preview_size.y + 8.0
	if share >= 0.0:
		_txt(Vector2(0, y + 12), share_label, 12, DIM)
		var bx := _tw(share_label, 12) + 8.0
		var bw := w - bx - 40.0
		draw_rect(Rect2(bx, y + 4, bw, 8), Color(1, 1, 1, 0.06))
		draw_rect(Rect2(bx, y + 4, bw * clampf(share, 0, 1), 8), GREEN)
		_txt(Vector2(w - 34, y + 13), "%d%%" % roundi(share * 100.0), 12, Color(0.7, 1, 0.7))
		y += 22.0
	if src_basic_h() > 0.0:
		_draw_src_basic(Vector2(0, y), w)
		y += src_basic_h()
	# 바로 아래 [자세히]/[간단히] 버튼(card_dock이 detail_btn_rect에 둠) 옆 안내
	var br := detail_btn_rect()
	if not detail:
		var hx := br.end.x + 10.0
		var hy := br.position.y + br.size.y * 0.5 + 5.0
		if not game.touch_ui:  # 마우스: 누르고 있는 동안만 보는 Shift도 그대로
			var kw := _tw("Shift", 11) + 8.0
			Glyph.keycap(self, font, Vector2(hx + kw, hy - 13.0), "Shift", 11)
			hx += kw + 6.0
		_txt(Vector2(hx, hy), "출처별 피해·내역", 12, DIM, w - hx)
		return
	y = br.end.y + 8.0
	draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.08), 1)
	y += 8.0
	# 피해 출처: 속성·기본 공격·강화·반응… 묶음마다 피해·몫, 강화·반응 등은 하나하나 펼침
	y = _draw_src_detail(y, w)
	# 피해 만들기: 곱셈 사슬
	var df := tw.dmg_factors()
	_txt(Vector2(0, y + 10), "피해 만들기", 12, DIM)
	y += 20.0
	var px := 0.0
	for c in df["chain"]:
		var cw := _tw(c[0], 15) + 14.0
		if px > 0.0 and px + cw > w:
			px = 0.0
			y += 46.0
		var last: bool = c[1] == ""
		_box(Rect2(px, y, cw, 26), Color(1, 0.85, 0.45, 0.18 if last else 0.07), Color(1, 0.85, 0.45, 0.3), 5)
		_txt(Vector2(px + 7, y + 19), c[0], 15, Color(1, 0.92, 0.6) if last else Color.WHITE)
		if not last:
			_txt(Vector2(px + 7, y + 39), c[1], 10, Color(1, 1, 1, 0.45), cw)
		px += cw + 6.0
	y += 50.0
	# 배율 내역: 막대 길이 = 얼마나 키웠나 (x2면 꽉 참)
	for row in _mul_rows(df):
		_bar(Vector2(0, y + 12), w, row[2], row[0], row[1], GOLD)
		y += 20.0
	y += 8.0
	# 공격 속도: 내역 막대 + 1초 동안 쏘는 순간
	_txt(Vector2(0, y + 10), ("%.2f초마다 한 번" % iv) if iv > 0.0 else "계속 뿜음", 12, Color(BLUE, 0.85))
	y += 20.0
	for sp in tw.spd_parts():
		_bar(Vector2(0, y + 12), w, "rate", sp[0], sp[1], BLUE)
		y += 20.0
	if iv > 0.0:
		_rate_strip(Vector2(6, y + 12), w - 12, iv)
		y += 34.0
	y += 8.0
	# 반응: 짝 속성 그림 + 이름
	for rx in tw.reactions():
		Glyph.elem(self, rx["a"], Vector2(8, y + 9), 7)
		_txt(Vector2(17, y + 14), "+", 13, DIM)
		Glyph.elem(self, rx["b"], Vector2(34, y + 9), 7)
		_txt(Vector2(48, y + 14), str(rx["name"]), 13, rx.get("color", Color(1, 0.75, 0.4)), w - 48)
		y += 22.0
	var ex := tw.extras_text()
	if ex != "":
		Glyph.kind(self, "mod", Vector2(8, y + 9), 7, Color(1, 0.85, 0.45))
		_txt(Vector2(22, y + 14), ex, 12, Color(1, 0.85, 0.45), w - 22)


## 기본: 이번 판 피해를 묶음 색으로 나눈 막대 한 줄 + 큰 묶음 칩(그림·몫).
func _draw_src_basic(p: Vector2, w: float) -> void:
	var gs := src_data()
	var tot := _src_total
	var lab := "이번 판 출처"
	_txt(Vector2(p.x, p.y + 12), lab, 12, DIM)
	var x := p.x + _tw(lab, _efs(12)) + 8.0
	var bw := w - x
	var bh := 10.0
	draw_rect(Rect2(x, p.y + 3, bw, bh), Color(1, 1, 1, 0.06))
	for g in gs:
		var gw: float = bw * g["val"] / tot
		draw_rect(Rect2(x, p.y + 3, maxf(gw - 1.0, 1.0), bh), Color(g["col"], 0.9))
		x += gw
	var cx := 0.0
	var cy := p.y + bh + 8.0
	var shown := 0
	for g in gs:
		var label := src_pct(g["val"], tot)
		var cw := 24.0 + _tw(label, _efs(12)) + 6.0
		var rest := gs.size() - shown - 1
		if cx + cw > w - (30.0 if rest > 0 else 0.0):
			break
		_box(Rect2(cx, cy, cw, 22), Color(g["col"], 0.12), Color(g["col"], 0.35), 11)
		_icon(g["icon"], Vector2(cx + 12, cy + 11), 6, g["col"])
		_txt(Vector2(cx + 22, cy + 16), label, 12, Color(g["col"]).lightened(0.3))
		cx += cw + 4.0
		shown += 1
	if shown < gs.size():
		_txt(Vector2(cx + 2, cy + 16), "+%d" % (gs.size() - shown), 12, DIM)


## 자세히: 묶음 한 줄(그림·이름·막대·피해·몫) + 강화·반응 등 안의 항목 줄. 끝난 y를 돌려준다.
func _draw_src_detail(y: float, w: float) -> float:
	var gs := src_data()
	if gs.is_empty():
		return y
	var tot := _src_total
	_txt(Vector2(0, y + 10), "피해 출처 · 이번 판 %s" % src_num(tot), 12, DIM, w)
	y += 20.0
	var rw := _tw("99.9만", 13) + _tw("100%", 13) + 10.0  # 오른쪽 숫자 칸
	var nx := 0.0  # 막대 시작: 가장 긴 이름 뒤 (너무 길면 폭의 45%에서 자름)
	for g in gs:
		nx = maxf(nx, 26.0 + _tw(src_row_name(g), 13))
	nx = clampf(nx, 80.0, w - rw - 48.0)  # 막대는 48 이상 남김
	for g in gs:
		var col: Color = g["col"]
		var kids: Array = g["kids"]
		var name := src_row_name(g)
		_icon(g["icon"], Vector2(8, y + 9), 7, col)
		_txt(Vector2(20, y + 15), name, 13, Color(col).lightened(0.25), nx - 24)
		_src_row_bar(Rect2(nx, y + 6, w - nx - rw, 8), g["val"] / tot, col, 0.85)
		_src_row_num(Vector2(w - rw, y + 15), rw, g["val"], tot, 13, Color.WHITE)
		y += SRC_ROW_H
		if src_kids_shown(g):
			for kd in kids:
				draw_line(Vector2(9, y - 4), Vector2(9, y + 9), Color(col, 0.35), 1)
				draw_line(Vector2(9, y + 9), Vector2(16, y + 9), Color(col, 0.35), 1)
				# 항목 줄은 막대 없이 이름을 숫자 칸 앞까지 (긴 반응·특징 이름이 잘리지 않게)
				_txt(Vector2(22, y + 13), str(kd[0]), 11, Color(1, 1, 1, 0.72), w - rw - 26)
				_src_row_num(Vector2(w - rw, y + 13), rw, kd[1], tot, 11, Color(1, 1, 1, 0.72))
				y += SRC_KID_H
	return y + 6.0


func _src_row_bar(r: Rect2, k: float, col: Color, a: float) -> void:
	draw_rect(r, Color(1, 1, 1, 0.06))
	draw_rect(Rect2(r.position, Vector2(maxf(r.size.x * clampf(k, 0.0, 1.0), 2.0), r.size.y)), Color(col, a))


## 오른쪽 정렬: 피해 · 몫%
func _src_row_num(p: Vector2, rw: float, v: float, tot: float, fs: float, col: Color) -> void:
	var pct := src_pct(v, tot)
	var pw := _tw("100%", _efs(fs))
	_txt(Vector2(p.x + rw - pw, p.y), pct, fs, col)
	var ns := src_num(v)
	_txt(Vector2(p.x + rw - pw - 6.0 - _tw(ns, _efs(fs)), p.y), ns, fs, Color(col, 0.6))


func _bar(p: Vector2, w: float, icon: String, label: String, val: float, col: Color) -> void:
	_icon(icon, p + Vector2(7, -4), 6, col)
	_txt(p + Vector2(18, 0), label, 12, Color(1, 1, 1, 0.7), 96)
	var bx := p.x + 116.0
	var bw := w - 116.0 - 48.0
	draw_rect(Rect2(bx, p.y - 9, bw, 7), Color(1, 1, 1, 0.06))
	var k := log(maxf(val, 0.01)) / log(2.0)
	if k >= 0.0:
		draw_rect(Rect2(bx, p.y - 9, bw * clampf(k, 0.03, 1.0), 7), Color(col, 0.85))
	else:
		draw_rect(Rect2(bx, p.y - 9, bw * clampf(-k, 0.03, 1.0), 7), Color(1, 0.5, 0.45, 0.85))
	_txt(Vector2(p.x + w - 44, p.y), "×%.2f" % val, 12, col.lightened(0.2))


## 1초 동안 공격하는 순간: 점이 지나가며 빛난다.
func _rate_strip(p: Vector2, w: float, iv: float) -> void:
	draw_line(p, p + Vector2(w, 0), Color(1, 1, 1, 0.15), 2)
	for i in 3:
		var x := p.x + w * i / 2.0
		draw_line(Vector2(x, p.y - 3), Vector2(x, p.y + 3), Color(1, 1, 1, 0.25), 1)
		_txt(Vector2(x - (10 if i == 2 else 4), p.y + 16), ["0", "0.5", "1초"][i], 9, Color(1, 1, 1, 0.4))
	var n := mini(floori(1.0 / iv), 20)
	var now := fmod(t, 1.0)
	for i in n:
		var at := (i + 0.5) * iv
		if at > 1.0:
			break
		var lit := absf(now - at) < 0.06
		draw_circle(Vector2(p.x + w * at, p.y), 6.0 if lit else 4.0, Color(BLUE, 1.0 if lit else 0.55))
	draw_circle(Vector2(p.x + w * now, p.y), 2, Color.WHITE)


func _draw_card() -> void:
	var w := size.x
	var col := Color(1, 0.85, 0.45)
	if head.has("e"):
		col = Elem.COLORS[head["e"]]
		Glyph.elem(self, head["e"], Vector2(10, 14), 9)
	elif head.has("pat"):
		col = Color.WHITE
		Glyph.pat(self, head["pat"], Vector2(10, 14), 9, col)
	else:
		Glyph.kind(self, str(head.get("kind", "mod")), Vector2(10, 14), 9, col)
	var name: String = head.get("name", "")
	_txt(Vector2(26, 21), name, 18, col.lightened(0.2), w - 70)
	if head.has("lv"):
		var bx := 32.0 + _tw(name, 18)
		_box(Rect2(bx, 3, 34, 20), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.2), 4)
		_txt(Vector2(bx + 6, 18), str(head["lv"]), 12)
	var y := 38.0
	var pr := Rect2(0, y, w, 90)
	match str(card.get("type", "")):
		"elem":
			_elem_preview(pr, card["e"])
		"pat":
			_pat_preview(pr, card["id"], -1, Tower.BASE_IV.get(card["id"], 0.0), card["id"] in Tower.FAR_PATS, "", "")
		_:
			_kind_preview(pr)
	y += 98.0
	var tw2 := (w - 8.0) / 2.0
	_tile(Rect2(0, y, tw2, 50), "i:place_on", Color(0.6, 0.85, 0.9), "%d곳" % take, "넣을 수 있음")
	_tile(Rect2(tw2 + 8, y, tw2, 50), "k:rx", Color(1, 0.75, 0.4), "%d곳" % react, "새 반응")
	y += 60.0
	# 고리 범례
	draw_arc(Vector2(9, y + 8), 7, 0, TAU, 20, Color(0.6, 0.85, 0.9), 1.5)
	_txt(Vector2(22, y + 13), "넣을 곳", 12, DIM)
	var lx := 34.0 + _tw("넣을 곳", 12)
	draw_arc(Vector2(lx + 10, y + 8), 7, 0, TAU, 20, Color(1, 0.75, 0.4), 3)
	draw_arc(Vector2(lx + 10, y + 8), 10, 0, TAU, 20, Color(1, 0.75, 0.4, 0.35), 3)
	_txt(Vector2(lx + 24, y + 13), "새 반응", 12, DIM)
	y += 22.0
	if not partners.is_empty():
		_txt(Vector2(0, y + 14), "반응 짝", 12, DIM)
		var px := _tw("반응 짝", 12) + 12.0
		var shown := 0
		for e in partners:
			if px + 24.0 > w - 26.0:
				break
			Glyph.elem(self, e, Vector2(px + 8, y + 9), 7)
			px += 24.0
			shown += 1
		if shown < partners.size():
			_txt(Vector2(px + 2, y + 14), "+%d" % (partners.size() - shown), 12, Color(1, 1, 1, 0.45))
