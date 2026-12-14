extends SceneTree
## 화면 배치 점검용 스크린샷: 시작 화면(줄이 가장 많을 때)·그 위 창들·카드·특성·일시정지·게임 오버.
## 인자: 저장 폴더 [글자 크기] [touch] [phone]. 예) xvfb-run godot --path . -s tools/shot.gd -- /tmp/shots 1.3 touch phone
var main
var f := 0
var out := "/tmp"
var z := 1.0
var touch := false  # 폰처럼 터치 화면 (범위 보기 버튼 등)
var steps: Array = []


func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: z = float(a[1])
	touch = a.size() > 2 and a[2] == "touch"
	Meta.sim_phone = a.size() > 3 and a[3] == "phone"  # 폰 화면 구성 (main._phone)
	if Meta.sim_phone and DisplayServer.window_get_size().x > DisplayServer.window_get_size().y * 2:
		Meta.sim_safe = Rect2(86, 0, 86, 38)  # 노치 있는 폰 가로: 양옆 노치·둥근 모서리, 아래 홈 막대
	main = load("res://main.tscn").instantiate()
	VirtualInput.mount(main, root)
	# 새 사본(user:// 비어 있음, session이 _ready에서 파일을 읽은 뒤)이면 첫 진입 튜토리얼 카드가 모든 화면을 덮는다: 기기 첫 소개는 본 것으로 (튜토리얼 화면은 아래에서 직접 연다)
	Tutorial.done = true
	Tutorial.play_done = true
	steps = [
		func():
			Tutorial.done = true
			Tutorial.play_done = true
			if main.tut and main.tut.visible:
				main.tut.close()
			Meta.ui_scale = z
			main.touch_ui = touch
			main.hud_system._apply_ui_scale()
			# 가장 긴 시작 화면: 이어하기·새 버전 알림·공지까지, 준비 화면(title_prep)은 회랑(좌우 줄)·규칙 3·모드 줄
			Meta.games = 5
			Meta.rules = 3
			Meta.map_id = "line"
			main.menu_system._refresh_menu()
			main.continue_info.text = "웨이브 29부터 · 소용돌이 · 랭크"
			if not Meta.sim_phone:
				var n := 2  # 이어하기 폭 = 타일 줄 폭 (persistence._refresh_continue)
				main.continue_btn.custom_minimum_size.x = n * main.menu_system._tile_w() + 16 * (n - 1)
			main.continue_btn.visible = true
			main.get_tree().call_group("keycap", "queue_redraw")
			main.update_btn.text = "새 버전 0.9.9 받기"
			main.update_btn.visible = true
			main.notice_label.text = "공지: 시즌 2가 시작됐어요"
			main.notice_label.visible = true,
		func(): _snap("title"); main.menu_system._set_prep(true),
		func(): _snap("title_prep"); main.menu_system._set_prep(false); main.patchlog_system._toggle_notes(),
		func(): _snap("notes"); main.patchlog_system._toggle_notes(); main.menu_system._toggle_records(),
		func():
			_snap("records"); main.menu_system._toggle_records(); main.leaderboard_system._toggle_board(),
		func():
			# 서버 없이 순위 10줄을 채워 본다 (연결 실패가 먼저 온 뒤에 덮어쓴다)
			var es := []
			for i in 10:
				es.append({"rank": i + 1, "nick": "닉네임%d" % i, "wave": 40 - i, "score": 9000000 - i * 1000, "me": i == 3, "ended": i != 1})
			main.leaderboard_system._on_board_loaded({"tag": main.leaderboard_system._board_tag(), "period": "all", "entries": es})
			main.leaderboard_system._on_board_loaded({"tag": main.leaderboard_system._board_tag(), "period": "week", "entries": es.slice(0, 5)}),
		func(): _snap("board"); main.leaderboard_system._toggle_board(); main.menu_system._toggle_settings(),
		func(): _snap("settings"); main.menu_system._toggle_settings(); main.menu_system._toggle_sound_pop(),
		func(): _snap("sound_pop"); main.menu_system._close_sound_pop(); main.menu_system._toggle_codex(),
		func(): _snap("codex"); main.codex_panel.tabs[1].pressed.emit(),
		func(): _snap("codex_pat"); main.codex_panel.tabs[5].pressed.emit(),
		func(): _snap("codex_rx"); main.codex_panel.tabs[6].pressed.emit(),
		func():
			_snap("codex_perk")
			# 업적 탭: 진행 막대·등급·칭호 버튼·숨긴 신화가 보이게 몇 개 채운다
			Meta.total_kills = 6342
			Meta.tally["max:wave"] = 27
			Meta.tally["max:burst"] = 22
			Meta.tally["boss_kills"] = 11
			for id in ["first", "wave10", "wave15", "boss", "rxk500", "calm10"]:
				Meta.achieved[id] = true
			Meta.title = "calm10"
			for i in 9:
				Meta.tally["pick:elem:" + Patch.ELEM_KEYS[i]] = 2 + i * 3
			for id in Pat.PATTERN_IDS.slice(1, 6):
				Meta.tally["pick:pat:" + id] = 3
			main.codex_panel.tabs[7].pressed.emit(),
		func(): _snap("codex_ach"); (main.codex_panel.list.get_parent() as ScrollContainer).scroll_vertical = 100000,
		func(): _snap("codex_ach_end"); main.codex_panel.tabs[0].pressed.emit(),
		func(): _snap("codex_elem"); main.menu_system._toggle_codex(); main.menu_system._toggle_modes(),
		func(): _snap("modes"); main.menu_system.easy_notice.visible = true,
		func(): _snap("modes_easy"); main.menu_system.easy_notice.visible = false; main.menu_system._toggle_modes(); main.onboarding_system._open_tut(Tutorial.FIRST, true),
		# 튜토리얼: 기기 첫 진입(건너뛰기) → 놓기(터치 글이 다름) → 항목 줄의 마지막 장 → 다른 그림 몇 개 → 다시 보기 목록
		func(): _snap("tut_goal"); main.tut._next(); main.tut._next(); main.tut._next(),
		func(): _snap("tut_place"); main.tut.qi = 3; main.tut.page = 1; main.tut._refresh(),
		func(): _snap("tut_react"); main.tut.close(); main.onboarding_system._open_tut(["boss", "mp"]); main.tut.page = 2; main.tut._refresh(),
		func(): _snap("tut_coin"); main.tut._next(); main.tut._next(),
		func(): _snap("tut_coop"); main.tut.close(); main.onboarding_system._open_tut(["link"]),
		func(): _snap("tut_link"); main.tut.close(); main.onboarding_system._open_tut_list(),
		func(): _snap("tut_list"); main.tut.close(); main.help_label.visible = true,
		func():
			_snap("help"); main.help_label.visible = false; main.continue_btn.visible = false
			main.remote_btn.text = "다른 기기에서 하던 판 이어하기   웨이브 29부터 · 소용돌이"
			main.remote_btn.visible = true,
		func(): _snap("title_remote"); main.remote_btn.visible = false; main.progression_system._close_title(),
		func():
			for i in 6:
				main.picked = {"e": Elem.ALL[i], "lv": 2}
				main.interaction_system._place_tower(main.viewport_system.core() + Vector2.from_angle(i * 1.0) * 160.0, Vector2.RIGHT)
			main.wave = 27
			main.wave_time = 30.0
			main.abilities_system._skills_new_run(1)
			main.run_id = "shot"
			main.abilities_system._ley_new_run()
			main.hud_system.build_cache = [["elem:wood", 0.34], ["share:electric", 0.18], ["pat:spray", 0.12]]
			main.offer = [{"type": "elem", "e": Elem.WOOD, "lv": 2}, {"type": "trig", "id": "echo"}, {"type": "link", "id": "pincer"}]
			main.cards_system._show_offer()
			main.cards_system._open_choose(),
		func():
			_snap("cards")
			# 폰: 한 번 누른 카드 (미리보기·다른 카드 옅게·[적용])
			main.touch_ui = true
			main.cards_system._on_card_tap(main.offer[0], 0),
		func():
			_snap("cards_tap")
			# 카드 [자세히]: 켠 채 한 번 누른 카드는 위에 모든 내용 창 (마우스는 올리면 같은 창)
			main.cards_system._set_card_detail(true),
		func():
			_snap("cards_detail_full")
			main.tap_sel = -1
			main.cards_system._tap_hover(),
		func():
			_snap("cards_detail")
			main.cards_system._set_card_detail(false)
			main.touch_ui = touch
			# 전장 확대 2배 (오른쪽 위 [확대 풀기], 배지·카드·정보는 그대로 화면에)
			main.cards_system._set_cards_hidden(true)
			main.viewport_system._zoom_to(2.0, main.get_viewport_rect().size * Vector2(0.3, 0.5)),
		func():
			_snap("zoom")
			main.viewport_system._reset_zoom()
			main.cards_system._set_cards_hidden(false)
			main.offer = [{"type": "pat", "id": Pat.PATTERN_IDS[2]}, {"type": "mod", "id": Pat.MOD_IDS[0]}, {"type": "cata", "id": "elem"}]
			main.cards_system._show_offer(),
		func():
			_snap("cards2")
			# 첫 판처럼 처음 안내가 떠 있을 때 (안내 글과 카드 줄이 겹치지 않는지)
			main.guide_lines.clear()
			Meta.guide_seen.erase("start")
			main.onboarding_system._guide("start", "빨간 화살표가 구체가 들어오는 길목이에요. 속성 카드를 고른 뒤 길목 쪽 빈 곳을 눌러 놓고, 한 번 더 눌러 쏠 방향을 정하세요"),
		func():
			_snap("cards_guide")
			main.guide_lines.clear()
			main.guide_label.visible = false
			# 조합을 적용한 오브젝트의 통합 공격 인스펙터
			_rx_show(1),
		func():
			_snap("combination_inspector")
			_rx_show(2),
		func():
			_snap("combination_inspector_multi")
			main.card_dock.close_inspector()
			# 강화 카드를 넣는 단계: 넣을 수 있는 오브젝트는 빛나는 고리, 못 넣는 것(관통 연사 ✕ 관통)은 흐리게·이유 글
			main.towers.get_child(0).set_pattern("thorn")
			main.towers.get_child(3).set_pattern("thorn")
			main.cards_system._on_pick({"type": "mod", "id": "pierce"})
			VirtualInput.move(main.towers.get_child(0).get_global_transform_with_canvas().origin),
		# 넣을 수 있는 오브젝트에 올린 설명 상자 (다른 오브젝트를 가리지 않는 자리)
		func(): _snap("place_mod"); VirtualInput.move(main.towers.get_child(1).get_global_transform_with_canvas().origin),
		func(): _snap("place_mod_ok"); main.interaction_system._cancel_step(); main.cards_system._set_cards_hidden(true),
		func():
			_snap("cards_hidden")
			# 오브젝트 정보창 (마우스를 올렸을 때, 화면 오른쪽 아래 쪽 오브젝트라 창이 화면 끝에 닿는지)
			var t: Node2D = main.towers.get_child(1)
			VirtualInput.move(t.get_global_transform_with_canvas().origin),
		func():
			_snap("tip")
			# 터치로 오브젝트 누르기: 정보창이 손가락 반대편에, 아래에 [자세히] (방향 편집 없음, 2026-12-14)
			main.touch_ui = true
			var t: Node2D = main.towers.get_child(1)
			main.interaction_system._select_tower(t)
			VirtualInput.move(t.get_global_transform_with_canvas().origin + Vector2(160, 0)),
		func(): main.touch_ui = true,  # 마우스를 옮기면(warp) touch_ui가 꺼진다
		func(): main.tip_detail = true,
		func():
			_snap("touch_select_detail")
			main.tip_detail = false
			main.interaction_system.selected.clear()
			main.card_dock.close_inspector()
			main.touch_ui = touch
			# 속성 카드를 들고 빈 곳에 올림: 방향 부채꼴 없이 사거리 원만
			main.cards_system._set_cards_hidden(false)
			var ec := {}
			for c in main.offer:
				if c.get("type", "") == "elem":
					ec = c
			if ec.is_empty():
				ec = {"type": "elem", "e": Elem.FIRE, "lv": 1}
				main.offer.append(ec)
			main.cards_system._on_pick(ec)
			VirtualInput.move(main.get_canvas_transform() * (main.viewport_system.core() + Vector2(-230, -90))),
		func():
			_snap("place_elem")
			main.interaction_system._cancel_step()
			main.touch_ui = touch; main.cards_system._set_cards_hidden(false); main.picks_left = 0; main.cards_system._enter_ready(),  # 마우스를 옮기면 touch_ui가 꺼진다
		# 카드를 다 고른 뒤: [웨이브 시작] 옆 [넘기기]·[×N]
		func(): if main.tut and main.tut.visible: main.tut.close(),
		func(): _snap("ready_skip"); main.run_flow_system._on_skip(),
		func(): _snap("skip_ready"); main.run_flow_system._start_wave(),
		func():
			_snap("skip_wave")
			# 웨이브 중 실시간 DPS 표 (폰은 접어 두고 시작하지만 겹침을 보려고 펼쳐 둔다)
			main.dps_hidden = false
			main.wave_time = 8.0
			var k := 1.0
			for t in main.towers.get_children():
				main.dps_hist[t.get_instance_id()] = [0.0, 40.0 * k]
				t.dealt = 60.0 * k
				k *= 1.7
			main.hud_system.dps_sig = ""
			main.abilities_system._arm_skill(1)
			VirtualInput.move(main.get_global_transform_with_canvas() * (main.viewport_system.core() + Vector2(200, 60))),
		func(): _snap("wave_dps"); main.skill_arm = ""; main.dps_hidden = Meta.dps_fold; _orb_tip(),
		func():
			_snap("orb_tip"); main.touch_ui = touch; main.skip_left = 0; VirtualInput.move(Vector2(5, 360))
			# 배속 '최대'가 x24까지 올라간 때: 펼친 설정 줄의 배속 버튼·목록
			main.set_meta("shot_bar", main.bar_open)
			main.mp_mode = "vs"  # 웨이브 중 압도 판정이 x8로 되돌리지 않게 (표시만 본다)
			main.bar_open = true
			main.fast_speed = main.SPEED_MAX
			main.game_speed = 24.0
			main.turbo_lv = 3
			main.speed_real = 24.0
			main.run_flow_system._update_speed_btn(),
		func():
			_snap("speed_max")
			main.mp_mode = ""
			main.mp_bar.hide()  # 위에서 잠깐 켠 대결 표시 줄이 동전 장면에 남지 않게
			main.bar_open = main.get_meta("shot_bar")
			main.fast_speed = 2.0
			main.game_speed = 1.0
			main.turbo_lv = 0
			main.run_flow_system._update_speed_btn()
			# 쉬는 시간 갈림길: 방식 2개 → 왕관 손질·깜깜이·새 터 선택지
			for o in main.orbs.get_children(): o.free()
			main.wave_active = false; main.phase = main.Phase.CHOOSE; main.picks_left = 1; main.fork_kind = ""
			main.perk_offer = [main.cards_system.fork_option("crown"), main.cards_system.fork_option("bundle")]
			main.fork_pick = true; main.perk_rerolls = 0; main.perks_system._show_perks(),
		func(): _snap("fork"); main.cards_system.on_fork(main.cards_system.fork_option("crown")),
		func(): _snap("fork_crown"); main.cards_system.on_fork(main.cards_system.fork_option("blind")),
		func(): _snap("fork_blind"); main.cards_system._on_pick(main.offer[0]),
		func(): _snap("fork_flip"); main.interaction_system._cancel_step(),
		func(): _snap("fork_flip_cancel"); main.fork_queue = []; main.picks_left = 1; main.cards_system.on_fork(main.cards_system.fork_option("newland")),
		func(): _snap("fork_newland"); main.fork_kind = ""; main.fork_queue = []; main.perks_system._start_perk(),
		func():
			_snap("perks")
			# 운명의 동전 연출: 장면마다 멈춰 두고 찍는다 (공중 → 떨어지는 중 → 모서리 → 결과 → 새 특성)
			main.perks_system.coin_anim = true
			main.perks_system._on_perk(main.PERKS[9])
			main.coin_next = "double"
			main.frame_system._process(0.0)  # 숨길 버튼·글을 한 번 정리하고
			main.set_process(false)  # 장면을 멈춰 둔다 (일시정지는 일시정지 창이 떠서 안 씀)
			main.perks_system.coin_t = 0.5; main.perks_system.coin_ang = 0.6; main.coin_fx.queue_redraw(),
		func():
			_snap("coin_air"); main.perks_system._coin_drop()
			main.perks_system.coin_t = 0.45; main.perks_system.coin_ang = main.perks_system.coin_ang0 + main.perks_system.coin_spin * 0.72; main.coin_fx.queue_redraw(),
		func(): _snap("coin_fall"); main.coin_stage = 3; main.perks_system.coin_t = 0.1; main.coin_fx.queue_redraw(),
		func(): _snap("coin_edge"); main.set_process(true); main.perks_system._coin_land(),
		func(): _snap("coin_land"),
		func(): pass,
		func(): _snap("coin_perks"); main.run_flow_system._toggle_pause(),
		func(): _snap("pause"); main.menu_system._toggle_settings(),
		func(): _snap("pause_settings"); main.menu_system._toggle_settings(); main.run_flow_system._toggle_pause(); main.run_flow_system._game_over(),
		func(): _snap("gameover"); _fake_hist(); main.run_flow_system._open_detail(),
		func():
			_snap("gameover_detail")
			main.run_detail.sel = 1
			main.run_detail.queue_redraw(),
		func():
			_snap("gameover_detail_one")
			main.run_detail.close(),
	]


