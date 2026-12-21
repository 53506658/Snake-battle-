extends Node3D

const WORLD_SIZE := 180.0
const FOOD_LIMIT := 90
const BOT_COUNT := 7
const SEGMENT_SPACING := 0.72
const PLAYER_SPEED := 8.0
const FLAME_RANGE := 8.0

var rng := RandomNumberGenerator.new()
var player: Node3D
var player_segments: Array[MeshInstance3D] = []
var player_path: Array[Vector3] = []
var foods: Array[Node3D] = []
var enemies: Array[Dictionary] = []
var direction := Vector3.FORWARD
var desired_direction := Vector3.FORWARD
var flame_active := false
var roasted_count := 0
var score := 0
var hud_label: Label
var fire_button: Button
var joystick_touch := -1
var joystick_origin := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var camera: Camera3D
var arena_material: StandardMaterial3D
var selected_skin_color := Color(0.55, 0.16, 0.9)
var selected_background_id := "forest"
var battle_sound_enabled := true
var music_player: AudioStreamPlayer
var flame_visual: MeshInstance3D
var joystick_base: Panel
var joystick_knob: Panel
var extra_lives := 0
var lives := 1
var game_over := false

func _ready() -> void:
    rng.randomize()
    _read_launch_options()
    if get_tree().root.has_meta("battle_extra_lives_remaining"):
        extra_lives = maxi(0, int(get_tree().root.get_meta("battle_extra_lives_remaining")))
    else:
        get_tree().root.set_meta("battle_extra_lives_remaining", extra_lives)
    lives = 1 + extra_lives
    _build_world()
    _build_player()
    _build_enemies()
    _build_food()
    _build_hud()
    _start_battle_music()
    _update_hud()

func _build_world() -> void:
    var floor := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(WORLD_SIZE, WORLD_SIZE)
    floor.mesh = plane
    arena_material = StandardMaterial3D.new()
    arena_material.albedo_color = Color.WHITE
    arena_material.roughness = 0.95
    var background_texture := load(_background_file_for_id(selected_background_id)) as Texture2D
    if background_texture:
        arena_material.albedo_texture = background_texture
    floor.material_override = arena_material
    floor.position.y = -0.15
    add_child(floor)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-58.0, -28.0, 0.0)
    sun.light_energy = 1.35
    add_child(sun)

    var world_env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.025, 0.045, 0.09)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.52, 0.62, 0.82)
    environment.ambient_light_energy = 0.8
    world_env.environment = environment
    add_child(world_env)

    camera = Camera3D.new()
    camera.position = Vector3(0, 25, 12)
    camera.rotation_degrees = Vector3(-64, 0, 0)
    camera.current = true
    add_child(camera)

func _make_sphere(radius: float, color: Color) -> MeshInstance3D:
    var mesh_instance := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = radius
    sphere.height = radius * 2.0
    sphere.radial_segments = 12
    sphere.rings = 8
    mesh_instance.mesh = sphere
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.62
    material.metallic = 0.03
    mesh_instance.material_override = material
    return mesh_instance

func _build_player() -> void:
    player = Node3D.new()
    player.name = "PlayerDragon"
    add_child(player)
    player.position = Vector3.ZERO

    var dragon_scene := load("res://assets/dragons/snake_dragon.glb") as PackedScene
    if dragon_scene:
        var imported_dragon := dragon_scene.instantiate()
        var head_pivot := Node3D.new()
        head_pivot.position.y = -0.45
        player.add_child(head_pivot)
        var head_parts := [
            "Dragon_Head", "Dragon_Snout", "Dragon_Mouth",
            "Left_Eye", "Right_Eye", "Left_Pupil", "Right_Pupil",
            "Left_Horn", "Right_Horn", "Left_Nostril", "Right_Nostril"
        ]
        for part_name in head_parts:
            var part := imported_dragon.get_node_or_null(part_name)
            if part:
                imported_dragon.remove_child(part)
                head_pivot.add_child(part)
                if part_name == "Dragon_Head" or part_name == "Dragon_Snout":
                    var skin_material := StandardMaterial3D.new()
                    skin_material.albedo_color = selected_skin_color
                    skin_material.roughness = 0.68
                    part.material_override = skin_material
        imported_dragon.queue_free()
    else:
        var fallback_head := _make_sphere(0.72, selected_skin_color)
        fallback_head.scale = Vector3(1.25, 0.9, 1.35)
        player.add_child(fallback_head)

    flame_visual = _make_sphere(0.1, Color(1.0, 0.25, 0.025))
    flame_visual.scale = Vector3(0.55, 0.45, 3.2)
    flame_visual.position = Vector3(0, 0.1, -3.2)
    flame_visual.visible = false
    var flame_material := StandardMaterial3D.new()
    flame_material.albedo_color = Color(1.0, 0.23, 0.015, 0.72)
    flame_material.emission_enabled = true
    flame_material.emission = Color(1.0, 0.12, 0.01)
    flame_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    flame_visual.material_override = flame_material
    player.add_child(flame_visual)

    for i in range(10):
        _add_player_segment()

    player_path.clear()
    for i in range(180):
        player_path.append(Vector3(0, 0.48, float(i) * 0.12))

