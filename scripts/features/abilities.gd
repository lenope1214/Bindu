class_name BinduAbilities
extends BinduFeature
## 기맥·중앙 기술과 쿨다운. 예약 콜백은 main의 순서를 따른다.

func leys_on() -> bool:
	var session: BinduSession = self.session
	return Rules.t("ley_on") > 0.0 and session.mp_mode == "" and OS.get_environment("LEY") != "0"  # 봇 비교용: LEY=0이면 끔


## 기맥 종류 (2026-12-04): 자리마다 효과가 다르다. 0 피해 · 1 공격 속도 · 2 사거리 · 3 특수 반응 피해.
const LEY_DMG := 0
const LEY_SPD := 1
const LEY_REACH := 2
const LEY_RX := 3
const LEY_NAMES := ["피해", "공격 속도", "사거리", "반응 피해"]
const LEY_KEYS := ["ley_dmg", "ley_spd", "ley_reach", "ley_rx"]
const LEY_GLYPH := ["dmg", "rate", "range", "rx"]
const LEY_COLORS := [Color(1.0, 0.55, 0.4), Color(1.0, 0.85, 0.35), Color(0.55, 0.95, 0.6), Color(0.8, 0.6, 1.0)]


## 새 판: ley_n곳을 전장 넓게(중앙에서 150 넘게, 가장자리 90 안쪽) 방향을 나눠 하나씩, 서로 200 넘게 떨어뜨려 뽑는다.
## 거리는 전장 가로 1280 기준이라 전장이 커지면 같이 커진다. 회랑은 길 안에서 가로로 고르게.
## 자리마다 종류(네 가지가 적어도 한 번씩), 켜지는 차례(ley_order)도 판 번호로 정한다.
func _ley_new_run() -> void:
	var session: BinduSession = self.session
	session.ley = []
	session.ley_kind = []
	session.ley_order = []
	if not leys_on():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(session.run_id + "ley")
	var fr := session.combat_system.field_rect().grow(-90.0)
	var c := session.viewport_system.core()
	var sc := session.combat_system.field_rect().size.x / 1232.0  # 1280 - 2 x (반지름 18 + 6)
	var n := maxi(1, int(Rules.t("ley_n")))
	var near := 150.0 * sc
	var sep := 200.0 * sc
	var line := Meta.map_id == "line"
	var rot := rng.randf() * TAU
	for k in n:
		for tries in 300:
			var p: Vector2
			if line:
				# 회랑: 문에서 near 넘게, 길 길이를 n칸으로 나눠 칸마다 하나
				var x0 := c.x + signf(session.viewport_system.center().x - c.x) * near
				var x1 := fr.end.x if x0 > c.x else fr.position.x
				var t := (k + rng.randf_range(0.15, 0.85)) / n
				p = Vector2(lerpf(x0, x1, t), c.y + rng.randf_range(-BinduSession.LINE_HALF + 50.0, BinduSession.LINE_HALF - 50.0))
			else:
				var a := rot + TAU * (k + rng.randf_range(0.1, 0.9)) / n
				p = c + Vector2.from_angle(a) * rng.randf_range(near, 900.0 * sc)
				if not fr.has_point(p):
					continue
			if session.ley.any(func(q): return q.distance_to(p) < sep):
				continue
			session.ley.append(p)
			break
	for tries in 600:  # 방향 칸에서 못 뽑은 자리는 아무 데나
		if session.ley.size() >= n:
			break
		var p := Vector2(rng.randf_range(fr.position.x, fr.end.x), rng.randf_range(fr.position.y, fr.end.y))
		if line:
			p.y = c.y + rng.randf_range(-BinduSession.LINE_HALF + 50.0, BinduSession.LINE_HALF - 50.0)
		var d := absf(p.x - c.x) if line else p.distance_to(c)
		if d < near or session.ley.any(func(q): return q.distance_to(p) < sep):
			continue
		session.ley.append(p)
	var kinds := [LEY_DMG, LEY_SPD, LEY_REACH, LEY_RX]
	while kinds.size() < session.ley.size():
		kinds.append(rng.randi_range(0, 3))
	_shuffle(kinds, rng)
	for i in session.ley.size():
		session.ley_kind.append(kinds[i])
		session.ley_order.append(i)
	_shuffle(session.ley_order, rng)


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func ley_kind_at(i: int) -> int:
	var session: BinduSession = self.session
	return session.ley_kind[i] if i < session.ley_kind.size() and session.ley_kind[i] in [0, 1, 2, 3] else LEY_DMG


