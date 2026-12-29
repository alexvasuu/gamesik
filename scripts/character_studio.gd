extends Node3D

const SAVE_PATH := "user://night_city_character_v02.json"
const SHADER_PATH := "res://shaders/character_customizer.gdshader"
const MODEL_PATHS := {
    "Женский": "res://assets/woman_base_rigged.glb",
    "Мужской": "res://assets/man_base_rigged.glb"
}
const HAIR_MASK_PATHS := {
    "Женский": ["res://assets/woman_hair_tint.png", "res://assets/woman_hair_motion.png"],
    "Мужской": ["res://assets/man_hair_tint.png", "res://assets/man_hair_motion.png"]
}
const DEFAULTS := {
    "height": 0.0, "shoulders": 0.0, "chest": 0.0, "bust": 0.0,
    "waist": 0.0, "abdomen": 0.0, "hips": 0.0, "glutes": 0.0,
    "thighs": 0.0, "calves": 0.0, "arms": 0.0, "neck": 0.0,
    "head_width": 0.0, "jaw_width": 0.0, "cheeks": 0.0, "nose": 0.0,
    "hair_motion": 0.35
}

var current_gender := "Женский"
var values: Dictionary = DEFAULTS.duplicate(true)
var hair_color := Color("#39251f")
var current_model: Node3D
var pivot: Node3D
var camera: Camera3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var shader_materials: Array[ShaderMaterial] = []
var bone_indices: Dictionary = {}
var base_bone_rotations: Dictionary = {}
var preview_mode := "idle"
var idle_clock := 0.0
var drag_view := false
var previous_mouse := Vector2.ZERO
var yaw := PI
var status_label: Label
var model_details: Label
var gender_option: OptionButton
var tabs: TabContainer
var body_box: VBoxContainer
var face_box: VBoxContainer
var hair_box: VBoxContainer
var motion_box: VBoxContainer

func _ready() -> void:
    _make_world()
    _make_ui()
    _load_preset()
    _load_model(current_gender)

func _process(delta: float) -> void:
    idle_clock += delta
    if pivot:
        pivot.rotation.y = lerp_angle(pivot.rotation.y, yaw, min(1.0, delta * 8.0))
    if preview_mode == "idle" and skeleton:
        _update_idle_pose()

func _input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                var pos := get_viewport().get_mouse_position()
                var width := get_viewport().get_visible_rect().size.x
                drag_view = pos.x > 430 and pos.x < width - 260
                previous_mouse = pos
            else:
                drag_view = false
        elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            camera.position.z = max(2.4, camera.position.z - 0.18)
            camera.look_at(Vector3(0, 0.9, 0), Vector3.UP)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            camera.position.z = min(5.5, camera.position.z + 0.18)
            camera.look_at(Vector3(0, 0.9, 0), Vector3.UP)
    elif event is InputEventMouseMotion and drag_view:
        var pos := get_viewport().get_mouse_position()
        yaw += (pos.x - previous_mouse.x) * 0.009
        previous_mouse = pos
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_LEFT:
            yaw -= 0.22
        elif event.keycode == KEY_RIGHT:
            yaw += 0.22