func _add_player_segment() -> void:
    var index := player_segments.size()
    var radius := maxf(0.30, 0.48 - float(index) * 0.004)
    var color := selected_skin_color.lightened(0.10) if index % 2 == 0 else selected_skin_color.darkened(0.10)
    var segment := _make_sphere(radius, color)
    segment.name = "BodySegment_%03d" % index
    add_child(segment)
    player_segments.append(segment)

func _build_enemies() -> void:
    for i in range(BOT_COUNT):
        var root := Node3D.new()
        add_child(root)
        root.position = _random_world_position()
        var color := Color.from_hsv(float(i) / float(BOT_COUNT), 0.78, 0.95)
        var head := _make_sphere(0.62, color)
        head.position.y = 0.48
        head.scale = Vector3(1.2, 0.9, 1.25)
        root.add_child(head)
        var segments: Array[MeshInstance3D] = []
        for j in range(5 + i % 4):
            var part := _make_sphere(0.38, color.darkened(float(j) * 0.025))
            add_child(part)
            segments.append(part)
        enemies.append({
            "root": root,
            "segments": segments,
            "path": [root.position + Vector3(0, 0.48, 0)],
            "direction": Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(),
            "roasted": false,
            "size": segments.size()
        })

func _build_food() -> void:
    for i in range(FOOD_LIMIT):
        _spawn_food()

func _spawn_food() -> void:
    var color := Color.from_hsv(rng.randf(), 0.78, 1.0)
    var food := _make_sphere(rng.randf_range(0.13, 0.22), color)
    food.position = _random_world_position()
    add_child(food)
    foods.append(food)

func _random_world_position() -> Vector3:
    return Vector3(
        rng.randf_range(-WORLD_SIZE * 0.46, WORLD_SIZE * 0.46),
        0.18,
        rng.randf_range(-WORLD_SIZE * 0.46, WORLD_SIZE * 0.46)
    )

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := Control.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(panel)

    hud_label = Label.new()
    hud_label.position = Vector2(22, 52)
    hud_label.add_theme_font_size_override("font_size", 23)
    hud_label.add_theme_color_override("font_color", Color.WHITE)
    panel.add_child(hud_label)

    joystick_base = Panel.new()
    joystick_base.anchor_left = 0.0
    joystick_base.anchor_right = 0.0
    joystick_base.anchor_top = 1.0
    joystick_base.anchor_bottom = 1.0
    joystick_base.offset_left = 24
    joystick_base.offset_right = 144
    joystick_base.offset_top = -152
    joystick_base.offset_bottom = -32
    var base_style := StyleBoxFlat.new()
    base_style.bg_color = Color(0.03, 0.05, 0.08, 0.42)
    base_style.border_color = Color(1, 1, 1, 0.42)
    base_style.set_border_width_all(2)
    base_style.set_corner_radius_all(60)
    joystick_base.add_theme_stylebox_override("panel", base_style)
    panel.add_child(joystick_base)

    joystick_knob = Panel.new()
    joystick_knob.position = Vector2(38, 38)
    joystick_knob.size = Vector2(44, 44)
    var knob_style := StyleBoxFlat.new()
    knob_style.bg_color = Color(0.9, 0.94, 1.0, 0.82)
    knob_style.set_corner_radius_all(24)
    joystick_knob.add_theme_stylebox_override("panel", knob_style)
    joystick_base.add_child(joystick_knob)

    var move_hint := Label.new()
    move_hint.text = "MOVE"
    move_hint.anchor_left = 0.0
    move_hint.anchor_right = 0.0
    move_hint.anchor_top = 1.0
    move_hint.anchor_bottom = 1.0
    move_hint.offset_left = 44
    move_hint.offset_right = 124
    move_hint.offset_top = -28
    move_hint.offset_bottom = -6
    move_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    move_hint.add_theme_font_size_override("font_size", 13)
    move_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
    panel.add_child(move_hint)

    fire_button = Button.new()
    fire_button.text = "🔥"
    fire_button.add_theme_font_size_override("font_size", 31)
    fire_button.custom_minimum_size = Vector2(86, 86)
    fire_button.anchor_left = 1.0
    fire_button.anchor_right = 1.0
    fire_button.anchor_top = 1.0
    fire_button.anchor_bottom = 1.0
    fire_button.offset_left = -116
    fire_button.offset_right = -24
    fire_button.offset_top = -184
    fire_button.offset_bottom = -92
    panel.add_child(fire_button)
    fire_button.button_down.connect(func(): flame_active = true)
    fire_button.button_up.connect(func(): flame_active = false)

    var flame_hint := Label.new()
    flame_hint.text = "FLAME"
    flame_hint.anchor_left = 1.0
    flame_hint.anchor_right = 1.0
    flame_hint.anchor_top = 1.0
    flame_hint.anchor_bottom = 1.0
    flame_hint.offset_left = -116
    flame_hint.offset_right = -24
    flame_hint.offset_top = -88
    flame_hint.offset_bottom = -58
    flame_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    flame_hint.add_theme_font_size_override("font_size", 14)
    flame_hint.add_theme_color_override("font_color", Color(1.0, 0.68, 0.25))
    panel.add_child(flame_hint)

