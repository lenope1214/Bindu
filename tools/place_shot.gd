extends SceneTree
## 카드를 오브젝트에 올렸을 때 상승분 표시 스크린샷 (공격방식 레벨업·새 속성·속성 레벨업·강화·연계·발동).
## tools/run.sh ui place_shot.gd <폴더> [글자 크기] [touch] [phone]
var main
var f := 0
var out := "/tmp"
var z := 1.0
var touch := false
var steps: Array = []
const CARDS := [
	["pat", {"type": "pat", "id": "shot"}],
	["elem_new", {"type": "elem", "e": Elem.LIGHT, "lv": 1}],
	["elem_up", {"type": "elem", "e": Elem.FIRE, "lv": 1}],
	["mod", {"type": "mod", "id": "rapid"}],
	["link", {"type": "link", "id": "reso"}],
	["trig", {"type": "trig", "id": "echo"}],
]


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
			for i in 5:
				main.picked = {"e": Elem.ALL[i], "lv": 2}
				main.interaction_system._place_tower(main.viewport_system.core() + Vector2.from_angle(i * 1.25 + 0.3) * 170.0, Vector2.RIGHT)
			main.wave = 12
			main.run_id = "shot"
			var t: Tower = main.towers.get_child(1)
			t.add(Elem.FIRE, 1)
			main.offer = [CARDS[0][1], CARDS[1][1], CARDS[2][1]]
			main.cards_system._show_offer()
			main.cards_system._open_choose(),
	]
	for c in CARDS:
		steps.append(func():
			if main.phase in [main.Phase.PLACE, main.Phase.AIM]:
				main.interaction_system._back_to_choose()
			main.offer = [c[1]]
			main.cards_system._show_offer()
			main.cards_system._on_pick(c[1])
			VirtualInput.move(main.towers.get_child(1).get_global_transform_with_canvas().origin))
		steps.append(func(): _snap("place_" + c[0]); Meta.card_detail = true)
		steps.append(func(): _snap("place_" + c[0] + "_detail"); Meta.card_detail = false)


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
