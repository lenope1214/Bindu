class_name RecordsView
extends Control
## 기록 창 그림판 (2026-12-13 글→그림): 예전엔 맵별 최고 기록·업적 등급별 수·조합 도감을 글 열두 줄로 적었다.
## 맵 카드 셋(길 그림·웨이브·점수) · 규칙별 최고 웨이브 막대 · 처치·판 수 칩 · 업적 등급 막대 · 조합 도감 막대 + 찾은 반응 색 점 쌍.
## 클릭은 뒤 창(records_panel)이 받아 닫는다 (MOUSE_FILTER_IGNORE).

var session  # BinduSession
const PAD := 18.0


func _init(s) -> void:
	session = s
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _fs(n: int) -> int:
	return Meta.fs(n)


## 그림판이 바라는 창 높이 (위아래 여백 포함).
func need_h() -> float:
	return PAD + 34.0 + 10.0 + _map_h() + 12.0 + 30.0 + 18.0 + _sec_h() + 14.0 + _sec_h() + 26.0 + PAD


func _map_h() -> float:
	return 62.0 + _fs(26) + _fs(13)


func _sec_h() -> float:
	return _fs(16) + 10.0 + 12.0 + 10.0 + _fs(13) + 6.0


func _text(t: String, at: Vector2, fs: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(session.ui_font, at, t, align, w, fs, col)


func _tw(t: String, fs: int) -> float:
	return session.ui_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _bar(r: Rect2, k: float, col: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.08)
	bg.set_corner_radius_all(int(r.size.y / 2.0))
	draw_style_box(bg, r)
	if k > 0.0:
		var fg := StyleBoxFlat.new()
		fg.bg_color = col
		fg.set_corner_radius_all(int(r.size.y / 2.0))
		draw_style_box(fg, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * clampf(k, 0.0, 1.0)), r.size.y)))


