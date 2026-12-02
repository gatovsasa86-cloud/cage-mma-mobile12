extends Node3D

# Конфиг бойца игрока
var fighter_name = "БОЕЦ #1"
var height_cm = 180
var weight_kg = 84
var style_id = "STRIKER" # STRIKER, GRAPPLER, BRAWLER
var face_preset = 0
var eye_preset = 0
var beard_preset = 0
var shorts_color = Color(0.12, 0.35, 0.85)
var glove_color = Color(0.15, 0.15, 0.18)

# Состояние боя
var in_fight = false
var p_hp = 100.0
var p_stamina = 100.0
var p_blocking = false
var p_action_cd = 0.0
var p_downed = false

var e_hp = 100.0
var e_stamina = 100.0
var e_blocking = false
var e_action_cd = 0.0
var e_ai_timer = 0.6
var e_downed = false

var player_rig: Node3D
var enemy_rig: Node3D
var camera: Camera3D

# Управление касаниями
var move_touch_id = -1
var move_start = Vector2.ZERO
var move_vec = Vector2.ZERO

# UI контейнеры
var creator_ui: Control
var fight_ui: Control
var status_label: Label
var p_hp_bar: ProgressBar
var p_stam_bar: ProgressBar
var e_hp_bar: ProgressBar
var e_stam_bar: ProgressBar
var log_label: Label

# Пресеты внешности и стилей
var face_shapes = ["Овальное", "Квадратное", "Атлетичное"]
var eye_colors = [Color(0.2, 0.45, 0.8), Color(0.35, 0.2, 0.1), Color(0.2, 0.65, 0.3)]
var beard_styles = ["Без бороды", "Щетина", "Полная борода"]
var styles_info = {
	"STRIKER": {"title": "Ударник (Striker)", "dmg_mult": 1.15, "spd_mult": 1.2, "hp_bonus": 0, "stam_cost": 11.0},
	"GRAPPLER": {"title": "Борец (Grappler)", "dmg_mult": 1.05, "spd_mult": 1.0, "hp_bonus": 15, "stam_cost": 13.0},
	"BRAWLER": {"title": "Рубака (Brawler)", "dmg_mult": 1.35, "spd_mult": 0.88, "hp_bonus": 25, "stam_cost": 16.0}
}

func _ready():
	setup_arena()
	build_creator_ui()
	build_fight_ui()
	fight_ui.visible = false

func setup_arena():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.12, 0.13, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.environment = e
	add_child(env)

	var light = DirectionalLight3D.new()
	light.position = Vector3(0, 10, 4)
	light.rotation_degrees = Vector3(-55, 15, 0)
	light.shadow_enabled = true
	add_child(light)

	# Пол октагона
	var mat_canvas = StandardMaterial3D.new()
	mat_canvas.albedo_color = Color(0.22, 0.24, 0.28)
	var floor_mi = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 6.5
	cyl.bottom_radius = 6.5
	cyl.height = 0.4
	cyl.material = mat_canvas
	floor_mi.mesh = cyl
	floor_mi.position.y = -0.2
	add_child(floor_mi)

	# Стойки клетки по кругу
	var post_mat = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.85, 0.18, 0.18)
	for i in range(8):
		var ang = i * TAU / 8.0
		var post = MeshInstance3D.new()
		var pm = CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.08
		pm.height = 2.6
		pm.material = post_mat
		post.mesh = pm
		post.position = Vector3(cos(ang) * 6.3, 1.3, sin(ang) * 6.3)
		add_child(post)

	camera = Camera3D.new()
	camera.position = Vector3(0, 3.2, 6.8)
	camera.look_at(Vector3(0, 1.1, 0), Vector3.UP)
	add_child(camera)