## 지금 싸우는(쉬는 시간이면 다음) 웨이브 번호.
func ley_wave() -> int:
	var session: BinduSession = self.session
	return session.wave if session.phase == BinduSession.Phase.WAVE else session.wave + 1


## 웨이브 w에 켜진 자리 번호들. ley_cycle 웨이브마다 차례(ley_order)에서 하나 꺼지고 다음 하나가 켜진다.
## 차례가 없거나(예전 저장·점검) 자리가 ley_live 이하면 모두 켜짐.
func ley_live_at(w: int) -> Array:
	var session: BinduSession = self.session
	var n := session.ley.size()
	var live := int(Rules.t("ley_live"))
	var cyc := int(Rules.t("ley_cycle"))
	if live <= 0 or n <= live or session.ley_order.size() != n:
		return range(n)
	var k := maxi(0, w - 1) / cyc if cyc > 0 else 0
	var out := []
	for j in live:
		out.append(int(session.ley_order[(k + j) % n]))
	return out


func ley_live() -> Array:
	return ley_live_at(ley_wave())


## 다음 웨이브에 바뀌면 [꺼질 자리, 켜질 자리], 아니면 [].
func ley_soon() -> Array:
	var now := ley_live()
	var nxt := ley_live_at(ley_wave() + 1)
	var off := now.filter(func(i): return not i in nxt)
	var on := nxt.filter(func(i): return not i in now)
	if off.is_empty() and on.is_empty():
		return []
	return [off, on]


## 켜진 자리 좌표 (튜토리얼·안내용).
func ley_live_pts() -> Array:
	var session: BinduSession = self.session
	return ley_live().map(func(i): return session.ley[i])


## 이 오브젝트가 받는 기맥 종류 (-1 없음): 켜진 자리 ley_r 안이고, 그 자리에 가장 가까운 오브젝트.
## 한 시뮬 단계 안에서는 맞을 때마다 다시 세지 않는다(ley_memo: sim_id → 결과).
var ley_memo := {}
var ley_memo_id := -1


func ley_kind_of(t: Node) -> int:
	var session: BinduSession = self.session
	if session.ley.is_empty():
		return -1
	if session.phase == BinduSession.Phase.WAVE:
		if ley_memo_id != session.sim_id:
			ley_memo_id = session.sim_id
			ley_memo = {}
		var id := t.get_instance_id()
		if not ley_memo.has(id):
			ley_memo[id] = _ley_kind_of(t)
		return ley_memo[id]
	return _ley_kind_of(t)


func on_ley(t: Node) -> bool:
	return ley_kind_of(t) >= 0


## 기맥 종류 kind의 배율 (그 종류 기맥 위가 아니면 1).
func ley_k(t: Node, kind: int) -> float:
	return 1.0 + Rules.t(LEY_KEYS[kind]) if ley_kind_of(t) == kind else 1.0


## 정보창 한 줄 ("기맥 공격 속도 +15%"), 기맥 위가 아니면 "".
func ley_text(t: Node) -> String:
	var k := ley_kind_of(t)
	if k < 0:
		return ""
	return "기맥 %s +%d%%" % [LEY_NAMES[k], roundi(Rules.t(LEY_KEYS[k]) * 100.0)]


