extends SceneTree
## 효과 끄기(UI-57) 스크린샷: 후반처럼 구체가 쌓인 같은 판을 효과 켬(fx_on)·끔(fx_off)으로, 전장 [효과 ▾] 메뉴(fx_menu)·설정 창(fx_settings).
## tools/run.sh ui fx_off_shot.gd <폴더> [글자 크기] [touch]
var main
var f := 0
var out := "/tmp"
var z := 1.0
var touch := false
var steps: Array = []


func _setup() -> void:
	Meta.ui_scale = z
	main.touch_ui = touch
	main.hud_system._apply_ui_scale()
	main.progression_system._hide_title()
	main.tut.close()
	main.tutor = false
	main.menu_system.set_fx_off(false)
	main.run_flow_system._start_choose()
	var c: Vector2 = main.viewport_system.center()
	var n := 10
	for i in n:
		var a := TAU * i / n
		main.picked = {"e": Elem.ALL[i % Elem.ALL.size()], "lv": 3}
		main.interaction_system._place_tower(c + Vector2(cos(a), sin(a)) * (150 + 70 * (i % 3)), Vector2(cos(a + 1.6), sin(a + 1.6)))
		var t = main.towers.get_child(i)
		t.set_pattern(Pat.PATTERN_IDS[i % Pat.PATTERN_IDS.size()])
		t.add(Elem.ALL[(i * 3 + 1) % Elem.ALL.size()], 2)
		t.eff = t.eff_now()
	main.core_hp = 99999
	main.core_max = 99999
	Rules.orb_hp = 40.0
	main.wave = 29
	main.run_flow_system._start_wave()
	main.to_spawn = 400
	main.spawn_interval = 0.03


func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: z = float(a[1])
	touch = a.size() > 2 and a[2] == "touch"
	main = load("res://main.tscn").instantiate()
	VirtualInput.mount(main, root)
	main.onboarding_system.tut_first = false
	steps = [
		func(): _setup(),
	]
	for i in 16:
		steps.append(func(): main.core_hp = 99999)
	steps.append(func(): _snap("fx_on"))
	steps.append(func(): main.menu_system.set_fx_off(true))
	for i in 3:
		steps.append(func(): main.core_hp = 99999)
	steps.append(func(): _snap("fx_off"))
	steps.append(func():
		main.menu_system._refresh_fx_menu()
		var pop: PopupMenu = main.fx_pick.get_popup()
		var r: Rect2 = main.fx_pick.get_global_rect()
		pop.popup(Rect2i(Vector2i(r.position - Vector2(0, 260)), Vector2i(0, 0)))
		main.set_process(false))
	steps.append(func():
		_snap("fx_menu")
		main.fx_pick.get_popup().hide()
		main.set_process(true)
		main.run_flow_system._toggle_pause()
		main.menu_system._toggle_settings())
	steps.append(func(): pass)
	steps.append(func(): _snap("fx_settings"))


func _snap(n: String):
	RenderingServer.force_draw()
	main.get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s%s.png" % [n, z, "_touch" if touch else ""]))
	print("SHOT ", n, " 구체 ", main.orbs.get_child_count(), " 글 ", main.popups.size(), " 파편 ", main.particles.size(), " 탄 ", main.projectiles.get_child_count())
	preload("res://tools/ui_check.gd").check(main, n)


func _process(_d) -> bool:
	f += 1
	if f % 15 == 5:
		var i := f / 15
		if i < steps.size():
			steps[i].call()
		else:
			quit()
	return false
