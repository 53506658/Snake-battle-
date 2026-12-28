extends Node3D

const WORLD_SIZE := 420.0
const FOOD_LIMIT := 90
const BOT_COUNT := 7
# Start among the enemy size range so growth and the stronger-eats-weaker rule matter from the first encounter.
const PLAYER_START_SIZE := 7
const SEGMENT_SPACING := 0.72
const PLAYER_SPEED := 14.0
const FLAME_RANGE := 12.0
const FLAME_COOLDOWN := 1.4
const FLIGHT_ALTITUDE := 7.0
const GROUND_DRAGON_SPEED := 11.0
enum DragonFlightState { FLYING, LANDING_ARMED, DESCENDING, GROUNDED, TAKING_OFF }

var rng := RandomNumberGenerator.new()
var player: Node3D
var player_segments: Array[int] = []
var player_body_mesh: MeshInstance3D
var player_dragon_visual: Node3D
var player_visual_ground_offset := 0.0
var wing_skeleton: Skeleton3D
var wing_bones: Array[Dictionary] = []
var wing_phase := 0.0
var has_flight_animation := false
var player_path: Array[Vector3] = []
var foods: Array[Node3D] = []
var enemies: Array[Dictionary] = []
var direction := Vector3.FORWARD
var desired_direction := Vector3.FORWARD
var previous_direction := Vector3.FORWARD
var player_motion_time := 0.0
var movement_joystick_direction := Vector3.ZERO
var turbo_joystick_direction := Vector3.ZERO
var movement_joystick_active := false
var turbo_joystick_active := false
var flight_vertical_input := 0.0
var flight_descent_input := 0.0
var joystick_controls: Array[Dictionary] = []
var turbo_active := false
var flight_state: DragonFlightState = DragonFlightState.FLYING
var player_ground_height := 0.0
var flame_aim_direction := Vector3.FORWARD
var player_leg_bones: Array[Dictionary] = []
var player_turn_bones: Array[Dictionary] = []
var player_body_turn_angle := 0.0
var player_animation_player: AnimationPlayer
var player_flight_clip := ""
var player_ground_clip := ""
var player_idle_clip := ""
var player_ground_phase := 0.0
var flame_cooldown := 0.0
var roasted_count := 0
var score := 0
var hud_label: Label
var stage_objective_label: Label
var minimap_panel: Panel
var minimap_player_marker: Panel
var minimap_enemy_markers: Array[Panel] = []
var minimap_food_markers: Array[Panel] = []
var camera: Camera3D
# Dragging the open arena rotates the chase camera without changing dragon steering.
var camera_drag_touch := -1
var camera_orbit_yaw := 0.0
var camera_pitch_offset := 0.0
const CAMERA_DRAG_SENSITIVITY := 0.006
var arena_material: StandardMaterial3D
var dragon_body_material: StandardMaterial3D
var dragon_detail_texture: Texture2D
var selected_skin_color := Color(0.298, 0.686, 0.314)
var selected_background_id := "forest"
var selected_world_id := "tropical_forest"
var nature_scenes: Dictionary = {}
var selected_dragon_id := "wyvern"
var selected_music_id := "dragon_dance"
var battle_sound_enabled := true
var music_player: AudioStreamPlayer
var fire_player: AudioStreamPlayer
const PLAYER_DRAGON_MODEL := "res://godot_battle/assets/external/dragons/pack1/dragons/wyvern.glb"
const ENEMY_DRAGON_MODELS := [
    "res://godot_battle/assets/external/dragons/pack1/dragons/fire-dragon.glb",
    "res://godot_battle/assets/external/dragons/pack1/dragons/ice-dragon.glb",
    "res://godot_battle/assets/external/dragons/pack1/dragons/wyvern.glb",
    "res://godot_battle/assets/external/dragons/pack2/dragons/forest-dragon.glb",
    "res://godot_battle/assets/external/dragons/pack2/dragons/sea-dragon.glb",
    "res://godot_battle/assets/external/dragons/pack2/dragons/shadow-dragon.glb",
    "res://godot_battle/assets/external/dragons/pack2/dragons/bone-dragon.glb"
]
const FIRE_VFX_SCENE := "res://godot_battle/assets/external/vfx/flame/extracted/FlameFXFree/assets/BinbunVFX_Vol2/FlameFX/effects/fire/vfx_basic_fire_01.tscn"
const DRAGON_ROAR_AUDIO := "res://godot_battle/assets/external/audio/dragons/dragon-studio-epic-dragon-roar-364481.mp3"
const BATTLE_MUSIC_AUDIO := "res://godot_battle/assets/external/audio/music/extracted/Dragon Dance - Loop.wav"
const FOOD_PICKUP_AUDIO := "res://godot_battle/assets/external/audio/chinese/extracted/coin-01.wav"
const ENEMY_HIT_AUDIO := "res://godot_battle/assets/external/audio/chinese/extracted/hit-punch-01.wav"
const PLAYER_DAMAGE_AUDIO := "res://godot_battle/assets/external/audio/chinese/extracted/thunder-01.wav"
const GAME_OVER_AUDIO := "res://godot_battle/assets/external/audio/chinese/extracted/gong-02.wav"
var extra_lives := 0
var dragon_stage_mode := false
var dragon_stage_number := 1
var dragon_challenge_id := 1
var dragon_difficulty := 1
var dragon_stage_biome := 0
var dragon_stage_map_style := 0
var dragon_stage_enemy_speed := 0.55
var dragon_stage_player_speed := 1.0
var dragon_stage_aggression := 1.0
var dragon_enemy_count := BOT_COUNT
var dragon_stage_obstacle_count := 0
var stage_obstacles: Array[Dictionary] = []
var dragon_stage_food_limit := FOOD_LIMIT
var dragon_enemy_start_size := 7
var dragon_stage_objective := 1
var dragon_stage_target_points := 500
var dragon_stage_target_kills := 3
var dragon_stage_target_food := 5
var dragon_stage_survive_seconds := 45
var dragon_stage_target_length := 12
var dragon_stage_player_lives := 3
var dragon_stage_elapsed := 0.0
var dragon_stage_food_collected := 0
var dragon_stage_damaged := false
var dragon_stage_completed := false
var lives := 3
var revive_invulnerability := 0.0
var game_over := false

func _ready() -> void:
    rng.randomize()
    _read_launch_options()
    extra_lives = maxi(0, extra_lives)
    lives = (clampi(dragon_stage_player_lives, 1, 5) if dragon_stage_mode else 3) + extra_lives
    # Give the player time to orient and reach food before enemy fire can hurt.
    if dragon_stage_mode and extra_lives == 0:
        revive_invulnerability = 5.0
    if extra_lives == 0 and FileAccess.file_exists("user://battle_revive.json"):
        DirAccess.remove_absolute(ProjectSettings.globalize_path("user://battle_revive.json"))
    var loading_layer := _show_loading_screen()
    # Let Android render the selected arena image before expensive 3D assets
    # are instantiated, avoiding a black transition between the menu and play.
    await RenderingServer.frame_post_draw
    _build_world()
    _build_player()
    _build_enemies()
    _build_food()
    _build_hud()
    _start_battle_music()
    if not dragon_stage_mode or extra_lives > 0:
        _restore_battle_snapshot()
    _update_hud()
    loading_layer.queue_free()

func _show_loading_screen() -> CanvasLayer:
    # Keep the selected arena artwork visible while the 3D world is prepared.
    var layer := CanvasLayer.new()
    layer.layer = 100
    add_child(layer)

    var background := TextureRect.new()
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    # Show the complete selected arena artwork; never crop the edges to fill
    # the phone's aspect ratio. The 3D world takes over once loading completes.
    background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    background.texture = load(_background_file_for_id(selected_world_id)) as Texture2D
    background.modulate = Color(1.0, 1.0, 1.0, 1.0)
    layer.add_child(background)

    # Keep the artwork bright enough to recognize during the transition.
    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.015, 0.025, 0.035, 0.20)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(center)

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(280.0, 124.0)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.025, 0.055, 0.075, 0.92)
    panel_style.border_color = Color(0.95, 0.38, 0.08, 0.95)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(14)
    panel.add_theme_stylebox_override("panel", panel_style)
    center.add_child(panel)

    var content := VBoxContainer.new()
    content.alignment = BoxContainer.ALIGNMENT_CENTER
    content.add_theme_constant_override("separation", 12)
    panel.add_child(content)

    var title := Label.new()
    title.text = "PREPARING BATTLE"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 22)
    title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.88))
    content.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Loading arena and dragons..."
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 14)
    subtitle.add_theme_color_override("font_color", Color(0.78, 0.84, 0.88))
    content.add_child(subtitle)

    var progress := ProgressBar.new()
    progress.custom_minimum_size = Vector2(230.0, 10.0)
    progress.min_value = 0.0
    progress.max_value = 100.0
    progress.indeterminate = true
    progress.show_percentage = false
    content.add_child(progress)

    return layer

func _create_terrain_texture() -> Texture2D:
    # Multi-scale ground detail: broad biome patches, soil/stone mottling,
    # leaf-litter variation and fine grain. This is generated once per arena.
    var broad := FastNoiseLite.new()
    broad.seed = rng.randi()
    broad.noise_type = FastNoiseLite.TYPE_SIMPLEX
    broad.frequency = 0.014
    var medium := FastNoiseLite.new()
    medium.seed = rng.randi()
    medium.noise_type = FastNoiseLite.TYPE_SIMPLEX
    medium.frequency = 0.052
    var detail := FastNoiseLite.new()
    detail.seed = rng.randi()
    detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
    detail.frequency = 0.19
    var cellular := FastNoiseLite.new()
    cellular.seed = rng.randi()
    cellular.noise_type = FastNoiseLite.TYPE_CELLULAR
    cellular.frequency = 0.085
    var grain := FastNoiseLite.new()
    grain.seed = rng.randi()
    grain.noise_type = FastNoiseLite.TYPE_SIMPLEX
    grain.frequency = 0.72

    var palette: Array[Color] = []
    match selected_world_id:
        "tropical_forest":
            palette = [Color(0.20, 0.14, 0.085), Color(0.34, 0.23, 0.13), Color(0.46, 0.33, 0.20), Color(0.23, 0.28, 0.15), Color(0.52, 0.42, 0.27), Color(0.30, 0.25, 0.16)]
        "farm_village":
            palette = [Color(0.34, 0.22, 0.12), Color(0.52, 0.36, 0.20), Color(0.31, 0.29, 0.18), Color(0.64, 0.51, 0.32), Color(0.27, 0.36, 0.19), Color(0.45, 0.39, 0.25)]
        "snowy_mountains":
            palette = [Color(0.68, 0.76, 0.84), Color(0.91, 0.93, 0.96), Color(0.49, 0.59, 0.69), Color(0.79, 0.85, 0.90), Color(0.39, 0.48, 0.58), Color(0.95, 0.95, 0.92)]
        "river_waterfall":
            palette = [Color(0.15, 0.28, 0.25), Color(0.30, 0.41, 0.31), Color(0.20, 0.35, 0.44), Color(0.43, 0.45, 0.29), Color(0.31, 0.45, 0.39), Color(0.47, 0.39, 0.27)]
        "bridges_dam":
            palette = [Color(0.24, 0.27, 0.27), Color(0.43, 0.41, 0.36), Color(0.31, 0.37, 0.38), Color(0.56, 0.50, 0.40), Color(0.22, 0.31, 0.29), Color(0.46, 0.45, 0.42)]
        "railway_tunnel":
            palette = [Color(0.19, 0.18, 0.15), Color(0.37, 0.29, 0.20), Color(0.27, 0.31, 0.29), Color(0.49, 0.39, 0.27), Color(0.31, 0.25, 0.19), Color(0.44, 0.42, 0.34)]
        "brazilian_wetlands":
            palette = [Color(0.16, 0.25, 0.17), Color(0.34, 0.37, 0.22), Color(0.19, 0.34, 0.32), Color(0.49, 0.42, 0.25), Color(0.29, 0.41, 0.28), Color(0.44, 0.36, 0.23)]
        _:
            palette = [Color(0.20, 0.25, 0.15), Color(0.34, 0.29, 0.18), Color(0.43, 0.36, 0.23), Color(0.24, 0.36, 0.20), Color(0.48, 0.43, 0.29), Color(0.30, 0.33, 0.22)]

    var terrain_image := Image.create(512, 512, false, Image.FORMAT_RGBA8)
    for y in range(512):
        for x in range(512):
            var px := float(x)
            var py := float(y)
            var patch := broad.get_noise_2d(px, py)
            var mid := medium.get_noise_2d(px, py)
            var fine := detail.get_noise_2d(px, py)
            var cells := cellular.get_noise_2d(px, py)
            var micro := grain.get_noise_2d(px, py)
            var blend := clampf((patch * 0.43 + mid * 0.30 + cells * 0.27 + 1.0) * 0.5, 0.0, 0.999)
            var scaled := blend * float(palette.size() - 1)
            var palette_index := mini(int(scaled), palette.size() - 2)
            var color := palette[palette_index].lerp(palette[palette_index + 1], scaled - float(palette_index))
            # Small-scale variation breaks the old smooth, painted-color look.
            color *= clampf(0.86 + mid * 0.10 + fine * 0.13 + micro * 0.10, 0.68, 1.18)
            if micro > 0.58:
                color = color.lerp(palette[mini(palette_index + 1, palette.size() - 1)], 0.12)
            elif micro < -0.62:
                color *= 0.84
            terrain_image.set_pixel(x, y, Color(color.r, color.g, color.b, 1.0))
    return ImageTexture.create_from_image(terrain_image)

func _missing_surface_color(model_name: String, surface_name: String) -> Color:
    var key := (model_name + " " + surface_name).to_lower()
    if "trunk" in key or "bark" in key or "wood" in key or "stem" in key or "log" in key:
        return Color(0.31, 0.19, 0.11)
    if "leaf" in key or "foliage" in key or "crown" in key or "canopy" in key or "grass" in key or "bush" in key or "banana" in key or "palm" in key or "tree" in key or "reeds" in key:
        return Color(0.29, 0.43, 0.22)
    if "rock" in key or "stone" in key or "concrete" in key or "dam" in key or "wall" in key or "road" in key or "rail" in key:
        return Color(0.43, 0.43, 0.40)
    if "roof" in key or "barn" in key or "hut" in key or "house" in key or "fence" in key or "pier" in key or "bridge" in key:
        return Color(0.39, 0.29, 0.19)
    return Color(0.42, 0.39, 0.31)

func _repair_missing_model_materials(node: Node, model_name: String) -> void:
    if node is MeshInstance3D:
        var mesh_instance := node as MeshInstance3D
        var mesh := mesh_instance.mesh
        if mesh != null:
            for surface_index in range(mesh.get_surface_count()):
                var current_material := mesh_instance.get_active_material(surface_index)
                var standard_material := current_material as StandardMaterial3D
                var missing_texture := current_material == null
                if standard_material != null:
                    var color := standard_material.albedo_color
                    missing_texture = standard_material.albedo_texture == null
                if missing_texture:
                    var repaired := StandardMaterial3D.new()
                    if standard_material != null:
                        repaired = standard_material.duplicate() as StandardMaterial3D
                    var surface_name := str(mesh_instance.name)
                    if current_material != null and not current_material.resource_name.is_empty():
                        surface_name += " " + current_material.resource_name
                    repaired.albedo_color = _missing_surface_color(model_name, surface_name)
                    repaired.roughness = 0.94
                    mesh_instance.set_surface_override_material(surface_index, repaired)
    for child in node.get_children():
        _repair_missing_model_materials(child, model_name)

func _build_world() -> void:
    # A gently rolling, fully 3D terrain replaces the single flat background card.
    var floor := MeshInstance3D.new()
    floor.name = "Procedural3DTerrain"
    floor.mesh = _create_terrain_mesh()
    arena_material = StandardMaterial3D.new()
    # The generated texture carries the arena's earth/grass palette.
    # Keep the material neutral so it cannot add a green cast.
    arena_material.albedo_color = Color.WHITE
    arena_material.albedo_texture = _create_terrain_texture()
    arena_material.uv1_scale = Vector3(7.5, 7.5, 1.0)
    arena_material.roughness = 0.98
    floor.material_override = arena_material
    floor.position.y = 0.0
    add_child(floor)
    _build_nature_world()
    _build_stage_obstacles()
    # Each world now uses only its own authored GLB scenery. Do not overlay
    # the old generic tree/rock/crystal field: it flattened every biome into
    # the same repetitive color and silhouette.

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-58.0, -28.0, 0.0)
    # Neutral daylight preserves the authored colors of every arena asset.
    # Biome identity comes from the scenery and sky, not a full-scene color cast.
    sun.light_color = Color(1.0, 1.0, 1.0)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    add_child(sun)

    var world_env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    # Sky, horizon, ambient light and fog follow the selected Battle world.
    match selected_world_id:
        "tropical_forest":
            sky_material.sky_top_color = Color(0.20, 0.43, 0.63)
            sky_material.sky_horizon_color = Color(0.70, 0.82, 0.86)
            sky_material.ground_bottom_color = Color(0.20, 0.30, 0.22)
            sky_material.ground_horizon_color = Color(0.49, 0.60, 0.45)
            environment.ambient_light_color = Color(0.72, 0.80, 0.70)
            environment.fog_light_color = Color(0.63, 0.74, 0.76)
        "farm_village":
            sky_material.sky_top_color = Color(0.34, 0.58, 0.78)
            sky_material.sky_horizon_color = Color(0.88, 0.78, 0.59)
            sky_material.ground_bottom_color = Color(0.31, 0.23, 0.15)
            sky_material.ground_horizon_color = Color(0.62, 0.49, 0.32)
            environment.ambient_light_color = Color(0.88, 0.80, 0.67)
            environment.fog_light_color = Color(0.78, 0.70, 0.56)
        "snowy_mountains":
            sky_material.sky_top_color = Color(0.24, 0.43, 0.67)
            sky_material.sky_horizon_color = Color(0.76, 0.84, 0.91)
            sky_material.ground_bottom_color = Color(0.48, 0.56, 0.66)
            sky_material.ground_horizon_color = Color(0.78, 0.84, 0.90)
            environment.ambient_light_color = Color(0.78, 0.84, 0.92)
            environment.fog_light_color = Color(0.70, 0.79, 0.89)
        "river_waterfall":
            sky_material.sky_top_color = Color(0.13, 0.42, 0.66)
            sky_material.sky_horizon_color = Color(0.66, 0.84, 0.88)
            sky_material.ground_bottom_color = Color(0.10, 0.29, 0.32)
            sky_material.ground_horizon_color = Color(0.31, 0.57, 0.57)
            environment.ambient_light_color = Color(0.67, 0.82, 0.83)
            environment.fog_light_color = Color(0.53, 0.73, 0.78)
        "bridges_dam":
            sky_material.sky_top_color = Color(0.25, 0.39, 0.54)
            sky_material.sky_horizon_color = Color(0.70, 0.76, 0.77)
            sky_material.ground_bottom_color = Color(0.24, 0.27, 0.27)
            sky_material.ground_horizon_color = Color(0.48, 0.52, 0.49)
            environment.ambient_light_color = Color(0.74, 0.78, 0.76)
            environment.fog_light_color = Color(0.62, 0.70, 0.72)
        "railway_tunnel":
            sky_material.sky_top_color = Color(0.17, 0.23, 0.32)
            sky_material.sky_horizon_color = Color(0.57, 0.56, 0.49)
            sky_material.ground_bottom_color = Color(0.18, 0.16, 0.13)
            sky_material.ground_horizon_color = Color(0.39, 0.34, 0.27)
            environment.ambient_light_color = Color(0.63, 0.62, 0.56)
            environment.fog_light_color = Color(0.49, 0.48, 0.43)
        "brazilian_wetlands":
            sky_material.sky_top_color = Color(0.16, 0.39, 0.56)
            sky_material.sky_horizon_color = Color(0.69, 0.78, 0.70)
            sky_material.ground_bottom_color = Color(0.17, 0.25, 0.18)
            sky_material.ground_horizon_color = Color(0.39, 0.52, 0.36)
            environment.ambient_light_color = Color(0.70, 0.79, 0.68)
            environment.fog_light_color = Color(0.58, 0.70, 0.64)
        _:
            sky_material.sky_top_color = Color(0.20, 0.43, 0.63)
            sky_material.sky_horizon_color = Color(0.70, 0.82, 0.86)
            sky_material.ground_bottom_color = Color(0.20, 0.30, 0.22)
            sky_material.ground_horizon_color = Color(0.49, 0.60, 0.45)
            environment.ambient_light_color = Color(0.72, 0.80, 0.70)
            environment.fog_light_color = Color(0.63, 0.74, 0.76)
    sky.sky_material = sky_material
    environment.sky = sky
    # Use neutral color ambient light. Sampling the green-biased forest horizon
    # as ambient illumination was tinting rocks, buildings and ground alike.
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.78, 0.78, 0.78)
    environment.ambient_light_energy = 0.78
    environment.fog_enabled = true
    # Very light neutral atmospheric depth; colored fog was washing out each
    # arena and making the whole background look like one flat color.
    environment.fog_light_color = Color(0.72, 0.76, 0.79)
    match selected_world_id:
        "railway_tunnel":
            environment.fog_density = 0.00004
        _:
            environment.fog_density = 0.000025
    environment.fog_sky_affect = 0.01
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world_env.environment = environment
    add_child(world_env)

    camera = Camera3D.new()
    camera.position = Vector3(0, 25, 12)
    camera.rotation_degrees = Vector3(-64, 0, 0)
    camera.current = true
    camera.far = 700.0
    add_child(camera)