func _ley_kind_of(t: Node) -> int:
	var session: BinduSession = self.session
	var r := Rules.t("ley_r")
	for i in ley_live():
		var p: Vector2 = session.ley[i]
		if t.position.distance_to(p) >= r:
			continue
		var mine := true
		for o in session.towers.get_children():
			if o != t and o.position.distance_to(p) < t.position.distance_to(p):
				mine = false
				break
		if mine:
			return ley_kind_at(i)
	return -1


## 켜진 자리: 청록 고리 + 가운데 종류 그림(종류 색). 꺼진 자리: 옅은 회색 고리.
## 다음 웨이브에 켜질 자리는 점선 청록 고리, 꺼질 자리는 깜빡인다.
func _draw_ley() -> void:
	var session: BinduSession = self.session
	if session.ley.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var r := Rules.t("ley_r")
	var live := ley_live()
	var soon := ley_soon()
	var off_soon: Array = soon[0] if not soon.is_empty() else []
	var on_soon: Array = soon[1] if not soon.is_empty() else []
	for i in session.ley.size():
		var p: Vector2 = session.ley[i]
		var kc: Color = LEY_COLORS[ley_kind_at(i)]
		if not i in live:
			if i in on_soon:
				var a2 := 0.55 + 0.3 * sin(now * 4.0)
				for k in 12:
					var a0 := TAU * k / 12.0 + now * 0.6
					session.draw_arc(p, r, a0, a0 + 0.26, 4, Color(BinduSession.BUILD_COLOR, a2), 2.0)
				Glyph.ui(session, LEY_GLYPH[ley_kind_at(i)], p, 9.0, Color(kc, a2))
			else:
				session.draw_arc(p, r, 0, TAU, 32, Color(0.6, 0.65, 0.7, 0.18), 1.5)
				Glyph.ui(session, LEY_GLYPH[ley_kind_at(i)], p, 8.0, Color(0.6, 0.65, 0.7, 0.25))
			continue
		var used := false
		for t in session.towers.get_children():
			if t.position.distance_to(p) < r:
				used = true
				break
		var a := 0.5 + 0.2 * sin(now * 2.0 + p.x * 0.01)
		if i in off_soon:
			a *= 0.35 + 0.65 * absf(sin(now * 5.0))  # 다음 웨이브에 꺼짐: 깜빡
		session.draw_circle(p, r, Color(BinduSession.BUILD_COLOR, 0.08 if not used else 0.16))
		for k in 6:
			var a0 := TAU * k / 6.0 + now * 0.4
			session.draw_arc(p, r, a0, a0 + 0.6, 6, Color(BinduSession.BUILD_COLOR, a if not used else 0.9), 2.0)
		if not used:
			Glyph.ui(session, LEY_GLYPH[ley_kind_at(i)], p, 13.0, Color(kc, 0.5 + a * 0.5))
		else:
			Glyph.ui(session, LEY_GLYPH[ley_kind_at(i)], p + Vector2(r * 0.72, -r * 0.72), 7.0, kc)


# ---------- 중앙 기술 (Skill) ----------

var auto_skills := false  # 봇·점검: 설정과 상관없이 자동 사용
var skill_auto_btn: Button

## 전투 조작부 전체. 정보창·배지는 수동/자동 전환도 기술 버튼과 함께 피한다.
func skill_controls() -> Array[Control]:
	var controls: Array[Control] = []
	for button: Button in session.skill_btns:
		controls.append(button)
	if is_instance_valid(skill_auto_btn):
		controls.append(skill_auto_btn)
	return controls
var _automatic_cast := false


## 이번 판에 중앙 기술을 쓰는가 (멀티플레이·온라인 패치 skill_on 0이면 없음).
func skills_on() -> bool:
	var session: BinduSession = self.session
	return Rules.t("skill_on") > 0.0 and session.mp_mode == "" and OS.get_environment("SKILL") != "0"  # 봇 비교용: SKILL=0이면 끔


func _skills_new_run(set_i: int) -> void:
	var session: BinduSession = self.session
	session.skill_set = clampi(set_i, 0, Skill.SETS.size() - 1)
	session.skill_ids = Skill.set_ids(session.skill_set).duplicate() if skills_on() else []
	session.skill_cd = {}
	session.skill_arm = ""
	session.skill_used = 0