func build_fighter_mesh(is_player: bool) -> Node3D:
	var root = Node3D.new()
	var h_scale = clamp(height_cm / 180.0, 0.9, 1.16)
	var w_scale = clamp(weight_kg / 84.0, 0.85, 1.35)

	var skin_color = Color(0.82, 0.62, 0.48) if is_player else Color(0.72, 0.52, 0.39)
	if face_preset == 1:
		skin_color = skin_color.darkened(0.08)
	elif face_preset == 2:
		skin_color = skin_color.lightened(0.06)

	var skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = skin_color

	var shorts_mat = StandardMaterial3D.new()
	shorts_mat.albedo_color = shorts_color if is_player else Color(0.85, 0.2, 0.2)

	var glove_mat = StandardMaterial3D.new()
	glove_mat.albedo_color = glove_color if is_player else Color(0.75, 0.12, 0.12)

	# Торс
	var torso = MeshInstance3D.new()
	var tm = BoxMesh.new()
	tm.size = Vector3(0.55 * sqrt(w_scale), 0.72 * h_scale, 0.3 * sqrt(w_scale))
	tm.material = skin_mat
	torso.mesh = tm
	torso.position.y = 1.15 * h_scale
	root.add_child(torso)

	# Шорты
	var shorts = MeshInstance3D.new()
	var sm = BoxMesh.new()
	sm.size = Vector3(0.58 * sqrt(w_scale), 0.32 * h_scale, 0.33 * sqrt(w_scale))
	sm.material = shorts_mat
	shorts.mesh = sm
	shorts.position.y = 0.75 * h_scale
	root.add_child(shorts)

	# Ноги
	for side in [-1, 1]:
		var leg = MeshInstance3D.new()
		var lm = CylinderMesh.new()
		lm.top_radius = 0.11 * sqrt(w_scale)
		lm.bottom_radius = 0.08 * sqrt(w_scale)
		lm.height = 0.65 * h_scale
		lm.material = skin_mat
		leg.mesh = lm
		leg.position = Vector3(side * 0.16 * sqrt(w_scale), 0.325 * h_scale, 0)
		root.add_child(leg)

	# Голова + глаза + борода
	var head = MeshInstance3D.new()
	var hm = SphereMesh.new()
	var head_w = 0.22 if face_preset != 1 else 0.25
	hm.radius = head_w
	hm.height = 0.48 if face_preset == 0 else 0.44
	hm.material = skin_mat
	head.mesh = hm
	head.position.y = 1.72 * h_scale
	root.add_child(head)

	var eye_mat = StandardMaterial3D.new()
	eye_mat.albedo_color = eye_colors[eye_preset % eye_colors.size()]
	for side in [-1, 1]:
		var eye = MeshInstance3D.new()
		var em = BoxMesh.new()
		em.size = Vector3(0.05, 0.03, 0.03)
		em.material = eye_mat
		eye.mesh = em
		eye.position = Vector3(side * 0.07, 1.75 * h_scale, 0.19)
		root.add_child(eye)

	if beard_preset > 0:
		var beard = MeshInstance3D.new()
		var bm = BoxMesh.new()
		var b_height = 0.08 if beard_preset == 1 else 0.18
		bm.size = Vector3(0.24, b_height, 0.18)
		var b_mat = StandardMaterial3D.new()
		b_mat.albedo_color = Color(0.14, 0.1, 0.07)
		bm.material = b_mat
		beard.mesh = bm
		beard.position = Vector3(0, (1.63 - b_height * 0.3) * h_scale, 0.08)
		root.add_child(beard)

	# Перчатки
	for side in [-1, 1]:
		var glove = MeshInstance3D.new()
		var gm = SphereMesh.new()
		gm.radius = 0.12 * sqrt(w_scale)
		gm.material = glove_mat
		glove.mesh = gm
		glove.position = Vector3(side * 0.42 * sqrt(w_scale), 1.32 * h_scale, 0.22)
		root.add_child(glove)

	return root

func refresh_preview():
	if player_rig:
		player_rig.queue_free()
	if enemy_rig:
		enemy_rig.queue_free()

	player_rig = build_fighter_mesh(true)
	player_rig.position = Vector3(-1.3, 0, 0.5)
	player_rig.rotation_degrees.y = 90
	add_child(player_rig)

	enemy_rig = build_fighter_mesh(false)
	enemy_rig.position = Vector3(1.3, 0, -0.5)
	enemy_rig.rotation_degrees.y = -90
	add_child(enemy_rig)

	if status_label:
		var s = styles_info[style_id]
		status_label.text = "%s | %d см, %d кг | %s | Лицо: %s | Глаза #%d | Борода: %s" % [
			fighter_name, height_cm, weight_kg, s["title"],
			face_shapes[face_preset], eye_preset + 1, beard_styles[beard_preset]
		]