func _terrain_height(x: float, z: float) -> float:
    # A gentle but visible rolling profile keeps the wrap seam continuous
    # without creating steep slopes for grounded dragons or scattered props.
    var broad_hills := sin(x * PI / (WORLD_SIZE * 0.48)) * cos(z * PI / (WORLD_SIZE * 0.52)) * 8.5
    var rolling_ridges := sin((x + z * 0.38) * 0.052) * cos((z - x * 0.22) * 0.041) * 3.8
    var local_undulation := sin(x * 0.075) * cos(z * 0.068) * 0.65
    return broad_hills + rolling_ridges + local_undulation

func _flight_height_at(x: float, z: float) -> float:
    # Flight altitude is measured above the local terrain, not world Y=0.
    return _terrain_height(x, z) + FLIGHT_ALTITUDE

func _create_terrain_mesh() -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    const GRID := 168
    var half := WORLD_SIZE
    var step := (half * 2.0) / float(GRID)
    for z_index in range(GRID):
        for x_index in range(GRID):
            var x0 := -half + float(x_index) * step
            var x1 := x0 + step
            var z0 := -half + float(z_index) * step
            var z1 := z0 + step
            var p00 := Vector3(x0, _terrain_height(x0, z0), z0)
            var p10 := Vector3(x1, _terrain_height(x1, z0), z0)
            var p01 := Vector3(x0, _terrain_height(x0, z1), z1)
            var p11 := Vector3(x1, _terrain_height(x1, z1), z1)
            surface.set_uv(Vector2(float(x_index) / float(GRID), float(z_index) / float(GRID)))
            surface.add_vertex(p00)
            surface.set_uv(Vector2(float(x_index) / float(GRID), float(z_index + 1) / float(GRID)))
            surface.add_vertex(p01)
            surface.set_uv(Vector2(float(x_index + 1) / float(GRID), float(z_index) / float(GRID)))
            surface.add_vertex(p10)
            surface.set_uv(Vector2(float(x_index + 1) / float(GRID), float(z_index) / float(GRID)))
            surface.add_vertex(p10)
            surface.set_uv(Vector2(float(x_index) / float(GRID), float(z_index + 1) / float(GRID)))
            surface.add_vertex(p01)
            surface.set_uv(Vector2(float(x_index + 1) / float(GRID), float(z_index + 1) / float(GRID)))
            surface.add_vertex(p11)
    surface.index()
    surface.generate_normals()
    return surface.commit()

func _add_multimesh_props(mesh: Mesh, material: Material, transforms: Array[Transform3D], node_name: String) -> void:
    if transforms.is_empty():
        return
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.mesh = mesh
    multi.instance_count = transforms.size()
    for i in range(transforms.size()):
        multi.set_instance_transform(i, transforms[i])
    var instance := MultiMeshInstance3D.new()
    instance.name = node_name
    instance.multimesh = multi
    instance.material_override = material
    add_child(instance)

func _build_3d_environment_props() -> void:
    var trunks: Array[Transform3D] = []
    var crowns: Array[Transform3D] = []
    var crowns_light: Array[Transform3D] = []
    var crowns_dark: Array[Transform3D] = []
    var rocks: Array[Transform3D] = []
    var structures: Array[Transform3D] = []
    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.16
    trunk_mesh.bottom_radius = 0.25
    trunk_mesh.height = 2.8
    trunk_mesh.radial_segments = 7
    var crown_mesh := CylinderMesh.new()
    crown_mesh.top_radius = 0.0
    crown_mesh.bottom_radius = 1.25
    crown_mesh.height = 3.4
    crown_mesh.radial_segments = 7
    var rock_mesh := SphereMesh.new()
    rock_mesh.radial_segments = 7
    rock_mesh.rings = 5
    var building_mesh := BoxMesh.new()
    var crystal_mesh := CylinderMesh.new()
    crystal_mesh.top_radius = 0.0
    crystal_mesh.bottom_radius = 0.9
    crystal_mesh.height = 3.8
    crystal_mesh.radial_segments = 6

    var trunk_material := StandardMaterial3D.new()
    trunk_material.albedo_color = Color(0.24, 0.12, 0.055)
    trunk_material.roughness = 1.0
    var crown_material := StandardMaterial3D.new()
    crown_material.albedo_color = Color(0.20, 0.39, 0.17)
    crown_material.roughness = 0.92
    var crown_light_material := StandardMaterial3D.new()
    crown_light_material.albedo_color = Color(0.39, 0.48, 0.20)
    crown_light_material.roughness = 0.94
    var crown_dark_material := StandardMaterial3D.new()
    crown_dark_material.albedo_color = Color(0.10, 0.25, 0.20)
    crown_dark_material.roughness = 0.96
    var rock_material := StandardMaterial3D.new()
    rock_material.albedo_color = Color(0.34, 0.37, 0.36)
    rock_material.roughness = 1.0
    var structure_material := StandardMaterial3D.new()
    structure_material.albedo_color = Color(0.36, 0.43, 0.49)
    structure_material.roughness = 0.88
    var crystal_material := StandardMaterial3D.new()
    crystal_material.albedo_color = Color(0.25, 0.62, 0.78)
    crystal_material.metallic = 0.22
    crystal_material.roughness = 0.28
    crystal_material.emission_enabled = selected_world_id == "snowy_mountains"
    crystal_material.emission = Color(0.08, 0.28, 0.55)
    crystal_material.emission_energy_multiplier = 0.65

    var forest_theme := selected_world_id in ["tropical_forest", "brazilian_wetlands"]
    var crystal_theme := selected_world_id == "snowy_mountains"
    var prop_count := 64
    for i in range(prop_count):
        var x := rng.randf_range(-WORLD_SIZE * 0.36, WORLD_SIZE * 0.36)
        var z := rng.randf_range(-WORLD_SIZE * 0.36, WORLD_SIZE * 0.36)
        if Vector2(x, z).length() < 14.0:
            x += 21.0 if x >= 0.0 else -21.0
            z += 21.0 if z >= 0.0 else -21.0
        var ground_y := _terrain_height(x, z) - 0.12
        var position := Vector3(x, ground_y, z)
        if forest_theme:
            var trunk_height := rng.randf_range(0.82, 1.2)
            trunks.append(Transform3D(Basis().scaled(Vector3.ONE * trunk_height), position + Vector3.UP * 1.35))
            var crown_transform := Transform3D(Basis().scaled(Vector3(rng.randf_range(0.8, 1.25), rng.randf_range(0.85, 1.25), rng.randf_range(0.8, 1.25))), position + Vector3.UP * rng.randf_range(3.0, 3.6))
            match i % 3:
                0:
                    crowns.append(crown_transform)
                1:
                    crowns_light.append(crown_transform)
                _:
                    crowns_dark.append(crown_transform)
        elif crystal_theme:
            var height_scale := rng.randf_range(0.65, 1.5)
            structures.append(Transform3D(Basis().scaled(Vector3.ONE * height_scale), position + Vector3.UP * 1.6))
        else:
            var rock_scale := Vector3(rng.randf_range(0.9, 2.3), rng.randf_range(0.55, 1.5), rng.randf_range(0.8, 2.0))
            rocks.append(Transform3D(Basis().scaled(rock_scale), position + Vector3.UP * 0.45))
            if selected_world_id == "brazilian_wetlands" and i % 5 == 0:
                trunks.append(Transform3D(Basis().scaled(Vector3(0.42, 1.6, 0.42)), position + Vector3.UP * 1.0))

    if forest_theme:
        _add_multimesh_props(trunk_mesh, trunk_material, trunks, "ForestTreeTrunks")
        _add_multimesh_props(crown_mesh, crown_material, crowns, "ForestTreeCanopies")
        _add_multimesh_props(crown_mesh, crown_light_material, crowns_light, "ForestTreeCanopiesSunlit")
        _add_multimesh_props(crown_mesh, crown_dark_material, crowns_dark, "ForestTreeCanopiesDeepShade")
    elif crystal_theme:
        _add_multimesh_props(crystal_mesh, crystal_material, structures, "CrystalRockFormations")
    else:
        _add_multimesh_props(rock_mesh, rock_material, rocks, "ScatteredRockFormations")
        if selected_background_id == "desert":
            var cactus_material := StandardMaterial3D.new()
            cactus_material.albedo_color = Color(0.16, 0.40, 0.18)
            _add_multimesh_props(trunk_mesh, cactus_material, trunks, "DesertCacti")

const NATURE_WORLD_SCENES := {
    "tropical_tree": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/tropical_tree.glb"),
    "palm_tree": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/palm_tree.glb"),
    "banana_plant": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/banana_plant.glb"),
    "cecropia_tree": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/cecropia_tree.glb"),
    "bush_green": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/bush_green.glb"),
    "grass_tuft_green": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/grass_tuft_green.glb"),
    "rock_large": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/rock_large.glb"),
    "reeds": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/reeds.glb"),
    "pond_with_pier": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/pond_with_pier.glb"),
    "waterfall": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/waterfall.glb"),
    "small_farmhouse": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/small_farmhouse.glb"),
    "small_farmhouse_blue": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/small_farmhouse_blue.glb"),
    "barn": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/barn.glb"),
    "weathered_barn": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/weathered_barn.glb"),
    "farm_windmill": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/farm_windmill.glb"),
    "water_tank_tower": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/water_tank_tower.glb"),
    "farm_gate": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/farm_gate.glb"),
    "broadleaf_tree": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/broadleaf_tree.glb"),
    "wire_fence": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/wire_fence.glb"),
    "pine_tree_snowy": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/pine_tree_snowy.glb"),
    "rock_snowy": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/rock_snowy.glb"),
    "bush_snowy": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/bush_snowy.glb"),
    "mountain_cabin_snowy": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/mountain_cabin_snowy.glb"),
    "stone_shelter_snowy": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/stone_shelter_snowy.glb"),
    "wooden_bridge": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/wooden_bridge.glb"),
    "concrete_dam": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/concrete_dam.glb"),
    "concrete_bridge": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/concrete_bridge.glb"),
    "stone_arch_bridge": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/stone_arch_bridge.glb"),
    "stone_retaining_wall": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/stone_retaining_wall.glb"),
    "pine_tree": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/pine_tree.glb"),
    "tunnel_portal": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/tunnel_portal.glb"),
    "railway_track_wooden_sleepers": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/railway_track_wooden_sleepers.glb"),
    "railway_track_concrete_sleepers": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/railway_track_concrete_sleepers.glb"),
    "level_crossing_signal": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/level_crossing_signal.glb"),
    "telegraph_pole": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/telegraph_pole.glb"),
    "wooden_utility_pole": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/wooden_utility_pole.glb"),
    "rock": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/rock.glb"),
    "buriti_palm": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/buriti_palm.glb"),
    "bush_dark": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/bush_dark.glb"),
    "thatched_hut": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/thatched_hut.glb"),
    "termite_mound": preload("res://downloads/nature-countryside/nature-countryside-low-poly-3d-models/models/termite_mound.glb"),
}

const NATURE_WORLD_GLTF_PATHS := {
    "kay_tree_1": "res://downloads/battle-nature/kaykit/Tree_1_A_Color1.gltf",
    "kay_tree_2": "res://downloads/battle-nature/kaykit/Tree_2_A_Color1.gltf",
    "kay_tree_3": "res://downloads/battle-nature/kaykit/Tree_3_A_Color1.gltf",
    "kay_tree_4": "res://downloads/battle-nature/kaykit/Tree_4_A_Color1.gltf",
    "kay_bush_1": "res://downloads/battle-nature/kaykit/Bush_1_A_Color1.gltf",
    "kay_bush_2": "res://downloads/battle-nature/kaykit/Bush_2_A_Color1.gltf",
    "kay_bush_3": "res://downloads/battle-nature/kaykit/Bush_3_A_Color1.gltf",
    "kay_grass_1": "res://downloads/battle-nature/kaykit/Grass_1_A_Color1.gltf",
    "kay_grass_2": "res://downloads/battle-nature/kaykit/Grass_2_A_Color1.gltf",
    "kay_rock_1": "res://downloads/battle-nature/kaykit/Rock_1_A_Color1.gltf",
    "kay_rock_2": "res://downloads/battle-nature/kaykit/Rock_2_A_Color1.gltf",
    "kay_rock_3": "res://downloads/battle-nature/kaykit/Rock_3_A_Color1.gltf",
    "mega_tree_1": "res://downloads/battle-nature/megakit/CommonTree_1.gltf",
    "mega_bush_flowers": "res://downloads/battle-nature/megakit/Bush_Common_Flowers.gltf",
    "mega_grass_tall": "res://downloads/battle-nature/megakit/Grass_Common_Tall.gltf",
    "mega_flower_group": "res://downloads/battle-nature/megakit/Flower_3_Group.gltf",
    "mega_rock_1": "res://downloads/battle-nature/megakit/Rock_Medium_1.gltf",
    "mega_mushroom": "res://downloads/battle-nature/megakit/Mushroom_Common.gltf",
}

func _disable_decorative_collisions(node: Node) -> void:
    if node is CollisionObject3D:
        var collision_object := node as CollisionObject3D
        collision_object.collision_layer = 0
        collision_object.collision_mask = 0
    if node is Area3D:
        var area := node as Area3D
        area.monitoring = false
        area.monitorable = false
    for child in node.get_children():
        _disable_decorative_collisions(child)

func _settle_nature_model_on_ground(model: Node3D, x: float, z: float) -> void:
    # Imported GLBs often have their origin at the model center, not at its feet.
    # Measure their actual transformed mesh bounds and align the lowest point to terrain.
    var lowest_y := INF
    var stack: Array[Node] = [model]
    while not stack.is_empty():
        var current: Node = stack.pop_back()
        if current is MeshInstance3D:
            var mesh_instance := current as MeshInstance3D
            if mesh_instance.mesh != null:
                var bounds := mesh_instance.get_aabb()
                for corner_index in range(8):
                    var corner := Vector3(
                        bounds.position.x + (bounds.size.x if (corner_index & 1) != 0 else 0.0),
                        bounds.position.y + (bounds.size.y if (corner_index & 2) != 0 else 0.0),
                        bounds.position.z + (bounds.size.z if (corner_index & 4) != 0 else 0.0)
                    )
                    var world_corner := mesh_instance.global_transform * corner
                    lowest_y = minf(lowest_y, world_corner.y)
        for child in current.get_children():
            stack.append(child)
    if is_finite(lowest_y):
        model.position.y += _terrain_height(x, z) - lowest_y

func _place_nature_model(model_name: String, x: float, z: float, scale_factor: float = 1.0, yaw: float = 0.0) -> void:
    var packed := NATURE_WORLD_SCENES.get(model_name) as PackedScene
    if packed == null:
        packed = nature_scenes.get(model_name) as PackedScene
    if packed == null:
        var gltf_path := String(NATURE_WORLD_GLTF_PATHS.get(model_name, ""))
        if gltf_path.is_empty():
            push_warning("[BATTLE_WORLD] Model missing from catalog: " + model_name)
            return
        # Load the supplied KayKit glTF source at runtime. This avoids relying
        # on editor-only FBX conversion and keeps its shared texture + BIN data.
        var document := GLTFDocument.new()
        var state := GLTFState.new()
        var import_error := document.append_from_file(gltf_path, state)
        if import_error != OK:
            push_warning("[BATTLE_WORLD] glTF import failed for %s: %s" % [model_name, error_string(import_error)])
            return
        var generated := document.generate_scene(state)
        if generated == null:
            push_warning("[BATTLE_WORLD] glTF scene generation failed: " + model_name)
            return
        var generated_pack := PackedScene.new()
        var pack_error := generated_pack.pack(generated)
        generated.free()
        if pack_error != OK:
            push_warning("[BATTLE_WORLD] Could not cache glTF model %s: %s" % [model_name, error_string(pack_error)])
            return
        nature_scenes[model_name] = generated_pack
        packed = generated_pack
    var instance := packed.instantiate()
    if not instance is Node3D:
        instance.queue_free()
        push_warning("[BATTLE_WORLD] Model root is not Node3D: " + model_name)
        return
    var model := instance as Node3D
    model.position = Vector3(x, _terrain_height(x, z), z)
    model.rotation.y = yaw
    model.scale = Vector3.ONE * scale_factor
    _repair_missing_model_materials(model, model_name)
    _disable_decorative_collisions(model)
    add_child(model)
    _settle_nature_model_on_ground(model, x, z)

func _scatter_nature_model(model_name: String, count: int, min_scale: float = 0.85, max_scale: float = 1.12, min_radius: float = 14.0) -> void:
    # Fill the complete playable landscape, including the outer skyline ring.
    # A small inner share preserves room around the dragon; most scenery sits
    # in the middle and far rings so the camera never looks over an empty plain.
    for index in range(count):
        var angle := rng.randf_range(0.0, TAU)
        var distribution := rng.randf()
        var radius := 0.0
        if distribution < 0.18:
            radius = rng.randf_range(maxf(min_radius, 22.0), 88.0)
        elif distribution < 0.52:
            radius = rng.randf_range(88.0, 205.0)
        elif distribution < 0.84:
            radius = rng.randf_range(205.0, 315.0)
        else:
            radius = rng.randf_range(315.0, 392.0)
        var x := cos(angle) * radius
        var z := sin(angle) * radius
        var distance_scale := 1.0
        if radius > 205.0:
            distance_scale = rng.randf_range(0.78, 0.98)
        _place_nature_model(model_name, x, z, rng.randf_range(min_scale, max_scale) * distance_scale, rng.randf_range(0.0, TAU))