func skill_left(id: String) -> float:
	var session: BinduSession = self.session
	return session.skill_cd.get(id, 0.0)


func _skill_tick(delta: float) -> void:
	var session: BinduSession = self.session
	if session.skill_ids.is_empty() or session.mp_ghost:
		return
	for id in session.skill_cd.keys():
		session.skill_cd[id] = maxf(session.skill_cd[id] - delta, 0.0)
	if Meta.skill_auto or auto_skills:
		for id in session.skill_ids:
			if skill_left(id) <= 0.0 and id != session.skill_arm:
				var p: Variant = Skill.auto_target(session, id)
				if p != null:
					_automatic_cast = true
					_use_skill(id, p)
					_automatic_cast = false


## 기술 버튼(1·2 키): 쓸 곳을 누르기를 기다린다. 다시 누르면 취소.
func _arm_skill(i: int) -> void:
	var session: BinduSession = self.session
	if session.phase != BinduSession.Phase.WAVE or i < 0 or i >= session.skill_ids.size():
		return
	var id: String = session.skill_ids[i]
	if skill_left(id) > 0.0:
		session.hud_system._show_toast("%s: %s" % [Skill.NAMES[id], skill_cooldown_text(id)])
		return
	session.skill_arm = "" if session.skill_arm == id else id
	if session.skill_arm != "":
		# 이름(집중·붙잡기·낙인)만으로는 무엇을 하는지 몰라 설명을 같이 (2026-11-03)
		session.hud_system._show_toast(("%s (%s): 쓸 곳을 누르세요" if session.touch_ui else "%s (%s): 쓸 곳을 클릭 (우클릭·Esc 취소)") % [Skill.NAMES[id], Skill.short(id)])


## p에 기술을 쓴다. 적용할 대상이 없으면 쓰지 않는다 (누른 기술이면 이유를 알림).
func _use_skill(id: String, p: Vector2) -> bool:
	var session: BinduSession = self.session
	if session.phase != BinduSession.Phase.WAVE or skill_left(id) > 0.0 or not id in session.skill_ids:
		return false
	if not Skill.use(session, id, p):
		if session.skill_arm == id:
			if id == "hold" and not Skill.hold_targets(session, p).is_empty():
				session.hud_system._show_toast("붙잡기: 구체가 기절·속박 면역 중이에요")
			else:
				session.hud_system._show_toast("집중: 오브젝트 위를 누르세요" if id == "focus" else "%s: 둘레에 구체가 없어요" % Skill.NAMES[id])
		return false
	session.skill_cd[id] = Skill.cd_full(id, session.perks.get("quick", 0))
	session.skill_used += 1
	if session.skill_arm == id:
		session.skill_arm = ""
	session.sfx.play("place")
	if _automatic_cast and not auto_skills:
		session.hud_system._show_toast("%s 자동 사용 · %s" % [Skill.NAMES[id], Skill.short(id)])
	return true


## 수동 조준만 감속한다. 멀티·미리보기·봇의 전투 규칙은 바꾸지 않는다.
func skill_speed_factor() -> float:
	return 0.25 if Meta.skill_aim_slow and session.mp_mode == "" and session.phase == BinduSession.Phase.WAVE and session.skill_arm != "" and not auto_skills else 1.0


func skill_mode_text() -> String:
	return "기술: 자동" if Meta.skill_auto else "기술: 수동"


## 기술 자동·수동 버튼 글 (그림 옆 한 낱말).
func skill_mode_short() -> String:
	return "자동" if Meta.skill_auto else "수동"