func build_creator_ui():
	creator_ui = Control.new()
	creator_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(creator_ui)

	var panel = Panel.new()
	panel.position = Vector2(20, 20)
	panel.size = Vector2(560, 680)
	creator_ui.add_child(panel)

	var title = Label.new()
	title.text = "СОЗДАНИЕ БОЙЦА (ММА)"
	title.position = Vector2(20, 15)
	title.add_theme_font_size_override("font_size", 26)
	panel.add_child(title)

	status_label = Label.new()
	status_label.position = Vector2(20, 55)
	status_label.size = Vector2(520, 60)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status_label)

	# Рост
	var btn_h_minus = Button.new()
	btn_h_minus.text = "Рост -5 см"
	btn_h_minus.position = Vector2(20, 130)
	btn_h_minus.size = Vector2(160, 55)
	btn_h_minus.pressed.connect(func():
		height_cm = clamp(height_cm - 5, 165, 205)
		refresh_preview()
	)
	panel.add_child(btn_h_minus)

	var btn_h_plus = Button.new()
	btn_h_plus.text = "Рост +5 см"
	btn_h_plus.position = Vector2(195, 130)
	btn_h_plus.size = Vector2(160, 55)
	btn_h_plus.pressed.connect(func():
		height_cm = clamp(height_cm + 5, 165, 205)
		refresh_preview()
	)
	panel.add_child(btn_h_plus)

	# Вес
	var btn_w_minus = Button.new()
	btn_w_minus.text = "Вес -5 кг"
	btn_w_minus.position = Vector2(20, 200)
	btn_w_minus.size = Vector2(160, 55)
	btn_w_minus.pressed.connect(func():
		weight_kg = clamp(weight_kg - 5, 60, 120)
		refresh_preview()
	)
	panel.add_child(btn_w_minus)

	var btn_w_plus = Button.new()
	btn_w_plus.text = "Вес +5 кг"
	btn_w_plus.position = Vector2(195, 200)
	btn_w_plus.size = Vector2(160, 55)
	btn_w_plus.pressed.connect(func():
		weight_kg = clamp(weight_kg + 5, 60, 120)
		refresh_preview()
	)
	panel.add_child(btn_w_plus)

	# Лицо, глаза, борода
	var btn_face = Button.new()
	btn_face.text = "Форма лица"
	btn_face.position = Vector2(20, 275)
	btn_face.size = Vector2(160, 55)
	btn_face.pressed.connect(func():
		face_preset = (face_preset + 1) % face_shapes.size()
		refresh_preview()
	)
	panel.add_child(btn_face)

	var btn_eyes = Button.new()
	btn_eyes.text = "Цвет глаз"
	btn_eyes.position = Vector2(195, 275)
	btn_eyes.size = Vector2(160, 55)
	btn_eyes.pressed.connect(func():
		eye_preset = (eye_preset + 1) % eye_colors.size()
		refresh_preview()
	)
	panel.add_child(btn_eyes)

	var btn_beard = Button.new()
	btn_beard.text = "Борода"
	btn_beard.position = Vector2(370, 275)
	btn_beard.size = Vector2(165, 55)
	btn_beard.pressed.connect(func():
		beard_preset = (beard_preset + 1) % beard_styles.size()
		refresh_preview()
	)
	panel.add_child(btn_beard)

	# Стили боя
	var btn_st_strike = Button.new()
	btn_st_strike.text = "Стиль: Ударник"
	btn_st_strike.position = Vector2(20, 355)
	btn_st_strike.size = Vector2(160, 60)
	btn_st_strike.pressed.connect(func():
		style_id = "STRIKER"
		refresh_preview()
	)
	panel.add_child(btn_st_strike)

	var btn_st_grap = Button.new()
	btn_st_grap.text = "Стиль: Борец"
	btn_st_grap.position = Vector2(195, 355)
	btn_st_grap.size = Vector2(160, 60)
	btn_st_grap.pressed.connect(func():
		style_id = "GRAPPLER"
		refresh_preview()
	)
	panel.add_child(btn_st_grap)

	var btn_st_brawl = Button.new()
	btn_st_brawl.text = "Стиль: Рубака"
	btn_st_brawl.position = Vector2(370, 355)
	btn_st_brawl.size = Vector2(165, 60)
	btn_st_brawl.pressed.connect(func():
		style_id = "BRAWLER"
		refresh_preview()
	)
	panel.add_child(btn_st_brawl)

	# Цвет шорт
	var btn_shorts = Button.new()
	btn_shorts.text = "Сменить цвет шорт"
	btn_shorts.position = Vector2(20, 435)
	btn_shorts.size = Vector2(240, 55)
	btn_shorts.pressed.connect(func():
		shorts_color = Color(randf_range(0.1, 0.9), randf_range(0.1, 0.9), randf_range(0.1, 0.9))
		refresh_preview()
	)
	panel.add_child(btn_shorts)

	# Кнопка запуска боя
	var btn_fight = Button.new()
	btn_fight.text = "ВЫЙТИ В ОКТАГОН"
	btn_fight.position = Vector2(20, 540)
	btn_fight.size = Vector2(515, 95)
	btn_fight.add_theme_font_size_override("font_size", 24)
	btn_fight.pressed.connect(start_fight)
	panel.add_child(btn_fight)

	refresh_preview()