func _build_nature_world() -> void:
    print("[BATTLE_WORLD] Loading selected arena: ", selected_world_id)
    match selected_world_id:
        "tropical_forest":
            # Layered canopy, understory, ground cover and rock clusters make
            # the full play area read as a forest instead of isolated props.
            _scatter_nature_model("tropical_tree", 22, 1.45, 1.95)
            _scatter_nature_model("palm_tree", 10, 1.45, 1.90)
            _scatter_nature_model("banana_plant", 12, 1.25, 1.65)
            _scatter_nature_model("cecropia_tree", 9, 1.40, 1.85)
            _scatter_nature_model("bush_green", 20, 1.20, 1.65)
            _scatter_nature_model("grass_tuft_green", 28, 1.10, 1.65)
            _scatter_nature_model("rock_large", 8, 1.45, 2.15)
            _scatter_nature_model("reeds", 12, 1.15, 1.55)
            _scatter_nature_model("kay_tree_1", 6, 1.65, 2.05)
            _scatter_nature_model("kay_tree_2", 6, 1.65, 2.05)
            _scatter_nature_model("kay_tree_3", 6, 1.65, 2.05)
            _scatter_nature_model("kay_tree_4", 6, 1.65, 2.05)
            _scatter_nature_model("kay_bush_1", 6, 0.82, 1.12)
            _scatter_nature_model("kay_bush_2", 6, 0.82, 1.12)
            _scatter_nature_model("kay_bush_3", 6, 0.82, 1.12)
            _scatter_nature_model("kay_grass_1", 12, 0.78, 1.18)
            _scatter_nature_model("kay_grass_2", 12, 0.78, 1.18)
            _scatter_nature_model("kay_rock_1", 3, 0.72, 1.08)
            _scatter_nature_model("kay_rock_2", 3, 0.72, 1.08)
            _scatter_nature_model("kay_rock_3", 3, 0.72, 1.08)
            _scatter_nature_model("mega_tree_1", 8, 1.55, 1.95)
            _scatter_nature_model("mega_bush_flowers", 5, 0.85, 1.15)
            _scatter_nature_model("mega_grass_tall", 6, 0.85, 1.20)
            _scatter_nature_model("mega_flower_group", 6, 0.85, 1.15)
            _scatter_nature_model("mega_rock_1", 4, 0.75, 1.10)
            _scatter_nature_model("mega_mushroom", 8, 0.90, 1.25)
            _scatter_nature_model("mega_tree_1", 10, 1.45, 1.85)
            _scatter_nature_model("kay_tree_1", 8, 1.55, 1.95)
            _scatter_nature_model("kay_tree_2", 8, 1.55, 1.95)
            _scatter_nature_model("kay_tree_3", 8, 1.55, 1.95)
            _scatter_nature_model("kay_tree_4", 8, 1.55, 1.95)
            _place_nature_model("pond_with_pier", -30.0, -42.0, 1.25, 0.25)
            _place_nature_model("waterfall", 34.0, -50.0, 1.35, PI)
            _place_nature_model("wooden_bridge", 0.0, -72.0, 1.15, 0.0)
        "farm_village":
            _place_nature_model("small_farmhouse", -48.0, -58.0, 1.25)
            _place_nature_model("small_farmhouse_blue", 48.0, -66.0, 1.20, PI)
            _place_nature_model("barn", -72.0, 52.0, 1.15)
            _place_nature_model("weathered_barn", 72.0, 54.0, 1.1, PI)
            _place_nature_model("farm_windmill", 0.0, -104.0, 1.1)
            _place_nature_model("water_tank_tower", 98.0, -30.0, 1.0)
            _place_nature_model("farm_gate", -8.0, 62.0, 1.0)
            _scatter_nature_model("broadleaf_tree", 18, 0.90, 1.15)
            _scatter_nature_model("bush_green", 20, 0.90, 1.20)
            _scatter_nature_model("grass_tuft_green", 28, 0.90, 1.20)
            _scatter_nature_model("wire_fence", 16, 0.85, 1.05)
            # Newly supplied KayKit + MegaKit models are used in the village
            # tree lines, hedges, grass margins and rocky field edges.
            _scatter_nature_model("kay_tree_1", 8, 1.35, 1.70)
            _scatter_nature_model("kay_tree_2", 8, 1.35, 1.70)
            _scatter_nature_model("kay_tree_3", 8, 1.35, 1.70)
            _scatter_nature_model("kay_tree_4", 8, 1.35, 1.70)
            _scatter_nature_model("kay_bush_1", 8, 0.80, 1.05)
            _scatter_nature_model("kay_bush_2", 8, 0.80, 1.05)
            _scatter_nature_model("mega_tree_1", 12, 1.40, 1.75)
            _scatter_nature_model("mega_bush_flowers", 10, 0.80, 1.10)
            _scatter_nature_model("mega_grass_tall", 14, 0.80, 1.10)
            _scatter_nature_model("mega_flower_group", 10, 0.80, 1.10)
            _scatter_nature_model("mega_rock_1", 8, 0.75, 1.05)
        "snowy_mountains":
            _scatter_nature_model("pine_tree_snowy", 30, 0.88, 1.18)
            _scatter_nature_model("rock_snowy", 18, 0.85, 1.25)
            _scatter_nature_model("bush_snowy", 16, 0.85, 1.15)
            _place_nature_model("mountain_cabin_snowy", 54.0, -70.0, 1.15)
            _place_nature_model("stone_shelter_snowy", -68.0, 48.0, 1.0)
            _place_nature_model("stone_shelter_snowy", 72.0, 52.0, 0.92, PI * 0.5)
        "river_waterfall":
            _place_nature_model("pond_with_pier", -52.0, -72.0, 1.2, 0.25)
            _place_nature_model("waterfall", 48.0, -100.0, 1.15, PI)
            _place_nature_model("wooden_bridge", 0.0, 72.0, 1.2)
            _scatter_nature_model("reeds", 26, 0.90, 1.25)
            _scatter_nature_model("rock_large", 15, 0.80, 1.20)
            _scatter_nature_model("broadleaf_tree", 18, 0.90, 1.15)
            _scatter_nature_model("bush_green", 20, 0.90, 1.20)
            _scatter_nature_model("kay_tree_1", 7, 1.30, 1.65)
            _scatter_nature_model("kay_tree_2", 7, 1.30, 1.65)
            _scatter_nature_model("kay_tree_3", 7, 1.30, 1.65)
            _scatter_nature_model("kay_tree_4", 7, 1.30, 1.65)
            _scatter_nature_model("kay_bush_1", 8, 0.78, 1.05)
            _scatter_nature_model("mega_tree_1", 10, 1.35, 1.70)
            _scatter_nature_model("mega_rock_1", 10, 0.80, 1.10)
            _scatter_nature_model("mega_grass_tall", 12, 0.78, 1.05)
        "bridges_dam":
            _place_nature_model("concrete_dam", 0.0, -105.0, 1.15)
            _place_nature_model("concrete_bridge", -62.0, 54.0, 1.15, PI * 0.5)
            _place_nature_model("stone_arch_bridge", 62.0, 58.0, 1.0, PI * 0.5)
            _place_nature_model("stone_retaining_wall", -104.0, -20.0, 1.0)
            _place_nature_model("stone_retaining_wall", 104.0, 20.0, 1.0, PI)
            _scatter_nature_model("rock_large", 22, 0.85, 1.25)
            _scatter_nature_model("pine_tree", 16, 0.90, 1.10)
            _scatter_nature_model("grass_tuft_green", 24, 0.90, 1.20)
            _scatter_nature_model("kay_tree_1", 8, 1.30, 1.65)
            _scatter_nature_model("kay_tree_2", 8, 1.30, 1.65)
            _scatter_nature_model("kay_tree_3", 8, 1.30, 1.65)
            _scatter_nature_model("kay_tree_4", 8, 1.30, 1.65)
            _scatter_nature_model("kay_rock_1", 6, 0.78, 1.12)
            _scatter_nature_model("kay_rock_2", 6, 0.78, 1.12)
            _scatter_nature_model("mega_tree_1", 10, 1.35, 1.70)
            _scatter_nature_model("mega_rock_1", 8, 0.78, 1.10)
            _scatter_nature_model("mega_grass_tall", 12, 0.78, 1.05)
        "railway_tunnel":
            _place_nature_model("tunnel_portal", 0.0, -112.0, 1.15)
            _place_nature_model("railway_track_wooden_sleepers", 0.0, -58.0, 1.0)
            _place_nature_model("railway_track_concrete_sleepers", 0.0, 36.0, 1.0)
            _place_nature_model("level_crossing_signal", 10.0, 24.0, 1.0)
            _place_nature_model("telegraph_pole", -18.0, -62.0, 1.0)
            _place_nature_model("wooden_utility_pole", 18.0, 72.0, 1.0)
            _scatter_nature_model("pine_tree", 20, 0.85, 1.15)
            _scatter_nature_model("bush_green", 18, 0.90, 1.15)
            _scatter_nature_model("rock", 18, 0.90, 1.25)
            _scatter_nature_model("kay_tree_1", 7, 1.30, 1.65)
            _scatter_nature_model("kay_tree_2", 7, 1.30, 1.65)
            _scatter_nature_model("kay_tree_3", 7, 1.30, 1.65)
            _scatter_nature_model("kay_tree_4", 7, 1.30, 1.65)
            _scatter_nature_model("kay_bush_1", 8, 0.78, 1.05)
            _scatter_nature_model("mega_tree_1", 10, 1.35, 1.70)
            _scatter_nature_model("mega_bush_flowers", 8, 0.78, 1.05)
            _scatter_nature_model("mega_grass_tall", 12, 0.78, 1.05)
            _scatter_nature_model("mega_rock_1", 7, 0.78, 1.08)
        "brazilian_wetlands":
            _scatter_nature_model("buriti_palm", 20, 0.85, 1.15)
            _scatter_nature_model("cecropia_tree", 15, 0.90, 1.15)
            _scatter_nature_model("banana_plant", 12, 0.90, 1.15)
            _scatter_nature_model("bush_dark", 20, 0.90, 1.20)
            _scatter_nature_model("reeds", 22, 0.90, 1.20)
            _scatter_nature_model("rock", 16, 0.85, 1.20)
            _scatter_nature_model("kay_tree_1", 8, 1.35, 1.70)
            _scatter_nature_model("kay_tree_2", 8, 1.35, 1.70)
            _scatter_nature_model("kay_tree_3", 8, 1.35, 1.70)
            _scatter_nature_model("kay_tree_4", 8, 1.35, 1.70)
            _scatter_nature_model("kay_bush_1", 8, 0.80, 1.08)
            _scatter_nature_model("mega_tree_1", 12, 1.35, 1.70)
            _scatter_nature_model("mega_bush_flowers", 10, 0.80, 1.08)
            _scatter_nature_model("mega_grass_tall", 12, 0.80, 1.08)
            _scatter_nature_model("mega_rock_1", 8, 0.78, 1.10)
            _place_nature_model("thatched_hut", -56.0, -72.0, 1.15)
            _place_nature_model("pond_with_pier", 54.0, -84.0, 1.0, PI)
            _place_nature_model("termite_mound", 74.0, 56.0, 1.1)
        _:
            selected_world_id = "tropical_forest"
            _build_nature_world()

func _build_stage_obstacles() -> void:
    stage_obstacles.clear()
    if not dragon_stage_mode or dragon_stage_obstacle_count <= 0:
        return
    for i in range(dragon_stage_obstacle_count):
        var position := Vector3.ZERO
        var attempts := 0
        while attempts < 30:
            position = Vector3(rng.randf_range(-150.0, 150.0), 0.0, rng.randf_range(-150.0, 150.0))
            if Vector2(position.x, position.z).length() > 32.0:
                break
            attempts += 1
        var radius := rng.randf_range(1.8, 3.2)
        var rock := _make_sphere(radius, Color(0.34, 0.31, 0.27).lerp(Color(0.52, 0.47, 0.39), rng.randf()))
        rock.name = "StageObstacle_%02d" % i
        rock.position = Vector3(position.x, _terrain_height(position.x, position.z) + radius * 0.48, position.z)
        rock.scale = Vector3(rng.randf_range(1.0, 1.45), rng.randf_range(0.72, 1.05), rng.randf_range(0.95, 1.4))
        add_child(rock)
        stage_obstacles.append({"position": position, "radius": radius * 1.15})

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
    player.position = Vector3(0.0, _flight_height_at(0.0, 0.0), 0.0)
    player_dragon_visual = _create_dragon_visual(player, _player_dragon_model_for_id(selected_dragon_id), 1.20)
    if player_dragon_visual != null:
        _play_dragon_animation(player_dragon_visual)
        player_animation_player = player_dragon_visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
        if is_instance_valid(player_animation_player):
            # Let authored animation evaluate first; procedural spine/leg poses
            # are applied afterward by this controller in the same frame.
            player_animation_player.process_priority = -10
        _cache_player_motion_clips()
        _collect_player_leg_bones()
    if player_dragon_visual != null:
        # Preserve authored textures; only color untextured white surfaces by dragon species.
        var player_model_path := _player_dragon_model_for_id(selected_dragon_id)
        _repair_untextured_dragon_materials(player_dragon_visual, player_model_path)
        # When a model contains separate decorative body spheres, replace them
        # with one continuous path-following body that grows with collected food.
        var body_color := _get_dragon_body_color(player_dragon_visual, _dragon_palette_color(player_model_path))
        var hidden_body_parts := _hide_embedded_dragon_body(player_dragon_visual)
        if hidden_body_parts > 0:
            player_body_mesh = _create_dragon_body_mesh(body_color)
            print("[DRAGON_BODY] continuous body enabled; replaced_parts=", hidden_body_parts)
        else:
            print("[DRAGON_BODY] model has no replaceable body segments; keeping authored body.")
        # Imported dragon pivots differ between species. Align the visible
        # mesh bounds to the player root after hidden body pieces are removed.
        player_visual_ground_offset = _settle_dragon_visual_on_root(player_dragon_visual, player)
    if player_dragon_visual == null:
        var fallback := _make_sphere(0.72, selected_skin_color)
        fallback.position.y = 0.7
        player.add_child(fallback)
    for i in range(PLAYER_START_SIZE):
        _add_player_segment()
    player_path.clear()
    for i in range(180):
        player_path.append(Vector3(0, FLIGHT_ALTITUDE + 0.48, float(i) * 0.12))
    # Keep the dragon's authored body meshes visible. The extra procedural
    # tube previously rendered beneath the model as a detached green line.
    # player_path remains active for movement history and save/restore.

func _create_dragon_visual(parent: Node3D, model_path: String, model_scale: float) -> Node3D:
    var packed := load(model_path) as PackedScene
    if packed == null:
        push_error("DRAGON_MODEL_LOAD_FAILED: " + model_path)
        return null
    var visual := packed.instantiate() as Node3D
    if visual == null:
        push_error("DRAGON_MODEL_ROOT_INVALID: " + model_path)
        return null
    visual.name = "AnimatedFullBodyDragon"
    visual.scale = Vector3.ONE * model_scale
    # Vinish GLBs face +Z; the gameplay root faces -Z toward its direction.
    visual.rotation.y = PI
    parent.add_child(visual)
    return visual

func _settle_dragon_visual_on_root(visual: Node3D, root: Node3D) -> float:
    if not is_instance_valid(visual) or not is_instance_valid(root):
        return 0.0
    visual.force_update_transform()
    var lowest_y := INF
    var stack: Array[Node] = [visual]
    while not stack.is_empty():
        var current: Node = stack.pop_back()
        if current is MeshInstance3D:
            var mesh_instance := current as MeshInstance3D
            if mesh_instance.visible and mesh_instance.mesh != null:
                mesh_instance.force_update_transform()
                var bounds := mesh_instance.get_aabb()
                for corner_index in range(8):
                    var corner := Vector3(
                        bounds.position.x + (bounds.size.x if (corner_index & 1) != 0 else 0.0),
                        bounds.position.y + (bounds.size.y if (corner_index & 2) != 0 else 0.0),
                        bounds.position.z + (bounds.size.z if (corner_index & 4) != 0 else 0.0)
                    )
                    var world_corner := mesh_instance.global_transform * corner
                    lowest_y = minf(lowest_y, world_corner.y)
        for child in current.get_children():
            stack.append(child)
    if is_finite(lowest_y):
        # The dragon root represents its ground/flight reference height.
        # Correct the imported model pivot once at spawn, not every frame.
        var correction := root.global_position.y - lowest_y
        visual.position.y = correction
        print("[DRAGON_GROUND] visual aligned to root; offset=", correction)
        return correction
    return 0.0

func _dragon_palette_color(model_path: String) -> Color:
    var key := model_path.to_lower()
    if "fire" in key:
        return Color(0.72, 0.16, 0.09)
    if "ice" in key:
        return Color(0.28, 0.66, 0.86)
    if "forest" in key:
        return Color(0.35, 0.48, 0.19)
    if "wyvern" in key:
        return Color(0.48, 0.29, 0.58)
    if "sea" in key:
        return Color(0.10, 0.48, 0.58)
    if "shadow" in key:
        return Color(0.25, 0.22, 0.34)
    if "bone" in key:
        return Color(0.72, 0.61, 0.43)
    if "eastern" in key or "hydra" in key:
        return Color(0.72, 0.34, 0.12)
    if "saddled" in key:
        return Color(0.48, 0.30, 0.18)
    if "hatchling" in key:
        return Color(0.82, 0.56, 0.20)
    return Color(0.48, 0.31, 0.24)

func _create_dragon_detail_texture() -> Texture2D:
    if dragon_detail_texture != null:
        return dragon_detail_texture
    # Subtle organic mottling prevents fallback-colored GLB surfaces from
    # looking like a single flat paint layer while retaining species colors.
    var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
    var broad := FastNoiseLite.new()
    broad.seed = 731
    broad.noise_type = FastNoiseLite.TYPE_SIMPLEX
    broad.frequency = 0.035
    var scales := FastNoiseLite.new()
    scales.seed = 1947
    scales.noise_type = FastNoiseLite.TYPE_CELLULAR
    scales.frequency = 0.105
    var fine := FastNoiseLite.new()
    fine.seed = 2903
    fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
    fine.frequency = 0.24
    for y in range(128):
        for x in range(128):
            var variation := broad.get_noise_2d(float(x), float(y)) * 0.075
            variation += scales.get_noise_2d(float(x), float(y)) * 0.035
            variation += fine.get_noise_2d(float(x), float(y)) * 0.018
            var value := clampf(0.94 + variation, 0.78, 1.08)
            image.set_pixel(x, y, Color(value, value, value, 1.0))
    dragon_detail_texture = ImageTexture.create_from_image(image)
    return dragon_detail_texture

func _repair_untextured_dragon_materials(node: Node, model_path: String) -> void:
    if node is MeshInstance3D:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh != null:
            # Apply the species color as the material base, not as a weak
            # blend with a white GLB default. Keep authored albedo textures
            # so scales, markings and painted details remain visible.
            var global_material := mesh_instance.material_override
            mesh_instance.material_override = null
            var palette := _dragon_palette_color(model_path)
            var colored_surfaces := 0
            for surface_index in range(mesh_instance.mesh.get_surface_count()):
                var source: Material = global_material
                if source == null:
                    source = mesh_instance.get_active_material(surface_index)
                var material := StandardMaterial3D.new()
                if source is BaseMaterial3D:
                    var duplicated := (source as BaseMaterial3D).duplicate() as BaseMaterial3D
                    if duplicated is StandardMaterial3D:
                        material = duplicated as StandardMaterial3D
                # Multiplying the existing texture by the palette preserves
                # its detail while ensuring white/default surfaces take color.
                material.albedo_color = palette
                if material.albedo_texture == null:
                    material.albedo_texture = _create_dragon_detail_texture()
                    material.uv1_scale = Vector3(3.0, 3.0, 1.0)
                # Prevent a white emissive map from washing the species color out.
                material.emission_enabled = false
                material.metallic = minf(material.metallic, 0.08)
                material.roughness = maxf(material.roughness, 0.72)
                mesh_instance.set_surface_override_material(surface_index, material)
                colored_surfaces += 1
            if colored_surfaces > 0:
                print("[DRAGON_COLOR] species palette applied: ", mesh_instance.name,
                    " surfaces=", colored_surfaces, " color=", palette)
    for child in node.get_children():
        _repair_untextured_dragon_materials(child, model_path)

func _apply_skin_tint_recursive(node: Node) -> void:
    # Tint every mesh, including a mesh used as the imported scene root.
    # Remove scene-wide overrides so they cannot mask the starter's emerald color.
    if node is MeshInstance3D:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh != null:
            var global_material := mesh_instance.material_override
            mesh_instance.material_override = null
            for surface_index in range(mesh_instance.mesh.get_surface_count()):
                var source_material: Material = global_material
                if source_material == null:
                    source_material = mesh_instance.get_active_material(surface_index)
                var tinted_material: BaseMaterial3D = StandardMaterial3D.new()
                if source_material is BaseMaterial3D:
                    var duplicated := (source_material as BaseMaterial3D).duplicate() as BaseMaterial3D
                    if duplicated != null:
                        tinted_material = duplicated
                tinted_material.albedo_color = Color(0.25, 0.42, 0.24, 1.0)
                # Imported dragon materials may carry emissive maps; disable
                # emission on the starter tint to prevent the neon-green glow.
                tinted_material.emission_enabled = false
                tinted_material.metallic = 0.0
                tinted_material.roughness = maxf(tinted_material.roughness, 0.78)
                mesh_instance.set_surface_override_material(surface_index, tinted_material)
            print("[BATTLE_DRAGON] Emerald tint applied: ", mesh_instance.name,
                " surfaces=", mesh_instance.mesh.get_surface_count(), " color=#4caf50")
    for child in node.get_children():
        _apply_skin_tint_recursive(child)

func _player_dragon_model_for_id(dragon_id: String) -> String:
    var models := {
        "wyvern": "pack1/dragons/wyvern.glb",
        "fire": "pack1/dragons/fire-dragon.glb",
        "ice": "pack1/dragons/ice-dragon.glb",
        "eastern": "pack1/dragons/eastern-dragon.glb",
        "saddled": "pack1/dragons/saddled-drake.glb",
        "sleeping": "pack1/dragons/sleeping-dragon.glb",
        "forest": "pack2/dragons/forest-dragon.glb",
        "sea": "pack2/dragons/sea-dragon.glb",
        "shadow": "pack2/dragons/shadow-dragon.glb",
        "bone": "pack2/dragons/bone-dragon.glb",
        "hydra": "pack2/dragons/three-headed-hydra.glb",
        "hatchling": "pack2/dragons/dragon-hatchling.glb"
    }
    return "res://godot_battle/assets/external/dragons/" + str(models.get(dragon_id, models["wyvern"]))