## 기술 버튼 한 칸: 왼쪽 그림 · 이름 · 짧은 효과, 아래 다시 차는 막대 (남은 초는 막대 오른쪽 끝).
func _draw_skill_btn(b: Button) -> void:
	var session: BinduSession = self.session
	if not b.has_meta("skill_st"):
		return
	var st: Array = b.get_meta("skill_st")
	var id: String = st[0]
	var fill: float = st[1]
	var ready: bool = st[2] == 0
	var col: Color = Skill.COLORS[id]
	var h := b.size.y
	var ic := Vector2(minf(28.0, h * 0.55), h * 0.45)
	b.draw_circle(ic, h * 0.3, Color(col, 0.22 if ready else 0.1))
	Icons.draw(b, id, ic, h * 0.17, col if ready else Color(col, 0.6))
	var fs := Meta.fs(17)
	var x := ic.x + h * 0.36 + 4.0
	var short: String = {"focus": "공격 속도↑", "hold": "구체 멈춤", "brand": "받는 피해↑"}.get(id, "")
	b.draw_string(session.ui_font, Vector2(x, h * 0.45), Skill.NAMES[id], HORIZONTAL_ALIGNMENT_LEFT, b.size.x - x - 6.0, fs, col if ready else Color(1, 1, 1, 0.8))
	b.draw_string(session.ui_font, Vector2(x, h * 0.45 + Meta.fs(12) + 3.0), short, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - x - 6.0, Meta.fs(12), Color(1, 1, 1, 0.55))
	# 다시 차는 막대: 다 차면 기술 색으로 꽉
	var bar := Rect2(8.0, h - 7.0, b.size.x - 16.0, 3.0)
	b.draw_rect(bar, Color(1, 1, 1, 0.12))
	b.draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), col if ready else Color(col, 0.75))
	if not ready:
		var sec := "%.1f" % (st[2] / 10.0)
		b.draw_string(session.ui_font, Vector2(0, h - 11.0), sec, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 8.0, Meta.fs(12), Color(1, 1, 1, 0.75))


func toggle_skill_auto() -> void:
	Meta.skill_auto = not Meta.skill_auto
	session.progression_system._save_best()
	_skill_ui()
	session.hud_system._show_toast(skill_mode_text() + (" · 조건에 맞으면 바로 사용해요" if Meta.skill_auto else " · 기술을 고른 뒤 쓸 곳을 누르세요"))


func skill_cooldown_text(id: String) -> String:
	var left := skill_left(id)
	if left <= 0.0:
		return "준비됨 · 웨이브마다 재충전"
	if session.get_tree().paused:
		return "정지 중 · 게임 시간 %.1f초 남음" % left
	var speed := maxf(0.01, session.game_speed * skill_speed_factor())
	return "실제 약 %.1f초 · 게임 시간 %.1f초" % [left / speed, left]


## 기술 버튼: 웨이브 중에만, 다시 쓰기까지 남은 초를 글로.
func _skill_ui() -> void:
	var session: BinduSession = self.session
	var show := session.phase == session.Phase.WAVE and not session.skill_ids.is_empty() and not session.title_label.visible
	if is_instance_valid(skill_auto_btn):
		skill_auto_btn.visible = show
		var mode_t := skill_mode_short()
		if skill_auto_btn.text != mode_t:
			skill_auto_btn.text = mode_t
			skill_auto_btn.tooltip_text = "%s · 누르면 수동·자동 전환\n자동은 조건에 맞을 때 기술을 사용해요" % skill_mode_text()
		skill_auto_btn.set_pressed_no_signal(Meta.skill_auto)
	for i in session.skill_btns.size():
		var b: Button = session.skill_btns[i]
		b.visible = show and i < session.skill_ids.size()
		if not b.visible:
			continue
		var id: String = session.skill_ids[i]
		var left := skill_left(id)
		# 글 세 줄(이름·효과·남은 초) 대신 그림 + 이름 + 다시 차는 막대 (2026-12-13 글→그림): 남은 실제 초는 막대 끝 작은 숫자
		var real_left := left / maxf(0.01, session.game_speed * skill_speed_factor())
		var full := maxf(0.01, Skill.cd_full(id, session.perks.get("quick", 0)))
		var st := [id, snappedf(clampf(1.0 - left / full, 0.0, 1.0), 0.02), ceili(real_left * 10.0) if left > 0.0 else 0, session.skill_arm == id]
		if not b.has_meta("skill_st") or b.get_meta("skill_st") != st:
			b.set_meta("skill_st", st)
			b.queue_redraw()
		if b.text != "":
			b.text = ""
		var col: Color = Skill.COLORS[id]
		b.modulate = Color(1, 1, 1, 1) if left <= 0.0 else Color(1, 1, 1, 0.7)
		b.tooltip_text = "%s (%d): %s\n%s\n웨이브마다 재충전 · 현재 x%.2f · %s" % [Skill.NAMES[id], i + 1, Skill.desc(id), skill_cooldown_text(id), session.game_speed * skill_speed_factor(), skill_mode_text()]
		var armed := session.skill_arm == id
		if not b.has_meta("armed") or b.get_meta("armed") != armed:
			b.set_meta("armed", armed)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col, 0.35) if armed else Color(0.06, 0.07, 0.1, 0.85)
			sb.border_color = col
			sb.set_border_width_all(3 if armed else 2)
			sb.set_corner_radius_all(10)
			for style_name in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(style_name, sb)