func _make_world() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("#0c121b")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#a4b3ca")
    env.ambient_light_energy = 0.72
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world.environment = env
    add_child(world)

    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-34, -26, 0)
    key.light_color = Color("#fff0df")
    key.light_energy = 1.45
    key.shadow_enabled = true
    add_child(key)

    var fill := OmniLight3D.new()
    fill.position = Vector3(-2.2, 2.5, 1.8)
    fill.light_color = Color("#92b8ed")
    fill.light_energy = 1.8
    fill.omni_range = 6.5
    add_child(fill)

    var rim := OmniLight3D.new()
    rim.position = Vector3(1.8, 2.6, -1.7)
    rim.light_color = Color("#e8a9a0")
    rim.light_energy = 2.4
    rim.omni_range = 6.0
    add_child(rim)

    var floor := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(30, 30)
    floor.mesh = plane
    var floor_mat := StandardMaterial3D.new()
    floor_mat.albedo_color = Color("#1c2633")
    floor_mat.roughness = 0.78
    floor.material_override = floor_mat
    floor.position.y = -0.08
    add_child(floor)

    var dais := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 1.08
    cylinder.bottom_radius = 1.14
    cylinder.height = 0.13
    cylinder.radial_segments = 96
    dais.mesh = cylinder
    var dais_mat := StandardMaterial3D.new()
    dais_mat.albedo_color = Color("#2c3949")
    dais_mat.metallic = 0.22
    dais_mat.roughness = 0.34
    dais.material_override = dais_mat
    dais.position.y = -0.02
    add_child(dais)

    var ring := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = 1.12
    torus.outer_radius = 1.16
    ring.mesh = torus
    var ring_mat := StandardMaterial3D.new()
    ring_mat.albedo_color = Color("#93b9e5")
    ring_mat.emission_enabled = true
    ring_mat.emission = Color("#496e9c")
    ring_mat.emission_energy_multiplier = 0.4
    ring.material_override = ring_mat
    ring.position.y = 0.05
    add_child(ring)

    pivot = Node3D.new()
    pivot.position.y = 0.04
    add_child(pivot)

    camera = Camera3D.new()
    camera.position = Vector3(0, 1.02, 4.25)
    camera.fov = 33
    camera.look_at(Vector3(0, 0.88, 0), Vector3.UP)
    add_child(camera)
    camera.current = true

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 2
    add_child(layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(root)

    var header := PanelContainer.new()
    header.anchor_left = 0.0
    header.anchor_right = 1.0
    header.offset_left = 20
    header.offset_right = -20
    header.offset_top = 16
    header.offset_bottom = 74
    _panel_style(header, Color("#151e2a", 0.97), 13)
    root.add_child(header)
    var header_row := HBoxContainer.new()
    header_row.add_theme_constant_override("separation", 14)
    header.add_child(header_row)
    var logo := Label.new()
    logo.text = "NIGHT CITY"
    logo.add_theme_font_size_override("font_size", 22)
    logo.add_theme_color_override("font_color", Color("#f0f3f8"))
    header_row.add_child(logo)
    var subtitle := Label.new()
    subtitle.text = "CHARACTER STUDIO  /  BODY & FACE"
    subtitle.add_theme_font_size_override("font_size", 10)
    subtitle.add_theme_color_override("font_color", Color("#93a5bc"))
    subtitle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    header_row.add_child(subtitle)
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header_row.add_child(spacer)
    var reset := _button("СБРОСИТЬ")
    reset.pressed.connect(_reset_values)
    header_row.add_child(reset)
    var save := _button("СОХРАНИТЬ ОБРАЗ")
    save.pressed.connect(_save_preset)
    header_row.add_child(save)

    var panel := PanelContainer.new()
    panel.anchor_top = 0.0
    panel.anchor_bottom = 1.0
    panel.offset_left = 20
    panel.offset_top = 90
    panel.offset_right = 420
    panel.offset_bottom = -18
    _panel_style(panel, Color("#151e2a", 0.98), 15)
    root.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 9)
    panel.add_child(column)

    var title := Label.new()
    title.text = "КОНСТРУКТОР ПЕРСОНАЖА"
    title.add_theme_font_size_override("font_size", 15)
    title.add_theme_color_override("font_color", Color("#f2f4f8"))
    column.add_child(title)
    var info := Label.new()
    info.text = "Изменения применяются к модели в реальном времени"
    info.add_theme_font_size_override("font_size", 10)
    info.add_theme_color_override("font_color", Color("#91a1b6"))
    column.add_child(info)

    gender_option = OptionButton.new()
    gender_option.add_item("Женский персонаж")
    gender_option.add_item("Мужской персонаж")
    gender_option.item_selected.connect(_on_gender)
    column.add_child(gender_option)

    tabs = TabContainer.new()
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(tabs)

    body_box = _new_tab("Тело")
    _section(body_box, "РОСТ И СИЛУЭТ")
    _slider(body_box, "Рост", "height", -0.08, 0.08, " см")
    _section(body_box, "ВЕРХНЯЯ ЧАСТЬ")
    _slider(body_box, "Ширина плеч", "shoulders", -1.0, 1.0, "")
    _slider(body_box, "Объём груди", "chest", -1.0, 1.0, "")
    _slider(body_box, "Размер груди", "bust", -1.0, 1.0, "")
    _slider(body_box, "Объём рук", "arms", -1.0, 1.0, "")
    _slider(body_box, "Толщина шеи", "neck", -1.0, 1.0, "")
    _section(body_box, "ТАЛИЯ И НИЖНЯЯ ЧАСТЬ")
    _slider(body_box, "Талия", "waist", -1.0, 1.0, "")
    _slider(body_box, "Живот", "abdomen", -1.0, 1.0, "")
    _slider(body_box, "Ширина бёдер", "hips", -1.0, 1.0, "")
    _slider(body_box, "Объём ягодиц", "glutes", -1.0, 1.0, "")
    _slider(body_box, "Объём бёдер / ног", "thighs", -1.0, 1.0, "")
    _slider(body_box, "Икры", "calves", -1.0, 1.0, "")

    face_box = _new_tab("Лицо")
    _section(face_box, "ПРОПОРЦИИ ЛИЦА")
    _slider(face_box, "Ширина головы", "head_width", -1.0, 1.0, "")
    _slider(face_box, "Ширина челюсти", "jaw_width", -1.0, 1.0, "")
    _slider(face_box, "Объём щёк", "cheeks", -1.0, 1.0, "")
    _slider(face_box, "Выступ носа", "nose", -1.0, 1.0, "")
    var face_note := Label.new()
    face_note.text = "Эти параметры — процедурные деформации сетки, не фотограмметрический скульпт. Настоящая мимика и лицевой риг пока отсутствуют в исходной модели."
    face_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    face_note.add_theme_font_size_override("font_size", 10)
    face_note.add_theme_color_override("font_color", Color("#899ab0"))
    face_box.add_child(face_note)

    hair_box = _new_tab("Волосы")
    _section(hair_box, "ЦВЕТ ВОЛОС")
    _hair_color_button(hair_box, "Натуральный каштановый", Color("#503222"))
    _hair_color_button(hair_box, "Тёмный шоколад", Color("#261913"))
    _hair_color_button(hair_box, "Чёрный", Color("#151519"))
    _hair_color_button(hair_box, "Пшеничный блонд", Color("#b99558"))
    _hair_color_button(hair_box, "Светлый блонд", Color("#d3b77b"))
    _hair_color_button(hair_box, "Медный", Color("#994b2b"))
    _hair_color_button(hair_box, "Красный", Color("#8d3028"))
    _hair_color_button(hair_box, "Пепельный", Color("#777b81"))
    _hair_color_button(hair_box, "Платиновый", Color("#c7c2ae"))
    _hair_color_button(hair_box, "Тёмно-синий", Color("#25364b"))
    _section(hair_box, "ДВИЖЕНИЕ ВОЛОС")
    _slider(hair_box, "Лёгкое движение", "hair_motion", 0.0, 1.0, "")
    var hair_note := Label.new()
    hair_note.text = "Цвет меняется по UV-маске участков волос. Исходная причёска пока одна; реалистичные отдельные Groom-пряди и физика длинных волос — следующий уровень модели."
    hair_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hair_note.add_theme_font_size_override("font_size", 10)
    hair_note.add_theme_color_override("font_color", Color("#899ab0"))
    hair_box.add_child(hair_note)

    motion_box = _new_tab("Движение")
    _section(motion_box, "ПОВЕДЕНИЕ ПЕРСОНАЖА")
    var idle := _button("СПОКОЙНАЯ СТОЙКА")
    idle.pressed.connect(func() -> void: _set_preview_mode("idle"))
    motion_box.add_child(idle)
    var walk := _button("ХОДЬБА")
    walk.pressed.connect(func() -> void: _set_preview_mode("walk"))
    motion_box.add_child(walk)
    var run := _button("БЕГ")
    run.pressed.connect(func() -> void: _set_preview_mode("run"))
    motion_box.add_child(run)
    var preview_note := Label.new()
    preview_note.text = "В спокойной стойке персонаж дышит, слегка переносит вес, двигает плечами и головой. Ходьба и бег проигрываются циклически."
    preview_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    preview_note.add_theme_font_size_override("font_size", 10)
    preview_note.add_theme_color_override("font_color", Color("#899ab0"))
    motion_box.add_child(preview_note)
    var details_title := Label.new()
    details_title.text = "ДАННЫЕ МОДЕЛИ"
    details_title.add_theme_font_size_override("font_size", 10)
    details_title.add_theme_color_override("font_color", Color("#91a6c1"))
    motion_box.add_child(details_title)
    model_details = Label.new()
    model_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    model_details.add_theme_font_size_override("font_size", 10)
    model_details.add_theme_color_override("font_color", Color("#a9b8cb"))
    motion_box.add_child(model_details)

    var footer := PanelContainer.new()
    _panel_style(footer, Color("#202b3a"), 8)
    column.add_child(footer)
    status_label = Label.new()
    status_label.text = "Подготовка модели…"
    status_label.add_theme_font_size_override("font_size", 10)
    status_label.add_theme_color_override("font_color", Color("#b8c8db"))
    footer.add_child(status_label)

    var hint := Label.new()
    hint.text = "Вращение: зажми ЛКМ на модели  •  Приближение: колесо мыши"
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 10)
    hint.add_theme_color_override("font_color", Color("#8092aa"))
    root.add_child(hint)
    hint.anchor_left = 0.27
    hint.anchor_right = 0.97
    hint.anchor_top = 0.93
    hint.anchor_bottom = 0.98