func _play_dragon_animation(visual: Node3D, allow_flight: bool = true) -> bool:
    var animation_player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
    var is_player_visual := visual.get_parent() == player
    var player_has_flight_clip := false
    if animation_player != null:
        var clips := animation_player.get_animation_list()
        # Flight clips in some GLBs are imported as one-shots. Force looping
        # so the wings keep flapping for the entire match.
        for clip in clips:
            var lower_name := String(clip).to_lower()
            if allow_flight and (lower_name.contains("fly") or lower_name.contains("flight")):
                var flight_animation := animation_player.get_animation(clip)
                if flight_animation != null:
                    flight_animation.loop_mode = Animation.LOOP_LINEAR
                animation_player.play(clip)
                animation_player.advance(0.0)
                player_has_flight_clip = true
                break
        if not player_has_flight_clip:
            for motion in ["walk", "run", "swim", "move", "locomotion"]:
                for clip in clips:
                    if String(clip).to_lower().contains(motion):
                        var motion_animation := animation_player.get_animation(clip)
                        if motion_animation != null:
                            motion_animation.loop_mode = Animation.LOOP_LINEAR
                        animation_player.play(clip)
                        animation_player.advance(0.0)
                        break
                if animation_player.is_playing():
                    break
            if not animation_player.is_playing():
                for clip in clips:
                    var lower_name := String(clip).to_lower()
                    if lower_name.contains("idle") or lower_name.contains("breath"):
                        var idle_animation := animation_player.get_animation(clip)
                        if idle_animation != null:
                            idle_animation.loop_mode = Animation.LOOP_LINEAR
                        animation_player.play(clip)
                        break
                if not animation_player.is_playing() and not clips.is_empty():
                    var first_animation := animation_player.get_animation(clips[0])
                    if first_animation != null:
                        first_animation.loop_mode = Animation.LOOP_LINEAR
                    animation_player.play(clips[0])
    # Enemy dragons must not overwrite the player's wing-animation state.
    if is_player_visual:
        has_flight_animation = player_has_flight_clip
        _setup_procedural_wings(visual)
    return player_has_flight_clip

func _collect_procedural_wings(visual: Node3D) -> Dictionary:
    var skeleton: Skeleton3D
    var skeleton_nodes := visual.find_children("*", "Skeleton3D", true, false)
    if not skeleton_nodes.is_empty():
        skeleton = skeleton_nodes[0] as Skeleton3D
    var bones: Array[Dictionary] = []
    if skeleton == null:
        return {"skeleton": null, "bones": bones}
    for bone_index in range(skeleton.get_bone_count()):
        var bone_name := skeleton.get_bone_name(bone_index).to_lower()
        var is_left := bone_name.contains("left") or bone_name.ends_with("_l") or bone_name.ends_with(".l")
        var is_right := bone_name.contains("right") or bone_name.ends_with("_r") or bone_name.ends_with(".r")
        if bone_name.contains("wing") and (is_left or is_right):
            bones.append({"index": bone_index, "base": skeleton.get_bone_pose_rotation(bone_index), "side": -1.0 if is_left else 1.0})
    return {"skeleton": skeleton, "bones": bones}

func _setup_procedural_wings(visual: Node3D) -> void:
    var data := _collect_procedural_wings(visual)
    wing_skeleton = data["skeleton"]
    wing_bones = data["bones"]
    if wing_bones.is_empty():
        push_warning("[DRAGON_WINGS] Player model has no detectable wing bones; authored flight animation is required.")
    else:
        print("[DRAGON_WINGS] Player procedural wing bones ready: ", wing_bones.size())

func _animate_procedural_wings(delta: float) -> void:
    if has_flight_animation or wing_skeleton == null or wing_bones.is_empty():
        return
    var rate := 1.25
    var strength := 0.62
    if flight_state == DragonFlightState.DESCENDING:
        rate = 2.8
        strength = 0.78
    elif flight_state == DragonFlightState.GROUNDED:
        rate = 0.35
        strength = 0.18
    elif flight_state == DragonFlightState.TAKING_OFF:
        rate = 3.0
        strength = 0.82
    elif turbo_active:
        rate = 2.0
    wing_phase = fposmod(wing_phase + delta * TAU * rate, TAU)
    var flap := sin(wing_phase) * strength
    for wing_data in wing_bones:
        var bone_index: int = wing_data["index"]
        var base_rotation: Quaternion = wing_data["base"]
        var side: float = wing_data["side"]
        var flap_rotation := Quaternion(Vector3.RIGHT, flap * side)
        wing_skeleton.set_bone_pose_rotation(bone_index, base_rotation * flap_rotation)

func _collect_dragon_leg_bones(visual: Node3D) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    if visual == null:
        return result
    var skeleton_nodes := visual.find_children("*", "Skeleton3D", true, false)
    if skeleton_nodes.is_empty():
        return result
    var skeleton := skeleton_nodes[0] as Skeleton3D
    for bone_index in range(skeleton.get_bone_count()):
        var bone_name := skeleton.get_bone_name(bone_index).to_lower()
        var is_leg := bone_name.contains("leg") or bone_name.contains("foot") or bone_name.contains("ankle") or bone_name.contains("thigh") or bone_name.contains("limb") or bone_name.contains("paw")
        if not is_leg:
            continue
        var is_left := bone_name.contains("left") or bone_name.ends_with("_l") or bone_name.ends_with(".l")
        var is_right := bone_name.contains("right") or bone_name.ends_with("_r") or bone_name.ends_with(".r")
        var side := -1.0 if is_left else 1.0 if is_right else (-1.0 if bone_index % 2 == 0 else 1.0)
        result.append({"skeleton": skeleton, "index": bone_index, "base": skeleton.get_bone_pose_rotation(bone_index), "side": side, "hind": bone_name.contains("hind") or bone_name.contains("back") or bone_name.contains("rear")})
    return result

func _animate_enemy_ground_motion(enemy: Dictionary, delta: float, move_speed: float) -> void:
    var bones: Array = enemy.get("leg_bones", [])
    var animation_player := enemy.get("animation_player") as AnimationPlayer
    var walk_clip := String(enemy.get("ground_walk_clip", ""))
    if not walk_clip.is_empty() and is_instance_valid(animation_player):
        if animation_player.current_animation != walk_clip or not animation_player.is_playing():
            var animation := animation_player.get_animation(walk_clip)
            if animation != null:
                animation.loop_mode = Animation.LOOP_LINEAR
            animation_player.play(walk_clip)
        animation_player.speed_scale = clampf(move_speed / 4.4, 0.65, 1.5)
        return
    if is_instance_valid(animation_player) and animation_player.is_playing():
        animation_player.stop()
    if bones.is_empty():
        return
    var phase := fposmod(float(enemy.get("ground_phase", 0.0)) + delta * move_speed * 1.35, TAU)
    enemy["ground_phase"] = phase
    var blend := 1.0 - exp(-12.0 * delta)
    for leg in bones:
        var skeleton := leg["skeleton"] as Skeleton3D
        if not is_instance_valid(skeleton):
            continue
        var index := int(leg["index"])
        var side := float(leg["side"])
        var phase_offset := (0.0 if side < 0.0 else PI) + (PI if bool(leg["hind"]) else 0.0)
        var stride := sin(phase + phase_offset)
        var base: Quaternion = leg["base"]
        var target := base * Quaternion(Vector3.RIGHT, stride * 0.42)
        skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index).slerp(target, blend))

func _animate_enemy_procedural_wings(enemy: Dictionary, delta: float) -> void:
    if bool(enemy.get("has_flight_animation", false)):
        return
    var skeleton := enemy.get("wing_skeleton") as Skeleton3D
    var bones: Array = enemy.get("wing_bones", [])
    if not is_instance_valid(skeleton) or bones.is_empty():
        return
    var flap_rate := 1.5 if bool(enemy.get("airborne", false)) else 0.35
    var flap_strength := 0.66 if bool(enemy.get("airborne", false)) else 0.12
    var phase := fposmod(float(enemy.get("wing_phase", 0.0)) + delta * TAU * flap_rate, TAU)
    enemy["wing_phase"] = phase
    var flap := sin(phase) * flap_strength
    for wing_data in bones:
        var bone_index: int = wing_data["index"]
        var base_rotation: Quaternion = wing_data["base"]
        var side: float = wing_data["side"]
        skeleton.set_bone_pose_rotation(bone_index, base_rotation * Quaternion(Vector3.RIGHT, flap * side))

func _add_player_segment() -> void:
    # Logical growth only. The visible body is one continuous procedural mesh.
    player_segments.append(player_segments.size())

func _build_enemies() -> void:
    for i in range(dragon_enemy_count):
        var root := Node3D.new()
        root.name = "EnemyDragon_%d" % i
        add_child(root)
        var airborne := (i % 2) == 1
        root.position = _random_enemy_spawn_position(airborne)
        var model_path: String = ENEMY_DRAGON_MODELS[i % ENEMY_DRAGON_MODELS.size()]
        var visual := _create_dragon_visual(root, model_path, 0.76)
        if visual != null:
            # Give untextured/white enemy surfaces their species palette while
            # preserving authored albedo textures and painted material details.
            _repair_untextured_dragon_materials(visual, model_path)
        var has_flight_clip := visual != null and _play_dragon_animation(visual, airborne)
        var wing_data := _collect_procedural_wings(visual) if visual != null and not has_flight_clip else {"skeleton": null, "bones": []}
        var enemy_animation_player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer if visual != null else null
        var enemy_leg_bones := _collect_dragon_leg_bones(visual)
        var enemy_walk_clip := ""
        if is_instance_valid(enemy_animation_player):
            for clip in enemy_animation_player.get_animation_list():
                var clip_name := String(clip).to_lower()
                if clip_name.contains("walk") or clip_name.contains("run") or clip_name.contains("locomotion"):
                    enemy_walk_clip = String(clip)
                    break
        if visual == null:
            var fallback := _make_sphere(0.62, Color.from_hsv(float(i) / float(maxi(1, dragon_enemy_count)), 0.78, 0.95))
            fallback.position.y = 0.65
            root.add_child(fallback)
        # Campaign enemies must not spawn larger than the player's initial body.
        # Difficulty scales pursuit pressure and objectives, not an unavoidable first collision.
        var count := mini(dragon_enemy_start_size + i % 4, PLAYER_START_SIZE - 1) if dragon_stage_mode else dragon_enemy_start_size + i % 4
        enemies.append({
            "root": root,
            "visual": visual,
            "airborne": airborne,
            "flight_mode": "flying" if airborne else "grounded",
            "animation_player": enemy_animation_player,
            "leg_bones": enemy_leg_bones,
            "ground_walk_clip": enemy_walk_clip,
            "ground_phase": rng.randf_range(0.0, TAU),
            "base_altitude": root.position.y,
            "flight_offset": 0.0,
            "flight_target_altitude": root.position.y,
            "pursuit_altitude_offset": rng.randf_range(-1.8, 1.8),
            "flight_change_timer": rng.randf_range(0.5, 2.0),
            "wing_skeleton": wing_data["skeleton"],
            "wing_bones": wing_data["bones"],
            "wing_phase": rng.randf_range(0.0, TAU),
            "has_flight_animation": has_flight_clip,
            "segments": range(count),
            "path": [root.position + Vector3(0, 0.48, 0)],
            "direction": Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(),
            "roasted": false,
            "size": count,
            "fire_cooldown": rng.randf_range(0.4, 1.8)
        })

func _build_food() -> void:
    var food_count := dragon_stage_food_limit if dragon_stage_mode else FOOD_LIMIT
    for i in range(food_count):
        _spawn_food()

func _fruit_piece(parent: Node3D, mesh: Mesh, color: Color, piece_name: String) -> MeshInstance3D:
    var piece := MeshInstance3D.new()
    piece.name = piece_name
    piece.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.68
    material.metallic = 0.0
    piece.material_override = material
    parent.add_child(piece)
    return piece

func _make_fruit() -> Node3D:
    var fruit := Node3D.new()
    fruit.name = "LargeFruit"
    var kind := rng.randi_range(0, 3)
    var body_mesh := SphereMesh.new()
    body_mesh.radial_segments = 20
    body_mesh.rings = 14
    var body: MeshInstance3D
    if kind == 0:
        # Red apple: broad, slightly flattened, with a visible green leaf.
        body_mesh.radius = 0.72
        body_mesh.height = 1.22
        body = _fruit_piece(fruit, body_mesh, Color(0.88, 0.055, 0.035), "RedApple")
        body.scale = Vector3(1.0, 0.88, 1.0)
        var stem_mesh := CylinderMesh.new()
        stem_mesh.top_radius = 0.045
        stem_mesh.bottom_radius = 0.055
        stem_mesh.height = 0.24
        var stem := _fruit_piece(fruit, stem_mesh, Color(0.25, 0.12, 0.045), "AppleStem")
        stem.position.y = 0.65
        var leaf_mesh := SphereMesh.new()
        leaf_mesh.radius = 0.23
        leaf_mesh.height = 0.10
        var leaf := _fruit_piece(fruit, leaf_mesh, Color(0.12, 0.48, 0.08), "AppleLeaf")
        leaf.position = Vector3(0.20, 0.72, 0.0)
        leaf.rotation.z = -0.45
        leaf.scale = Vector3(1.35, 0.55, 0.65)
    elif kind == 1:
        # Orange: large round citrus fruit with a small green crown.
        body_mesh.radius = 0.68
        body_mesh.height = 1.30
        body = _fruit_piece(fruit, body_mesh, Color(1.0, 0.38, 0.025), "Orange")
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = 0.13
        crown_mesh.height = 0.08
        var crown := _fruit_piece(fruit, crown_mesh, Color(0.18, 0.43, 0.06), "OrangeCrown")
        crown.position.y = 0.67
    elif kind == 2:
        # Strawberry: tapered red berry with green leaves at the top.
        body_mesh.radius = 0.58
        body_mesh.height = 1.30
        body = _fruit_piece(fruit, body_mesh, Color(0.91, 0.035, 0.075), "Strawberry")
        body.scale = Vector3(0.86, 1.0, 0.86)
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = 0.25
        crown_mesh.height = 0.12
        var crown := _fruit_piece(fruit, crown_mesh, Color(0.12, 0.48, 0.055), "StrawberryLeaves")
        crown.position.y = 0.62
        crown.scale = Vector3(1.4, 0.42, 1.4)
    else:
        # Banana: a chunky curved yellow fruit built from overlapping segments.
        for i in range(5):
            var t := float(i) / 4.0
            var segment_mesh := CapsuleMesh.new()
            segment_mesh.radius = 0.25
            segment_mesh.height = 0.48
            var segment := _fruit_piece(fruit, segment_mesh, Color(1.0, 0.78, 0.08), "BananaSegment_%d" % i)
            segment.position = Vector3((t - 0.5) * 1.45, 0.18 + sin(t * PI) * 0.38, 0.0)
            segment.rotation.z = -0.55 + t * 1.1
            segment.scale = Vector3(0.9, 1.0, 0.9)
        var tip_mesh := SphereMesh.new()
        tip_mesh.radius = 0.12
        tip_mesh.height = 0.18
        var tip := _fruit_piece(fruit, tip_mesh, Color(0.30, 0.18, 0.06), "BananaTip")
        tip.position = Vector3(-0.82, 0.18, 0.0)
    fruit.position = _random_world_position()
    # Keep the fruit's base just above the actual local terrain surface.
    fruit.position.y = _terrain_height(fruit.position.x, fruit.position.z) + 0.82
    fruit.rotation.y = rng.randf_range(0.0, TAU)
    return fruit

func _spawn_food() -> void:
    var food := _make_fruit()
    add_child(food)
    foods.append(food)

func _random_world_position() -> Vector3:
    var x := rng.randf_range(-WORLD_SIZE * 0.76, WORLD_SIZE * 0.76)
    var z := rng.randf_range(-WORLD_SIZE * 0.76, WORLD_SIZE * 0.76)
    return Vector3(x, _terrain_height(x, z) + 0.18, z)

func _random_enemy_spawn_position(airborne: bool) -> Vector3:
    # Spawn opponents around the player, not at arbitrary coordinates across
    # the enormous arena. This keeps them in the active camera area and spreads
    # them across the full screen instead of clustering along its lower edge.
    var center := player.global_position if is_instance_valid(player) else Vector3.ZERO
    var angle := rng.randf_range(0.0, TAU)
    # Keep opponents inside the active arena view so they are visible and can engage sooner.
    var radius := rng.randf_range(16.0, 24.0)
    var offset := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
    var candidate := center + offset
    candidate.x = wrapf(candidate.x, -WORLD_SIZE, WORLD_SIZE)
    candidate.z = wrapf(candidate.z, -WORLD_SIZE, WORLD_SIZE)
    var ground_y := _terrain_height(candidate.x, candidate.z)
    if airborne:
        candidate.y = center.y
    else:
        candidate.y = ground_y
    return candidate

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := Control.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(panel)
    hud_label = Label.new()
    hud_label.position = Vector2(22, 52)
    hud_label.add_theme_font_size_override("font_size", 23)
    hud_label.add_theme_color_override("font_color", Color.WHITE)
    panel.add_child(hud_label)
    stage_objective_label = Label.new()
    stage_objective_label.name = "DragonStageObjective"
    stage_objective_label.position = Vector2(22, 82)
    stage_objective_label.custom_minimum_size = Vector2(310, 54)
    stage_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    stage_objective_label.add_theme_font_size_override("font_size", 16)
    stage_objective_label.add_theme_color_override("font_color", Color(1.0, 0.83, 0.38))
    stage_objective_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
    stage_objective_label.add_theme_constant_override("shadow_offset_x", 2)
    stage_objective_label.add_theme_constant_override("shadow_offset_y", 2)
    panel.add_child(stage_objective_label)
    _build_minimap(panel)
    _make_joystick(panel, false)
    _make_joystick(panel, true)
    _make_flame_button(panel)


func _create_minimap_marker(color: Color, marker_size: float) -> Panel:
    var marker := Panel.new()
    marker.custom_minimum_size = Vector2(marker_size, marker_size)
    marker.size = Vector2(marker_size, marker_size)
    marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(roundi(marker_size * 0.5))
    style.border_color = Color(0.035, 0.045, 0.055, 0.98)
    style.set_border_width_all(1.5)
    marker.add_theme_stylebox_override("panel", style)
    return marker

func _build_minimap(parent: Control) -> void:
    # Battle-only radar: green is always the player, red is always an enemy.
    minimap_panel = Panel.new()
    minimap_panel.name = "BattleMinimap"
    minimap_panel.anchor_left = 1.0
    minimap_panel.anchor_right = 1.0
    minimap_panel.anchor_top = 0.0
    minimap_panel.anchor_bottom = 0.0
    minimap_panel.offset_left = -164.0
    minimap_panel.offset_right = -16.0
    # GodotApp places a 40dp gameplay banner at the top edge. Keep the
    # complete radar below it instead of letting the banner cover its upper row.
    minimap_panel.offset_top = 54.0
    minimap_panel.offset_bottom = 202.0
    minimap_panel.custom_minimum_size = Vector2(148.0, 148.0)
    minimap_panel.clip_contents = true
    minimap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var background := StyleBoxFlat.new()
    background.bg_color = Color(0.025, 0.045, 0.055, 0.84)
    background.border_color = Color(0.72, 0.79, 0.78, 0.9)
    background.set_border_width_all(2)
    background.set_corner_radius_all(9)
    minimap_panel.add_theme_stylebox_override("panel", background)
    parent.add_child(minimap_panel)

    # A subtle center cross makes the radar readable without changing marker colors.
    var center_h := ColorRect.new()
    center_h.color = Color(0.55, 0.66, 0.64, 0.20)
    center_h.position = Vector2(10.0, 73.0)
    center_h.size = Vector2(128.0, 1.0)
    center_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
    minimap_panel.add_child(center_h)
    var center_v := ColorRect.new()
    center_v.color = Color(0.55, 0.66, 0.64, 0.20)
    center_v.position = Vector2(73.0, 10.0)
    center_v.size = Vector2(1.0, 128.0)
    center_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
    minimap_panel.add_child(center_v)

    minimap_player_marker = _create_minimap_marker(Color(0.10, 1.0, 0.22), 12.0)
    minimap_player_marker.name = "PlayerMarker"
    minimap_player_marker.z_index = 5
    minimap_panel.add_child(minimap_player_marker)
    _update_minimap()

