extends SceneTree
## 공격방식 일식(PAT-12) 스크린샷: 충전 중(charge)·터지는 순간(pulse)·효과 끄기로 터짐(pulse_fxoff)·카드(card)·정보창(tip).
## tools/run.sh ui eclipse_shot.gd <폴더> [글자 크기] [touch]
var main
var f := 0
var out := "/tmp"
var z := 1.0
var touch := false
var steps: Array = []
var et: Tower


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
	var els := [Elem.FIRE, Elem.WATER, Elem.ELECTRIC, Elem.WOOD, Elem.ICE]
	var pats := ["shot", "spray", "chain", "thorn", "sonic"]
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		main.picked = {"e": els[i], "lv": 2}
		main.interaction_system._place_tower(c + Vector2(cos(a), sin(a)) * 170.0, Vector2.RIGHT)
		main.towers.get_child(i).set_pattern(pats[i])
	main.picked = {"e": Elem.DARK, "lv": 2}
	main.interaction_system._place_tower(c + Vector2(90, 40), Vector2.RIGHT)
	et = main.towers.get_child(5)
	et.set_pattern("eclipse")
	et.plv = 3
	for t in main.towers.get_children():
		t.eff = t.eff_now()
	main.core_hp = 99999
	main.core_max = 99999
	Rules.orb_hp = 400.0
	main.wave = 14
	main.run_flow_system._start_wave()
	main.to_spawn = 60
	main.spawn_interval = 0.05


func _pulse() -> void:
	et.cd["p"] = 0.0
	main.eclipse_gap_t = 0.0
	main.eclipse_cd = 0.0


func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: z = float(a[1])
	touch = a.size() > 2 and a[2] == "touch"
	main = load("res://main.tscn").instantiate()
	VirtualInput.mount(main, root)
	main.onboarding_system.tut_first = false
	steps = [func(): _setup()]
	for i in 12:
		steps.append(func(): main.core_hp = 99999)
	steps.append(func(): et.cd["p"] = Tower.BASE_IV.eclipse / Tower.spd(et.plv) * 0.4)
	steps.append(func(): _snap("charge"))
	steps.append(func(): _pulse())
	steps.append(func(): _snap("pulse"))
	steps.append(func():
		main.menu_system.set_fx_off(true)
		_pulse())
	steps.append(func(): _snap("pulse_fxoff"))
	steps.append(func():
		main.menu_system.set_fx_off(false)
		main.interaction_system._select_tower(et))
	steps.append(func(): _snap("tip"))
	steps.append(func():
		main.orbs.get_children().map(func(o): o.queue_free())
		main.to_spawn = 0
		main.wave_active = false
		main.run_flow_system._start_choose()
		main.offer = [{"type": "pat", "id": "eclipse"}, {"type": "mod", "id": "multi"}, {"type": "elem", "e": Elem.DARK, "lv": 1}]
		main.cards_system._show_offer()
		main.cards_system._open_choose())
	steps.append(func(): pass)
	steps.append(func(): _snap("card"))


func _snap(n: String):
	RenderingServer.force_draw()
	main.get_viewport().get_texture().get_image().save_png(out.path_join("eclipse_%s_%s%s.png" % [n, z, "_touch" if touch else ""]))
	print("SHOT ", n, " 구체 ", main.orbs.get_child_count())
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
