extends SceneTree
## 넓은 시야 특성(PERK-13) 화면 점검: 카드 5장 줄·한 장 누른 모습·특성 고르기 화면의 넓은 시야 카드.
## tools/run.sh ui wide_shot.gd <폴더> [글자 크기] [touch] [phone]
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
	if Meta.sim_phone and DisplayServer.window_get_size().x > DisplayServer.window_get_size().y * 2:
		Meta.sim_safe = Rect2(86, 0, 86, 38)
	main = load("res://main.tscn").instantiate()
	VirtualInput.mount(main, root)
	Tutorial.done = true
	Tutorial.play_done = true
	steps = [
		func():
			if main.tut and main.tut.visible:
				main.tut.close()
			Meta.ui_scale = z
			main.touch_ui = touch
			main.hud_system._apply_ui_scale()
			main.progression_system._close_title(),
		func():
			for i in 6:
				main.picked = {"e": Elem.ALL[i], "lv": 2}
				main.interaction_system._place_tower(main.viewport_system.core() + Vector2.from_angle(i * 1.0) * 160.0, Vector2.RIGHT)
			main.wave = 12
			main.perks = {"wide": 2}
			main.offer = [{"type": "elem", "e": Elem.WOOD, "lv": 2}, {"type": "pat", "id": Pat.PATTERN_IDS[2]}, {"type": "mod", "id": Pat.MOD_IDS[0]},
				{"type": "trig", "id": "echo"}, {"type": "link", "id": "pincer"}]
			main.cards_system._show_offer()
			main.cards_system._open_choose(),
		func():
			_snap("cards5")
			main.cards_system._on_card_tap(main.offer[1], 1),
		func():
			_snap("cards5_tap")
			main.perks = {"wide": 1}
			main.wave = 10
			main.perks_system._start_perk()
			var wide: Array = main.PERKS.filter(func(pk): return pk["id"] == "wide")
			main.perk_offer[0] = wide[0]
			main.perks_system._show_perks(),
		func(): _snap("perk_wide"),
	]


func _snap(n: String):
	RenderingServer.force_draw()
	main.get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s%s%s.png" % [n, z, "_touch" if touch else "", "_phone" if Meta.sim_phone else ""]))
	print("SHOT ", n)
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