func _new_tab(tab_name: String) -> VBoxContainer:
    var scroll := ScrollContainer.new()
    scroll.name = tab_name
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var box := VBoxContainer.new()
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.add_theme_constant_override("separation", 8)
    scroll.add_child(box)
    tabs.add_child(scroll)
    return box

func _load_model(gender: String) -> void:
    current_gender = gender
    if current_model:
        pivot.remove_child(current_model)
        current_model.queue_free()
    current_model = null
    skeleton = null
    animation_player = null
    shader_materials.clear()
    bone_indices.clear()
    base_bone_rotations.clear()

    var path: String = MODEL_PATHS[current_gender]
    if not ResourceLoader.exists(path):
        status_label.text = "Не найдена модель: " + path
        return
    var packed := load(path) as PackedScene
    if packed == null:
        status_label.text = "Ошибка импорта GLB."
        return
    current_model = packed.instantiate() as Node3D
    pivot.add_child(current_model)
    current_model.position = Vector3.ZERO
    current_model.rotation = Vector3.ZERO
    current_model.scale = Vector3.ONE

    _scan_model(current_model)
    _capture_bones()
    _prepare_character_materials()
    _set_preview_mode("idle")
    _apply_customization()
    _update_model_details()
    status_label.text = current_gender + " модель загружена"