## 결과 상세 그림용: 오브젝트마다 웨이브 18개쯤 기록을 지어 넣는다 (찍는 판은 웨이브를 다 돌지 않음).
func _fake_hist() -> void:
	var i := 0
	for t in main.towers.get_children():
		t.hist = []
		t.run_dealt = 0.0
		t.dealt = 0.0
		for w in range(1, 19):
			var d := roundi(40.0 * w * w * (1.0 + 0.6 * sin(w * 0.7 + i)) / (1.0 + i * 0.5))
			t.hist.append([w, d, (w + i) % 5, 12.0 + w * 0.8])
			t.run_dealt += d
		i += 1


## 오브젝트 하나에 새 조합이 가장 많이(want개 이상) 생기는 속성을 더하고 조합 카드를 띄운다 (미리보기는 중간 장면)
func _rx_show(want: int) -> void:
	var best_t: Tower = null
	var best_e := -1
	var best: Array = []
	for t: Tower in main.towers.get_children():
		for e in Elem.ALL:
			if t.elements.has(e) or not t.can_take({"type": "elem", "e": e, "lv": 1}):
				continue
			var fr: Array = Elem.new_reactions(t.eff_now(), e)
			if fr.size() >= want and (best.is_empty() or (want == 1 and fr.size() < best.size()) or (want > 1 and fr.size() > best.size())):
				best_t = t
				best_e = e
				best = fr
	if best_t == null:
		print("SHOT combination_inspector 건너뜀: 새 조합이 생기는 오브젝트 없음")
		return
	if main.phase in [main.Phase.PLACE, main.Phase.AIM]:
		main.interaction_system._back_to_choose()  # 넣는 단계에는 카드가 숨으니 고르기로 돌아가 찍는다
	best_t.add(best_e, 1)
	main.card_dock.inspector_dismissed = false
	main.interaction_system._select_tower(best_t)
	main.card_dock._update_side()