func _update_minimap() -> void:
    if not is_instance_valid(minimap_panel) or not is_instance_valid(player):
        return
    var map_size := minimap_panel.size
    if map_size.x <= 0.0 or map_size.y <= 0.0:
        map_size = Vector2(148.0, 148.0)
    var usable := map_size - Vector2(18.0, 18.0)
    var player_x := 9.0 + (wrapf(player.global_position.x, -WORLD_SIZE, WORLD_SIZE) + WORLD_SIZE) / (WORLD_SIZE * 2.0) * usable.x
    var player_z := 9.0 + (wrapf(player.global_position.z, -WORLD_SIZE, WORLD_SIZE) + WORLD_SIZE) / (WORLD_SIZE * 2.0) * usable.y
    minimap_player_marker.position = Vector2(player_x, player_z) - minimap_player_marker.size * 0.5

    if minimap_enemy_markers.size() != enemies.size():
        for old_marker in minimap_enemy_markers:
            if is_instance_valid(old_marker):
                old_marker.queue_free()
        minimap_enemy_markers.clear()
        for i in range(enemies.size()):
            var marker := _create_minimap_marker(Color(1.0, 0.12, 0.10), 9.0)
            marker.name = "EnemyMarker_%d" % i
            marker.z_index = 4
            minimap_panel.add_child(marker)
            minimap_enemy_markers.append(marker)

    for i in range(enemies.size()):
        var enemy_root := enemies[i].get("root") as Node3D
        if not is_instance_valid(enemy_root) or bool(enemies[i].get("roasted", false)):
            minimap_enemy_markers[i].visible = false
            continue
        var enemy_x := 9.0 + (wrapf(enemy_root.global_position.x, -WORLD_SIZE, WORLD_SIZE) + WORLD_SIZE) / (WORLD_SIZE * 2.0) * usable.x
        var enemy_z := 9.0 + (wrapf(enemy_root.global_position.z, -WORLD_SIZE, WORLD_SIZE) + WORLD_SIZE) / (WORLD_SIZE * 2.0) * usable.y
        minimap_enemy_markers[i].visible = true
        minimap_enemy_markers[i].position = Vector2(enemy_x, enemy_z) - minimap_enemy_markers[i].size * 0.5

    # Food pickups are shown as small white dots and follow respawns/pickups.
    if minimap_food_markers.size() != foods.size():
        for old_marker in minimap_food_markers:
            if is_instance_valid(old_marker):
                old_marker.queue_free()
        minimap_food_markers.clear()
        for i in range(foods.size()):
            var marker := _create_minimap_marker(Color(1.0, 1.0, 1.0), 6.0)
            marker.name = "FoodMarker_%d" % i
            marker.z_index = 3
            minimap_panel.add_child(marker)
            minimap_food_markers.append(marker)

    for i in range(foods.size()):
        var food := foods[i]
        if not is_instance_valid(food):
            minimap_food_markers[i].visible = false
            continue
        var food_x := 9.0 + (wrapf(food.global_position.x, -WORLD_SIZE, WORLD_SIZE) + WORLD_SIZE) / (WORLD_SIZE * 2.0) * usable.x
        var food_z := 9.0 + (wrapf(food.global_position.z, -WORLD_SIZE, WORLD_SIZE) + WORLD_SIZE) / (WORLD_SIZE * 2.0) * usable.y
        minimap_food_markers[i].visible = true
        minimap_food_markers[i].position = Vector2(food_x, food_z) - minimap_food_markers[i].size * 0.5

func _make_flame_button(parent: Control) -> void:
    var ui_scale := _joystick_ui_scale()
    var pad_size := 120.0 * ui_scale
    var button_size := 68.0 * ui_scale
    var margin := 25.0 * ui_scale
    var bottom_margin := 30.0 * ui_scale
    var gap := 17.0 * ui_scale
    var button := Button.new()
    button.text = "🔥"
    button.custom_minimum_size = Vector2(button_size, button_size)
    button.anchor_left = 1.0
    button.anchor_right = 1.0
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    # Keep the fire button centered above the enlarged movement joystick.
    button.offset_left = -margin - pad_size + (pad_size - button_size) * 0.5
    button.offset_right = -margin - (pad_size - button_size) * 0.5
    button.offset_bottom = -bottom_margin - pad_size - gap
    button.offset_top = button.offset_bottom - button_size
    button.add_theme_font_size_override("font_size", roundi(30.0 * ui_scale))
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.z_index = 20
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.82, 0.20, 0.035, 0.94)
    normal.border_color = Color(1.0, 0.72, 0.30, 0.95)
    normal.set_border_width_all(2.0 * ui_scale)
    normal.set_corner_radius_all(button_size * 0.5)
    normal.shadow_color = Color(0.9, 0.16, 0.02, 0.5)
    normal.shadow_size = roundi(8.0 * ui_scale)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", normal)
    var pressed := StyleBoxFlat.new()
    pressed.bg_color = Color(1.0, 0.42, 0.04, 1.0)
    pressed.set_corner_radius_all(button_size * 0.5)
    button.add_theme_stylebox_override("pressed", pressed)
    parent.add_child(button)
    # Fire on touch-down, not touch-up: finger drift/release outside the circle must not cancel the attack.
    button.button_down.connect(_fire_flame)

func _get_dragon_body_color(node: Node, fallback_color: Color) -> Color:
    var stack: Array[Node] = [node]
    while not stack.is_empty():
        var current: Node = stack.pop_back()
        if current is MeshInstance3D:
            var mesh_instance := current as MeshInstance3D
            if String(mesh_instance.name).begins_with("Body_Segment_") and mesh_instance.mesh != null:
                var material := mesh_instance.get_active_material(0) as BaseMaterial3D
                if material != null:
                    return material.albedo_color
        for child in current.get_children():
            stack.append(child)
    return fallback_color

func _hide_embedded_dragon_body(node: Node) -> int:
    # Replace only models that actually contain the source pack's segmented body.
    var hidden_count := 0
    for child in node.get_children():
        if child is GeometryInstance3D:
            var part_name := String(child.name)
            if part_name.begins_with("Body_Segment_") or part_name.begins_with("Tail_Segment_") or part_name == "Tail_Tip":
                child.visible = false
                hidden_count += 1
        hidden_count += _hide_embedded_dragon_body(child)
    return hidden_count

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
    # Dense path samples keep the long body visibly curved through turns.
    var spacing := 0.12
    var target_distance := 0.06
    var travelled := 0.0
    for i in range(1, path.size()):
        var from_point: Vector3 = path[i - 1]
        var to_point: Vector3 = path[i]
        var segment_length := from_point.distance_to(to_point)
        if segment_length < 0.0001:
            continue
        while target_distance <= travelled + segment_length and target_distance <= body_length + 0.10:
            var blend := (target_distance - travelled) / segment_length
            samples.append(from_point.lerp(to_point, blend))
            target_distance += spacing
        travelled += segment_length
    if samples.size() < 2:
        return

    const SIDES := 12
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

func _create_fire_particles(parent: Node3D, local_position: Vector3, particle_scale: Vector3, amount: int = 90) -> GPUParticles3D:
    var particles := GPUParticles3D.new()
    particles.name = "VisibleDragonFire"
    particles.amount = amount
    particles.lifetime = 0.82
    particles.one_shot = true
    particles.explosiveness = 0.82
    particles.emitting = false

    var process_material := ParticleProcessMaterial.new()
    process_material.direction = Vector3(0.0, 0.05, -1.0)
    process_material.spread = 22.0
    process_material.initial_velocity_min = 9.0
    process_material.initial_velocity_max = 13.0
    process_material.gravity = Vector3(0.0, 0.15, 0.0)
    process_material.scale_min = 0.45
    process_material.scale_max = 1.0
    process_material.color = Color(1.0, 0.30, 0.025, 1.0)
    particles.process_material = process_material
    # The flame travels forward beyond the default 4m particle culling box.
    particles.visibility_aabb = AABB(Vector3(-4.0, -4.0, -16.0), Vector3(8.0, 8.0, 20.0))

    var flame_mesh := SphereMesh.new()
    flame_mesh.radius = 0.20
    flame_mesh.height = 0.40
    flame_mesh.radial_segments = 8
    flame_mesh.rings = 5
    var flame_material := StandardMaterial3D.new()
    flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flame_material.albedo_color = Color(1.0, 0.30, 0.025)
    flame_material.emission_enabled = true
    flame_material.emission = Color(1.0, 0.16, 0.01)
    flame_material.emission_energy_multiplier = 3.0
    flame_mesh.material = flame_material
    particles.draw_pass_1 = flame_mesh
    particles.position = local_position
    particles.scale = particle_scale
    parent.add_child(particles)
    particles.emitting = true
    return particles

func _dragon_mouth_world_position(root: Node3D, visual: Node3D, forward: Vector3) -> Vector3:
    # Find the actual head geometry, not an imported skeleton pivot. Several
    # dragon packs place the head/jaw pivot at the torso or belly.
    var fallback := root.global_position + Vector3.UP * 2.4 + forward * 0.8
    if not is_instance_valid(visual):
        return fallback

    var best_mesh: MeshInstance3D = null
    var best_score := 0
    var all_corners: Array[Vector3] = []
    var stack: Array[Node] = [visual]
    while not stack.is_empty():
        var node: Node = stack.pop_back()
        if node is MeshInstance3D:
            var mesh_instance := node as MeshInstance3D
            if mesh_instance.mesh != null:
                var bounds := mesh_instance.get_aabb()
                for ix in range(2):
                    for iy in range(2):
                        for iz in range(2):
                            var local_corner := bounds.position + Vector3(
                                bounds.size.x * float(ix),
                                bounds.size.y * float(iy),
                                bounds.size.z * float(iz)
                            )
                            all_corners.append(mesh_instance.global_transform * local_corner)

                # Names may be on the mesh, its parent, or a head/jaw bone.
                var score := 0
                var ancestor: Node = mesh_instance
                while ancestor != null and ancestor != visual.get_parent():
                    var key := String(ancestor.name).to_lower()
                    if key.contains("mouth") or key.contains("snout") or key.contains("muzzle"):
                        score = maxi(score, 4)
                    elif key.contains("jaw") or key.contains("head") or key.contains("skull"):
                        score = maxi(score, 3)
                    ancestor = ancestor.get_parent()
                if score > best_score:
                    best_score = score
                    best_mesh = mesh_instance
        for child in node.get_children():
            stack.append(child)

    var mouth_corners: Array[Vector3] = []
    if is_instance_valid(best_mesh):
        var bounds := best_mesh.get_aabb()
        for ix in range(2):
            for iy in range(2):
                for iz in range(2):
                    var local_corner := bounds.position + Vector3(
                        bounds.size.x * float(ix),
                        bounds.size.y * float(iy),
                        bounds.size.z * float(iz)
                    )
                    mouth_corners.append(best_mesh.global_transform * local_corner)
    else:
        mouth_corners = all_corners

    if mouth_corners.is_empty():
        return fallback

    # Place the emitter on the forward-most face of the head. If the model
    # has no named head mesh, use the upper-front edge of its complete bounds.
    var max_forward := -INF
    var min_y := INF
    var max_y := -INF
    for point in mouth_corners:
        max_forward = maxf(max_forward, point.dot(forward))
        min_y = minf(min_y, point.y)
        max_y = maxf(max_y, point.y)

    var front_sum := Vector3.ZERO
    var front_count := 0
    var tolerance := 0.025 if is_instance_valid(best_mesh) else 0.08
    for point in mouth_corners:
        if max_forward - point.dot(forward) <= tolerance:
            front_sum += point
            front_count += 1
    var origin := front_sum / float(maxi(1, front_count))
    if not is_instance_valid(best_mesh):
        origin.y = lerpf(min_y, max_y, 0.78)
    else:
        origin.y = clampf(origin.y + 0.06, min_y, max_y)
    return origin + Vector3.UP * 0.08 + forward * 0.24

func _collect_dragon_mouth_candidates(node: Node, output: Array[Node]) -> void:
    output.append(node)
    for child in node.get_children():
        _collect_dragon_mouth_candidates(child, output)

func _spawn_fire_breath() -> void:
    if player == null:
        return
    # Fire breath must travel straight ahead; vertical target differences must not pitch the flame downward.
    var forward := Vector3(flame_aim_direction.x, 0.0, flame_aim_direction.z).normalized()
    if forward.length_squared() < 0.001:
        forward = Vector3(direction.x, 0.0, direction.z).normalized()
    if forward.length_squared() < 0.001:
        forward = Vector3.FORWARD
    var origin := _dragon_mouth_world_position(player, player_dragon_visual, forward)
    var flame := Node3D.new()
    flame.name = "DragonFireBreath"
    add_child(flame)
    flame.global_position = origin
    flame.look_at(origin + forward, Vector3.UP)
    _create_fire_particles(flame, Vector3.ZERO, Vector3(1.55, 1.25, 2.5), 150)
    get_tree().create_timer(0.8).timeout.connect(func():
        if is_instance_valid(flame):
            flame.queue_free()
    )

func _set_enemy_burning_visual(node: Node) -> void:
    if node is GeometryInstance3D:
        var burn_material := StandardMaterial3D.new()
        burn_material.albedo_color = Color(1.0, 0.24, 0.025)
        burn_material.emission_enabled = true
        burn_material.emission = Color(1.0, 0.12, 0.005)
        burn_material.emission_energy_multiplier = 1.8
        burn_material.roughness = 0.55
        (node as GeometryInstance3D).material_override = burn_material
    for child in node.get_children():
        _set_enemy_burning_visual(child)

func _roast_enemy(enemy: Dictionary, award_player: bool = true) -> void:
    var root: Node3D = enemy["root"]
    if not is_instance_valid(root) or bool(enemy["roasted"]):
        return
    enemy["roasted"] = true
    var visual: Node3D = enemy["visual"]
    if is_instance_valid(visual):
        _set_enemy_burning_visual(visual)
    _create_fire_particles(root, Vector3.UP * 1.0, Vector3(1.35, 1.5, 1.35), 110)
    var enemy_size := int(enemy["size"])
    if award_player:
        roasted_count += 1
        score += enemy_size * 7
        for j in range(enemy_size):
            _add_player_segment()
    _play_battle_sfx(ENEMY_HIT_AUDIO, -3.0, rng.randf_range(0.9, 1.1))
    get_tree().create_timer(0.85).timeout.connect(func():
        if is_instance_valid(root):
            root.queue_free()
    )

func _enemy_breathe_fire(attacker: Dictionary, target_root: Node3D, target_is_player: bool) -> void:
    if game_over:
        return
    # Ignore overlapping fire hits while the player is recovering.
    if target_is_player and revive_invulnerability > 0.0:
        return
    var attacker_root: Node3D = attacker["root"]
    if not is_instance_valid(attacker_root) or not is_instance_valid(target_root):
        return
    # Dragon fire follows the same strength rule as direct combat.
    var attacker_size := int(attacker.get("size", 0))
    if target_is_player:
        if attacker_size <= player_segments.size():
            return
    else:
        var target_size := -1
        for candidate in enemies:
            if candidate.get("root") == target_root:
                target_size = int(candidate.get("size", 0))
                break
        if target_size < 0 or attacker_size <= target_size:
            return
    # Keep the visible breath level and forward-facing, even when the target is at another altitude.
    var target_offset := target_root.global_position - attacker_root.global_position
    var forward := Vector3(target_offset.x, 0.0, target_offset.z).normalized()
    if forward.length_squared() < 0.001:
        var attacker_direction: Vector3 = attacker["direction"]
        forward = Vector3(attacker_direction.x, 0.0, attacker_direction.z).normalized()
    if forward.length_squared() < 0.001:
        forward = Vector3.FORWARD
    var attacker_visual := attacker.get("visual") as Node3D
    var origin := _dragon_mouth_world_position(attacker_root, attacker_visual, forward)
    var flame := Node3D.new()
    flame.name = "EnemyDragonFireBreath"
    add_child(flame)
    flame.global_position = origin
    flame.look_at(origin + forward, Vector3.UP)
    _create_fire_particles(flame, Vector3.ZERO, Vector3(1.35, 1.15, 2.2), 100)
    get_tree().create_timer(0.8).timeout.connect(func():
        if is_instance_valid(flame):
            flame.queue_free()
    )
    _play_battle_sfx(DRAGON_ROAR_AUDIO, -5.0, rng.randf_range(0.9, 1.08))
    if target_is_player:
        dragon_stage_damaged = true
        if lives > 1:
            lives -= 1
            extra_lives = maxi(0, lives - 3)
            revive_invulnerability = 2.8
            _play_battle_sfx(PLAYER_DAMAGE_AUDIO, -3.0, 1.0)
            # Damage no longer teleports the player to a random location.
        else:
            lives = 0
            _play_battle_sfx(GAME_OVER_AUDIO, -2.0, 0.85)
            _show_game_over()
        return
    for index in range(enemies.size()):
        var target: Dictionary = enemies[index]
        if target["root"] != target_root or bool(target["roasted"]):
            continue
        _roast_enemy(target, false)
        attacker_size += int(target["size"])
        attacker["size"] = attacker_size
        attacker["segments"] = range(attacker_size)
        # Do not mutate the enemies array while _update_enemies is iterating it.
        get_tree().create_timer(0.82).timeout.connect(func():
            _remove_roasted_enemy_and_respawn(target_root)
        )
        break

func _remove_roasted_enemy_and_respawn(target_root: Node3D) -> void:
    for index in range(enemies.size() - 1, -1, -1):
        var pending_enemy: Dictionary = enemies[index]
        if pending_enemy.get("root") == target_root:
            enemies.remove_at(index)
            _spawn_enemy()
            return

func _play_battle_sfx(path: String, volume_db: float = -5.0, pitch: float = 1.0) -> void:
    if not battle_sound_enabled:
        return
    var stream := load(path) as AudioStream
    if stream == null:
        push_warning("[BATTLE_AUDIO] SFX failed to load: " + path)
        return
    var player_sfx := AudioStreamPlayer.new()
    player_sfx.stream = stream
    player_sfx.volume_db = volume_db
    player_sfx.pitch_scale = pitch
    player_sfx.bus = "Master"
    add_child(player_sfx)
    player_sfx.finished.connect(func():
        if is_instance_valid(player_sfx):
            player_sfx.queue_free()
    )
    player_sfx.play()

func _play_fire_breath_sound() -> void:
    if not battle_sound_enabled:
        return
    if fire_player and is_instance_valid(fire_player):
        fire_player.stop()
        fire_player.queue_free()
    fire_player = AudioStreamPlayer.new()
    fire_player.stream = load(DRAGON_ROAR_AUDIO) as AudioStream
    if fire_player.stream == null:
        push_error("DRAGON_ROAR_AUDIO_LOAD_FAILED")
        fire_player.queue_free()
        fire_player = null
        return
    fire_player.volume_db = -4.0
    fire_player.pitch_scale = rng.randf_range(0.96, 1.04)
    add_child(fire_player)
    fire_player.finished.connect(func():
        if is_instance_valid(fire_player):
            fire_player.queue_free()
            fire_player = null
    )
    fire_player.play()

func _fire_flame() -> void:
    if game_over or flame_cooldown > 0.0 or player == null:
        return
    flame_cooldown = FLAME_COOLDOWN
    var roasted_indices: Array[int] = []
    var closest_aim_distance := INF
    flame_aim_direction = direction.normalized()
    for i in range(enemies.size()):
        var enemy: Dictionary = enemies[i]
        if bool(enemy["roasted"]):
            continue
        # A direct fire-breath hit defeats the target regardless of size.
        # Size still governs ordinary body-to-body combat.
        var root: Node3D = enemy["root"]
        if not is_instance_valid(root):
            continue
        var offset := root.global_position - player.global_position
        var horizontal_offset := Vector3(offset.x, 0.0, offset.z)
        var horizontal_distance := horizontal_offset.length()
        var distance := offset.length()
        if distance > FLAME_RANGE or distance < 0.01 or absf(offset.y) > FLAME_RANGE:
            continue
        # Give the visible forward flame a forgiving but still directional hit cone.
        if horizontal_distance < 0.01 or direction.dot(horizontal_offset.normalized()) < 0.15:
            continue
        roasted_indices.append(i)
        if distance < closest_aim_distance:
            closest_aim_distance = distance
            # Aim the flame horizontally; altitude is handled by hit detection, not visual pitch.
            flame_aim_direction = horizontal_offset.normalized()
    for i in range(roasted_indices.size() - 1, -1, -1):
        var enemy: Dictionary = enemies[roasted_indices[i]]
        _roast_enemy(enemy)
        enemies.remove_at(roasted_indices[i])
        _spawn_enemy()
    _play_fire_breath_sound()
    _spawn_fire_breath()
    _update_hud()