func _scan_model(node: Node) -> void:
    if node is Skeleton3D and skeleton == null:
        skeleton = node as Skeleton3D
    if node is AnimationPlayer and animation_player == null:
        animation_player = node as AnimationPlayer
    for child in node.get_children():
        _scan_model(child)

func _capture_bones() -> void:
    if skeleton == null:
        return
    for i in range(skeleton.get_bone_count()):
        var name := skeleton.get_bone_name(i)
        bone_indices[name.to_lower()] = i
        base_bone_rotations[i] = skeleton.get_bone_pose_rotation(i)

func _prepare_character_materials() -> void:
    if current_model == null:
        return
    var tint_path: String = HAIR_MASK_PATHS[current_gender][0]
    var motion_path: String = HAIR_MASK_PATHS[current_gender][1]
    if not ResourceLoader.exists(tint_path) or not ResourceLoader.exists(motion_path):
        status_label.text = "Не найдены UV-маски волос."
        return
    var tint_mask := load(tint_path) as Texture2D
    var motion_mask := load(motion_path) as Texture2D
    var shader := load(SHADER_PATH) as Shader
    if shader == null:
        status_label.text = "Не найден шейдер персонажа."
        return
    var stack: Array[Node] = [current_model]
    while not stack.is_empty():
        var node := stack.pop_back()
        if node is MeshInstance3D:
            var mesh_instance := node as MeshInstance3D
            if mesh_instance.mesh == null:
                continue
            for surface in range(mesh_instance.mesh.get_surface_count()):
                var source := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
                var mat := ShaderMaterial.new()
                mat.shader = shader
                if source:
                    mat.set_shader_parameter("base_color_texture", source.albedo_texture)
                    mat.set_shader_parameter("normal_texture", source.normal_texture)
                    mat.set_shader_parameter("orm_texture", source.metallic_texture)
                    mat.set_shader_parameter("roughness_fallback", source.roughness)
                    mat.set_shader_parameter("metallic_fallback", source.metallic)
                mat.set_shader_parameter("hair_tint_mask", tint_mask)
                mat.set_shader_parameter("hair_motion_mask", motion_mask)
                mat.set_shader_parameter("hair_color", hair_color)
                mesh_instance.set_surface_override_material(surface, mat)
                shader_materials.append(mat)
        for child in node.get_children():
            stack.append(child)
    if shader_materials.is_empty():
        status_label.text = "В модели не найдены MeshInstance3D."

