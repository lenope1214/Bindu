extends SceneTree
## 기맥 순환·종류 스크린샷 (LEY-04): 켜진 3곳·꺼진 곳, 바뀌기 한 웨이브 전 예고, 오브젝트를 올린 모습. 인자: 저장 폴더 [글자 크기] [touch] [phone]
var main
var f := 0
var out := "/tmp"
var z := 1.0
var touch := false
var steps: Array = []


func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: z = float(a[1])
	touch = a.size() > 2 and a[2] == "touch"
	Meta.sim_phone = a.size() > 3 and a[3] == "phone"
	main = load("res://main.tscn").instantiate()
	VirtualInput.mount(main, root)
	steps = [
		func():
			Meta.ui_scale = z
			main.touch_ui = touch
			main.hud_system._apply_ui_scale()
			main.onboarding_system.tut_first = false
			Tutorial.loaded = true
			Tutorial.done = true
			for tp in Tutorial.TOPICS:
				Tutorial.seen[tp["id"]] = true
			if main.tut.visible:
				main.tut.close()
			get_paused_fix()
			main.progression_system._close_title(),
		func():
			if not main.legend_hidden:
				main.cards_system._toggle_legend()
			main.run_id = "ley-shot-3"
			main.abilities_system._ley_new_run()
			main.wave = 4
			main.cards_system._set_cards_hidden(true),
		func(): VirtualInput.move(Vector2(5, 5)),
		func(): _snap("ley_rest"),
		func():
			main.wave = 9  # 다음 웨이브 10 뒤에 하나 바뀜: 꺼질 고리 깜빡, 켜질 고리 점선
			var live: Array = main.abilities_system.ley_live()
			for j in 2:
				main.picked = {"e": [Elem.FIRE, Elem.WATER][j], "lv": 2}
				main.interaction_system._place_tower(main.ley[live[j]] + Vector2(6, 0), Vector2.RIGHT),
		func(): _snap("ley_soon"),
		func():
			main.wave = 10
			main.run_flow_system._new_rest(),
		func():
			_snap("ley_moved")
			main.onboarding_system._open_tut(["skill"])
			while main.tut.page < 2:
				main.tut._next(),
		func(): _snap("ley_tut"),
	]


func get_paused_fix():
	paused = false
	main.tut_paused = false


func _snap(n: String):
	RenderingServer.force_draw()
	main.get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s%s%s.png" % [n, z, "_touch" if touch else "", "_phone" if Meta.sim_phone else ""]))
	print("SHOT ", n)


func _process(_d) -> bool:
	f += 1
	if f % 15 == 5:
		var i := f / 15
		if i < steps.size():
			steps[i].call()
		else:
			quit()
	return false
