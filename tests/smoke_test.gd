extends SceneTree

# Automatischer Rauchtest: laedt die Arena und spielt Kampf, Tod, Respawn, Pickups und Pause durch.
# Start (aus dem Projektordner):
#   Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/smoke_test.gd
# Exit-Code 0 = alles bestanden.
# Hinweis: Klassen wie Bot oder Player hier nicht direkt nennen. Sonst werden ihre Skripte
# kompiliert, bevor der Autoload GameManager existiert, und der Test bricht ab.

var fails := 0

func check(cond: bool, label: String) -> void:
	print(("PASS " if cond else "FAIL ") + label)
	if not cond:
		fails += 1

func wait(sec: float) -> void:
	await create_timer(sec).timeout

func _initialize() -> void:
	run()

func aim_at(player: Node3D, target: Vector3) -> void:
	var flat := Vector3(target.x, player.global_position.y, target.z)
	player.look_at(flat, Vector3.UP)
	player.camera_pitch = 0.0
	player.head.rotation.x = 0.0

func fire_for(wm, sec: float) -> void:
	var t := 0.0
	while t < sec:
		wm.fire_current_weapon()
		await physics_frame
		t += 1.0 / 120.0

func run() -> void:
	# Einen Frame warten: Erst dann hat der GameManager die gespeicherten Einstellungen geladen
	await process_frame
	var gm = root.get_node_or_null("GameManager")
	check(gm != null, "GameManager-Autoload vorhanden")
	if gm == null:
		quit(1)
		return
	# Testwerte setzen, die echten Einstellungen am Ende wiederherstellen
	var orig_bot_count: int = gm.bot_count
	var orig_gore := Oil.level
	Oil.level = Oil.FULL
	var orig_bot_skill: int = gm.bot_skill
	gm.bot_count = 2
	gm.bot_skill = 4
	# Ohne Countdown und Limits, sonst endet das Match mitten im Test
	var orig_frag_limit: int = gm.frag_limit
	var orig_time_limit: float = gm.time_limit_minutes
	gm.match_countdown = 0.0
	gm.frag_limit = 0
	gm.time_limit_minutes = 0.0
	gm.reset_game()
	change_scene_to_file("res://levels/test_arena.tscn")
	await wait(1.5)

	var player = gm.current_player
	check(is_instance_valid(player), "Spieler registriert")
	var bots := get_nodes_in_group("enemies")
	check(bots.size() == gm.bot_count, "Bot-Anzahl aus Einstellungen (%d)" % bots.size())
	check(bots[0].inaccuracy_degrees == bots[0].SKILL_PRESETS[4].inaccuracy and bots[0].reaction_time == bots[0].SKILL_PRESETS[4].reaction, "Schwierigkeit 'Gott' uebernommen")
	check(bots[0].display_name == "Vex" and bots[1].display_name == "Kortex", "Bot-Namen vergeben")
	print("Ticks/s: ", Engine.physics_ticks_per_second, "  Physik: ", ProjectSettings.get_setting("physics/3d/physics_engine"))

	# Bots patrouillieren?
	var b1 = bots[0]
	var start_pos: Vector3 = b1.global_position
	# Nur patrouillieren, nicht kaempfen: Sonst fliegen Raketen der Gott-Bots durch die folgenden Pruefungen
	for b in bots:
		b.sight_range = 0.0
		b.target = null
		b._switch_state(b.State.PATROL)
	await wait(3.0)
	for b in bots:
		b.apply_skill(gm.bot_skill)
	print("Bot1 bewegt: ", start_pos.distance_to(b1.global_position), " m, Zustand ", b1.current_state, ", Ziel ", b1.patrol_target)

	# MG auf Bot
	var wm = player.weapon_manager
	for b in bots:
		b.set_physics_process(false)
	b1.velocity = Vector3.ZERO
	# Feste, freie Stelle (Raketen der kaempfenden Bots koennen den Spieler verschoben haben)
	player.global_position = Vector3(0, 0.1, 25)
	player.velocity = Vector3.ZERO
	await wait(0.3)
	var clear := false
	for ang in [0.0, 90.0, 180.0, 270.0, 45.0, 135.0, 225.0, 315.0]:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(ang))
		b1.global_position = player.global_position + dir * 5.0
		await physics_frame
		await physics_frame
		aim_at(player, b1.global_position)
		await physics_frame
		var cam: Camera3D = player.camera
		var q0 := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * 50.0, Layers.HITTABLE)
		q0.exclude = [player.get_rid()]
		if cam.get_world_3d().direct_space_state.intersect_ray(q0).get("collider") == b1:
			clear = true
			break
	check(clear, "Freie Schussbahn zum Bot gefunden")
	wm.switch_to_weapon(0)
	var hp_before: float = b1.health.health
	var ammo_before: int = wm.get_current_weapon().current_ammo
	await fire_for(wm, 1.0)
	var shots: int = ammo_before - wm.get_current_weapon().current_ammo
	print("MG-Schuesse in 1 s: ", shots)
	check(shots >= 10 and shots <= 12, "MG-Feuerrate ~11/s (%d)" % shots)
	check(b1.health.health < hp_before, "MG trifft Bot (%.0f -> %.0f)" % [hp_before, b1.health.health])

	# Railgun toetet Bot
	b1.health.health = 50.0
	if b1.current_state == b1.State.DEAD:
		b1._respawn()
		b1.global_position = player.global_position - player.global_transform.basis.z * 5.0
		b1.health.health = 50.0
		b1.set_physics_process(false)
		await physics_frame
	# Shotgun: alle Kugeln auf 5 m in einem einzigen Treffer zusammengefasst
	b1.health.health = 100.0
	var dmg_events: Array = []
	var on_dmg := func(info: DamageInfo, _lost: float): dmg_events.append(info.amount)
	b1.health.damaged.connect(on_dmg)
	wm.switch_to_weapon_id(&"shotgun")
	await wait(0.2)
	check(wm.get_current_weapon().weapon_name == "Shotgun", "Taste 2 = Shotgun")
	wm.fire_current_weapon()
	await physics_frame
	b1.health.damaged.disconnect(on_dmg)
	print("Shotgun-Treffer: ", dmg_events)
	check(dmg_events.size() == 1 and dmg_events[0] >= 45.0, "Shotgun: ein Treffer mit >= 45 Schaden")

	b1.health.health = 50.0
	var frags_before: int = gm.player_frags
	check(not wm.get_weapon(&"railgun").owned and not wm.get_weapon(&"rocket_launcher").owned and wm.get_weapon(&"shotgun").owned,
		"Start nur mit MG und Shotgun, Railgun und Raketenwerfer einsammeln")
	wm.give_weapon(&"railgun", 10)
	wm.give_weapon(&"rocket_launcher", 10)
	# Leere Waffe: automatisch zur staerksten mit Munition (Raketenwerfer leer -> Railgun)
	var rl = wm.get_weapon(&"rocket_launcher")
	var rl_ammo: int = rl.current_ammo
	rl.current_ammo = 0
	rl.ammo_changed.emit(0, rl.max_ammo)
	await process_frame
	check(wm.get_current_weapon().weapon_id == &"railgun", "Leere Waffe: Wechsel zur staerksten mit Munition (%s)" % wm.get_current_weapon().weapon_id)
	# Mausrad zurueck ueberspringt den leeren Raketenwerfer (sonst springt der Auto-Wechsel gleich wieder zur Railgun)
	wm.cycle_weapon(-1)
	await process_frame
	check(wm.get_current_weapon().weapon_id == &"shotgun", "Mausrad ueberspringt leere Waffe (%s)" % wm.get_current_weapon().weapon_id)
	rl.current_ammo = rl_ammo
	wm.switch_to_weapon_id(&"railgun")
	await wait(0.2)
	wm.fire_current_weapon()
	await physics_frame
	check(b1.current_state == b1.State.DEAD, "Railgun toetet Bot")
	check(gm.player_frags == frags_before + 1, "Frag gezaehlt (%d)" % gm.player_frags)
	var feed: VBoxContainer = player.hud.kill_feed
	check(feed.get_child_count() >= 1 and b1.display_name in feed.get_child(feed.get_child_count() - 1).text, "Killfeed zeigt Abschuss")
	var board: Array = gm.get_scoreboard()
	check(board.size() == 3 and board[0].name == player.display_name, "Scoreboard: 3 Eintraege, Spieler vorn")

	# Utility-AI: gesund und Gegner in Sicht -> angreifen; fast tot -> Leben holen; nichts los -> patrouillieren
	var pick := func(scores: Dictionary) -> String: return scores.keys().reduce(func(x, y): return x if scores[x] >= scores[y] else y)
	var healthy: String = pick.call(b1.utility_scores(1.0, true, 0.0, 10.0, 20.0))
	var hurt: String = pick.call(b1.utility_scores(0.2, true, 0.0, 10.0, 60.0))
	var idle: String = pick.call(b1.utility_scores(1.0, false, 99.0, 9999.0, 5.0))
	check([healthy, hurt, idle] == ["attack", "collect", "patrol"], "Utility-AI: angreifen / heilen / patrouillieren (%s)" % [[healthy, hurt, idle]])

	# Koerpertreffer mit 100 Schaden -> Ragdoll faellt um; Kopf landet nahe am Boden.
	# (Der Railgun-Schuss oben war auf Augenhoehe ein Kopftreffer mit 150 Schaden -> Gib.)
	b1._respawn()
	b1.set_physics_process(false)
	b1.take_damage(DamageInfo.create(100.0, player, b1.global_position + Vector3(0, 1.0, 0), Vector3.FORWARD, "Test"))
	check(b1.model.visible and b1.ragdoll.is_simulating_physics(), "Bot faellt als Ragdoll um")
	# Getroffen ist der Knochen am naechsten zum Trefferpunkt (wie in Bot._start_ragdoll)
	var hit_at: Vector3 = b1.global_position + Vector3(0, 1.0, 0)
	var hit_bone: PhysicalBone3D = null
	for bone: PhysicalBone3D in b1.ragdoll.get_children():
		if hit_bone == null or bone.global_position.distance_squared_to(hit_at) < hit_bone.global_position.distance_squared_to(hit_at):
			hit_bone = bone
	var hit_speed: float = hit_bone.linear_velocity.length()
	var foot_speed: float = b1.ragdoll.get_node("Rag_DEF-shin_L").linear_velocity.length()
	check(hit_speed > foot_speed + 1.0, "Getroffener Knochen fliegt staerker weg (%.1f vs. %.1f m/s)" % [hit_speed, foot_speed])
	await wait(2.0)
	# Die Waffe haengt am Handknochen und zeigt so, dass das sichtbare Modell dem Ragdoll folgt
	var head_y: float = b1.ragdoll.get_node("Rag_DEF-head").global_position.y - b1.global_position.y
	var gun_y: float = b1.weapon_manager.global_position.y - b1.global_position.y
	check(head_y < 0.7 and gun_y < 0.7, "Ragdoll liegt am Boden (Kopf %.2f m, Waffe %.2f m hoch)" % [head_y, gun_y])
	b1._respawn()
	b1.set_physics_process(false)
	check(b1.ragdoll == null and b1.anim_tree.active, "Respawn beendet den Ragdoll")
	# Grosser Treffer -> Roboterteile statt Ragdoll
	b1.take_damage(DamageInfo.create(200.0, player, b1.global_position, Vector3.FORWARD, "Test"))
	check(not b1.model.visible and b1.ragdoll == null, "Grosser Treffer: Bot zerplatzt (Gib)")
	var gib_parts: Array = current_scene.get_children().filter(func(n): return n is RigidBody3D and n.collision_layer == 0)
	check(gib_parts.size() >= Oil.PARTS.size() and Oil._pool.size() > 0, "Gore: Koerperteile (%d) und Oelflecken (%d)" % [gib_parts.size(), Oil._pool.size()])
	var debris := get_nodes_in_group("robot_debris")
	var arms := get_nodes_in_group("robot_arms")
	check(arms.size() >= 2 and
		not arms.back().find_children("*", "GPUParticles3D", false, false).is_empty(), "Roboterarme mit Oelspur")
	Oil.level = 0
	var sprays := Oil._sprays
	Oil.spray(current_scene, Vector3.UP, Vector3.UP, 20.0)
	check(Oil._sprays == sprays, "Robo-Gore aus unterdrueckt Oelspritzer")
	Oil.level = Oil.FULL
	check(debris.size() >= 11 and debris.size() <= Oil.MAX_PARTS, "Roboter zerfaellt in elf Segmente")
	var fragment: RigidBody3D = debris.back()
	fragment.global_position = Vector3(-35, 0.6, 30)
	fragment.linear_velocity = Vector3.DOWN * 5.0
	await wait(0.3)
	check(not fragment.contact_monitor and fragment.linear_velocity.y > -4.0, "Aufprall federt ab und loest nur einmal Oelspritzer aus")
	b1._respawn()
	b1.set_physics_process(false)
	# Bots bleiben bis zum Bot-gegen-Bot-Test eingefroren, sonst stoeren sie die folgenden Pruefungen

	# Rocket-Jump: nach unten schiessen
	wm.switch_to_weapon_id(&"rocket_launcher")
	await wait(0.3)
	player.camera_pitch = deg_to_rad(-89.0)
	player.head.rotation.x = player.camera_pitch
	var hp_p: float = player.health.health + player.health.armor
	wm.fire_current_weapon()
	var max_vy := 0.0
	for i in 60:
		await physics_frame
		max_vy = max(max_vy, player.velocity.y)
	print("Rocket-Jump max. vy: ", max_vy, "  HP+Armor: ", hp_p, " -> ", player.health.health + player.health.armor)
	check(max_vy > 5.0, "Rocket-Jump hebt Spieler an")
	check(player.health.health + player.health.armor < hp_p, "Eigenschaden durch Rakete")
	player.camera_pitch = 0.0
	player.head.rotation.x = 0.0

	# FOV aus den Einstellungen
	check(absf(player.camera.fov - gm.fov) < 0.01, "FOV angewendet (%.0f)" % player.camera.fov)

	# Jump-Pad: Spieler landet auf der Turm-Plattform
	var pad: Node3D = current_scene.get_node("JumpPads/PadTower")
	var tower_target: Vector3 = current_scene.get_node("JumpPads/TowerTarget").global_position
	player.velocity = Vector3.ZERO
	player.global_position = pad.global_position + Vector3(0, 0.3, 0)
	await wait(3.0)
	var flat_dist := Vector2(player.global_position.x - tower_target.x, player.global_position.z - tower_target.z).length()
	print("Jump-Pad Landung: ", player.global_position, " Abstand zum Ziel ", flat_dist)
	check(player.global_position.y > 5.5 and flat_dist < 3.0, "Jump-Pad bringt Spieler auf den Turm")

	# Pickup: Health
	player.health.health = 40.0
	var health_pickup: Node3D = null
	for item in current_scene.get_node("Items").get_children():
		if item.pickup_type == item.PickupType.HEALTH:
			health_pickup = item
			break
	player.global_position = health_pickup.global_position - Vector3(0, 0.5, 0)
	await wait(0.5)
	check(player.health.health > 40.0, "Health-Pickup wirkt (%.0f)" % player.health.health)
	check(not health_pickup.is_active, "Pickup danach inaktiv")

	# HUD zeigt die Lebenspunkte
	check(player.hud.health_label.text == str(int(player.health.health)), "HUD zeigt HP (%s)" % player.hud.health_label.text)

	# Munitionskiste: nur einsammeln, wenn etwas fehlt
	var ammo_box: Node3D = null
	for item in current_scene.get_node("Items").get_children():
		if item.pickup_type == item.PickupType.AMMO_BOX:
			ammo_box = item
			break
	for w in wm.weapons:
		w.current_ammo = w.max_ammo
	player.global_position = ammo_box.global_position - Vector3(0, 0.5, 0)
	await wait(0.5)
	check(ammo_box.is_active, "Volle Munition: Kiste bleibt liegen")
	player.global_position = Vector3(0, 30, 0)
	await wait(0.2)
	var rail = wm.get_weapon(&"railgun")
	rail.current_ammo = 1
	player.global_position = ammo_box.global_position - Vector3(0, 0.5, 0)
	await wait(0.5)
	check(not ammo_box.is_active, "Munitionskiste eingesammelt")
	check(rail.current_ammo == 1 + rail.data.ammo_box_amount, "Railgun +%d Munition (%d)" % [rail.data.ammo_box_amount, rail.current_ammo])
	check(wm.get_current_weapon().weapon_name.to_upper() == player.hud.weapon_name_label.text, "HUD zeigt aktive Waffe")

	# Tod durch Bot und Respawn
	var b2 = bots[1]
	var bot_frags_before: int = gm.bot_frags
	player.powerups.give_quad(12.0)
	player.take_damage(DamageInfo.create(1000.0, b2, player.global_position, Vector3.ZERO, "Test"))
	check(player.is_dead, "Spieler stirbt")
	check(not wm.visible, "Tot: keine Waffe in der Hand")
	var drops: Array = get_nodes_in_group("pickups").filter(func(p): return p.dropped)
	check(drops.size() == 1 and drops[0].quad_seconds > 11.0 and drops[0].quad_seconds <= 12.0 and drops[0].global_position.distance_to(player.global_position) < 2.0,
		"Quad faellt beim Tod mit Restzeit (%s)" % [drops.map(func(p): return snappedf(p.quad_seconds, 0.1))])
	if drops.size() == 1:
		drops[0].queue_free()  # nicht vom Respawn wieder einsammeln lassen
	check(gm.bot_frags == bot_frags_before + 1, "Bot-Frag gezaehlt (%d)" % gm.bot_frags)

	# Pause waehrend des Todes: Respawn darf nicht weiterlaufen
	gm.current_state = gm.GameState.PLAYING
	gm.toggle_pause()
	check(paused, "Pause aktiv")
	check(gm._pause_layer.visible, "Pause-Menue sichtbar")
	var arms_option: OptionButton = gm._pause_layer.arms_color_option
	var rf: Callable = gm.render_factor
	check(rf.call(0, Vector2i(1920, 1080), Vector2i(2560, 1440)) == 1.0 and is_equal_approx(rf.call(1, Vector2i(1920, 1080), Vector2i(2560, 1440)), 0.75)
		and rf.call(2, Vector2i(3840, 2160), Vector2i(2560, 1440)) == 1.0, "Vollbild rendert in der gewaehlten Aufloesung")
	check(arms_option.item_count > 1 and arms_option.selected == gm.arms_color, "Pause-Menue: Armfarbe waehlbar")
	check(player.hud.death_overlay.visible, "Todes-Overlay sichtbar")
	await wait(4.0)
	check(player.is_dead, "Respawn wartet waehrend Pause")
	gm.toggle_pause()
	for b in bots:
		b.set_physics_process(false)
	await wait(3.5)
	check(not player.is_dead, "Respawn nach Pause")
	check(wm.visible, "Nach Respawn: Waffe wieder da")
	check(player.health.armor == player.health.start_armor, "Start-Ruestung nach Respawn")

	# Spawn: Der gewaehlte Punkt liegt weit weg von allen anderen Kaempfern
	var spawn_pos: Vector3 = gm.get_spawn_transform(player).origin
	var nearest := INF
	for b in bots:
		if not b.health.is_dead:
			nearest = minf(nearest, spawn_pos.distance_to(b.global_position))
	check(nearest > 15.0, "Spawn weit weg von Bots (%.0f m)" % nearest)

	# Jeder gegen jeden: Bots greifen sich gegenseitig an, wenn der Spieler nicht zu sehen ist
	player.remove_from_group("player")
	var bot_hits: Array = []
	var on_bot_hit := func(info: DamageInfo, _lost: float):
		if is_instance_valid(info.attacker) and info.attacker.is_in_group("enemies"):
			bot_hits.append(info.attacker.display_name)
	for b in bots:
		if b.health.is_dead:
			b._respawn()
		b.health.damaged.connect(on_bot_hit)
		b.set_physics_process(true)
	bots[0].global_position = Vector3(-35, 1.0, 30)
	bots[1].global_position = Vector3(-35, 1.0, 12)
	await wait(5.0)
	for b in bots:
		b.health.damaged.disconnect(on_bot_hit)
	player.add_to_group("player")
	print("Bot-gegen-Bot-Treffer: ", bot_hits.size())
	check(bot_hits.size() > 0, "Bots kaempfen gegeneinander (%d Treffer)" % bot_hits.size())

	# --- Bot-Waffen: Wahl nach Entfernung, Vorhalt bei Raketen ---
	var shooter_bot = bots[0]
	for b in bots:
		b.set_physics_process(false)
	# Ausstehende Respawns aus dem Bot-Kampf abwarten, sonst versetzen sie die Bots mitten im Test
	if bots.any(func(b): return b.health.is_dead):
		await wait(shooter_bot.respawn_delay + 0.3)
	var arsenal = shooter_bot.weapon_manager
	for w in arsenal.weapons:
		w.owned = true
		w.current_ammo = w.max_ammo
	arsenal.switch_hold = 5.0
	arsenal._next_switch_msec = 0
	arsenal._equip(arsenal.get_weapon(&"machine_gun"))  # sonst haelt der Bot schon die Shotgun: kein Wechsel, keine Haltezeit
	var held: Array = [5.0, 30.0].map(func(d): return arsenal.choose_for(d).weapon_id)
	check(held == [&"shotgun", &"shotgun"], "Bot haelt Waffe nach Wechsel eine Weile (%s)" % [held])
	arsenal.switch_hold = 0.0
	arsenal._next_switch_msec = 0
	var picks: Array = [5.0, 15.0, 30.0].map(func(d): return arsenal.choose_for(d).weapon_id)
	check(picks == [&"shotgun", &"rocket_launcher", &"railgun"], "Bot-Waffe nach Entfernung (%s)" % [picks])
	# Ziel 15 m vor dem Bot, laeuft mit 8 m/s nach rechts: Rakete muss vorgehalten werden
	var victim = bots[1]
	shooter_bot.global_position = Vector3(-35, 1.0, 30)
	shooter_bot.rotation = Vector3.ZERO
	victim.global_position = Vector3(-35, 1.0, 15)
	victim.velocity = Vector3(8, 0, 0)
	shooter_bot.inaccuracy_degrees = 0.0
	arsenal.choose_for(15.0)
	await wait(1.0)  # Waffe hochziehen
	var rockets_before: Array = current_scene.get_children().filter(func(n): return n.has_method("_explode"))
	# Ein Respawn aus dem Bot-Kampf kann die Waffen zurueckgesetzt haben: Rakete schussbereit machen
	var launcher = arsenal.get_weapon(&"rocket_launcher")
	launcher.owned = true
	launcher.current_ammo = launcher.max_ammo
	arsenal.choose_for(15.0)
	launcher.cooldown_timer = 0.0
	var fired: bool = shooter_bot._fire_at(victim, 15.0)
	var rocket = current_scene.get_children().filter(func(n): return n.has_method("_explode") and not n in rockets_before).front() if fired else null
	var rocket_dir: Vector3 = -rocket.global_transform.basis.z if rocket else Vector3.ZERO
	check(fired and rocket_dir.x > 0.15, "Bot haelt Raketen vor (Richtung %s)" % rocket_dir)
	victim.velocity = Vector3.ZERO

	# --- Item-Timing: Grosse Items lohnen sich schon kurz vor dem Respawn ---
	var armor_item = current_scene.find_children("*", "Area3D", true, false).filter(func(a): return a.get("pickup_type") == 3).front()
	victim.health.armor = 0.0
	armor_item._collect()
	armor_item._respawn_timer.time_left = 20.0
	var useful_early: bool = armor_item.is_useful_for(victim)
	armor_item._respawn_timer.time_left = 2.0
	check(not useful_early and armor_item.is_useful_for(victim), "Bot kennt Respawn-Zeit der Ruestung (20 s: nein, 2 s: ja)")

	# Tastenbelegung: neue Taste ersetzt die alte (danach Original wiederherstellen)
	var jump_events: Array = InputMap.action_get_events("jump")
	var q_key := InputEventKey.new()
	q_key.physical_keycode = KEY_Q
	gm.set_binding(&"jump", q_key)
	check(InputMap.action_get_events("jump").size() == 1 and gm.binding_text(&"jump") == "Q", "Tastenbelegung: Springen auf Q")
	var fire_click := InputEventMouseButton.new()
	fire_click.button_index = MOUSE_BUTTON_LEFT
	check(not gm.set_binding(&"jump", fire_click) and gm.binding_text(&"jump") == "Q", "Tastenbelegung: schon belegte Taste (Schiessen) wird abgelehnt")
	InputMap.action_erase_events("jump")
	for ev in jump_events:
		InputMap.action_add_event("jump", ev)

	# Grafik-Preset "Niedrig": geringere Aufloesung mit FSR, ohne SSAO, Nebel und Schatten
	var orig_preset: int = gm.graphics_preset
	gm.graphics_preset = 0
	gm.apply_graphics(current_scene)
	var env: Environment = current_scene.find_children("*", "WorldEnvironment", true, false)[0].environment
	check(is_equal_approx(root.scaling_3d_scale, 0.67) and not env.ssao_enabled and not env.volumetric_fog_enabled, "Grafik-Preset Niedrig angewendet")
	gm.graphics_preset = 3
	gm.apply_graphics(current_scene)
	check(env.sdfgi_enabled and root.msaa_3d == Viewport.MSAA_4X, "Grafik-Preset Ultra: SDFGI und MSAA")
	gm.graphics_preset = orig_preset
	gm.apply_graphics(current_scene)

	# Einstellungen (echte Werte wiederherstellen, damit der Test sie nicht ueberschreibt)
	gm.bot_count = orig_bot_count
	Oil.level = orig_gore
	gm.bot_skill = orig_bot_skill
	gm.frag_limit = orig_frag_limit
	gm.time_limit_minutes = orig_time_limit
	gm.save_settings()
	check(FileAccess.file_exists("user://settings.cfg"), "Einstellungen gespeichert")

	# Sound-Daten signed: Stille nahe 0
	var snd: AudioStream = SoundGenerator.create_hitsound()
	check(snd == SoundGenerator.create_hitsound(), "Sound-Cache liefert dieselbe Instanz")
	var impact: AudioStream = SoundGenerator.create_impact_sound()
	# Eigene Sounds (custom/) vor Kenney-OGG: Einschlag hat in beiden 4 Varianten, also auf den Ordner pruefen
	var first_impact: AudioStream = impact.get_stream(0) if impact is AudioStreamRandomizer else null
	check(impact is AudioStreamRandomizer and impact.streams_count == 4 and first_impact and first_impact.resource_path.contains("/custom/"),
		"Eigene Sounds: Einschlag aus custom/ mit 4 Varianten")
	check(SoundGenerator.create_machinegun_sound().resource_path.contains("/custom/"), "Eigener MG-Sound aus custom/")
	check(SoundGenerator.create_glass_break_sound() != null, "Fehlender eigener Sound faellt zurueck (Glas)")
	# Matchende mit 16 Spielern: Panel samt Buttons passt in 720 px Hoehe
	var end_screen: Node = load("res://scenes/ui/match_end.tscn").instantiate()
	root.add_child(end_screen)
	var end_rows := []
	for i in 16:
		end_rows.append({"name": "Bot%d" % i, "frags": 0, "deaths": 0, "damage_dealt": 0, "is_player": i == 0})
	end_screen.show_results({"player_won": true, "winner": "Bot0", "reason": "Fraglimit", "rows": end_rows, "accuracy": 0.0,
		"player": {"frags": 0, "deaths": 0, "damage_dealt": 0, "damage_taken": 0, "best_spree": 0, "weapon_kills": {}}})
	var end_height: float = end_screen.get_node("Center/Panel").get_combined_minimum_size().y
	check(end_height <= 720.0, "Matchende mit 16 Spielern passt in 720 px (%d)" % end_height)
	end_screen.free()
	# Waffenmodell (Quaternius): Laufspitze kurz vor dem Muzzle, Akzent leuchtet in der Waffenfarbe
	var gun: Node3D = load("res://scenes/weapons/railgun.tscn").instantiate()
	gun.set_script(null)
	current_scene.add_child(gun)
	var gun_model: WeaponModel = gun.get_node("Model")
	var tip_z: float = (gun_model.transform * gun_model._bounds(gun_model.get_node("Mesh"))).position.z
	var glowing := gun_model.find_children("*", "MeshInstance3D", true, false).any(func(m): return range(m.mesh.get_surface_count()).any(
		func(i): return m.get_surface_override_material(i) is StandardMaterial3D and m.get_surface_override_material(i).emission_enabled))
	check(absf(tip_z - gun.get_node("Muzzle").position.z) < 0.05 and glowing, "Waffenmodell: Lauf am Muzzle (%.2f), Akzent leuchtet" % tip_z)
	gun.queue_free()
	var first_blood: AudioStream = SoundGenerator.load_announcer("first_blood")
	check(SoundGenerator.load_announcer("fight") is AudioStreamMP3 and first_blood is AudioStreamRandomizer and first_blood.streams_count == 2,
		"Eigene Ansager: MP3, First Blood mit 2 Varianten")

	# Viewmodel-Editor: Werte pro Waffe (Pfeil verschiebt nur die aktuelle Waffe), Arme an der Waffe
	var tuner = player.get_node("ViewmodelTuner")
	var press := func(keys: Array):
		for k in keys:
			var ev := InputEventKey.new()
			ev.keycode = k
			ev.pressed = true
			tuner._input(ev)
	var saved: Dictionary = tuner.settings.duplicate(true)
	var cur_id: StringName = player.weapon_manager.get_current_weapon().weapon_id
	var other_id: StringName = &"railgun" if cur_id != &"railgun" else &"shotgun"
	var pos_before: Vector3 = tuner.current().pos
	press.call([KEY_F4, KEY_RIGHT])
	var moved: Vector3 = player.weapon_manager.default_pos - pos_before
	check(tuner._active and moved.is_equal_approx(Vector3(0.01, 0, 0)), "Viewmodel-Editor: Pfeil verschiebt die Waffe (%s)" % moved)
	player.weapon_manager.give_weapon(other_id, 10)
	player.weapon_manager.switch_to_weapon_id(other_id)
	check(player.weapon_manager.default_pos.is_equal_approx(tuner.settings[other_id].pos) and not tuner.settings[other_id].pos.is_equal_approx(tuner.settings[cur_id].pos),
		"Viewmodel-Editor: jede Waffe hat eigene Werte")
	# Ego-Arme: rechte Handflaeche am Griff der Waffe (seitlich daneben), H blendet sie fuer diese Waffe aus
	# Mit Grundwerten messen (die gespeicherten Werte stellt tuner.settings = saved unten wieder her)
	tuner.current().merge({"arms_offset": Vector3.ZERO, "arms_rot": Vector3.ZERO, "arms_scale": 1.0}, true)
	await create_timer(0.3).timeout  # Waffenwechsel abwarten
	var hands = tuner.hands
	var skel: Skeleton3D = hands.find_children("*", "Skeleton3D", true, false)[0]
	var palm: Vector3 = skel.global_transform * skel.get_bone_global_pose(skel.find_bone("R_palm_039")).origin
	var weapon: Node3D = player.weapon_manager.get_current_weapon()
	var grip: Vector3 = player.weapon_manager.global_transform * (weapon.transform * weapon.get_node("Model").grip_point())
	check(hands.visible and palm.distance_to(grip) < 0.3, "Ego-Arme greifen die Waffe (Abstand %.2f)" % palm.distance_to(grip))
	var arm_mesh: MeshInstance3D = hands.find_children("*", "MeshInstance3D", true, false)[0]
	check(arm_mesh.get_surface_override_material(0).albedo_color == hands.COLORS[gm.arms_color] and skel.find_children("*", "TwoBoneIK3D", true, false).size() == 1,
		"Ego-Arme: Farbe aus den Einstellungen, linke Hand per IK")
	var orig_arms_color: int = gm.arms_color
	gm.arms_color = (orig_arms_color + 1) % hands.COLORS.size()
	await process_frame
	await process_frame
	check(arm_mesh.get_surface_override_material(0).albedo_color == hands.COLORS[gm.arms_color], "Ego-Arme: neue Armfarbe gilt sofort")
	gm.arms_color = orig_arms_color
	press.call([KEY_H])
	await process_frame
	await process_frame
	check(not hands.visible, "Viewmodel-Editor: H blendet die Arme aus")
	tuner.settings = saved
	tuner.set_active(false)
	player.weapon_manager.switch_to_weapon_id(cur_id)

	var hud = player.hud
	# Fallschaden: 9 m nichts, 15 m 5, 25 m 15
	var g: float = player.movement.gravity
	var falls: Array = [9.0, 15.0, 25.0].map(func(h): return player.movement.fall_damage_for(-sqrt(2.0 * g * h)))
	check(falls == [0.0, 5.0, 15.0], "Fallschaden nach Hoehe (%s)" % [falls])

	# Trefferrichtung: Markierung am Fadenkreuz; Bot-Spruch erscheint im Chat
	var markers_before: int = hud.find_children("*", "Polygon2D", false, false).size()
	player.take_damage(DamageInfo.create(1.0, bots[1], player.global_position, Vector3.ZERO, "Test"))
	check(hud.find_children("*", "Polygon2D", false, false).size() == markers_before + 1, "Trefferrichtung wird angezeigt")
	gm.bot_chat.emit("Vex", "Test", Color.RED)
	check(hud.chat_box.get_child_count() >= 1 and "Vex" in hud.chat_box.get_child(hud.chat_box.get_child_count() - 1).text, "Bot-Spruch im Chat")

	# HUD-Layout: Hauptelemente ueberlappen sich nicht und liegen im Bild (1280x720 und 1152x648)
	hud.quad_label.visible = true
	var hud_ok := true
	# 16:9, 4:3 und 21:9 (die Oberflaeche skaliert mit, breitere/hoehere Formate bekommen mehr Platz)
	for screen in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 768), Vector2i(2560, 1080)]:
		root.size = screen
		await process_frame
		await process_frame
		var visible_rect: Rect2 = hud.get_viewport().get_visible_rect()
		var parts: Array = ["Vitals", "AmmoBox", "QuadLabel", "ControlHints", "KillFeed", "TimerLabel", "FragsLabel"].map(func(n): return hud.get_node(n).get_global_rect())
		for i in parts.size():
			hud_ok = hud_ok and visible_rect.encloses(parts[i])
			for j in range(i + 1, parts.size()):
				hud_ok = hud_ok and not parts[i].intersects(parts[j])
	check(hud_ok, "HUD-Elemente ueberlappen nicht")
	hud.quad_label.visible = false
	root.size = Vector2i(1280, 720)

	# Pools: Funken bleiben bei Dauerfeuer begrenzt, abgelaufene Leuchtspuren werden wiederverwendet
	var count_sparks := func() -> int: return current_scene.find_children("*", "HitSpark", false, false).size()
	var sparks_before: int = count_sparks.call()
	for i in 80:
		HitSpark.spawn(current_scene, Vector3(i * 0.1, 0.0, 40.0), Vector3.UP)
	check(count_sparks.call() <= HitSpark.MAX_SPARKS, "Funken-Pool begrenzt (%d -> %d)" % [sparks_before, count_sparks.call()])
	await wait(0.5)
	var count_tracers := func() -> int: return current_scene.find_children("*", "Tracer", false, false).size()
	var tracers_before: int = count_tracers.call()
	for i in 5:
		Tracer.spawn(current_scene, Vector3(0, 2, 0), Vector3(0, 2, -10), Color.WHITE)
		await wait(0.2)
	check(count_tracers.call() <= tracers_before + 1, "Leuchtspuren werden wiederverwendet (%d -> %d)" % [tracers_before, count_tracers.call()])

	# Zerstoerbare Objekte: Kiste zerplatzt, Glas haelt Schuesse auf und zerspringt
	var crate = load("res://scenes/props/physics_crate.tscn").instantiate()
	current_scene.add_child(crate)
	crate.freeze = true
	crate.global_position = Vector3(0, 60, 0)
	crate.take_damage(DamageInfo.create(100.0, null, crate.global_position, Vector3.ZERO, "Test"))
	await process_frame
	check(not is_instance_valid(crate) and current_scene.find_children("*", "VoxelBurst", false, false).size() > 0, "Kiste zerplatzt in Wuerfel")
	var glass = load("res://scripts/props/glass_pane.gd").new()
	current_scene.add_child(glass)
	glass.global_position = Vector3(0, 60, 5)
	await physics_frame
	var space: PhysicsDirectSpaceState3D = current_scene.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(0, 60, 8), Vector3(0, 60, 2), 1 | 16)
	check(space.intersect_ray(ray).get("collider") == glass, "Glas haelt Schuesse auf")
	glass.take_damage(DamageInfo.create(30.0, null, glass.global_position, Vector3(0, 0, -1), "Test"))
	await physics_frame
	await physics_frame
	check(space.intersect_ray(ray).is_empty(), "Glas zerspringt, der Weg ist frei")

	# Einschussloecher: bleiben stehen, hoechstens so viele wie die Grafikstufe erlaubt
	var hole_script = load("res://scripts/effects/bullet_hole.gd")
	for i in 400:
		hole_script.spawn(current_scene, Vector3(i * 0.05, 60, 12), Vector3.UP)
	var holes: int = current_scene.find_children("*", "BulletHole", false, false).size()
	check(holes == hole_script.pool_size, "Einschussloecher begrenzt (%d)" % holes)

	# Hall: Busse angelegt, Testarena hat eine Raum-Zone, 3D-Sounds sehen die Zonen
	check(AudioServer.get_bus_index("Hall Raum") >= 0 and AudioServer.get_bus_index("Hall Halle") >= 0, "Hall-Busse angelegt")
	check(current_scene.find_children("*", "ReverbZone", false, false).size() == 1, "Testarena hat eine Hall-Zone")
	var probe := AudioStreamPlayer3D.new()
	current_scene.add_child(probe)
	check(probe.area_mask & (1 << 6) != 0 and probe.bus == &"SFX", "3D-Sounds hallen in den Zonen")
	probe.queue_free()

	# Hauptmenue: CTF zeigt das Capture-Limit, "Beliebig" uebernimmt den Wert aus dem Zahlenfeld
	var old_mode: int = gm.game_mode
	var old_capture: int = gm.capture_limit
	var menu: Control = load("res://scenes/menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.game_mode_option.item_selected.emit(gm.Mode.CTF)
	check(menu.capture_box.visible and not menu.frag_box.visible, "Menue: CTF zeigt Capture-Limit statt Frag-Limit")
	check(menu.match_title.text == "CAPTURE THE FLAG", "Menue: Titel zeigt den Modus (%s)" % menu.match_title.text)
	menu.capture_limit_option.item_selected.emit(1)
	check(gm.capture_limit == 3 and not menu.capture_spin.visible, "Menue: Capture-Limit 3 gewaehlt")
	menu.capture_limit_option.item_selected.emit(gm.CAPTURE_LIMITS.size())
	menu.capture_spin.value = 7
	check(gm.capture_limit == 7 and menu.capture_spin.visible, "Menue: beliebiges Capture-Limit (%d)" % gm.capture_limit)
	var old_map: int = gm.selected_map
	var old_bots: int = gm.bot_count
	menu.map_option.item_selected.emit(3)  # Duck 17: 16 Spieler
	menu.bot_slider.value = 15
	check(menu.bot_slider.max_value == 15 and gm.bot_count == 15, "Menue: Duck 17 erlaubt 15 Bots")
	menu.map_option.item_selected.emit(0)  # Neon Foundry: 8 Spieler
	check(menu.bot_slider.max_value == 7 and gm.bot_count == 7, "Menue: kleine Map kuerzt auf 7 Bots (%d)" % gm.bot_count)
	gm.selected_map = old_map
	gm.bot_count = old_bots
	menu.queue_free()
	gm.game_mode = old_mode
	gm.capture_limit = old_capture

	print("FEHLER: ", fails)
	quit(1 if fails > 0 else 0)