func _apply_customization() -> void:
    if shader_materials.is_empty():
        return
    var height_base := 1.68 if current_gender == "Женский" else 1.80
    for mat in shader_materials:
        mat.set_shader_parameter("character_height", height_base)
        mat.set_shader_parameter("is_female", 1.0 if current_gender == "Женский" else 0.0)
        mat.set_shader_parameter("height_offset", float(values.height))
        mat.set_shader_parameter("shoulders", float(values.shoulders))
        mat.set_shader_parameter("chest_volume", float(values.chest))
        mat.set_shader_parameter("bust_volume", float(values.bust))
        mat.set_shader_parameter("waist_width", float(values.waist))
        mat.set_shader_parameter("abdomen_volume", float(values.abdomen))
        mat.set_shader_parameter("hip_width", float(values.hips))
        mat.set_shader_parameter("glute_volume", float(values.glutes))
        mat.set_shader_parameter("thigh_volume", float(values.thighs))
        mat.set_shader_parameter("calf_volume", float(values.calves))
        mat.set_shader_parameter("arm_volume", float(values.arms))
        mat.set_shader_parameter("neck_width", float(values.neck))
        mat.set_shader_parameter("head_width", float(values.head_width))
        mat.set_shader_parameter("jaw_width", float(values.jaw_width))
        mat.set_shader_parameter("cheek_fullness", float(values.cheeks))
        mat.set_shader_parameter("nose_projection", float(values.nose))
        mat.set_shader_parameter("hair_color", hair_color)
        mat.set_shader_parameter("hair_motion_strength", float(values.hair_motion))

func _set_preview_mode(mode: String) -> void:
    preview_mode = mode
    if animation_player:
        animation_player.stop()
    if skeleton:
        for index in base_bone_rotations:
            skeleton.set_bone_pose_rotation(int(index), base_bone_rotations[index])
    if mode == "walk" or mode == "run":
        if animation_player == null:
            status_label.text = "В модели отсутствует AnimationPlayer."
            preview_mode = "idle"
            return
        var target := mode
        for clip in animation_player.get_animation_list():
            if clip.to_lower() == target:
                var anim := animation_player.get_animation(clip)
                anim.loop_mode = Animation.LOOP_LINEAR
                animation_player.play(clip)
                status_label.text = "Циклическая анимация: " + clip
                return
        status_label.text = "Не найдена анимация: " + target
        preview_mode = "idle"
    elif status_label:
        status_label.text = "Активна живая спокойная стойка."

func _update_idle_pose() -> void:
    if skeleton == null:
        return
    var breath := sin(idle_clock * 1.65)
    var sway := sin(idle_clock * 0.62)
    var settle := sin(idle_clock * 0.31 + 1.1)
    _rotate_bone("Hips", Vector3(0.0, 0.0, sway * 0.009))
    _rotate_bone("Spine02", Vector3(breath * 0.010, 0.0, sway * 0.003))
    _rotate_bone("Spine01", Vector3(breath * 0.006, 0.0, -sway * 0.002))
    _rotate_bone("Spine", Vector3(breath * 0.004, 0.0, 0.0))
    _rotate_bone("neck", Vector3(settle * 0.008, sway * 0.004, 0.0))
    _rotate_bone("Head", Vector3(sin(idle_clock * 0.48) * 0.008, sin(idle_clock * 0.36) * 0.009, 0.0))
    _rotate_bone("LeftShoulder", Vector3(0.0, 0.0, sin(idle_clock * 0.9) * 0.006))
    _rotate_bone("RightShoulder", Vector3(0.0, 0.0, -sin(idle_clock * 0.9) * 0.006))

func _rotate_bone(bone_name: String, euler_delta: Vector3) -> void:
    var key := bone_name.to_lower()
    if not bone_indices.has(key):
        return
    var index: int = bone_indices[key]
    var base: Quaternion = base_bone_rotations[index]
    skeleton.set_bone_pose_rotation(index, base * Quaternion.from_euler(euler_delta))

func _update_model_details() -> void:
    var bones := skeleton.get_bone_count() if skeleton else 0
    var clips := animation_player.get_animation_list() if animation_player else PackedStringArray()
    model_details.text = "Скелет: %d костей\nАнимации: %s\nФормы лица в исходнике: нет\nПроцедурные параметры: 16" % [bones, ", ".join(clips)]

