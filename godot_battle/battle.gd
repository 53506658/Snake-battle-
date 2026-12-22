extends Node3D

const WORLD_SIZE := 180.0
const FOOD_LIMIT := 90
const BOT_COUNT := 7
const SEGMENT_SPACING := 0.72
const PLAYER_SPEED := 8.0
const FLAME_RANGE := 8.0
const FLAME_COOLDOWN := 2.0

var rng := RandomNumberGenerator.new()
var player: Node3D
var player_segments: Array[int] = []
var player_body_mesh: MeshInstance3D
var player_path: Array[Vector3] = []
var foods: Array[Node3D] = []
var enemies: Array[Dictionary] = []
var direction := Vector3.FORWARD
var desired_direction := Vector3.FORWARD
var movement_joystick_direction := Vector3.ZERO
var turbo_joystick_direction := Vector3.ZERO
var movement_joystick_active := false
var turbo_joystick_active := false
var turbo_active := false
var flame_cooldown := 0.0
var roasted_count := 0
var score := 0
var hud_label: Label
var camera: Camera3D
var arena_material: StandardMaterial3D
var dragon_body_material: StandardMaterial3D
var selected_skin_color := Color(0.55, 0.16, 0.9)
var selected_background_id := "forest"
var battle_sound_enabled := true
var music_player: AudioStreamPlayer
var fire_player: AudioStreamPlayer
var extra_lives := 0
var lives := 1
var game_over := false

func _ready() -> void:
    rng.randomize()
    _read_launch_options()
    extra_lives = maxi(0, extra_lives)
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
    # Extend the arena floor beyond the playable limits so the camera
    # never reveals the empty world background at the screen edges.
    plane.size = Vector2(WORLD_SIZE * 2.0, WORLD_SIZE * 2.0)
    floor.mesh = plane
    arena_material = StandardMaterial3D.new()
    arena_material.albedo_color = Color.WHITE
    arena_material.roughness = 0.95
    arena_material.texture_repeat = BaseMaterial3D.TEXTURE_REPEAT_ENABLED
    arena_material.uv1_scale = Vector3(2.0, 2.0, 1.0)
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
        var dragon_visual := dragon_scene.instantiate() as Node3D
        dragon_visual.name = "Full3DChineseDragon"
        dragon_visual.scale = Vector3.ONE * 0.85
        player.add_child(dragon_visual)
        _tint_dragon_head(dragon_visual, selected_skin_color)
        _hide_embedded_dragon_body(dragon_visual)
    else:
        var fallback_head := _make_sphere(0.72, selected_skin_color)
        fallback_head.scale = Vector3(1.25, 0.9, 1.35)
        player.add_child(fallback_head)


    for i in range(10):
        _add_player_segment()

    player_path.clear()
    for i in range(180):
        player_path.append(Vector3(0, 0.48, float(i) * 0.12))
    player_body_mesh = _create_dragon_body_mesh(selected_skin_color)
    _update_dragon_body(player_body_mesh, player_path, 5.2, 0.48)

func _add_player_segment() -> void:
    # Logical growth only. The visible body is one continuous procedural mesh.
    player_segments.append(player_segments.size())

func _build_enemies() -> void:
    for i in range(BOT_COUNT):
        var root := Node3D.new()
        add_child(root)
        root.position = _random_world_position()
        var color := Color.from_hsv(float(i) / float(BOT_COUNT), 0.78, 0.95)
        var dragon_scene := load("res://assets/dragons/snake_dragon.glb") as PackedScene
        var segments: Array[MeshInstance3D] = []
        if dragon_scene:
            var dragon_visual := dragon_scene.instantiate() as Node3D
            dragon_visual.name = "EnemyChineseDragon"
            dragon_visual.scale = Vector3.ONE * 0.78
            root.add_child(dragon_visual)
            _tint_dragon_head(dragon_visual, color)
            _hide_embedded_dragon_body(dragon_visual)
            for j in range(5 + i % 4):
                segments.append(j)
        else:
            var head := _make_sphere(0.62, color)
            head.position.y = 0.48
            head.scale = Vector3(1.2, 0.9, 1.25)
            root.add_child(head)
            for j in range(5 + i % 4):
                var part := _make_sphere(0.38, color.darkened(float(j) * 0.025))
                add_child(part)
                segments.append(part)
        enemies.append({
            "root": root,
            "segments": segments,
            "body_mesh": _create_dragon_body_mesh(color),
            "path": [root.position + Vector3(0, 0.48, 0)],
            "direction": Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(),
            "roasted": false,
            "size": segments.size()
        })

func _build_food() -> void:
    for i in range(FOOD_LIMIT):
        _spawn_food()

