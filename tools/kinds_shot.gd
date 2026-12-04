extends SceneTree
## 구체 종류 개편(ORB-04~07, BOSS-02) 스크린샷: 새 종류 첫 등장 안내(NEW), 다음 보스 안내, 전장 위 모양
## (무리 대열·돌진 웅크림/돌진·앞 방패·갈지자·껍질 숨음·둥지와 새끼·보스 넷).
## tools/run.sh ui kinds_shot.gd <폴더> [글자 크기] [touch]
var main
var f := 0
var out := "/tmp"
var z := 1.0
var touch := false
var steps: Array = []


func _orb(p: Vector2, kind := Orb.Kind.NORMAL, sp := "", hp := 40.0) -> Orb:
	var o := Orb.new()
	o.main = main
	o.position = p
	o.target = main.viewport_system.center()
	o.setup(kind, hp, 0.0)
	o.bodied = true
	o.species = sp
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
			main.wave = 11
			main.lanes.clear()
			main.waves_system._roll_lanes()
			main.waves_system._update_preview()
			main.queue_redraw(),
		func():
			if not main.tip_rects.is_empty():
				VirtualInput.move(main.tip_rects[0][0].get_center()),
		func(): _snap("kinds_preview_12"); main.wave = 14; main.spawning_system._plan_boss(); main.waves_system._update_preview(),
		func(): pass,
		func():
			if not main.tip_rects.is_empty():
				VirtualInput.move(main.tip_rects[0][0].get_center()),
		func(): _snap("kinds_boss_15"); VirtualInput.move(Vector2(5, 360)); main.run_flow_system._start_wave(),
		func():
			for o in main.orbs.get_children():
				o.free()
			main.to_spawn = 0
			var c: Vector2 = main.viewport_system.center()
			# 무리 대열 (왼쪽 위에서 중앙으로)
			var lead := c + Vector2(-420, -200)
			var out_d := (lead - c).normalized()
			var side := out_d.orthogonal()
			for p in [Vector2.ZERO, out_d * 24.0 + side * 17.0, out_d * 24.0 - side * 17.0, out_d * 48.0]:
				_orb(lead + p, Orb.Kind.NORMAL, "", 12.0)
			# 빠른: 웅크림 · 돌진
			var f1 := _orb(c + Vector2(-200, -250), Orb.Kind.FAST)
			f1.dash_st = 1
			var f2 := _orb(c + Vector2(-90, -270), Orb.Kind.FAST)
			f2.dash_st = 2
			# 단단한 앞 방패
			_orb(c + Vector2(80, -250), Orb.Kind.TANK, "", 20.0)
			# 갈지자 · 껍질(걷기·숨음) · 둥지와 새끼
			_orb(c + Vector2(-430, 60), Orb.Kind.NORMAL, "zigzag", 10.0)
			_orb(c + Vector2(-330, 170), Orb.Kind.NORMAL, "shell", 10.0)
			var sh := _orb(c + Vector2(-250, 230), Orb.Kind.NORMAL, "shell", 10.0)
			sh.shell_t = 0.4
			var ns := _orb(c + Vector2(230, 230), Orb.Kind.NORMAL, "nest", 40.0)
			ns.brood_n = 2
			for i in 2:
				_orb(c + Vector2(190 + i * 30, 190 + i * 12), Orb.Kind.NORMAL, "brood", 3.0)
			# 보스 넷
			for b in [["summon", Vector2(300, -230)], ["giant", Vector2(420, -60)], ["split", Vector2(-480, -40)], ["charge", Vector2(430, 120)]]:
				var o := _orb(c + b[1], Orb.Kind.BOSS, "", 30.0)
				o.boss_t = b[0]
				if b[0] == "giant":
					o.plates = 2
					o.crack_t = 1.0
				if b[0] == "charge":
					o.charge_st = 1
					o.charge_left = 0.4
					o.charge_dir = (c - o.position).normalized()
			main.set_process(false)
			for o in main.orbs.get_children():
				o.queue_redraw(),
		func(): pass,
		func(): _snap("kinds_orbs"),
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