func _input(event: InputEvent) -> void:
    var viewport_size := get_viewport().get_visible_rect().size
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < viewport_size.x * 0.48 and event.position.y > viewport_size.y * 0.48:
            joystick_touch = event.index
            joystick_origin = event.position
            joystick_vector = Vector2.ZERO
        elif not event.pressed and event.index == joystick_touch:
            joystick_touch = -1
            joystick_vector = Vector2.ZERO
            if joystick_knob:
                joystick_knob.position = Vector2(38, 38)
    elif event is InputEventScreenDrag and event.index == joystick_touch:
        var delta: Vector2 = event.position - joystick_origin
        joystick_vector = delta.limit_length(90.0) / 90.0
        if joystick_knob:
            joystick_knob.position = Vector2(38, 38) + joystick_vector * 34.0
    elif event is InputEventKey and event.pressed:
        if event.keycode == KEY_SPACE:
            flame_active = true
    elif event is InputEventKey and not event.pressed and event.keycode == KEY_SPACE:
        flame_active = false

func _process(delta: float) -> void:
    if player == null or game_over:
        return
    _update_player(delta)
    _update_enemies(delta)
    _check_food()
    _check_enemy_combat()
    _update_camera(delta)
    _update_hud()

func _update_player(delta: float) -> void:
    var keyboard := Vector2(
        Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
        Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    )
    var input_vector := joystick_vector if joystick_vector.length() > 0.08 else keyboard
    if input_vector.length() > 0.08:
        desired_direction = Vector3(input_vector.x, 0, input_vector.y).normalized()
    direction = direction.lerp(desired_direction, minf(1.0, delta * 5.0)).normalized()
    player.position += direction * PLAYER_SPEED * delta
    player.position.x = clampf(player.position.x, -WORLD_SIZE * 0.48, WORLD_SIZE * 0.48)
    player.position.z = clampf(player.position.z, -WORLD_SIZE * 0.48, WORLD_SIZE * 0.48)
    player.look_at(player.position + direction, Vector3.UP)

    player_path.push_front(Vector3(player.position.x, 0.48, player.position.z))
    var needed := (player_segments.size() + 8) * 5
    while player_path.size() > needed:
        player_path.pop_back()
    for i in range(player_segments.size()):
        var path_index := mini((i + 1) * 5, player_path.size() - 1)
        var target: Vector3 = player_path[path_index]
        player_segments[i].position = player_segments[i].position.lerp(target, minf(1.0, delta * 14.0))
        var scale_factor := 1.0 - minf(0.24, float(i) * 0.008)
        player_segments[i].scale = Vector3.ONE * scale_factor

    if flame_visual:
        flame_visual.visible = flame_active
    if flame_active:
        _fire_flame()

