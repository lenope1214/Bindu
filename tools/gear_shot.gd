extends SceneTree
## 톱니(LINK-03) 스크린샷: 부모(불·물·전기, 톱니 Lv5 = 작은 톱니 9개)·맞물린 톱니 오브젝트 둘·작은 톱니가 쏘는 모습.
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
			var p := _tower(c + Vector2(-260, 40), Elem.FIRE, 4)
			p.add(Elem.WATER, 2)
			p.add(Elem.ELECTRIC, 1)
			for i in 5:
				p.add_link("gear")
			var b := _tower(c + Vector2(-140, 40), Elem.ICE, 1)
			b.add_link("gear")
			var d := _tower(c + Vector2(-60, -60), Elem.EARTH, 1)
			d.add_link("gear")
			d.add_link("gear")
			d.add_link("gear")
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