func _spawn_food() -> void:
    var color := Color.from_hsv(rng.randf(), 0.88, 1.0)
    var food := _make_sphere(rng.randf_range(0.32, 0.44), color)
    food.scale = Vector3(1.0, 1.25, 1.0)
    var food_material := food.material_override as StandardMaterial3D
    food_material.emission_enabled = true
    food_material.emission = color
    food_material.emission_energy_multiplier = 1.35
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
    _make_joystick(panel, false)
    _make_joystick(panel, true)
    _make_flame_button(panel)

func _make_flame_button(parent: Control) -> void:
    var button := Button.new()
    button.text = "🔥"
    button.custom_minimum_size = Vector2(68, 68)
    button.anchor_left = 1.0
    button.anchor_right = 1.0
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    # Centered above the right (normal movement) joystick.
    button.offset_left = -25 - 120 + 26
    button.offset_right = -25 - 26
    button.offset_top = -235
    button.offset_bottom = -167
    button.add_theme_font_size_override("font_size", 30)
    button.focus_mode = Control.FOCUS_NONE
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.82, 0.20, 0.035, 0.94)
    normal.border_color = Color(1.0, 0.72, 0.30, 0.95)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(34)
    normal.shadow_color = Color(0.9, 0.16, 0.02, 0.5)
    normal.shadow_size = 8
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", normal)
    var pressed := StyleBoxFlat.new()
    pressed.bg_color = Color(1.0, 0.42, 0.04, 1.0)
    pressed.set_corner_radius_all(34)
    button.add_theme_stylebox_override("pressed", pressed)
    parent.add_child(button)
    button.pressed.connect(_fire_flame)

func _hide_embedded_dragon_body(node: Node) -> void:
    # The source GLB contains decorative spherical body pieces. Hide them:
    # the runtime replaces them with a single smooth, connected tube mesh.
    for child in node.get_children():
        if child is GeometryInstance3D:
            var part_name := String(child.name)
            if part_name.begins_with("Body_Segment_") or part_name.begins_with("Tail_Segment_") or part_name == "Tail_Tip":
                child.visible = false
        _hide_embedded_dragon_body(child)

func _create_dragon_body_mesh(color: Color) -> MeshInstance3D:
    var body := MeshInstance3D.new()
    body.name = "ContinuousDragonBody"
    body.mesh = ArrayMesh.new()
    var material := StandardMaterial3D.new()
    material.albedo_color = color.lightened(0.08)
    material.roughness = 0.48
    material.metallic = 0.08
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    body.material_override = material
    add_child(body)
    return body

func _update_dragon_body(body: MeshInstance3D, path: Array, body_length: float, base_radius: float) -> void:
    if not is_instance_valid(body) or path.size() < 2:
        return
    var samples: Array[Vector3] = []
    var spacing := 0.20
    var target_distance := 0.92
    var travelled := 0.0
    for i in range(1, path.size()):
        var from_point: Vector3 = path[i - 1]
        var to_point: Vector3 = path[i]
        var segment_length := from_point.distance_to(to_point)
        if segment_length < 0.0001:
            continue
        while target_distance <= travelled + segment_length and target_distance <= body_length + 0.92:
            var blend := (target_distance - travelled) / segment_length
            samples.append(from_point.lerp(to_point, blend))
            target_distance += spacing
        travelled += segment_length
    if samples.size() < 2:
        return

    const SIDES := 10
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var indices := PackedInt32Array()
    for ring in range(samples.size()):
        var previous := samples[maxi(0, ring - 1)]
        var following := samples[mini(samples.size() - 1, ring + 1)]
        var tangent := (previous - following).normalized()
        if tangent.length_squared() < 0.001:
            tangent = Vector3.FORWARD
        var side := tangent.cross(Vector3.UP).normalized()
        if side.length_squared() < 0.001:
            side = Vector3.RIGHT
        var up := side.cross(tangent).normalized()
        var progress := float(ring) / float(maxi(1, samples.size() - 1))
        var radius := base_radius * (1.0 - 0.68 * progress)
        for side_index in range(SIDES):
            var angle := TAU * float(side_index) / float(SIDES)
            var radial := (side * cos(angle) + up * sin(angle)).normalized()
            vertices.append(samples[ring] + radial * radius)
            normals.append(radial)
    for ring in range(samples.size() - 1):
        for side_index in range(SIDES):
            var next_side := (side_index + 1) % SIDES
            var a := ring * SIDES + side_index
            var b := ring * SIDES + next_side
            var c := (ring + 1) * SIDES + side_index
            var d := (ring + 1) * SIDES + next_side
            indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh := body.mesh as ArrayMesh
    mesh.clear_surfaces()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