func _joystick_ui_scale() -> float:
    # Match Flutter's 120dp joystick proportionally on every landscape display.
    # The visible Godot viewport may be physical pixels or stretched canvas units;
    # using its width keeps the pad at the same 15.3% screen-width ratio either way.
    var viewport_width := get_viewport().get_visible_rect().size.x
    return maxf(1.0, (viewport_width * 0.153) / 120.0)

func _make_joystick(parent: Control, turbo_pad: bool) -> void:
    # Same proportions, colors and touch travel as Flutter's _joystickPad().
    var ui_scale := _joystick_ui_scale()
    var pad_size := 120.0 * ui_scale
    var knob_size := 52.0 * ui_scale
    var margin := 25.0 * ui_scale
    var bottom_margin := 30.0 * ui_scale
    var knob_home := Vector2((pad_size - knob_size) * 0.5, (pad_size - knob_size) * 0.5)
    var travel := (pad_size - knob_size) * 0.5

    var pad := Control.new()
    pad.custom_minimum_size = Vector2(pad_size, pad_size)
    pad.anchor_top = 1.0
    pad.anchor_bottom = 1.0
    if turbo_pad:
        pad.anchor_left = 0.0
        pad.anchor_right = 0.0
        pad.offset_left = margin
        pad.offset_right = margin + pad_size
    else:
        pad.anchor_left = 1.0
        pad.anchor_right = 1.0
        pad.offset_left = -margin - pad_size
        pad.offset_right = -margin
    pad.offset_top = -(pad_size + bottom_margin)
    pad.offset_bottom = -bottom_margin
    pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(pad)

    # Original Flutter base: translucent black circle, white rim and soft shadow.
    var base := Panel.new()
    base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var base_style := StyleBoxFlat.new()
    base_style.bg_color = Color(0.0, 0.0, 0.0, 0.38)
    base_style.border_color = Color(1.0, 1.0, 1.0, 0.48)
    base_style.set_border_width_all(1.5 * ui_scale)
    base_style.set_corner_radius_all(pad_size * 0.5)
    base_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
    base_style.shadow_size = roundi(8.0 * ui_scale)
    base.add_theme_stylebox_override("panel", base_style)
    pad.add_child(base)

    # Original Flutter radial knob gradient: #F4FAFF -> #B7CFDC -> #8197A4.
    var knob_gradient := Gradient.new()
    knob_gradient.colors = PackedColorArray([
        Color("#F4FAFF"),
        Color("#B7CFDC"),
        Color("#8197A4")
    ])
    knob_gradient.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
    var knob_texture := GradientTexture2D.new()
    knob_texture.gradient = knob_gradient
    knob_texture.fill = GradientTexture2D.FILL_RADIAL
    knob_texture.fill_from = Vector2(0.5, 0.5)
    knob_texture.fill_to = Vector2(0.5, 1.0)
    knob_texture.width = maxi(1, roundi(knob_size))
    knob_texture.height = maxi(1, roundi(knob_size))

    var knob := TextureRect.new()
    knob.texture = knob_texture
    knob.custom_minimum_size = Vector2(knob_size, knob_size)
    knob.size = Vector2(knob_size, knob_size)
    knob.position = knob_home
    knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    knob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    knob.stretch_mode = TextureRect.STRETCH_SCALE
    pad.add_child(knob)

    var knob_border := Panel.new()
    knob_border.position = knob_home
    knob_border.size = Vector2(knob_size, knob_size)
    knob_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var knob_style := StyleBoxFlat.new()
    knob_style.bg_color = Color(1.0, 1.0, 1.0, 0.0)
    knob_style.border_color = Color(1.0, 1.0, 1.0, 0.85)
    knob_style.set_border_width_all(1.2 * ui_scale)
    knob_style.set_corner_radius_all(knob_size * 0.5)
    knob_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
    knob_style.shadow_size = roundi(5.0 * ui_scale)
    knob_border.add_theme_stylebox_override("panel", knob_style)
    pad.add_child(knob_border)

    if turbo_pad:
        var flash := Label.new()
        flash.text = "⚡"
        flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        flash.add_theme_font_size_override("font_size", roundi(16.0 * ui_scale))
        flash.add_theme_color_override("font_color", Color(0.18, 0.25, 0.30, 0.95))
        flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
        knob.add_child(flash)

    # Route touch globally so a drag remains active even outside the pad.
    joystick_controls.append({
        "pad": pad,
        "knob": knob,
        "knob_border": knob_border,
        "home": knob_home,
        "travel": travel,
        "turbo": turbo_pad,
        "active_touch": -1
    })

func _input(event: InputEvent) -> void:
    var touch_index := -1
    var event_position := Vector2.ZERO
    var pressed := false
    var moved := false
    var released := false
    if event is InputEventScreenTouch:
        touch_index = event.index
        event_position = event.position
        pressed = event.pressed
        released = not event.pressed
    elif event is InputEventScreenDrag:
        touch_index = event.index
        event_position = event.position
        moved = true
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        touch_index = -2
        event_position = event.position
        pressed = event.pressed
        released = not event.pressed
    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        touch_index = -2
        event_position = event.position
        moved = true
    else:
        return

    # Only consume the event when one of our joystick pads owns this pointer.
    # Otherwise Godot's GUI phase must receive it (notably the FIRE Button).
    var joystick_consumed_event := false
    for control_index in range(joystick_controls.size()):
        var control: Dictionary = joystick_controls[control_index]
        var pad: Control = control["pad"]
        var local_position: Vector2 = pad.get_global_transform_with_canvas().affine_inverse() * event_position
        var active_touch := int(control["active_touch"])
        if pressed and active_touch == -1 and Rect2(Vector2.ZERO, pad.size).has_point(local_position):
            active_touch = touch_index
            control["active_touch"] = active_touch
        if active_touch != touch_index:
            continue
        joystick_consumed_event = true
        if pressed or moved:
            var center := Vector2(pad.size.x * 0.5, pad.size.y * 0.5)
            var displacement := local_position - center
            var distance := displacement.length()
            var travel_distance := float(control["travel"])
            var normalized_offset := Vector2.ZERO
            if distance > 0.0:
                normalized_offset = displacement / maxf(distance, travel_distance)
            var clamped_displacement := normalized_offset * travel_distance
            var home: Vector2 = control["home"]
            var knob: Control = control["knob"]
            var knob_border: Control = control["knob_border"]
            knob.position = home + clamped_displacement
            knob_border.position = home + clamped_displacement
            # Left circle steers in the air and climbs when pushed upward.
            # Right circle descends in the air; on the ground it steers walking.
            var vertical_axis := clampf(-displacement.y / maxf(1.0, travel_distance), -1.0, 1.0)
            if bool(control["turbo"]):
                flight_vertical_input = maxf(0.0, vertical_axis)
            else:
                flight_descent_input = maxf(0.0, -vertical_axis)
            var heading := Vector3.ZERO
            if distance > travel_distance * 0.05:
                # Up on screen remains forward (-Z) for horizontal steering.
                var angle := atan2(displacement.y, displacement.x)
                heading = Vector3(cos(angle), 0.0, sin(angle)).normalized()
            if bool(control["turbo"]):
                turbo_joystick_direction = heading
                turbo_joystick_active = heading.length_squared() > 0.0
                turbo_active = turbo_joystick_active
                if flight_state == DragonFlightState.GROUNDED and turbo_joystick_active and flight_vertical_input > 0.18:
                    flight_state = DragonFlightState.TAKING_OFF
                    print("[DRAGON_FLIGHT] Left circle initiated takeoff.")
            else:
                movement_joystick_direction = heading
                movement_joystick_active = heading.length_squared() > 0.0
            _refresh_combined_joystick_direction()
        elif released:
            control["active_touch"] = -1
            var home: Vector2 = control["home"]
            var knob: Control = control["knob"]
            var knob_border: Control = control["knob_border"]
            knob.position = home
            knob_border.position = home
            if bool(control["turbo"]):
                flight_vertical_input = 0.0
            else:
                flight_descent_input = 0.0
            if bool(control["turbo"]):
                turbo_joystick_active = false
                turbo_joystick_direction = Vector3.ZERO
                turbo_active = false
            else:
                movement_joystick_active = false
                movement_joystick_direction = Vector3.ZERO
            _refresh_combined_joystick_direction()
        joystick_controls[control_index] = control

    # A swipe on the free arena surface orbits the camera. Joystick pads and
    # interactive HUD controls keep their existing touch behavior.
    if not joystick_consumed_event:
        if pressed:
            var hovered_control := get_viewport().gui_get_hovered_control()
            if camera_drag_touch == -1 and hovered_control == null:
                camera_drag_touch = touch_index
        elif moved and camera_drag_touch == touch_index:
            var drag_delta := Vector2.ZERO
            if event is InputEventScreenDrag:
                drag_delta = event.relative
            elif event is InputEventMouseMotion:
                drag_delta = event.relative
            camera_orbit_yaw = wrapf(
                camera_orbit_yaw - drag_delta.x * CAMERA_DRAG_SENSITIVITY,
                -PI,
                PI
            )
            camera_pitch_offset = clampf(
                camera_pitch_offset - drag_delta.y * CAMERA_DRAG_SENSITIVITY,
                -0.42,
                0.48
            )
            get_viewport().set_input_as_handled()
        elif released and camera_drag_touch == touch_index:
            camera_drag_touch = -1
            get_viewport().set_input_as_handled()

    if joystick_consumed_event:
        get_viewport().set_input_as_handled()

func _refresh_combined_joystick_direction() -> void:
    # In flight the left circle steers; on the ground the right circle walks.
    var selected_direction := Vector3.ZERO
    if flight_state == DragonFlightState.GROUNDED:
        if movement_joystick_active:
            selected_direction = movement_joystick_direction
    elif turbo_joystick_active:
        selected_direction = turbo_joystick_direction
    if selected_direction.length_squared() > 0.001:
        desired_direction = selected_direction.normalized()
    else:
        # Releasing the active joystick must clear movement intent immediately.
        # Keep "direction" unchanged so the dragon continues facing its last heading.
        desired_direction = Vector3.ZERO

func _has_forward_joystick_input() -> bool:
    var forward_axis := Vector3(0.0, 0.0, -1.0)
    return (
        (movement_joystick_active and movement_joystick_direction.dot(forward_axis) > 0.62)
        or (turbo_joystick_active and turbo_joystick_direction.dot(forward_axis) > 0.62)
    )

func _cache_player_motion_clips() -> void:
    if not is_instance_valid(player_animation_player):
        return
    var best_ground_score := -1
    var best_idle_score := -1
    for clip in player_animation_player.get_animation_list():
        var clip_name := String(clip).to_lower()
        if player_flight_clip.is_empty() and (clip_name.contains("fly") or clip_name.contains("flight")):
            player_flight_clip = String(clip)
        var idle_score := 0
        if clip_name.contains("idle"):
            idle_score = 3
        elif clip_name.contains("breath") or clip_name.contains("stand"):
            idle_score = 2
        if idle_score > best_idle_score:
            best_idle_score = idle_score
            player_idle_clip = String(clip) if idle_score > 0 else ""
        # Never treat an idle/breath clip as a walking cycle. Prefer authored
        # walk/run locomotion and use the procedural gait when the model lacks it.
        var ground_score := 0
        if clip_name.contains("walk"):
            ground_score = 3
        elif clip_name.contains("run"):
            ground_score = 2
        elif clip_name.contains("locomotion") or clip_name.contains("move"):
            ground_score = 1
        if ground_score > best_ground_score:
            best_ground_score = ground_score
            player_ground_clip = String(clip) if ground_score > 0 else ""
    _play_player_motion_clip(player_flight_clip)
    print("[DRAGON_GROUND] flight_clip=", player_flight_clip,
        " walk_clip=", player_ground_clip,
        " idle_clip=", player_idle_clip,
        " procedural_gait=", player_ground_clip.is_empty())

func _play_player_motion_clip(clip_name: String) -> void:
    if not is_instance_valid(player_animation_player) or clip_name.is_empty():
        return
    if player_animation_player.current_animation == clip_name and player_animation_player.is_playing():
        return
    var animation := player_animation_player.get_animation(clip_name)
    if animation != null:
        animation.loop_mode = Animation.LOOP_LINEAR
        player_animation_player.play(clip_name)

func _collect_player_leg_bones() -> void:
    player_leg_bones.clear()
    if player_dragon_visual == null:
        return
    var skeleton_nodes := player_dragon_visual.find_children("*", "Skeleton3D", true, false)
    if skeleton_nodes.is_empty():
        return
    var skeleton := skeleton_nodes[0] as Skeleton3D
    for bone_index in range(skeleton.get_bone_count()):
        var bone_name := skeleton.get_bone_name(bone_index).to_lower()
        var is_leg := bone_name.contains("leg") or bone_name.contains("foot") or bone_name.contains("ankle") or bone_name.contains("thigh") or bone_name.contains("limb") or bone_name.contains("paw")
        if is_leg:
            var is_left := bone_name.contains("left") or bone_name.ends_with("_l") or bone_name.ends_with(".l")
            var is_right := bone_name.contains("right") or bone_name.ends_with("_r") or bone_name.ends_with(".r")
            var side := -1.0 if is_left else 1.0 if is_right else (-1.0 if bone_index % 2 == 0 else 1.0)
            player_leg_bones.append({"skeleton": skeleton, "index": bone_index, "base": skeleton.get_bone_pose_rotation(bone_index), "side": side})
    print("[DRAGON_LANDING] Leg pose bones detected: ", player_leg_bones.size())

    player_turn_bones.clear()
    for bone_index in range(skeleton.get_bone_count()):
        var bone_name := skeleton.get_bone_name(bone_index).to_lower()
        var weight := 0.0
        if bone_name.contains("tail"):
            weight = 1.0
        elif bone_name.contains("spine") or bone_name.contains("body"):
            weight = 0.78
        elif bone_name.contains("neck"):
            weight = 0.32
        if weight > 0.0:
            player_turn_bones.append({
                "skeleton": skeleton,
                "index": bone_index,
                "base": skeleton.get_bone_pose_rotation(bone_index),
                "weight": weight
            })
    print("[DRAGON_TURN] Flexible body bones detected: ", player_turn_bones.size())

func _update_player_body_turn(delta: float, turn_amount: float) -> void:
    if player_turn_bones.is_empty():
        return
    # Counter the rigid-root feeling by twisting the neck, spine and tail
    # progressively. The tail follows the turn more strongly than the neck.
    var target_angle := clampf(turn_amount * 0.68, -0.58, 0.58)
    player_body_turn_angle = lerpf(player_body_turn_angle, target_angle, 1.0 - exp(-7.0 * delta))
    for bone in player_turn_bones:
        var skeleton := bone["skeleton"] as Skeleton3D
        if not is_instance_valid(skeleton):
            continue
        var index := int(bone["index"])
        var base: Quaternion = bone["base"]
        var current_pose := skeleton.get_bone_pose_rotation(index)
        # Only use the live pose while an authored clip is actively writing
        # the skeleton. A stopped AnimationPlayer leaves the previous
        # procedural pose in place; using it as a new base accumulates twist
        # every frame and makes the dragon look rigidly over-rotated.
        if is_instance_valid(player_animation_player) and player_animation_player.is_playing():
            base = current_pose
        var weight := float(bone["weight"])
        var target := base * Quaternion(Vector3.UP, player_body_turn_angle * weight)
        skeleton.set_bone_pose_rotation(index, current_pose.slerp(target, 1.0 - exp(-11.0 * delta)))

func _update_landing_pose(delta: float) -> void:
    if player_leg_bones.is_empty():
        return
    var blend := 1.0 - exp(-10.0 * delta)
    var extend := 0.0
    if flight_state == DragonFlightState.DESCENDING:
        var ground_y := _terrain_height(player.position.x, player.position.z)
        extend = clampf(1.0 - (player.position.y - ground_y) / 3.2, 0.0, 1.0)
    elif flight_state == DragonFlightState.GROUNDED:
        extend = 1.0

    # Only animate a walking gait while the ground steering control is held.
    # When released, settle the legs instead of continuing a walk cycle in place.
    var grounded_moving := flight_state == DragonFlightState.GROUNDED and movement_joystick_active
    var procedural_walk := grounded_moving and player_ground_clip.is_empty()
    if procedural_walk:
        var gait_rate := clampf(GROUND_DRAGON_SPEED / 7.2, 0.65, 1.8)
        player_ground_phase = fposmod(player_ground_phase + delta * GROUND_DRAGON_SPEED * 1.35 * gait_rate, TAU)
    if flight_state == DragonFlightState.GROUNDED and not grounded_moving and not player_idle_clip.is_empty():
        return
    for leg in player_leg_bones:
        var skeleton := leg["skeleton"] as Skeleton3D
        if not is_instance_valid(skeleton):
            continue
        var index := int(leg["index"])
        var base: Quaternion = leg["base"]
        var side := float(leg["side"])
        var target := base
        if flight_state == DragonFlightState.DESCENDING:
            target = base * Quaternion(Vector3.RIGHT, -0.62 * extend * side)
        elif flight_state == DragonFlightState.GROUNDED:
            if procedural_walk:
                var bone_name := skeleton.get_bone_name(index).to_lower()
                var phase_offset := 0.0 if side < 0.0 else PI
                if bone_name.contains("hind") or bone_name.contains("back") or bone_name.contains("rear"):
                    phase_offset += PI
                var stride := sin(player_ground_phase + phase_offset)
                var amplitude := 0.48 if (bone_name.contains("leg") or bone_name.contains("thigh")) else 0.30
                target = base * Quaternion(Vector3.RIGHT, stride * amplitude)
            else:
                target = base * Quaternion(Vector3.RIGHT, -0.12 * side)
        skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index).slerp(target, blend))

func _process(delta: float) -> void:
    if player == null or game_over:
        return
    flame_cooldown = maxf(0.0, flame_cooldown - delta)
    revive_invulnerability = maxf(0.0, revive_invulnerability - delta)
    if dragon_stage_mode:
        dragon_stage_elapsed += delta
    _update_player(delta)
    _animate_procedural_wings(delta)
    _update_enemies(delta)
    # Enemy fire can end the round; do not run collision/HUD updates afterward.
    if game_over:
        return
    _check_food()
    _check_enemy_combat()
    if game_over:
        return
    _check_dragon_stage_completion()
    if game_over:
        return
    _update_camera(delta)
    _update_hud()
    _update_minimap()

