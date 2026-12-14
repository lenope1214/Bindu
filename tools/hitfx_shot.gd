extends SceneTree
## 구체 피격·상태 그림(UI-59) 스크린샷: 오브젝트 여럿이 때리는 판에서 구체마다 상태를 하나씩 걸어 둔 장면.
## status = 효과 켬, status_fx_off = 효과 끔(멈춘 상태 그림만), zoom_* = 가운데 2배 확대.
## tools/run.sh ui hitfx_shot.gd <폴더>
var main
var f := 0
var out := "/tmp"
const STATES := ["burn", "wet", "chill", "frozen", "vine", "stun", "stagger", "vuln", "poison", "bleed", "confuse", "tune", "echo", "soul", "mix"]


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
	main.menu_system.set_fx_off(false)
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


## 구체 15개를 가운데 둘레에 세워 두고 하나씩 상태를 건다 (움직이지 않게 매 프레임 자리·상태 다시)
var placed: Array = []
func _place() -> void:
	var c: Vector2 = main.viewport_system.center()
	for i in STATES.size():
		var o := Orb.new()
		o.main = main
		o.setup(Orb.Kind.NORMAL, 9999.0, 0.0)
		o.age = 1.0
		o.position = c + _spot(i)
		o.target = c
		main.orbs.add_child(o)
		placed.append(o)


func _hold() -> void:
	for i in placed.size():
		var o: Orb = placed[i]
		if not is_instance_valid(o):
			continue
		o.hp = o.max_hp * 0.7
		var c: Vector2 = main.viewport_system.center()
		o.position = c + _spot(i)
		match STATES[i]:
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
			"tune": o.tune_t = 5.0; o.ring = 2.0
			"echo": o.echo_t = 1.0
			"soul": o.soul_t = 5.0
			"mix": o.burn_t = 5.0; o.burn_dps = 0.0; o.poison_t = 5.0; o.poison_dps = 0.0; o.slow_timer = 5.0; o.vuln_t = 5.0


## 가운데 오브젝트 둘레(맞는 곳)를 비켜 양옆 다섯 줄
func _spot(i: int) -> Vector2:
	var xs := [-520.0, -380.0, -240.0, 240.0, 380.0]
	return Vector2(xs[i % 5], -170.0 + (i / 5) * 170.0)


func _process(_d) -> bool:
	f += 1
	if f == 5: _setup()
	if f == 8: _place()
	if f > 8:
		main.core_hp = 99999
		_hold()
	if f == 60: _snap("status")
	if f == 61: main.menu_system.set_fx_off(true)
	if f == 64: _snap("status_fx_off")
	if f > 66: quit()
	return false


func _snap(n: String) -> void:
	RenderingServer.force_draw()
	var img: Image = main.get_viewport().get_texture().get_image()
	img.save_png(out.path_join(n + ".png"))
	var w := img.get_width()
	var h := img.get_height()
	for k in 2:
		var x0 := w / 2 - 600 if k == 0 else w / 2 + 160
		var z := img.get_region(Rect2i(x0, h / 2 - 230, 440, 460))
		z.resize(880, 920, Image.INTERPOLATE_BILINEAR)
		z.save_png(out.path_join("zoom%d_%s.png" % [k, n]))
	print("SHOT ", n, " 구체 ", main.orbs.get_child_count(), " 꾸밈 ", main.field_view_system.orb_fx_n)
