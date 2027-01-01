extends SceneTree
## Balance messen: ein Testspieler mit menschlicher Reaktionszeit kämpft N-mal ohne Fenster.
## godot --headless --path . -s res://tools/balance_sim.gd -- [--n=40] [--react=0.3] [--from=1] [--duel=1] [--coop=1] [--hp=1.3] [--power=1.2]
## duel=1: ein einzelner Kampf 1 gegen 3; sonst der ganze Durchlauf mit allen Runden. hp/power/poise/gap: Koop-Werte aus rounds.json zum Ausprobieren überschreiben.


func _initialize() -> void:
	var opt := {"n": 40.0, "react": 0.3, "from": 1.0, "duel": 0.0, "coop": 0.0, "hp": 0.0, "power": 0.0, "poise": 0.0, "gap": 0.0}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			opt[kv[0]] = float(kv[1])
	for key: String in ["hp", "power", "poise", "gap"]:
		if float(opt[key]) > 0.0:
			SeRun.cfg()["coop"][key] = float(opt[key])
	var won := 0
	var reached: Dictionary = {}  # Runde → wie oft dort Schluss war
	var sum := {"time": 0.0, "taken": 0.0, "hits": 0.0, "kills": 0.0, "stun": 0.0, "falls": 0.0}
	for i in int(opt["n"]):
		var a := SeArena.new()
		a.duel = float(opt["duel"]) > 0.0
		a.seed_value = int(opt["from"]) + i
		a.coop = float(opt["coop"]) > 0.0
		var h: Array[SeHumanBot] = []
		for k in 2 if a.coop else 1:
			h.append(SeHumanBot.new(a, float(opt["react"]), k))
			a.bots.append(h[k].drive)
		var down := 0
		a.start(false)
		while a.result == "" and a.time < 600.0:
			a.step(1.0 / 60.0)
			if a.player.state == SeFighter.STAGGER:
				sum["stun"] += 1.0 / 60.0
			sum["falls"] += maxi(0, a.seats.size() - a.living().size() - down)
			down = a.seats.size() - a.living().size()
		var at := a.run.index + 1
		reached[at] = int(reached.get(at, 0)) + int(a.result != "won")
		won += int(a.result == "won")
		sum["time"] += a.time
		sum["taken"] += float(a.stats["taken"])
		sum["hits"] += int(a.stats["hits"])
		sum["kills"] += a.kills
		for c in a.get_children():
			c.free()
		a.free()
	var n := float(opt["n"])
	print("BALANCE n=%d react=%.2f Siege=%.0f%% Zeit=%.0fs Treffer=%.1f Kills=%.2f Schaden=%.0f betäubt=%.0f%% Schaden/s=%.1f" % [n, opt["react"], won / n * 100.0,
		sum["time"] / n, sum["hits"] / n, sum["kills"] / n, sum["taken"] / n, sum["stun"] / sum["time"] * 100.0, sum["taken"] / sum["time"]])
	print("  verloren in Runde: ", reached, "  gefallen je Durchlauf: %.1f" % (sum["falls"] / n))
	quit()