func _tint_dragon_head(root: Node, color: Color) -> void:
    var head_material := StandardMaterial3D.new()
    head_material.albedo_color = color
    head_material.roughness = 0.55
    head_material.metallic = 0.12
    for part_name in ["Dragon_Head", "Dragon_Snout"]:
        var part := root.find_child(part_name, true, false)
        if part is GeometryInstance3D:
            part.material_override = head_material

func _spawn_fire_breath() -> void:
    if player == null:
        return
    var flame := MeshInstance3D.new()
    var cone := CylinderMesh.new()
    cone.top_radius = 0.08
    cone.bottom_radius = 0.92
    cone.height = 5.2
    cone.radial_segments = 16
    flame.mesh = cone
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.albedo_color = Color(1.0, 0.20, 0.015, 0.82)
    material.emission_enabled = true
    material.emission = Color(1.0, 0.12, 0.005)
    material.emission_energy_multiplier = 4.0
    flame.material_override = material
    flame.position = player.position + direction * 3.0 + Vector3.UP * 0.72
    flame.look_at(flame.position + direction, Vector3.UP)
    flame.rotate_object_local(Vector3.RIGHT, PI * 0.5)
    add_child(flame)
    var tween := create_tween()
    tween.tween_property(flame, "scale", Vector3(1.45, 1.0, 1.45), 0.42)
    tween.parallel().tween_property(material, "albedo_color", Color(0.22, 0.015, 0.0, 0.0), 0.42)
    tween.tween_callback(flame.queue_free)

func _play_fire_breath_sound() -> void:
    if fire_player and fire_player.playing:
        fire_player.stop()
    fire_player = AudioStreamPlayer.new()
    var generator := AudioStreamGenerator.new()
    generator.mix_rate = 22050
    generator.buffer_length = 1.0
    fire_player.stream = generator
    fire_player.volume_db = -3.0
    add_child(fire_player)
    fire_player.play()
    var playback := fire_player.get_stream_playback() as AudioStreamGeneratorPlayback
    if playback == null:
        return
    var sample_rate := 22050.0
    for i in range(11025):
        var t := float(i) / sample_rate
        var envelope := sin(PI * float(i) / 11025.0)
        var noise := rng.randf_range(-1.0, 1.0)
        var roar := sin(TAU * (72.0 + 38.0 * sin(t * 8.0)) * t)
        var sample := (noise * 0.46 + roar * 0.54) * envelope * 0.62
        playback.push_frame(Vector2(sample, sample))
    get_tree().create_timer(0.75).timeout.connect(func():
        if is_instance_valid(fire_player):
            fire_player.stop()
            fire_player.queue_free()
            fire_player = null
    )

func _fire_flame() -> void:
    if game_over or flame_cooldown > 0.0 or player == null:
        return
    flame_cooldown = FLAME_COOLDOWN
    var hit_count := 0
    var roasted_indices: Array[int] = []
    for i in range(enemies.size()):
        var enemy: Dictionary = enemies[i]
        var root: Node3D = enemy["root"]
        var offset: Vector3 = root.position - player.position
        var distance := offset.length()
        if distance > FLAME_RANGE or distance < 0.01:
            continue
        if direction.dot(offset.normalized()) < 0.38:
            continue
        roasted_indices.append(i)
    for i in range(roasted_indices.size() - 1, -1, -1):
        var enemy: Dictionary = enemies[roasted_indices[i]]
        var root: Node3D = enemy["root"]
        root.queue_free()
        var body_mesh: MeshInstance3D = enemy["body_mesh"]
        if is_instance_valid(body_mesh):
            body_mesh.queue_free()
        score += int(enemy["size"]) * 7
        for j in range(int(enemy["size"])):
            _add_player_segment()
        enemies.remove_at(roasted_indices[i])
        _spawn_enemy()
        hit_count += 1
    _play_fire_breath_sound()
    _spawn_fire_breath()
    if hit_count > 0:
        _update_hud()