func _snap(n: String):
	RenderingServer.force_draw()
	main.get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s%s%s.png" % [n, z, "_touch" if touch else "", "_phone" if Meta.sim_phone else ""]))
	print("SHOT ", n)
	preload("res://tools/ui_check.gd").check(main, n)  # 겹침·화면 밖 (UI OVERLAP 줄)


func _process(_d) -> bool:
	f += 1
	if f % 15 == 5:
		var i := f / 15
		if i < steps.size():
			steps[i].call()
		else:
			quit()
	return false


## 상태가 많은 구체에 마우스를 올린다 (구체 정보창이 한 줄로 화면 밖까지 나가지 않는지)
func _orb_tip() -> void:
	if main.orbs.get_child_count() == 0:
		main.spawning_system._spawn_orb(2)  # 단단한 구체
	var o = main.orbs.get_child(0)
	o.position = main.get_canvas_transform().affine_inverse() * Vector2(760, 440)  # 막 나온 구체는 화면 끝이라 가운데로
	o.shield = 30.0; o.splits = true; o.burn_t = 2.0; o.poison_t = 2.0; o.vuln_t = 2.0; o.slow_timer = 2.0
	o.silence_t = 2.0; o.resist_e = 0; o.sturdy = true; o.echo_t = 2.0; o.vine = 2.0
	o.root_timer = 30.0  # 제자리에
	VirtualInput.move(o.get_global_transform_with_canvas().origin)