func build_fight_ui():
	fight_ui = Control.new()
	fight_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fight_ui)

	p_hp_bar = ProgressBar.new()
	p_hp_bar.position = Vector2(30, 25)
	p_hp_bar.size = Vector2(420, 28)
	p_hp_bar.value = 100
	fight_ui.add_child(p_hp_bar)

	p_stam_bar = ProgressBar.new()
	p_stam_bar.position = Vector2(30, 60)
	p_stam_bar.size = Vector2(320, 18)
	p_stam_bar.value = 100
	fight_ui.add_child(p_stam_bar)

	e_hp_bar = ProgressBar.new()
	e_hp_bar.position = Vector2(830, 25)
	e_hp_bar.size = Vector2(420, 28)
	e_hp_bar.value = 100
	fight_ui.add_child(e_hp_bar)

	e_stam_bar = ProgressBar.new()
	e_stam_bar.position = Vector2(930, 60)
	e_stam_bar.size = Vector2(320, 18)
	e_stam_bar.value = 100
	fight_ui.add_child(e_stam_bar)

	log_label = Label.new()
	log_label.position = Vector2(400, 100)
	log_label.size = Vector2(480, 40)
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_label.add_theme_font_size_override("font_size", 22)
	fight_ui.add_child(log_label)

	# Кнопки ММА справа
	var btn_punch = Button.new()
	btn_punch.text = "УДАР РУКОЙ"
	btn_punch.position = Vector2(1040, 430)
	btn_punch.size = Vector2(200, 95)
	btn_punch.pressed.connect(func(): perform_attack("PUNCH"))
	fight_ui.add_child(btn_punch)

	var btn_kick = Button.new()
	btn_kick.text = "УДАР НОГОЙ"
	btn_kick.position = Vector2(1040, 540)
	btn_kick.size = Vector2(200, 95)
	btn_kick.pressed.connect(func(): perform_attack("KICK"))
	fight_ui.add_child(btn_kick)

	var btn_takedown = Button.new()
	btn_takedown.text = "ТЕЙКДАУН / КЛИНЧ"
	btn_takedown.position = Vector2(820, 540)
	btn_takedown.size = Vector2(200, 95)
	btn_takedown.pressed.connect(func(): perform_attack("TAKEDOWN"))
	fight_ui.add_child(btn_takedown)

	var btn_block = Button.new()
	btn_block.text = "БЛОК"
	btn_block.position = Vector2(820, 430)
	btn_block.size = Vector2(200, 95)
	btn_block.button_down.connect(func(): p_blocking = true)
	btn_block.button_up.connect(func(): p_blocking = false)
	fight_ui.add_child(btn_block)

	var btn_back = Button.new()
	btn_back.text = "В КОНСТРУКТОР"
	btn_back.position = Vector2(560, 20)
	btn_back.size = Vector2(160, 45)
	btn_back.pressed.connect(func():
		in_fight = false
		fight_ui.visible = false
		creator_ui.visible = true
		refresh_preview()
	)
	fight_ui.add_child(btn_back)

func start_fight():
	var s = styles_info[style_id]
	p_hp = 100.0 + s["hp_bonus"]
	p_hp_bar.max_value = p_hp
	p_hp_bar.value = p_hp
	p_stamina = 100.0
	p_downed = false

	e_hp = 110.0
	e_hp_bar.max_value = e_hp
	e_hp_bar.value = e_hp
	e_stamina = 100.0
	e_downed = false

	player_rig.position = Vector3(-2.2, 0, 0)
	enemy_rig.position = Vector3(2.2, 0, 0)

	creator_ui.visible = false
	fight_ui.visible = true
	in_fight = true
	log_label.text = "БОЙ НАЧАЛСЯ!"

