extends SceneTree
## 톱니(LINK-03) 스크린샷: 시작 오브젝트(불·물·전기)에서 붙여 놓은 톱니가 얼음·땅 오브젝트까지 이어진 망, 속성이 흐르는 모습.
## tools/run.sh ui gear_shot.gd <폴더> [글자 크기] [touch]
var main
var f := 0
var out := "/tmp"
var z := 1.0
var touch := false
var steps: Array = []


func _tower(p: Vector2, e: int, lv: int) -> Tower:
	main.picked = {"type": "elem", "e": e, "lv": lv}
	main.interaction_system._place_tower(p, Vector2.RIGHT)
	return main.towers.get_child(main.towers.get_child_count() - 1)


func _orb(p: Vector2) -> Orb:
	var o := Orb.new()
	o.main = main
	o.position = p
	o.target = p
	o.setup(Orb.Kind.NORMAL, 1e6, 0.0)
	o.age = 1.0
	main.orbs.add_child(o)
	return o


func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: z = float(a[1])
	touch = a.size() > 2 and a[2] == "touch"
	main = load("res://main.tscn").instantiate()
	VirtualInput.mount(main, root)
	main.onboarding_system.tut_first = false
	steps = [
		func():
			Meta.ui_scale = z
			main.touch_ui = touch
			main.hud_system._apply_ui_scale()
			main.progression_system._hide_title()
			main.tut.close()
			main.tutor = false,
		func():
			main.tut.close()
			main.wave = 12
			main.run_flow_system._start_wave(),
		func():
			for o in main.orbs.get_children():
				o.free()
			main.to_spawn = 0
			main.core_hp = 9999
			var c: Vector2 = main.viewport_system.center()
			var p := _tower(c + Vector2(-300, 40), Elem.FIRE, 4)
			p.add(Elem.WATER, 2)
			p.add(Elem.ELECTRIC, 1)
			p.add_link("gear")
			var b := _tower(c + Vector2(-60, 40), Elem.ICE, 1)
			var d := _tower(c + Vector2(-180, -120), Elem.EARTH, 1)
			main.gear_pts = []
			for k in [Vector2(-252, 40), Vector2(-204, 40), Vector2(-156, 40), Vector2(-108, 40), Vector2(-180, -10), Vector2(-180, -60)]:
				main.gear_pts.append(c + k)
			for i in 6:
				_orb(c + Vector2(-120 + i * 40, 220 + (i % 2) * 30)),
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): pass,
		func(): _snap("gear_field"),
		func():
			# 쉬는 시간에 톱니 카드를 들고 놓을 자리를 가리킨 모습 (초록 미리 보기)
			main.wave_active = false
			main.phase = BinduSession.Phase.PLACE
			main.picked = {"type": "link", "id": "gear"}
			var c: Vector2 = main.viewport_system.center()
			VirtualInput.move(main.get_canvas_transform() * (c + Vector2(-140, 110))),
		func(): pass,
		func(): _snap("gear_place"),
	]


func _snap(n: String):
	RenderingServer.force_draw()
	main.get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s%s.png" % [n, z, "_touch" if touch else ""]))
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