func _draw() -> void:
	var W := size.x - PAD * 2.0
	var x0 := PAD
	var y := PAD
	var dim := Color(1, 1, 1, 0.5)
	# 머리: 그림 + 기록 + 규칙 칩, 오른쪽 끝에 닫는 법
	Glyph.ui(self, "records", Vector2(x0 + 10.0, y + 14.0), 10.0, Color(1, 0.85, 0.4))
	_text("기록", Vector2(x0 + 28.0, y + 14.0 + _fs(20) * 0.36), _fs(20), Color.WHITE)
	var rn: String = Rules.NAMES[Meta.rules]
	var cw := _tw(rn, _fs(13)) + 20.0
	var hx := x0 + 34.0 + _tw("기록", _fs(20))
	Icons.chip(self, session.ui_font, Rect2(hx, y + 2.0, cw, 24.0), "", Color.WHITE, rn, Color(0.75, 0.9, 1), _fs(13), Color(0.3, 0.5, 0.8, 0.18), Color(0.5, 0.7, 1, 0.35))
	var close_t := "누르면 닫기" if session.touch_ui else "아무 곳이나 클릭: 닫기"
	_text(close_t, Vector2(x0, y + 14.0 + _fs(12) * 0.36), _fs(12), Color(1, 1, 1, 0.35), HORIZONTAL_ALIGNMENT_RIGHT, W)
	y += 44.0
	# 맵 카드 셋
	var n: int = Meta.PICK_MAPS.size()
	var gap := 10.0
	var mw := (W - gap * (n - 1)) / n
	var mh := _map_h()
	for i in n:
		var id: String = Meta.PICK_MAPS[i]
		var r := Rect2(x0 + i * (mw + gap), y, mw, mh)
		var m: Dictionary = Meta.MAPS[id]
		var sb := StyleBoxFlat.new()
		sb.bg_color = (m["bg"] as Color).lightened(0.06)
		sb.border_color = Color(1, 0.85, 0.45, 0.8) if id == Meta.map_id else Color(1, 1, 1, 0.1)
		sb.set_border_width_all(2 if id == Meta.map_id else 1)
		sb.set_corner_radius_all(8)
		draw_style_box(sb, r)
		session.menu_system._draw_map_path(self, id, r.position + Vector2(36.0, 44.0), 14.0, Color(0.75, 0.85, 1.0, 0.6))
		_text(m["name"], r.position + Vector2(72.0, 26.0), _fs(15), Color(1, 1, 1, 0.85))
		var b := Meta.best_of(Meta.key(id))
		# 큰 웨이브 수
		Icons.draw(self, "wave", r.position + Vector2(82.0, 56.0), 8.0, Color(0.6, 0.8, 1))
		_text(str(b[0]), r.position + Vector2(96.0, 56.0 + _fs(26) * 0.36), _fs(26), Color.WHITE if b[0] > 0 else dim)
		# 점수
		var sy := r.position.y + 66.0 + _fs(26) * 0.4
		Icons.draw(self, "score", Vector2(r.position.x + 82.0, sy), 7.0, Color(1, 0.85, 0.4))
		_text(session.num(b[1]), Vector2(r.position.x + 96.0, sy + _fs(14) * 0.36), _fs(14), Color(1, 0.9, 0.6) if b[1] > 0 else dim)
		# 쉽게 모드 기록은 따로 작은 칩
		var e := Meta.best_of(Meta.key(id) + Meta.EASY_TAG)
		if e[0] > 0:
			var et := "쉽게 %d" % e[0]
			var ew := _tw(et, _fs(11)) + 14.0
			Icons.chip(self, session.ui_font, Rect2(r.end.x - ew - 8.0, r.end.y - 24.0, ew, 18.0), "", Color.WHITE, et, Color(0.6, 0.85, 1), _fs(11), Color(0.2, 0.4, 0.7, 0.25), Color(0.5, 0.7, 1, 0.3))
	y += mh + 12.0
	# 지금 맵의 규칙별 최고 웨이브 막대 + 처치·판 수 칩
	var vals := []
	var mx := 1
	for rid in Rules.IDS:
		var w: int = Meta.best_of(Meta.key(Meta.map_id, rid))[0]
		vals.append([Rules.NAMES[rid], w])
		mx = maxi(mx, w)
	var rx := x0
	_text(Meta.map_name(Meta.map_id), Vector2(rx, y + 15.0 + _fs(12) * 0.36), _fs(12), dim)
	rx += _tw(Meta.map_name(Meta.map_id), _fs(12)) + 12.0
	for v in vals:
		_text(v[0], Vector2(rx, y + 15.0 + _fs(13) * 0.36), _fs(13), Color(1, 1, 1, 0.75))
		rx += _tw(v[0], _fs(13)) + 6.0
		_bar(Rect2(rx, y + 10.0, 70.0, 10.0), float(v[1]) / mx, Color(0.55, 0.8, 1.0))
		_text(str(v[1]), Vector2(rx + 76.0, y + 15.0 + _fs(13) * 0.36), _fs(13), Color.WHITE)
		rx += 76.0 + _tw(str(v[1]), _fs(13)) + 16.0
	var chips := [["kill", session.num(Meta.total_kills), "처치"], ["flag", "%d판" % Meta.games, ""]]
	var cx := x0 + W
	for ch in chips:
		var t: String = ch[1]
		var w := _tw(t, _fs(14)) + 34.0
		cx -= w
		Icons.chip(self, session.ui_font, Rect2(cx, y + 2.0, w, 26.0), "", Color.WHITE, "", Color.WHITE, _fs(14))
		Glyph.ui(self, ch[0], Vector2(cx + 14.0, y + 15.0), 7.0, Color(0.85, 0.9, 1))
		_text(t, Vector2(cx + 26.0, y + 15.0 + _fs(14) * 0.36), _fs(14), Color.WHITE)
		cx -= 8.0
	y += 30.0
	# 예전 규칙 기록 (있을 때만, 한 줄)
	var olds := PackedStringArray()
	for r in Rules.OLD_IDS:
		var w: int = Meta.best_of(Meta.key(Meta.map_id, r, true))[0]
		if w > 0:
			olds.append("버전 %d: %d" % [r, w])
	if not olds.is_empty():
		_text("이전 규칙 최고 웨이브  " + " · ".join(olds), Vector2(x0, y + _fs(11)), _fs(11), Color(1, 1, 1, 0.4))
	y += 18.0
	# 업적: 전체 막대 + 등급별 막대
	var got: int = Meta.achieved.size()
	var all_n: int = Ach.LIST.size()
	_section(Vector2(x0, y), W, "ach", Color(1, 0.8, 0.4), "업적", got, all_n, Color(1, 0.8, 0.4))
	if Meta.title != "":
		var tt: String = "칭호 " + Meta.ACHIEVEMENTS[Meta.title]["name"]
		_text(tt, Vector2(x0, y + _fs(16) * 0.8), _fs(13), Color(1, 0.85, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, W - 70.0)
	var ty := y + _fs(16) + 10.0 + 12.0 + 10.0
	var tw := W / Ach.TIER_IDS.size()
	for i in Ach.TIER_IDS.size():
		var tid: String = Ach.TIER_IDS[i]
		var of_t := Ach.LIST.filter(func(a): return a["tier"] == tid)
		var g := of_t.filter(func(a): return Meta.achieved.has(a["id"])).size()
		var col: Color = Ach.TIERS[tid]["color"]
		var tx := x0 + i * tw
		draw_circle(Vector2(tx + 5.0, ty + _fs(13) * 0.5), 4.0, col)
		_text("%s %d/%d" % [Ach.TIERS[tid]["name"], g, of_t.size()], Vector2(tx + 14.0, ty + _fs(13) * 0.86), _fs(13), Color(col, 0.9))
		_bar(Rect2(tx + 14.0, ty + _fs(13) + 4.0, tw - 30.0, 4.0), float(g) / maxi(1, of_t.size()), col)
	y += _sec_h() + 14.0
	# 조합 도감: 막대 + 찾은 반응을 두 속성 색 점 쌍으로
	_section(Vector2(x0, y), W, "rx", Color(0.75, 0.6, 1), "조합 도감", Meta.codex.size(), Elem.REACTIONS.size(), Color(0.75, 0.6, 1))
	var py := y + _fs(16) + 10.0 + 12.0 + 10.0 + _fs(13) * 0.5
	var px := x0 + 6.0
	var shown := 0
	var found := 0
	for r in Elem.REACTIONS:
		if Meta.codex.has(r["id"]):
			found += 1
	for r in Elem.REACTIONS:
		if not Meta.codex.has(r["id"]):
			continue
		if px + 26.0 > x0 + W - 60.0:
			break
		draw_circle(Vector2(px + 5.0, py), 5.0, Elem.COLORS[r["a"]])
		draw_circle(Vector2(px + 13.0, py), 5.0, Elem.COLORS[r["b"]])
		px += 24.0
		shown += 1
	if found == 0:
		_text("아직 찾은 조합이 없어요", Vector2(x0, py + _fs(12) * 0.36), _fs(12), Color(1, 1, 1, 0.4))
	elif shown < found:
		_text("+%d" % (found - shown), Vector2(px + 2.0, py + _fs(12) * 0.36), _fs(12), dim)
	y += _sec_h()
	_text("업적·조합 전체는 도감%s" % ("" if session.touch_ui else "(K)"), Vector2(x0, y + 14.0), _fs(12), Color(1, 1, 1, 0.35), HORIZONTAL_ALIGNMENT_CENTER, W)


## 소제목 줄: 그림 · 이름 · 막대 · n / m.
func _section(at: Vector2, W: float, icon: String, icol: Color, title: String, got: int, all_n: int, col: Color) -> void:
	var cy := at.y + _fs(16) * 0.5
	Glyph.kind(self, icon, Vector2(at.x + 9.0, cy), 8.0, icol)
	_text(title, Vector2(at.x + 24.0, cy + _fs(16) * 0.36), _fs(16), Color.WHITE)
	var t := "%d / %d" % [got, all_n]
	_text(t, Vector2(at.x, cy + _fs(14) * 0.36), _fs(14), Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, W)
	_bar(Rect2(at.x, at.y + _fs(16) + 10.0, W, 12.0), float(got) / maxi(1, all_n), col)