func _update_player(delta: float) -> void:
    var keyboard := Vector2(Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"), Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up"))
    if keyboard.length() > 0.08:
        desired_direction = Vector3(keyboard.x, 0, keyboard.y).normalized()
    if flight_state != DragonFlightState.GROUNDED and flight_state != DragonFlightState.TAKING_OFF:
        # Resolve simultaneous climb/descent touches as one vertical command.
        # This lets the player reverse a descent immediately without releasing
        # the descent joystick first.
        var vertical_command := flight_vertical_input - flight_descent_input
        if vertical_command < -0.12:
            flight_state = DragonFlightState.DESCENDING
        else:
            flight_state = DragonFlightState.FLYING
    if flight_state == DragonFlightState.GROUNDED and turbo_joystick_active and flight_vertical_input > 0.18:
        flight_state = DragonFlightState.TAKING_OFF
    _refresh_combined_joystick_direction()

    var speed_multiplier := 2.2 if turbo_active else 1.0
    var has_horizontal_input := (
        (flight_state == DragonFlightState.GROUNDED and movement_joystick_active)
        or (flight_state != DragonFlightState.GROUNDED and turbo_joystick_active)
    )
    if is_instance_valid(player_animation_player):
        if flight_state == DragonFlightState.GROUNDED:
            if has_horizontal_input and not player_ground_clip.is_empty():
                _play_player_motion_clip(player_ground_clip)
                player_animation_player.speed_scale = 1.0
            elif not has_horizontal_input and not player_idle_clip.is_empty():
                _play_player_motion_clip(player_idle_clip)
                player_animation_player.speed_scale = 1.0
            else:
                # No authored idle/walk clip: procedural leg poses handle gait
                # and the animation player must not keep a stale walk cycle.
                player_animation_player.stop()
        elif flight_state == DragonFlightState.DESCENDING or flight_state == DragonFlightState.TAKING_OFF:
            player_animation_player.speed_scale = 1.75
        else:
            _play_player_motion_clip(player_flight_clip)
            player_animation_player.speed_scale = 1.0
    if has_horizontal_input and desired_direction.length_squared() > 0.001:
        # Interpolate heading angles instead of Vector3.slerp: slerp is
        # unstable for exactly opposite directions (a 180-degree joystick turn).
        var current_yaw := atan2(-direction.x, -direction.z)
        var target_yaw := atan2(-desired_direction.x, -desired_direction.z)
        var steering_blend := 1.0 - exp(-4.8 * delta)
        var next_yaw := lerp_angle(current_yaw, target_yaw, steering_blend)
        direction = Vector3(-sin(next_yaw), 0.0, -cos(next_yaw)).normalized()
        speed_multiplier = 2.2 if turbo_active else 1.0
        var stage_speed := dragon_stage_player_speed if dragon_stage_mode else 1.0
        var speed := (GROUND_DRAGON_SPEED if flight_state == DragonFlightState.GROUNDED else PLAYER_SPEED) * stage_speed
        var next_position := player.position + direction * speed * speed_multiplier * delta
        if flight_state == DragonFlightState.GROUNDED:
            for obstacle in stage_obstacles:
                var obstacle_position: Vector3 = obstacle["position"]
                var collision_radius := float(obstacle["radius"]) + 1.8
                if Vector2(next_position.x - obstacle_position.x, next_position.z - obstacle_position.z).length() < collision_radius:
                    next_position = player.position
                    break
        player.position = next_position

    match flight_state:
        DragonFlightState.FLYING, DragonFlightState.LANDING_ARMED, DragonFlightState.DESCENDING:
            # Both joysticks contribute to one vertical velocity. Opposing
            # input cancels out; upward input can immediately reverse descent.
            var vertical_command := flight_vertical_input - flight_descent_input
            player_ground_height = _terrain_height(player.position.x, player.position.z)
            player.position.y += vertical_command * 9.0 * delta
            if player.position.y <= player_ground_height + 0.12:
                player.position.y = player_ground_height
                flight_state = DragonFlightState.GROUNDED
                _play_player_motion_clip(player_ground_clip)
                print("[DRAGON_FLIGHT] Landed; right circle walking controls active.")
            else:
                player.position.y = maxf(player.position.y, player_ground_height + 0.12)
        DragonFlightState.GROUNDED:
            player_ground_height = _terrain_height(player.position.x, player.position.z)
            player.position.y = player_ground_height
        DragonFlightState.TAKING_OFF:
            var takeoff_height := _flight_height_at(player.position.x, player.position.z)
            player.position.y = move_toward(player.position.y, takeoff_height, delta * 5.2)
            if player.position.y >= takeoff_height - 0.08:
                player.position.y = takeoff_height
                flight_state = DragonFlightState.FLYING
                _play_player_motion_clip(player_flight_clip)
                print("[DRAGON_FLIGHT] Takeoff complete.")

    var wrap := Vector3.ZERO
    if player.position.x > WORLD_SIZE:
        wrap.x = -WORLD_SIZE * 2.0
    elif player.position.x < -WORLD_SIZE:
        wrap.x = WORLD_SIZE * 2.0
    if player.position.z > WORLD_SIZE:
        wrap.z = -WORLD_SIZE * 2.0
    elif player.position.z < -WORLD_SIZE:
        wrap.z = WORLD_SIZE * 2.0
    if wrap != Vector3.ZERO:
        player.position += wrap
        for i in range(player_path.size()):
            player_path[i] += wrap

    var yaw := atan2(-direction.x, -direction.z)
    player.rotation.y = lerp_angle(player.rotation.y, yaw, 1.0 - exp(-4.6 * delta))
    if flight_state != DragonFlightState.GROUNDED or has_horizontal_input:
        player_motion_time += delta * (1.0 + speed_multiplier * 0.65)
    var turn := clampf(previous_direction.cross(direction).y * 3.2, -1.0, 1.0)
    # Convert per-frame heading delta into angular turn intensity. The old
    # value was almost zero at normal frame rates, so the body never articulated.
    var turn_rate := clampf(previous_direction.cross(direction).y / maxf(delta, 0.001) * 0.75, -1.0, 1.0)
    _update_player_body_turn(delta, turn_rate)
    previous_direction = direction
    if player_dragon_visual:
        var bank := -turn * (0.28 if flight_state != DragonFlightState.GROUNDED else 0.16)
        var pitch := sin(player_motion_time * 2.0) * 0.035
        var bob := sin(player_motion_time * 2.4) * 0.20
        if flight_state == DragonFlightState.FLYING or flight_state == DragonFlightState.LANDING_ARMED:
            pitch += clampf((flight_vertical_input - flight_descent_input) * 0.30, -0.30, 0.30)
        if flight_state == DragonFlightState.DESCENDING:
            var ground_y := _terrain_height(player.position.x, player.position.z)
            var progress := clampf(1.0 - (player.position.y - ground_y) / FLIGHT_ALTITUDE, 0.0, 1.0)
            pitch = -0.20 - progress * 0.18
            bob = sin(player_motion_time * 7.0) * 0.035
        elif flight_state == DragonFlightState.GROUNDED:
            pitch = 0.08
            bob = sin(player_motion_time * 5.0) * 0.025
        elif flight_state == DragonFlightState.TAKING_OFF:
            pitch = 0.20
            bob = sin(player_motion_time * 8.0) * 0.04
        player_dragon_visual.rotation.z = lerpf(player_dragon_visual.rotation.z, bank, 1.0 - exp(-8.0 * delta))
        player_dragon_visual.rotation.x = lerpf(player_dragon_visual.rotation.x, pitch, 1.0 - exp(-5.0 * delta))
        var visual_lift := 0.035 if flight_state == DragonFlightState.GROUNDED else 0.14
        player_dragon_visual.position.y = player_visual_ground_offset + visual_lift + bob

    _update_landing_pose(delta)
    player_path.push_front(Vector3(player.position.x, player.position.y + 0.48, player.position.z))
    var body_length := float(player_segments.size() + 2) * SEGMENT_SPACING
    var needed := maxi(180, int(ceil((body_length + 2.0) / 0.12)))
    while player_path.size() > needed:
        player_path.pop_back()
    if is_instance_valid(player_body_mesh):
        _update_dragon_body(player_body_mesh, player_path, body_length, 0.52)

func _set_enemy_motion(enemy: Dictionary, flying: bool) -> void:
    var animation_player := enemy.get("animation_player") as AnimationPlayer
    if not is_instance_valid(animation_player):
        return
    var clips := animation_player.get_animation_list()
    var wanted := ["fly", "flight"] if flying else ["walk", "run", "move", "locomotion", "idle"]
    for motion in wanted:
        for clip in clips:
            if String(clip).to_lower().contains(motion):
                var animation := animation_player.get_animation(clip)
                if animation != null:
                    animation.loop_mode = Animation.LOOP_LINEAR
                animation_player.play(clip)
                return

func _update_enemies(delta: float) -> void:
    for i in range(enemies.size() - 1, -1, -1):
        var enemy: Dictionary = enemies[i]
        _animate_enemy_procedural_wings(enemy, delta)
        if bool(enemy["roasted"]):
            continue
        var root: Node3D = enemy["root"]
        var target_root: Node3D = player
        var target_is_player := true
        var nearest_distance := root.global_position.distance_to(player.global_position)
        for j in range(enemies.size()):
            if i == j:
                continue
            var candidate: Dictionary = enemies[j]
            if bool(candidate["roasted"]):
                continue
            var candidate_root: Node3D = candidate["root"]
            var candidate_distance := root.global_position.distance_to(candidate_root.global_position)
            if candidate_distance < nearest_distance:
                nearest_distance = candidate_distance
                target_root = candidate_root
                target_is_player = false
        var to_target := target_root.global_position - root.global_position
        var bot_direction: Vector3 = enemy["direction"]
        var flight_mode := String(enemy.get("flight_mode", "flying" if bool(enemy.get("airborne", false)) else "grounded"))
        var pursuit_range := 32.0 * (dragon_stage_aggression if dragon_stage_mode else 1.0)
        if nearest_distance < pursuit_range and to_target.length_squared() > 0.001:
            bot_direction = Vector3(to_target.x, 0.0, to_target.z).normalized()
        elif rng.randf() < 0.018:
            bot_direction = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
        bot_direction.y = 0.0
        bot_direction = bot_direction.normalized()
        enemy["direction"] = bot_direction
        var enemy_ground := _terrain_height(root.position.x, root.position.z)
        enemy["flight_change_timer"] = float(enemy.get("flight_change_timer", 0.0)) - delta
        if flight_mode == "grounded" and float(enemy["flight_change_timer"]) <= 0.0:
            flight_mode = "taking_off"
            enemy["airborne"] = true
            enemy["flight_target_altitude"] = enemy_ground + rng.randf_range(7.0, 22.0)
            enemy["flight_change_timer"] = rng.randf_range(5.0, 10.0)
            _set_enemy_motion(enemy, true)
        elif flight_mode == "flying" and float(enemy["flight_change_timer"]) <= 0.0:
            if rng.randf() < 0.48:
                flight_mode = "landing"
                enemy["flight_target_altitude"] = enemy_ground
            else:
                enemy["flight_target_altitude"] = enemy_ground + rng.randf_range(5.0, 25.0)
            enemy["flight_change_timer"] = rng.randf_range(4.0, 8.0)
        var airborne := flight_mode != "grounded"
        var move_speed := 5.6 if airborne else 4.4
        if dragon_stage_mode:
            move_speed *= clampf(dragon_stage_enemy_speed / 0.55, 0.65, 1.5)
        root.position += bot_direction * move_speed * delta
        enemy_ground = _terrain_height(root.position.x, root.position.z)
        var flight_target := float(enemy.get("flight_target_altitude", enemy_ground))
        if flight_mode == "taking_off":
            var takeoff_target := maxf(flight_target, enemy_ground + 7.0)
            if nearest_distance < pursuit_range:
                takeoff_target = maxf(enemy_ground + 4.0, target_root.global_position.y + float(enemy.get("pursuit_altitude_offset", 0.0)))
            root.position.y = move_toward(root.position.y, takeoff_target, delta * 5.0)
            if root.position.y >= takeoff_target - 0.15:
                flight_mode = "flying"
                enemy["flight_change_timer"] = rng.randf_range(4.0, 8.0)
        elif flight_mode == "landing":
            root.position.y = move_toward(root.position.y, enemy_ground, delta * 5.5)
            if root.position.y <= enemy_ground + 0.08:
                root.position.y = enemy_ground
                flight_mode = "grounded"
                enemy["airborne"] = false
                enemy["flight_change_timer"] = rng.randf_range(3.0, 7.0)
                _set_enemy_motion(enemy, false)
        elif flight_mode == "flying":
            # Follow the selected target vertically instead of staying in a random altitude band.
            if nearest_distance < 32.0:
                var pursuit_offset := float(enemy.get("pursuit_altitude_offset", 0.0))
                flight_target = maxf(enemy_ground + 3.0, target_root.global_position.y + pursuit_offset)
                enemy["flight_target_altitude"] = flight_target
            else:
                flight_target = maxf(flight_target, enemy_ground + 3.0)
                if float(enemy.get("flight_change_timer", 0.0)) > 0.0 and rng.randf() < 0.012:
                    flight_target = maxf(enemy_ground + 3.0, flight_target + rng.randf_range(-5.0, 5.0))
                    enemy["flight_target_altitude"] = flight_target
            root.position.y = move_toward(root.position.y, flight_target, delta * 5.0)
        else:
            root.position.y = enemy_ground
        enemy["flight_mode"] = flight_mode
        # Store the state after this frame's takeoff/landing transition.
        enemy["airborne"] = flight_mode != "grounded"
        # Enemies use the same open-world wrap instead of turning at a wall.
        if root.position.x > WORLD_SIZE:
            root.position.x -= WORLD_SIZE * 2.0
        elif root.position.x < -WORLD_SIZE:
            root.position.x += WORLD_SIZE * 2.0
        if root.position.z > WORLD_SIZE:
            root.position.z -= WORLD_SIZE * 2.0
        elif root.position.z < -WORLD_SIZE:
            root.position.z += WORLD_SIZE * 2.0
        var target_yaw := atan2(-bot_direction.x, -bot_direction.z)
        root.rotation.y = lerp_angle(root.rotation.y, target_yaw, minf(1.0, delta * 7.0))
        if flight_mode != "grounded" and nearest_distance < 32.0:
            var horizontal_distance := Vector2(to_target.x, to_target.z).length()
            var target_pitch := atan2(to_target.y, maxf(horizontal_distance, 0.05))
            root.rotation.x = lerp_angle(root.rotation.x, target_pitch, minf(1.0, delta * 4.5))
        elif flight_mode == "grounded":
            root.rotation.x = lerp_angle(root.rotation.x, 0.0, minf(1.0, delta * 5.0))
        var visual: Node3D = enemy["visual"]
        if flight_mode == "grounded":
            _animate_enemy_ground_motion(enemy, delta, move_speed)
        elif is_instance_valid(enemy.get("animation_player") as AnimationPlayer):
            (enemy["animation_player"] as AnimationPlayer).speed_scale = 1.0
        if is_instance_valid(visual):
            var count := int(enemy["size"])
            visual.scale = Vector3(0.76, 0.76, 0.76 + maxf(0.0, float(count - 5)) * 0.024)
            var visual_ground_offset := float(enemy.get("visual_ground_offset", 0.0))
            var grounded_bob := 0.035 + sin(float(enemy.get("ground_phase", 0.0)) * 2.0) * 0.018 if flight_mode == "grounded" else 0.0
            visual.position.y = visual_ground_offset + grounded_bob
        enemy["fire_cooldown"] = maxf(0.0, float(enemy.get("fire_cooldown", 0.0)) - delta)
        var attack_direction := to_target.normalized() if to_target.length_squared() > 0.001 else Vector3.ZERO
        var facing_direction := -root.global_transform.basis.z.normalized()
        if nearest_distance <= FLAME_RANGE and enemy["fire_cooldown"] <= 0.0 and facing_direction.dot(attack_direction) > 0.35:
            enemy["fire_cooldown"] = FLAME_COOLDOWN + rng.randf_range(0.2, 1.0)
            _enemy_breathe_fire(enemy, target_root, target_is_player)
            if game_over:
                return

func _check_food() -> void:
    for i in range(foods.size() - 1, -1, -1):
        var food := foods[i]
        if player.position.distance_to(food.position) < 1.85:
            food.queue_free()
            foods.remove_at(i)
            dragon_stage_food_collected += 1
            _add_player_segment()
            score += 1
            _play_battle_sfx(FOOD_PICKUP_AUDIO, -7.0, rng.randf_range(0.94, 1.08))
            _spawn_food()

func _check_enemy_combat() -> void:
    if game_over or revive_invulnerability > 0.0:
        return
    for i in range(enemies.size() - 1, -1, -1):
        var enemy = enemies[i]
        if bool(enemy.get("roasted", false)):
            continue
        var root: Node3D = enemy["root"]
        if player.global_position.distance_to(root.global_position) > 3.2:
            continue
        var enemy_size: int = enemy["size"]
        # Only a strictly larger dragon can consume its opponent.
        if player_segments.size() > enemy_size:
            root.queue_free()
            _play_battle_sfx(ENEMY_HIT_AUDIO, -4.0, rng.randf_range(0.88, 1.08))
            score += enemy_size * (7 if enemy["roasted"] else 5)
            for j in range(enemy_size):
                _add_player_segment()
            roasted_count += 1
            enemies.remove_at(i)
            _spawn_enemy()
        elif player_segments.size() == enemy_size:
            # Equal-sized dragons cannot eat one another. Separate them without
            # taking a life so only the stronger dragon wins a collision.
            var separation := player.global_position - root.global_position
            separation.y = 0.0
            if separation.length_squared() < 0.001:
                separation = direction
            separation = separation.normalized()
            player.position += separation * 1.2
            root.position -= separation * 1.2
        elif lives > 1:
            _play_battle_sfx(PLAYER_DAMAGE_AUDIO, -3.0, 1.0)
            dragon_stage_damaged = true
            lives -= 1
            extra_lives = maxi(0, lives - 3)
            revive_invulnerability = 2.8
            # Take damage in place; a collision must never teleport the player
            # or reset the flight path/control state.
            var escape_direction := player.global_position - root.global_position
            escape_direction.y = 0.0
            if escape_direction.length_squared() > 0.001:
                player.position += escape_direction.normalized() * 2.2
        else:
            _play_battle_sfx(GAME_OVER_AUDIO, -2.0, 0.85)
            lives = 0
            _show_game_over()
            return

func _spawn_enemy() -> void:
    var root := Node3D.new()
    root.name = "EnemyDragon"
    add_child(root)
    var airborne := rng.randf() < 0.5
    root.position = _random_enemy_spawn_position(airborne)
    var model_path: String = ENEMY_DRAGON_MODELS[rng.randi_range(0, ENEMY_DRAGON_MODELS.size() - 1)]
    var visual := _create_dragon_visual(root, model_path, 0.76)
    var visual_ground_offset := 0.0
    if visual != null:
        _repair_untextured_dragon_materials(visual, model_path)
        visual_ground_offset = _settle_dragon_visual_on_root(visual, root)
    var has_flight_clip := visual != null and _play_dragon_animation(visual, airborne)
    var wing_data := _collect_procedural_wings(visual) if visual != null and not has_flight_clip else {"skeleton": null, "bones": []}
    var enemy_animation_player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer if visual != null else null
    var enemy_leg_bones := _collect_dragon_leg_bones(visual)
    var enemy_walk_clip := ""
    if is_instance_valid(enemy_animation_player):
        for clip in enemy_animation_player.get_animation_list():
            var clip_name := String(clip).to_lower()
            if clip_name.contains("walk") or clip_name.contains("run") or clip_name.contains("locomotion"):
                enemy_walk_clip = String(clip)
                break
    if visual == null:
        var fallback := _make_sphere(0.62, Color.from_hsv(rng.randf(), 0.78, 0.95))
        fallback.position.y = 0.65
        root.add_child(fallback)
    var count := rng.randi_range(5, 14)
    enemies.append({
        "root": root,
        "visual": visual,
        "visual_ground_offset": visual_ground_offset,
        "airborne": airborne,
        "flight_mode": "flying" if airborne else "grounded",
        "animation_player": enemy_animation_player,
        "leg_bones": enemy_leg_bones,
        "ground_walk_clip": enemy_walk_clip,
        "ground_phase": rng.randf_range(0.0, TAU),
        "base_altitude": root.position.y,
        "flight_offset": 0.0,
            "flight_target_altitude": root.position.y,
            "pursuit_altitude_offset": rng.randf_range(-1.8, 1.8),
            "flight_change_timer": rng.randf_range(0.5, 2.0),
        "wing_skeleton": wing_data["skeleton"],
        "wing_bones": wing_data["bones"],
        "wing_phase": rng.randf_range(0.0, TAU),
        "has_flight_animation": has_flight_clip,
        "segments": range(count),
        "path": [root.position + Vector3(0, 0.48, 0)],
        "direction": Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(),
        "roasted": false,
        "size": count,
        "fire_cooldown": rng.randf_range(0.4, 1.8)
    })

func _respawn_player() -> void:
    player.position = _random_world_position()
    player.position.y = _flight_height_at(player.position.x, player.position.z)
    flight_state = DragonFlightState.FLYING
    player_path.clear()
    for j in range(120):
        player_path.append(Vector3(player.position.x, player.position.y + 0.48, player.position.z + float(j) * 0.12))

func _save_battle_snapshot() -> void:
    var enemy_states: Array[Dictionary] = []
    var saved_player_path: Array = []
    for point in player_path:
        saved_player_path.append([point.x, point.y, point.z])
    for enemy in enemies:
        var root: Node3D = enemy.get("root")
        if not is_instance_valid(root):
            continue
        var enemy_direction: Vector3 = enemy.get("direction", Vector3.FORWARD)
        enemy_states.append({
            "position": [root.position.x, root.position.y, root.position.z],
            "direction": [enemy_direction.x, enemy_direction.y, enemy_direction.z],
            "airborne": bool(enemy.get("airborne", false)),
            "size": int(enemy.get("size", 5)),
            "roasted": bool(enemy.get("roasted", false)),
            "fire_cooldown": float(enemy.get("fire_cooldown", 1.0))
        })
    var food_positions: Array = []
    for food in foods:
        if is_instance_valid(food):
            food_positions.append([food.position.x, food.position.y, food.position.z])
    var snapshot := {
        "score": score,
        "player_position": [player.position.x, player.position.y, player.position.z] if is_instance_valid(player) else [0.0, 0.0, 0.0],
        "segments": player_segments.size(),
        "player_direction": [direction.x, direction.y, direction.z],
        "player_path": saved_player_path,
        "enemies": enemy_states,
        "foods": food_positions,
        "dragon_stage_elapsed": dragon_stage_elapsed,
        "dragon_stage_food_collected": dragon_stage_food_collected,
        "dragon_stage_damaged": dragon_stage_damaged,
        "roasted_count": roasted_count
    }
    var file := FileAccess.open("user://battle_revive.json", FileAccess.WRITE)
    if file != null:
        file.store_string(JSON.stringify(snapshot))
        file.close()