func _input(event):
	if not in_fight:
		return
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < 550 and move_touch_id == -1:
			move_touch_id = event.index
			move_start = event.position
		elif not event.pressed and event.index == move_touch_id:
			move_touch_id = -1
			move_vec = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == move_touch_id:
		var d = event.position - move_start
		move_vec = d.limit_length(75.0) / 75.0

func _process(delta):
	if not in_fight:
		return

	if p_action_cd > 0:
		p_action_cd -= delta
	if e_action_cd > 0:
		e_action_cd -= delta

	p_stamina = clamp(p_stamina + (6.0 if p_blocking else 12.0) * delta, 0, 100)
	e_stamina = clamp(e_stamina + 11.0 * delta, 0, 100)

	# Движение игрока внутри круга клетки
	var s = styles_info[style_id]
	var move_spd = 4.2 * s["spd_mult"] * (0.55 if p_blocking else 1.0)
	var next_p = player_rig.position + Vector3(move_vec.x, 0, move_vec.y) * move_spd * delta
	if Vector2(next_p.x, next_p.z).length() < 5.6:
		player_rig.position = next_p

	# Поворот друг на друга
	player_rig.look_at(Vector3(enemy_rig.position.x, player_rig.position.y, enemy_rig.position.z), Vector3.UP)
	enemy_rig.look_at(Vector3(player_rig.position.x, enemy_rig.position.y, player_rig.position.z), Vector3.UP)

	update_enemy_ai(delta)

	p_hp_bar.value = p_hp
	p_stam_bar.value = p_stamina
	e_hp_bar.value = e_hp
	e_stam_bar.value = e_stamina

func perform_attack(kind: String):
	if p_action_cd > 0 or p_downed:
		return
	var s = styles_info[style_id]
	var cost = s["stam_cost"]
	if kind == "KICK":
		cost += 5.0
	elif kind == "TAKEDOWN":
		cost += 8.0

	if p_stamina < cost:
		log_label.text = "Мало выносливости!"
		return

	p_stamina -= cost
	p_action_cd = 0.42 / s["spd_mult"]

	var dist = player_rig.position.distance_to(enemy_rig.position)
	var reach = 2.2 if kind == "KICK" else 1.75

	# Рывок вперед при атаке
	if dist > 1.1:
		var dir = (enemy_rig.position - player_rig.position).normalized()
		player_rig.position += Vector3(dir.x, 0, dir.z) * 0.45

	if dist <= reach:
		var base_dmg = 9.0 if kind == "PUNCH" else (14.0 if kind == "KICK" else 11.0)
		if kind == "TAKEDOWN" and style_id == "GRAPPLER":
			base_dmg += 7.0
		var weight_factor = clamp(weight_kg / 84.0, 0.8, 1.35)
		var dmg = base_dmg * s["dmg_mult"] * weight_factor
		if e_blocking:
			dmg *= 0.3

		e_hp = max(0.0, e_hp - dmg)
		log_label.text = "%s: -%.1f HP" % [kind, dmg]

		if e_hp <= 0 and not e_downed:
			e_downed = true
			enemy_rig.rotation_degrees.x = -80
			log_label.text = "НОКАУТ! Ты победил!"

func update_enemy_ai(delta):
	if e_downed or p_downed:
		return

	e_ai_timer -= delta
	var dist = enemy_rig.position.distance_to(player_rig.position)

	if dist > 1.65:
		var dir = (player_rig.position - enemy_rig.position).normalized()
		enemy_rig.position += Vector3(dir.x, 0, dir.z) * 3.5 * delta

	if e_ai_timer <= 0:
		e_ai_timer = randf_range(0.65, 1.25)
		if dist <= 2.1 and e_stamina >= 12.0:
			e_stamina -= 12.0
			var dmg = randf_range(7.0, 13.0)
			if p_blocking:
				dmg *= 0.25
				log_label.text = "Блок! Поглотил удар"
			else:
				p_hp = max(0.0, p_hp - dmg)
				log_label.text = "Соперник попал: -%.1f HP" % dmg
				if p_hp <= 0 and not p_downed:
					p_downed = true
					player_rig.rotation_degrees.x = -80
					log_label.text = "Тебя отправили в нокаут!"
