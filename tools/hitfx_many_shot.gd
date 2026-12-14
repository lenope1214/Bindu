extends SceneTree
## 구체가 많을 때 간단 그림(UI-59) 스크린샷: 구체 84개에 상태를 돌려 가며 걸고 오브젝트가 때리는 장면.
## many_full = 간단 그림 끔(상태 그림 그대로), many_lite = 평소(60마리 이상이라 상태 색 조각으로 몸 나눠 칠하기). zoom_* = 가운데 확대.
## tools/run.sh ui hitfx_many_shot.gd <폴더>
var main
var f := 0
var out := "/tmp"
var placed: Array = []
const STATES := ["burn", "wet", "chill", "frozen", "vine", "stun", "stagger", "vuln", "poison", "bleed", "confuse", "echo", "soul", "mix", "mix2", "mix3"]


func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	main = load("res://main.tscn").instantiate()
	VirtualInput.mount(main, root)
	main.onboarding_system.tut_first = false


func _setup() -> void:
	main.progression_system._hide_title()
	main.tut.close()
	main.tutor = false
	main.run_flow_system._start_choose()
	var c: Vector2 = main.viewport_system.center()
	var els := [Elem.FIRE, Elem.WATER, Elem.ICE, Elem.ELECTRIC, Elem.EARTH, Elem.LIGHT]
	for i in els.size():
		var ang := TAU * i / els.size()
		main.picked = {"e": els[i], "lv": 2}
		main.interaction_system._place_tower(c + Vector2(cos(ang), sin(ang)) * 70, Vector2(cos(ang), sin(ang)))
	main.core_hp = 99999
	main.core_max = 99999
	main.wave = 3
	main.run_flow_system._start_wave()
	main.to_spawn = 1
	main.spawn_interval = 999.0
	for i in 84:
		var o := Orb.new()
		o.main = main
		o.setup(Orb.Kind.NORMAL, 9999.0, 0.0)
		o.max_hp = 4.0 + (i % 5) * 2.0
		o.age = 1.0
		o.target = c
		main.orbs.add_child(o)
		placed.append(o)


func _spot(i: int) -> Vector2:
	var c: Vector2 = main.viewport_system.center()
	var col := i % 14
	var row := i / 14
	return c + Vector2(-520 + col * 80, -250 + row * 80 + (40 if row >= 3 else 0))


func _hold() -> void:
	for i in placed.size():
		var o: Orb = placed[i]
		if not is_instance_valid(o):
			continue
		o.hp = o.max_hp * 0.7
		o.position = _spot(i)
		match STATES[(i + i / 14) % STATES.size()]:
			"burn": o.burn_t = 5.0; o.burn_dps = 0.0
			"wet": o.slow_timer = 5.0
			"chill": o.chill = 2.2
			"frozen": o.frozen_t = 5.0; o.root_timer = 5.0
			"vine": o.vine = 2.0; o.slow_timer = 5.0
			"stun": o.root_timer = 5.0
			"stagger": o.stagger_t = 5.0
			"vuln": o.vuln_t = 5.0
			"poison": o.poison_t = 5.0; o.poison_dps = 0.0
			"bleed": o.bleed_t = 5.0
			"confuse": o.confuse_t = 5.0; o.confuse_cd = 5.0
			"echo": o.echo_t = 1.0
			"soul": o.soul_t = 5.0
			"mix": o.burn_t = 5.0; o.burn_dps = 0.0; o.poison_t = 5.0; o.poison_dps = 0.0; o.slow_timer = 5.0; o.vuln_t = 5.0
			"mix2": o.burn_t = 5.0; o.burn_dps = 0.0; o.slow_timer = 5.0
			"mix3": o.poison_t = 5.0; o.poison_dps = 0.0; o.chill = 2.2; o.bleed_t = 5.0


func _process(_d) -> bool:
	f += 1
	if f == 5:
		OrbLook.lite_on = 99999
		_setup()
	if f > 5:
		main.core_hp = 99999
		_hold()
	if f == 50: _snap("many_full")
	if f == 51: OrbLook.lite_on = 60
	if f == 56: _snap("many_lite")
	if f > 58: quit()
	return false


func _snap(n: String) -> void:
	RenderingServer.force_draw()
	var img: Image = main.get_viewport().get_texture().get_image()
	img.save_png(out.path_join(n + ".png"))
	var w := img.get_width()
	var h := img.get_height()
	var z := img.get_region(Rect2i(w / 2 - 560, h / 2 - 300, 560, 330))
	z.resize(1120, 660, Image.INTERPOLATE_BILINEAR)
	z.save_png(out.path_join("zoom_" + n + ".png"))
	print("SHOT ", n, " 구체 ", main.orbs.get_child_count(), " 간단 ", OrbLook.lite)