func _make_joystick(parent: Control, turbo_pad: bool) -> void:
    const PAD_SIZE := 120.0
    const KNOB_SIZE := 52.0
    var pad := Control.new()
    pad.custom_minimum_size = Vector2(PAD_SIZE, PAD_SIZE)
    pad.anchor_top = 1.0
    pad.anchor_bottom = 1.0
    if turbo_pad:
        pad.anchor_left = 0.0
        pad.anchor_right = 0.0
        pad.offset_left = 25
        pad.offset_right = 25 + PAD_SIZE
    else:
        pad.anchor_left = 1.0
        pad.anchor_right = 1.0
        pad.offset_left = -25 - PAD_SIZE
        pad.offset_right = -25
    pad.offset_top = -150
    pad.offset_bottom = -30
    pad.mouse_filter = Control.MOUSE_FILTER_STOP
    parent.add_child(pad)

    var base := Panel.new()
    base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var base_style := StyleBoxFlat.new()
    base_style.bg_color = Color(0.02, 0.025, 0.035, 0.42)
    base_style.border_color = Color(1, 1, 1, 0.48)
    base_style.set_border_width_all(2)
    base_style.set_corner_radius_all(60)
    base.add_theme_stylebox_override("panel", base_style)
    pad.add_child(base)

    var knob := Panel.new()
    knob.custom_minimum_size = Vector2(KNOB_SIZE, KNOB_SIZE)
    knob.position = Vector2((PAD_SIZE - KNOB_SIZE) * 0.5, (PAD_SIZE - KNOB_SIZE) * 0.5)
    knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var knob_style := StyleBoxFlat.new()
    knob_style.bg_color = Color(0.82, 0.9, 0.95, 0.96)
    knob_style.border_color = Color.WHITE
    knob_style.set_border_width_all(2)
    knob_style.set_corner_radius_all(26)
    knob.add_theme_stylebox_override("panel", knob_style)
    pad.add_child(knob)

    var active_touch := -1
    var travel := (PAD_SIZE - KNOB_SIZE) * 0.5
    pad.gui_input.connect(func(event: InputEvent):
        var touch_index := -1
        var local_position := Vector2.ZERO
        var pressed := false
        var moved := false
        if event is InputEventScreenTouch:
            touch_index = event.index
            local_position = event.position
            pressed = event.pressed
        elif event is InputEventScreenDrag:
            touch_index = event.index
            local_position = event.position
            moved = true
        if pressed and active_touch == -1:
            active_touch = touch_index
        if active_touch != touch_index:
            return
        if pressed or moved:
            var displacement := local_position - Vector2(PAD_SIZE * 0.5, PAD_SIZE * 0.5)
            if displacement.length() > travel:
                displacement = displacement.normalized() * travel
            knob.position = Vector2((PAD_SIZE - KNOB_SIZE) * 0.5, (PAD_SIZE - KNOB_SIZE) * 0.5) + displacement
            if displacement.length() > 5.0:
                var heading := Vector3(displacement.x, 0, displacement.y).normalized()
                if turbo_pad:
                    turbo_joystick_direction = heading
                    desired_direction = heading
                    turbo_joystick_active = true
                    turbo_active = true
                else:
                    movement_joystick_direction = heading
                    desired_direction = heading
                    movement_joystick_active = true
        elif event is InputEventScreenTouch and not event.pressed:
            active_touch = -1
            knob.position = Vector2((PAD_SIZE - KNOB_SIZE) * 0.5, (PAD_SIZE - KNOB_SIZE) * 0.5)
            if turbo_pad:
                turbo_joystick_active = false
                turbo_active = false
            else:
                movement_joystick_active = false
        pad.accept_event()
    )

func _process(delta: float) -> void:
    if player == null or game_over:
        return
    flame_cooldown = maxf(0.0, flame_cooldown - delta)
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
    if keyboard.length() > 0.08:
        desired_direction = Vector3(keyboard.x, 0, keyboard.y).normalized()
    direction = direction.lerp(desired_direction, minf(1.0, delta * 5.0)).normalized()
    var speed_multiplier := 2.5 if turbo_active else 1.0
    player.position += direction * PLAYER_SPEED * speed_multiplier * delta
    player.position.x = clampf(player.position.x, -WORLD_SIZE * 0.48, WORLD_SIZE * 0.48)
    player.position.z = clampf(player.position.z, -WORLD_SIZE * 0.48, WORLD_SIZE * 0.48)
    player.look_at(player.position + direction, Vector3.UP)

    player_path.push_front(Vector3(player.position.x, 0.48, player.position.z))
    var needed := (player_segments.size() + 8) * 5
    while player_path.size() > needed:
        player_path.pop_back()
    _update_dragon_body(player_body_mesh, player_path, maxf(5.2, float(player_segments.size()) * 0.43), 0.48)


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
        var body_mesh: MeshInstance3D = enemy["body_mesh"]
        _update_dragon_body(body_mesh, path, maxf(3.4, float(parts.size()) * 0.43), 0.43)

func _check_food() -> void:
    for i in range(foods.size() - 1, -1, -1):
        var food := foods[i]
        if player.position.distance_to(food.position) < 1.15:
            food.queue_free()
            foods.remove_at(i)
            _add_player_segment()
            score += 1
            _spawn_food()