func _update_enemies(delta: float) -> void:
    for enemy in enemies:
        var root: Node3D = enemy["root"]
        var bot_direction: Vector3 = enemy["direction"]
        if root.position.distance_to(player.position) < 14.0:
            bot_direction = (root.position - player.position).normalized()
        elif rng.randf() < 0.012:
            bot_direction = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
        enemy["direction"] = bot_direction
        root.position += bot_direction * (4.0 if enemy["roasted"] else 5.4) * delta
        root.position.x = clampf(root.position.x, -WORLD_SIZE * 0.47, WORLD_SIZE * 0.47)
        root.position.z = clampf(root.position.z, -WORLD_SIZE * 0.47, WORLD_SIZE * 0.47)
        root.look_at(root.position + bot_direction, Vector3.UP)
        var path: Array = enemy["path"]
        path.push_front(Vector3(root.position.x, 0.48, root.position.z))
        if path.size() > (enemy["segments"].size() + 5) * 5:
            path.pop_back()
        enemy["path"] = path
        var parts: Array = enemy["segments"]
        for i in range(parts.size()):
            var pindex := mini((i + 1) * 5, path.size() - 1)
            parts[i].position = parts[i].position.lerp(path[pindex], minf(1.0, delta * 12.0))

func _check_food() -> void:
    for i in range(foods.size() - 1, -1, -1):
        var food := foods[i]
        if player.position.distance_to(food.position) < 1.15:
            food.queue_free()
            foods.remove_at(i)
            _add_player_segment()
            score += 1
            _spawn_food()

func _fire_flame() -> void:
    for enemy in enemies:
        if enemy["roasted"]:
            continue
        var root: Node3D = enemy["root"]
        var to_enemy := root.position - player.position
        var forward := Vector3(direction.x, 0, direction.z)
        if to_enemy.length() <= FLAME_RANGE and forward.dot(to_enemy.normalized()) > 0.62:
            enemy["roasted"] = true
            for part in enemy["segments"]:
                var material := StandardMaterial3D.new()
                material.albedo_color = Color(0.28, 0.12, 0.08)
                material.emission_enabled = true
                material.emission = Color(1.0, 0.18, 0.025)
                part.material_override = material

func _check_enemy_combat() -> void:
    for i in range(enemies.size() - 1, -1, -1):
        var enemy = enemies[i]
        var root: Node3D = enemy["root"]
        if player.position.distance_to(root.position) > 1.35:
            continue
        var enemy_size: int = enemy["size"]
        if player_segments.size() >= enemy_size:
            root.queue_free()
            for part in enemy["segments"]:
                part.queue_free()
            score += enemy_size * (7 if enemy["roasted"] else 5)
            for j in range(enemy_size):
                _add_player_segment()
            enemies.remove_at(i)
            _spawn_enemy()
        elif extra_lives > 0:
            extra_lives -= 1
            player.position = _random_world_position()
            player.position.y = 0.0
            player_path.clear()
            for j in range(120):
                player_path.append(Vector3(player.position.x, 0.48, player.position.z + float(j) * 0.12))
        elif lives > 1:
            lives -= 1
            extra_lives = maxi(0, lives - 1)
            get_tree().root.set_meta("battle_extra_lives_remaining", extra_lives)
            _respawn_player()
        else:
            lives = 0
            _show_game_over()

func _spawn_enemy() -> void:
    var root := Node3D.new()
    add_child(root)
    root.position = _random_world_position()
    var color := Color.from_hsv(rng.randf(), 0.78, 0.95)
    root.add_child(_make_sphere(0.62, color))
    var parts: Array[MeshInstance3D] = []
    var count := rng.randi_range(5, 14)
    for i in range(count):
        var part := _make_sphere(0.38, color.darkened(float(i) * 0.02))
        add_child(part)
        parts.append(part)
    enemies.append({
        "root": root,
        "segments": parts,
        "path": [root.position + Vector3(0, 0.48, 0)],
        "direction": Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(),
        "roasted": false,
        "size": count
    })


func _respawn_player() -> void:
    player.position = _random_world_position()
    player.position.y = 0.0
    player_path.clear()
    for j in range(120):
        player_path.append(Vector3(player.position.x, 0.48, player.position.z + float(j) * 0.12))