func _restore_battle_snapshot() -> void:
    if extra_lives <= 0 or not FileAccess.file_exists("user://battle_revive.json"):
        return
    var file := FileAccess.open("user://battle_revive.json", FileAccess.READ)
    if file == null:
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if not parsed is Dictionary:
        return
    var snapshot: Dictionary = parsed
    var player_position: Array = snapshot.get("player_position", [0.0, 0.0, 0.0])
    if player_position.size() >= 3:
        player.position = Vector3(float(player_position[0]), float(player_position[1]), float(player_position[2]))
        player_ground_height = _terrain_height(player.position.x, player.position.z)
        flight_state = DragonFlightState.GROUNDED if player.position.y <= player_ground_height + 0.6 else DragonFlightState.FLYING
    player_segments.clear()
    # Restore the actual saved size; do not silently inflate a small dragon after a rewarded revive.
    var segment_count := maxi(1, int(snapshot.get("segments", PLAYER_START_SIZE)))
    for i in range(segment_count):
        player_segments.append(i)
    score = int(snapshot.get("score", 0))
    var player_direction_data: Array = snapshot.get("player_direction", [0.0, 0.0, -1.0])
    if player_direction_data.size() >= 3:
        direction = Vector3(float(player_direction_data[0]), float(player_direction_data[1]), float(player_direction_data[2])).normalized()
        desired_direction = direction
    player_path.clear()
    var saved_path: Array = snapshot.get("player_path", [])
    for saved_path_point in saved_path:
        if saved_path_point is Array and saved_path_point.size() >= 3:
            player_path.append(Vector3(float(saved_path_point[0]), float(saved_path_point[1]), float(saved_path_point[2])))
    if player_path.is_empty():
        for i in range(180):
            player_path.append(Vector3(player.position.x, player.position.y + 0.48, player.position.z + float(i) * 0.12))
    for existing_enemy in enemies:
        var existing_root: Node3D = existing_enemy.get("root")
        if is_instance_valid(existing_root):
            existing_root.queue_free()
    enemies.clear()
    var saved_enemies: Array = snapshot.get("enemies", [])
    for saved_enemy_state in saved_enemies:
        if not saved_enemy_state is Dictionary:
            continue
        _spawn_enemy()
        var restored_enemy: Dictionary = enemies[enemies.size() - 1]
        var position_data: Array = saved_enemy_state.get("position", [0.0, 0.18, 0.0])
        var enemy_direction_data: Array = saved_enemy_state.get("direction", [0.0, 0.0, -1.0])
        var restored_root: Node3D = restored_enemy["root"]
        if position_data.size() >= 3:
            var saved_position := Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
            # Discard stale/off-screen enemy coordinates from older snapshots.
            # Keep saved positions only when they are still near the resumed player.
            if saved_position.distance_to(player.position) <= 58.0:
                restored_root.position = saved_position
            else:
                restored_root.position = _random_enemy_spawn_position(bool(saved_enemy_state.get("airborne", restored_enemy.get("airborne", false))))
        if enemy_direction_data.size() >= 3:
            restored_enemy["direction"] = Vector3(float(enemy_direction_data[0]), float(enemy_direction_data[1]), float(enemy_direction_data[2])).normalized()
        restored_enemy["airborne"] = bool(saved_enemy_state.get("airborne", restored_enemy.get("airborne", false)))
        var restored_ground_y := _terrain_height(restored_root.position.x, restored_root.position.z)
        if restored_enemy["airborne"]:
            restored_root.position.y = maxf(restored_root.position.y, restored_ground_y + 5.0)
            restored_enemy["flight_mode"] = "flying"
            restored_enemy["flight_target_altitude"] = restored_root.position.y
            _set_enemy_motion(restored_enemy, true)
        else:
            restored_root.position.y = restored_ground_y
            restored_enemy["flight_mode"] = "grounded"
            restored_enemy["flight_target_altitude"] = restored_ground_y
            _set_enemy_motion(restored_enemy, false)
        restored_enemy["flight_change_timer"] = rng.randf_range(3.0, 7.0)
        restored_enemy["base_altitude"] = restored_root.position.y
        restored_enemy["size"] = int(saved_enemy_state.get("size", restored_enemy["size"]))
        restored_enemy["roasted"] = bool(saved_enemy_state.get("roasted", false))
        restored_enemy["fire_cooldown"] = float(saved_enemy_state.get("fire_cooldown", 1.0))
    for existing_food in foods:
        if is_instance_valid(existing_food):
            existing_food.queue_free()
    foods.clear()
    var saved_foods: Array = snapshot.get("foods", [])
    for saved_food_position in saved_foods:
        if saved_food_position is Array and saved_food_position.size() >= 3:
            var restored_food := _make_fruit()
            restored_food.position = Vector3(float(saved_food_position[0]), float(saved_food_position[1]), float(saved_food_position[2]))
            add_child(restored_food)
            foods.append(restored_food)
    if dragon_stage_mode:
        dragon_stage_elapsed = float(snapshot.get("dragon_stage_elapsed", 0.0))
        dragon_stage_food_collected = int(snapshot.get("dragon_stage_food_collected", 0))
        dragon_stage_damaged = bool(snapshot.get("dragon_stage_damaged", false))
        roasted_count = int(snapshot.get("roasted_count", 0))
    lives = 1
    extra_lives = 0
    revive_invulnerability = 3.0
    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://battle_revive.json"))

func _check_dragon_stage_completion() -> void:
    if not dragon_stage_mode or dragon_stage_completed or game_over:
        return
    var completed := false
    match dragon_stage_objective:
        0:
            completed = score >= dragon_stage_target_points
        1:
            completed = roasted_count >= dragon_stage_target_kills
        2:
            completed = dragon_stage_elapsed >= float(dragon_stage_survive_seconds)
        3:
            completed = dragon_stage_food_collected >= dragon_stage_target_food
        4:
            completed = player_segments.size() >= dragon_stage_target_length
        5:
            completed = roasted_count >= dragon_stage_target_kills and dragon_stage_food_collected >= dragon_stage_target_food
        6:
            completed = dragon_stage_elapsed >= float(dragon_stage_survive_seconds) and not dragon_stage_damaged
        7:
            completed = roasted_count >= maxi(dragon_enemy_count, dragon_stage_target_kills)
    if completed:
        _show_dragon_stage_victory()

func _show_dragon_stage_victory() -> void:
    if dragon_stage_completed or game_over:
        return
    dragon_stage_completed = true
    game_over = true
    turbo_active = false
    movement_joystick_active = false
    turbo_joystick_active = false
    flight_state = DragonFlightState.GROUNDED
    var layer := CanvasLayer.new()
    add_child(layer)
    var shade := ColorRect.new()
    shade.color = Color(0.01, 0.015, 0.035, 0.86)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(shade)
    var title := Label.new()
    title.text = "STAGE %d COMPLETE" % dragon_stage_number
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    title.offset_left = -230
    title.offset_right = 230
    title.offset_top = -48
    title.offset_bottom = 12
    title.add_theme_font_size_override("font_size", 30)
    title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24))
    layer.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "CHALLENGE %03d CLEARED  •  SCORE %d" % [dragon_challenge_id, score]
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    subtitle.offset_left = -230
    subtitle.offset_right = 230
    subtitle.offset_top = 18
    subtitle.offset_bottom = 58
    subtitle.add_theme_font_size_override("font_size", 17)
    subtitle.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(subtitle)
    get_tree().create_timer(1.25).timeout.connect(_finish_godot_activity_for_flutter.bind(true))

func _show_game_over() -> void:
    # A single terminal transition prevents duplicate overlays and timers when
    # several enemies reach the player in the same frame.
    if game_over:
        return
    game_over = true
    _save_battle_snapshot()
    turbo_active = false
    movement_joystick_active = false
    turbo_joystick_active = false
    flight_state = DragonFlightState.GROUNDED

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

    # Close only the embedded Godot Activity so Android returns to MainActivity.
    # MainActivity then completes the pending Flutter channel call and Flutter
    # displays HOME / RETRY / WATCH AD +1 LIFE.
    get_tree().create_timer(1.25).timeout.connect(_finish_godot_activity_for_flutter)

func _finish_godot_activity_for_flutter(stage_completed: bool = false) -> void:
    # Only a confirmed defeat may return RESULT_OK to Flutter.
    # Android Activity lifecycle operations must run on Android's UI thread.
    if OS.get_name() != "Android":
        get_tree().quit()
        return

    var android_runtime = Engine.get_singleton("AndroidRuntime")
    if android_runtime == null:
        push_error("[BATTLE_RESULT] AndroidRuntime is unavailable; keeping the game-over screen open.")
        return

    var activity = android_runtime.getActivity()
    if activity == null:
        push_error("[BATTLE_RESULT] Android Activity is unavailable; keeping the game-over screen open.")
        return

    # Post the entire result handoff to the Android UI thread. Do not quit
    # Godot immediately: doing so can tear down the runtime before this
    # queued callback finishes and before MainActivity receives the result.
    var finish_on_ui_thread = func() -> void:
        var preferences = activity.getSharedPreferences("FlutterSharedPreferences", 0)
        var editor = preferences.edit()
        var saved: bool
        if stage_completed:
            saved = editor.putBoolean("flutter.sb_dragon_stage_completed", true).putInt("flutter.sb_dragon_completed_stage", dragon_stage_number).putBoolean("flutter.sb_battle_game_over_confirmed", false).commit()
            activity.setResult(0) # Activity.RESULT_CANCELED; Flutter reads the stage-complete marker.
            print("[BATTLE_RESULT] Dragon stage %d completed; marker persisted=%s" % [dragon_stage_number, str(saved)])
        else:
            saved = editor.putBoolean("flutter.sb_battle_game_over_confirmed", true).commit()
            activity.setResult(-1) # Activity.RESULT_OK
            print("[BATTLE_RESULT] defeat marker persisted=%s; finishing Godot Activity" % str(saved))
        activity.finish()

    var runnable = android_runtime.createRunnableFromGodotCallable(finish_on_ui_thread)
    activity.runOnUiThread(runnable)
    print("[BATTLE_RESULT] Activity finish queued on Android UI thread")

func _update_camera(delta: float) -> void:
    # Keep the chase camera on a stable world-space bearing. Following the
    # dragon's heading made the camera turn with it, hiding its full turns.
    # A fixed trailing offset lets the complete body rotation stay visible.
    var camera_height := 10.5
    var ground_y := _terrain_height(player.position.x, player.position.z)
    var altitude_progress := clampf((player.position.y - ground_y) / FLIGHT_ALTITUDE, 0.0, 1.0)
    if flight_state == DragonFlightState.FLYING or flight_state == DragonFlightState.LANDING_ARMED:
        camera_height = 13.0
    elif flight_state == DragonFlightState.DESCENDING or flight_state == DragonFlightState.TAKING_OFF:
        camera_height = lerpf(10.5, 13.0, altitude_progress)
    # Keep the existing chase distance and flight-height behavior, while
    # allowing horizontal orbit and vertical tilt from direct screen swipes.
    var base_pitch := atan2(camera_height, 15.0)
    var camera_pitch := clampf(base_pitch + camera_pitch_offset, 0.18, 1.18)
    var horizontal_distance := 15.0 * cos(camera_pitch)
    var follow_offset := Vector3(
        sin(camera_orbit_yaw) * horizontal_distance,
        sin(camera_pitch) * 15.0,
        cos(camera_orbit_yaw) * horizontal_distance
    )
    var target := player.position + follow_offset
    camera.position = camera.position.lerp(target, 1.0 - exp(-4.6 * delta))
    var look_target := player.position + Vector3(0, 0.75, 0)
    camera.look_at(look_target, Vector3.UP)


func _read_launch_options() -> void:
    for argument in OS.get_cmdline_user_args():
        if argument.begins_with("skin_color="):
            selected_skin_color = Color.from_string(argument.trim_prefix("skin_color="), selected_skin_color)
        elif argument.begins_with("background="):
            selected_background_id = argument.trim_prefix("background=")
        elif argument.begins_with("world_id="):
            selected_world_id = argument.trim_prefix("world_id=")
        elif argument.begins_with("dragon_id="):
            selected_dragon_id = argument.trim_prefix("dragon_id=")
        elif argument.begins_with("music_id="):
            selected_music_id = argument.trim_prefix("music_id=")
        elif argument.begins_with("sound_enabled="):
            battle_sound_enabled = argument.trim_prefix("sound_enabled=") == "1"
        elif argument.begins_with("extra_lives="):
            extra_lives = maxi(0, int(argument.trim_prefix("extra_lives=")))
        elif argument.begins_with("dragon_stage="):
            dragon_stage_number = clampi(int(argument.trim_prefix("dragon_stage=")), 1, 5000)
        elif argument.begins_with("dragon_challenge="):
            dragon_challenge_id = clampi(int(argument.trim_prefix("dragon_challenge=")), 1, 1000)
        elif argument.begins_with("dragon_difficulty="):
            dragon_difficulty = clampi(int(argument.trim_prefix("dragon_difficulty=")), 1, 5)
        elif argument.begins_with("dragon_biome="):
            dragon_stage_biome = clampi(int(argument.trim_prefix("dragon_biome=")), 0, 5)
        elif argument.begins_with("dragon_map_style="):
            dragon_stage_map_style = clampi(int(argument.trim_prefix("dragon_map_style=")), 0, 11)
        elif argument.begins_with("dragon_enemy_speed="):
            dragon_stage_enemy_speed = clampf(float(argument.trim_prefix("dragon_enemy_speed=")), 0.32, 0.82)
        elif argument.begins_with("dragon_player_speed="):
            dragon_stage_player_speed = clampf(float(argument.trim_prefix("dragon_player_speed=")), 0.82, 1.24)
        elif argument.begins_with("dragon_aggression="):
            dragon_stage_aggression = clampf(float(argument.trim_prefix("dragon_aggression=")), 0.55, 1.6)
        elif argument.begins_with("dragon_obstacle_count="):
            dragon_stage_obstacle_count = clampi(int(argument.trim_prefix("dragon_obstacle_count=")), 0, 40)
        elif argument.begins_with("dragon_enemy_count="):
            dragon_enemy_count = clampi(int(argument.trim_prefix("dragon_enemy_count=")), 2, 12)
        elif argument.begins_with("dragon_enemy_size="):
            dragon_enemy_start_size = clampi(int(argument.trim_prefix("dragon_enemy_size=")), 6, 20)
        elif argument.begins_with("dragon_food_count="):
            dragon_stage_food_limit = clampi(int(argument.trim_prefix("dragon_food_count=")), 6, 24)
        elif argument.begins_with("dragon_stage_mode="):
            dragon_stage_mode = argument.trim_prefix("dragon_stage_mode=") == "1"
        elif argument.begins_with("dragon_objective="):
            dragon_stage_objective = clampi(int(argument.trim_prefix("dragon_objective=")), 0, 7)
        elif argument.begins_with("dragon_target_points="):
            dragon_stage_target_points = maxi(1, int(argument.trim_prefix("dragon_target_points=")))
        elif argument.begins_with("dragon_target_kills="):
            dragon_stage_target_kills = maxi(1, int(argument.trim_prefix("dragon_target_kills=")))
        elif argument.begins_with("dragon_target_food="):
            dragon_stage_target_food = maxi(1, int(argument.trim_prefix("dragon_target_food=")))
        elif argument.begins_with("dragon_survive_seconds="):
            dragon_stage_survive_seconds = maxi(1, int(argument.trim_prefix("dragon_survive_seconds=")))
        elif argument.begins_with("dragon_target_length="):
            dragon_stage_target_length = clampi(int(argument.trim_prefix("dragon_target_length=")), 10, 30)
        elif argument.begins_with("dragon_player_lives="):
            dragon_stage_player_lives = clampi(int(argument.trim_prefix("dragon_player_lives=")), 1, 5)
        elif argument.begins_with("dragon_seed="):
            rng.seed = int(argument.trim_prefix("dragon_seed="))

    if dragon_stage_mode:
        var stage_worlds := ["tropical_forest", "farm_village", "snowy_mountains", "river_waterfall", "bridges_dam", "railway_tunnel"]
        selected_world_id = stage_worlds[dragon_stage_biome]
        rng.seed += dragon_stage_map_style * 104729

func _background_file_for_id(world_id: String) -> String:
    # The Battle loading artwork must match the selected Battle biome, not
    # the separate Snake Battle background selection.
    var files := {
        "tropical_forest": "battle_world_tropical.jpg",
        "farm_village": "battle_world_village.jpg",
        "snowy_mountains": "battle_world_snow.jpg",
        "river_waterfall": "battle_world_river.jpg",
        "bridges_dam": "battle_world_bridges.jpg",
        "railway_tunnel": "battle_world_railway.jpg",
        "brazilian_wetlands": "battle_world_wetlands.jpg"
    }
    return "res://assets/images/" + str(files.get(world_id, "battle_world_tropical.jpg"))

func _start_battle_music() -> void:
    if not battle_sound_enabled:
        print("[BATTLE_AUDIO] Music disabled in game settings")
        return

    var music_path := "res://godot_battle/assets/external/audio/music/extracted/Dragon Dance - Loop.wav"
    if selected_music_id == "lotus_pond":
        music_path = "res://godot_battle/assets/external/audio/music/extracted/Lotus Pond - Loop.wav"
    var music_stream := load(music_path) as AudioStream
    if music_stream == null:
        push_error("[BATTLE_AUDIO] Music asset failed to load: " + music_path)
        return

    if music_stream is AudioStreamWAV:
        (music_stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
    elif music_stream is AudioStreamOggVorbis:
        (music_stream as AudioStreamOggVorbis).loop = true
    elif music_stream is AudioStreamMP3:
        (music_stream as AudioStreamMP3).loop = true

    music_player = AudioStreamPlayer.new()
    music_player.name = "BattleBackgroundMusic"
    music_player.stream = music_stream
    music_player.volume_db = -7.0
    music_player.bus = "Master"
    add_child(music_player)
    music_player.play()
    print("[BATTLE_AUDIO] Music started: ", music_path, " length=", music_stream.get_length())

func _dragon_objective_progress() -> String:
    var current := 0
    var target := 1
    match dragon_stage_objective:
        0:
            current = score
            target = dragon_stage_target_points
        1:
            current = roasted_count
            target = dragon_stage_target_kills
        2:
            current = int(floor(dragon_stage_elapsed))
            target = dragon_stage_survive_seconds
        3:
            current = dragon_stage_food_collected
            target = dragon_stage_target_food
        4:
            current = player_segments.size()
            target = dragon_stage_target_length
        5:
            current = mini(roasted_count, dragon_stage_target_kills) + mini(dragon_stage_food_collected, dragon_stage_target_food)
            target = dragon_stage_target_kills + dragon_stage_target_food
        6:
            current = int(floor(dragon_stage_elapsed)) if not dragon_stage_damaged else 0
            target = dragon_stage_survive_seconds
        7:
            current = roasted_count
            target = maxi(dragon_enemy_count, dragon_stage_target_kills)
    return "%d / %d" % [mini(current, target), target]

func _dragon_objective_text() -> String:
    var description := ""
    match dragon_stage_objective:
        0:
            description = "Reach %d points" % dragon_stage_target_points
        1:
            description = "Defeat %d rival dragons" % dragon_stage_target_kills
        2:
            description = "Survive for %d seconds" % dragon_stage_survive_seconds
        3:
            description = "Collect %d food items" % dragon_stage_target_food
        4:
            description = "Grow to length %d" % dragon_stage_target_length
        5:
            description = "Defeat %d rivals and collect %d food" % [dragon_stage_target_kills, dragon_stage_target_food]
        6:
            description = "Survive %d seconds without taking damage" % dragon_stage_survive_seconds
        7:
            description = "Defeat every rival dragon (%d)" % maxi(dragon_enemy_count, dragon_stage_target_kills)
    return description

func _update_hud() -> void:
    if hud_label:
        hud_label.text = "BATTLE   SIZE %d   SCORE %d   LIVES %d" % [player_segments.size(), score, lives]
    if is_instance_valid(stage_objective_label):
        if dragon_stage_mode:
            stage_objective_label.visible = true
            stage_objective_label.text = "STAGE %d  •  CHALLENGE %03d\nGOAL: %s\nPROGRESS: %s" % [dragon_stage_number, dragon_challenge_id, _dragon_objective_text(), _dragon_objective_progress()]
        else:
            stage_objective_label.visible = false