func _check_enemy_combat() -> void:
    for i in range(enemies.size() - 1, -1, -1):
        var enemy = enemies[i]
        var root: Node3D = enemy["root"]
        if player.position.distance_to(root.position) > 1.35:
            continue
        var enemy_size: int = enemy["size"]
        if player_segments.size() >= enemy_size:
            root.queue_free()
            var body_mesh: MeshInstance3D = enemy["body_mesh"]
            if is_instance_valid(body_mesh):
                body_mesh.queue_free()
            score += enemy_size * (7 if enemy["roasted"] else 5)
            for j in range(enemy_size):
                _add_player_segment()
            enemies.remove_at(i)
            _spawn_enemy()
        elif lives > 1:
            lives -= 1
            extra_lives = lives - 1
            _respawn_player()
        else:
            lives = 0
            _show_game_over()

func _spawn_enemy() -> void:
    var root := Node3D.new()
    add_child(root)
    root.position = _random_world_position()
    var color := Color.from_hsv(rng.randf(), 0.78, 0.95)
    var dragon_scene := load("res://assets/dragons/snake_dragon.glb") as PackedScene
    var parts: Array[int] = []
    var count := rng.randi_range(5, 14)
    if dragon_scene:
        var dragon_visual := dragon_scene.instantiate() as Node3D
        dragon_visual.name = "EnemyChineseDragon"
        dragon_visual.scale = Vector3.ONE * 0.78
        root.add_child(dragon_visual)
        _tint_dragon_head(dragon_visual, color)
        _hide_embedded_dragon_body(dragon_visual)
        for i in range(count):
            parts.append(i)
    else:
        root.add_child(_make_sphere(0.62, color))
        for i in range(count):
            var part := _make_sphere(0.38, color.darkened(float(i) * 0.02))
            add_child(part)
            parts.append(part)
    enemies.append({
        "root": root,
        "segments": parts,
        "body_mesh": _create_dragon_body_mesh(color),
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
    turbo_active = false
    movement_joystick_active = false
    turbo_joystick_active = false

    var layer := CanvasLayer.new()
    add_child(layer)
    var shade := ColorRect.new()
    shade.color = Color(0.01, 0.015, 0.035, 0.86)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(shade)

    var title := Label.new()
    title.text = "YOU LOST"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    title.offset_left = -150
    title.offset_right = 150
    title.offset_top = -45
    title.offset_bottom = 15
    title.add_theme_font_size_override("font_size", 34)
    title.add_theme_color_override("font_color", Color(1.0, 0.48, 0.22))
    layer.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "FINAL SCORE  %d" % score
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    subtitle.offset_left = -150
    subtitle.offset_right = 150
    subtitle.offset_top = 18
    subtitle.offset_bottom = 55
    subtitle.add_theme_font_size_override("font_size", 19)
    subtitle.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(subtitle)

    # Return to Flutter, where HOME / RETRY / WATCH AD are shown.
    get_tree().create_timer(1.25).timeout.connect(func(): get_tree().quit())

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
    # A more cinematic Chinese-dragon motif: deep war-drum pulses,
    # bright pentatonic phrases and a stronger low orchestral bed.
    var pentatonic: Array[int] = [0, 2, 4, 7, 9]
    var notes: Array[int] = [45, 52, 57, 59, 64, 69, 71, 76]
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
            var pluck := exp(-fmod(t * 1.5, 1.0) * 3.2)
            var zither := (sin(TAU * phase) + 0.42 * sin(TAU * phase * 2.0) + 0.18 * sin(TAU * phase * 3.0)) * pluck
            var bass_frequency := 55.0 if beat % 4 == 0 else 41.2
            var bass := sin(TAU * fmod(t * bass_frequency, 1.0)) * 0.34
            var drum_phase := fmod(t * 2.0, 1.0)
            var drum := sin(TAU * (42.0 + 105.0 * exp(-drum_phase * 11.0)) * t) * exp(-drum_phase * 8.0) if beat % 4 == 0 else 0.0
            var cymbal := sin(TAU * (740.0 + 120.0 * sin(t * 0.7)) * t) * exp(-fmod(t, 4.0) * 2.0) * 0.035
            var sample := clampf(zither * 0.38 + bass + drum * 0.72 + cymbal, -0.95, 0.95)
            playback.push_frame(Vector2(sample, sample))
            sample_index += 1
        await get_tree().process_frame

func _update_hud() -> void:
    if hud_label:
        hud_label.text = "BATTLE   SIZE %d   SCORE %d   LIVES %d" % [player_segments.size(), score, lives]
