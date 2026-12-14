extends SceneTree
# 공격방식 레벨별 피해/초: 제자리에 선 과녁(죽지 않는 구체)에 오브젝트 하나가 SECS초 동안 준 피해/초.
# 강화 없음, 속성은 ELEM(기본 금속 = 지속 피해·무작위 없음) Lv1 하나, 맵 친화·판 흐름 끔(MAPRULE=0 VARY=0으로 실행).
# 과녁: one = 앞 150에 하나, pack = 앞 150 둘레에 7개(반지름 35).
# 벽만 예외: 바위에 막혀야 피해가 나서 과녁이 오브젝트 쪽으로 느리게(초당 30) 걸어와 바위에 기댄다.
# 사용: MAPRULE=0 VARY=0 godot --headless --fixed-fps 60 --path . -s tools/still_dps.gd
# 환경 변수: PAT=a,b  LVS=1,2,3  ELEM=<속성 번호>  SECS(기본 20)  TGT=one|pack|both(기본 both)  PART=i/n
#   MULTI=0,1,2(다중 발사 강화 수, 기본 0)  DIST=과녁 거리(기본 150)
var main
var secs := 20.0
var dist := 150.0


func _initialize():
	Meta.map_id = "plain"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Meta.rules = int(OS.get_environment("RULES")) if OS.get_environment("RULES") != "" else 1
	Meta.map_id = "plain"
	main.run_flow_system._apply_rules()
	secs = float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 20.0
	var el := int(OS.get_environment("ELEM")) if OS.get_environment("ELEM") != "" else Elem.METAL
	var lvs: Array = Array(OS.get_environment("LVS").split(",")).map(func(x): return int(x)) if OS.get_environment("LVS") != "" else [1, 2, 3, 4, 5, 6, 8]
	var tg := OS.get_environment("TGT") if OS.get_environment("TGT") != "" else "both"
	var tgts: Array = ["one", "pack"] if tg == "both" else [tg]
	var multis: Array = Array(OS.get_environment("MULTI").split(",")).map(func(x): return int(x)) if OS.get_environment("MULTI") != "" else [0]
	dist = float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 150.0
	var jobs := []
	for p in Pat.PATTERN_IDS:
		if OS.get_environment("PAT") != "" and not p in OS.get_environment("PAT").split(","):
			continue
		for l in lvs:
			for g in tgts:
				for mu in multis:
					jobs.append({"pat": p, "plv": l, "tgt": g, "multi": mu})
	var part := OS.get_environment("PART")
	if part != "":
		var a := part.split("/")
		var mine := []
		for k in jobs.size():
			if k % int(a[1]) == int(a[0]):
				mine.append(jobs[k])
		jobs = mine
	for j in jobs:
		var r: Dictionary = await _run(j, el)
		print("PATDPS pat=%s plv=%d tgt=%s multi=%d dist=%d elem=%s dps=%.2f per_orb=%.2f rx=%.2f" % [j["pat"], j["plv"], j["tgt"], j["multi"], int(dist), Elem.NAMES[el], r["all"], r["all"] / r["n"], r["rx"]])
	quit()


func _clear():
	for c in main.towers.get_children(): c.free()
	for c in main.orbs.get_children(): c.free()
	for c in main.zones.get_children(): c.free()
	for c in main.projectiles.get_children(): c.free()


func _run(j: Dictionary, el: int) -> Dictionary:
	seed(7)
	_clear()
	main.wave = 20
	main.phase = main.Phase.WAVE
	main.wave_active = true
	main.wave_time = 10.0
	main.to_spawn = 0
	main.core_hp = 99999
	var c: Vector2 = main.viewport_system.center()
	var d := Vector2.LEFT
	var tp := c + Vector2(-60, 0)
	main.picked = {"e": el, "lv": 1}
	main.interaction_system._place_tower(tp, d)
	var t = main.towers.get_child(0)
	if j["pat"] != "shot":
		t.set_pattern(j["pat"])
	while t.plv < j["plv"]:
		t.set_pattern(j["pat"])
	for i in j["multi"]:
		t.add_mod("multi")
	t.dealt = 0.0
	t.rx_dealt = 0.0
	var walk: bool = j["pat"] == "wall"
	var spots: Array = [Vector2.ZERO]
	if j["tgt"] == "pack":
		for i in 6:
			spots.append(Vector2.from_angle(i * TAU / 6.0) * 35.0)
	for s in spots:
		var o := Orb.new()
		o.main = main
		o.position = tp + d * (260.0 if walk else dist) + s
		o.from_a = PI
		o.target = tp if walk else o.position
		o.swirl = 0.0
		o.setup(Orb.Kind.NORMAL, 1e9, 30.0 if walk else 0.0)
		main.orbs.add_child(o)
	var frames := int(60 * secs)
	for f in frames:
		main.phase = main.Phase.WAVE
		main.wave_active = true
		main.core_hp = 99999
		for o in main.orbs.get_children():
			if not walk and o.position.distance_to(o.target) > 1.0:
				o.position = o.target  # 밀려나도 제자리로 (가만히 있는 과녁)
		await process_frame
	return {"all": t.dealt / secs, "rx": t.rx_dealt / secs, "n": float(spots.size())}