func _on_gender(index: int) -> void:
    _load_model("Женский" if index == 0 else "Мужской")

func _slider(parent: VBoxContainer, title: String, key: String, min_value: float, max_value: float, suffix: String) -> void:
    var block := VBoxContainer.new()
    block.add_theme_constant_override("separation", 2)
    parent.add_child(block)
    var row := HBoxContainer.new()
    block.add_child(row)
    var label := Label.new()
    label.text = title
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.add_theme_font_size_override("font_size", 11)
    row.add_child(label)
    var value_label := Label.new()
    value_label.custom_minimum_size.x = 52
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value_label.add_theme_font_size_override("font_size", 10)
    row.add_child(value_label)
    var slider := HSlider.new()
    slider.min_value = min_value
    slider.max_value = max_value
    slider.step = 0.01
    slider.value = float(values[key])
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.custom_minimum_size.y = 18
    _update_value_label(value_label, float(values[key]), key, suffix)
    slider.value_changed.connect(func(value: float) -> void:
        values[key] = value
        _update_value_label(value_label, value, key, suffix)
        _apply_customization()
    )
    block.add_child(slider)

func _update_value_label(label: Label, value: float, key: String, suffix: String) -> void:
    if key == "height":
        label.text = "%+.0f cm" % (value * 100.0)
    else:
        label.text = "%+.0f%%" % (value * 100.0)

func _section(parent: VBoxContainer, title: String) -> void:
    var label := Label.new()
    label.text = title
    label.add_theme_font_size_override("font_size", 10)
    label.add_theme_color_override("font_color", Color("#91a8c4"))
    parent.add_child(label)

func _hair_color_button(parent: VBoxContainer, title: String, color: Color) -> void:
    var button := _button(title)
    button.pressed.connect(func() -> void:
        hair_color = color
        _apply_customization()
        status_label.text = "Цвет волос обновлён: " + title
    )
    parent.add_child(button)

func _button(title: String) -> Button:
    var button := Button.new()
    button.text = title
    button.custom_minimum_size.y = 32
    button.add_theme_font_size_override("font_size", 10)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color("#30435a")
    normal.set_corner_radius_all(7)
    button.add_theme_stylebox_override("normal", normal)
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color("#46627f")
    button.add_theme_stylebox_override("hover", hover)
    return button

func _panel_style(panel: PanelContainer, color: Color, radius: int) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(radius)
    style.set_border_width_all(1)
    style.border_color = Color("#35465d", 0.86)
    style.content_margin_left = 13
    style.content_margin_right = 13
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    panel.add_theme_stylebox_override("panel", style)

func _save_preset() -> void:
    var data := {
        "gender": current_gender,
        "values": values,
        "hair_color": hair_color.to_html(),
        "yaw": yaw
    }
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        status_label.text = "Не удалось сохранить образ."
        return
    file.store_string(JSON.stringify(data, "\t"))
    file.close()
    status_label.text = "Образ сохранён на этом компьютере."

func _load_preset() -> void:
    if not FileAccess.file_exists(SAVE_PATH):
        return
    var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        return
    var parsed = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        return
    current_gender = str(parsed.get("gender", "Женский"))
    var saved_values = parsed.get("values", {})
    if typeof(saved_values) == TYPE_DICTIONARY:
        for key in saved_values:
            if values.has(key):
                values[key] = float(saved_values[key])
    hair_color = Color.from_string(str(parsed.get("hair_color", "#39251f")), Color("#39251f"))
    yaw = float(parsed.get("yaw", PI))
    if gender_option:
        gender_option.select(0 if current_gender == "Женский" else 1)

func _reset_values() -> void:
    values = DEFAULTS.duplicate(true)
    hair_color = Color("#39251f")
    for child in body_box.get_children():
        _reset_slider_nodes(child)
    for child in face_box.get_children():
        _reset_slider_nodes(child)
    for child in hair_box.get_children():
        _reset_slider_nodes(child)
    _apply_customization()
    status_label.text = "Настройки сброшены."

func _reset_slider_nodes(node: Node) -> void:
    if node is HSlider:
        var slider := node as HSlider
        slider.value = 0.35 if slider.min_value == 0.0 and slider.max_value == 1.0 else 0.0
    for child in node.get_children():
        _reset_slider_nodes(child)