func _make_skill_btns(root: Control) -> void:
	var session: BinduSession = self.session
	skill_auto_btn = Button.new()
	skill_auto_btn.name = "SkillAutoMode"
	skill_auto_btn.toggle_mode = true
	skill_auto_btn.text = skill_mode_short()
	skill_auto_btn.tooltip_text = "%s · 누르면 수동·자동 전환\n자동은 조건에 맞을 때 기술을 사용해요" % skill_mode_text()
	skill_auto_btn.custom_minimum_size = Vector2(96, 36)
	skill_auto_btn.focus_mode = Control.FOCUS_ALL
	skill_auto_btn.hide()
	skill_auto_btn.pressed.connect(toggle_skill_auto)
	root.add_child(skill_auto_btn)
	session.cards_system._icon_btn(skill_auto_btn, func(): return ["auto" if Meta.skill_auto else "click", Color(0.6, 1, 0.7) if Meta.skill_auto else Color(1, 1, 1, 0.75)])
	for i in 2:
		var b := Button.new()
		b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		b.position = Vector2(-176 + i * 186, -104)
		b.size = Vector2(166, 50)
		b.add_theme_font_size_override("font_size", Meta.fs(20))
		b.focus_mode = Control.FOCUS_NONE
		b.visible = false
		b.pressed.connect(_arm_skill.bind(i))
		root.add_child(b)
		b.draw.connect(_draw_skill_btn.bind(b))
		session.cards_system._keycap(b, str(i + 1))
		session.skill_btns.append(b)


## 기술 효과·고른 기술의 범위 (fx_layer, 전장 좌표).
func _draw_skill_fx() -> void:
	var session: BinduSession = self.session
	for q in session.skill_fx:
		var k: float = 1.0 - q[2] / 0.5
		session.fx_layer.draw_arc(q[0], q[1] * (0.6 + 0.4 * k), 0, TAU, 48, Color(q[3], 0.9 * (1.0 - k)), 4.0)
	if session.skill_arm != "" and session.phase == BinduSession.Phase.WAVE:
		var mp := session.interaction_system._pointer_world()
		var col: Color = Skill.COLORS[session.skill_arm]
		if session.skill_arm == "focus":
			var t := Skill.focus_tower(session, mp)
			if t:
				session.fx_layer.draw_arc(t.position, Tower.RADIUS + 12.0, 0, TAU, 28, col, 3.0)
			session.fx_layer.draw_arc(mp, Skill.PICK_R, 0, TAU, 32, Color(col, 0.35), 1.5)
		else:
			var r := Skill.radius(session.skill_arm)
			session.fx_layer.draw_circle(mp, r, Color(col, 0.12))
			session.fx_layer.draw_arc(mp, r, 0, TAU, 48, Color(col, 0.8), 2.0)