func _show_game_over() -> void:
    game_over = true
    flame_active = false
    var layer := CanvasLayer.new()
    add_child(layer)
    var shade := ColorRect.new()
    shade.color = Color(0.01, 0.015, 0.035, 0.82)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(shade)

    var panel := VBoxContainer.new()
    panel.anchor_left = 0.5
    panel.anchor_right = 0.5
    panel.anchor_top = 0.5
    panel.anchor_bottom = 0.5
    panel.offset_left = -150
    panel.offset_right = 150
    panel.offset_top = -110
    panel.offset_bottom = 110
    panel.add_theme_constant_override("separation", 18)
    layer.add_child(panel)

    var title := Label.new()
    title.text = "DRAGON DEFEATED"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 27)
    title.add_theme_color_override("font_color", Color(1.0, 0.58, 0.24))
    panel.add_child(title)

    var result := Label.new()
    result.text = "FINAL SCORE  %d" % score
    result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    result.add_theme_font_size_override("font_size", 20)
    result.add_theme_color_override("font_color", Color.WHITE)
    panel.add_child(result)

    var retry := Button.new()
    retry.text = "PLAY AGAIN"
    retry.custom_minimum_size = Vector2(0, 54)
    retry.pressed.connect(func(): get_tree().reload_current_scene())
    panel.add_child(retry)

func _update_camera(delta: float) -> void:
    var target := player.position + Vector3(0, 24, 11)
    camera.position = camera.position.lerp(target, minf(1.0, delta * 3.5))
    camera.look_at(player.position, Vector3.UP)


func _read_launch_options() -> void:
    for argument in OS.get_cmdline_user_args():
        if argument.begins_with("skin_color="):
            selected_skin_color = Color.from_string(argument.trim_prefix("skin_color="), selected_skin_color)
        elif argument.begins_with("background="):
            selected_background_id = argument.trim_prefix("background=")
        elif argument.begins_with("sound_enabled="):
            battle_sound_enabled = argument.trim_prefix("sound_enabled=") == "1"
        elif argument.begins_with("extra_lives="):
            extra_lives = maxi(0, int(argument.trim_prefix("extra_lives=")))

func _background_file_for_id(background_id: String) -> String:
    var files := {
        "forest": "1.jpg",
        "desert": "2.jpg",
        "city": "3.jpg",
        "night": "4.jpg",
        "space": "5.jpg",
        "ocean": "6.jpg",
        "volcano": "6.jpg",
        "iceworld": "5.jpg"
    }
    return "res://assets/background/" + str(files.get(background_id, "1.jpg"))

func _start_battle_music() -> void:
    if not battle_sound_enabled:
        return
    music_player = AudioStreamPlayer.new()
    var generator := AudioStreamGenerator.new()
    generator.mix_rate = 22050
    generator.buffer_length = 2.0
    music_player.stream = generator
    music_player.volume_db = -15.0
    add_child(music_player)
    music_player.play()
    var playback := music_player.get_stream_playback() as AudioStreamGeneratorPlayback
    if playback == null:
        return
    var sample_rate := 22050.0
    var pentatonic: Array[int] = [0, 2, 4, 7, 9]
    var notes: Array[int] = [57, 64, 69, 71, 76, 81, 83, 88]
    var sample_index := 0
    while music_player.playing:
        var frames := playback.get_frames_available()
        for frame in range(frames):
            var t := float(sample_index) / sample_rate
            var beat := int(t * 2.0)
            var phrase_step: int = beat + floori(float(beat) / 4.0) * 2
            var note_index: int = pentatonic[phrase_step % pentatonic.size()]
            var midi: int = notes[note_index % notes.size()] + (12 if floori(float(beat) / 8.0) % 2 == 1 else 0)
            var frequency := 440.0 * pow(2.0, float(midi - 69) / 12.0)
            var phase := fmod(t * frequency, 1.0)
            var pluck := exp(-fmod(t * 2.0, 1.0) * 5.0)
            var zither := (sin(TAU * phase) + 0.32 * sin(TAU * phase * 2.0) + 0.12 * sin(TAU * phase * 3.0)) * pluck
            var bass_frequency := 110.0 if beat % 4 == 0 else 82.4
            var bass := sin(TAU * fmod(t * bass_frequency, 1.0)) * 0.18
            var drum_phase := fmod(t * 2.0, 1.0)
            var drum := sin(TAU * (55.0 + 90.0 * exp(-drum_phase * 18.0)) * t) * exp(-drum_phase * 13.0) if beat % 4 == 0 else 0.0
            var sample := clampf(zither * 0.22 + bass + drum * 0.32, -0.85, 0.85)
            playback.push_frame(Vector2(sample, sample))
            sample_index += 1
        await get_tree().process_frame

func _update_hud() -> void:
    if hud_label:
        hud_label.text = "BATTLE   SIZE %d   SCORE %d   LIVES %d" % [player_segments.size(), score, lives]
