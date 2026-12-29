extends Node3D

const SAVE_PATH := "user://night_city_character_v03.json"
const MODEL_PATHS := {
    "Женский": "res://assets/woman_base_rigged.glb",
    "Мужской": "res://assets/man_base_rigged.glb"
}
const HAIR_COLOR_KEYS := ["espresso", "chestnut", "black", "blonde", "platinum", "auburn", "copper", "ash", "blueblack", "rose"]
const HAIR_COLOR_LABELS := {
    "espresso": "Эспрессо",
    "chestnut": "Каштановый",
    "black": "Чёрный",
    "blonde": "Пшеничный блонд",
    "platinum": "Платиновый",
    "auburn": "Тёмно-рыжий",
    "copper": "Медный",
    "ash": "Пепельный",
    "blueblack": "Сине-чёрный",
    "rose": "Розово-русый"
}
const MORPH_KEYS := [
    "height", "shoulders", "chest", "bust", "arms", "neck",
    "waist", "abdomen", "hips", "glutes", "thighs", "calves",
    "head_width", "jaw_width", "cheeks", "nose",
    "eye_size", "eye_spacing", "nose_width", "lips_fullness", "chin"
]
const DEFAULTS := {
    "height": 0.0, "shoulders": 0.0, "chest": 0.0, "bust": 0.0,
    "arms": 0.0, "neck": 0.0, "waist": 0.0, "abdomen": 0.0,
    "hips": 0.0, "glutes": 0.0, "thighs": 0.0, "calves": 0.0,
    "head_width": 0.0, "jaw_width": 0.0, "cheeks": 0.0, "nose": 0.0,
    "eye_size": 0.0, "eye_spacing": 0.0, "nose_width": 0.0,
    "lips_fullness": 0.0, "chin": 0.0
}

var current_gender := "Женский"
var values: Dictionary = DEFAULTS.duplicate(true)
var hair_color_key := "chestnut"
var current_model: Node3D
var pivot: Node3D
var camera: Camera3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var morph_meshes: Array[MeshInstance3D] = []
var hair_materials: Array[StandardMaterial3D] = []
var hair_texture_cache: Dictionary = {}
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
var slider_controls: Dictionary = {}

func _ready() -> void:
    _make_world()
    _load_preset()
    _make_ui()
    _load_model(current_gender)
    if OS.get_environment("NIGHT_CITY_SELF_TEST") == "1":
        call_deferred("_run_self_test")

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
    subtitle.text = "CHARACTER STUDIO  /  CUSTOMIZER 04"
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
    column.add_theme_constant_override("separation", 8)
    panel.add_child(column)

    var title := Label.new()
    title.text = "КОНСТРУКТОР ПЕРСОНАЖА"
    title.add_theme_font_size_override("font_size", 15)
    title.add_theme_color_override("font_color", Color("#f2f4f8"))
    column.add_child(title)

    var info := Label.new()
    info.text = "Диапазоны настроены на более естественные изменения; формы плавно переходят друг в друга."
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info.add_theme_font_size_override("font_size", 10)
    info.add_theme_color_override("font_color", Color("#91a1b6"))
    column.add_child(info)

    gender_option = OptionButton.new()
    gender_option.add_item("Женский персонаж")
    gender_option.add_item("Мужской персонаж")
    gender_option.select(0 if current_gender == "Женский" else 1)
    gender_option.item_selected.connect(_on_gender)
    column.add_child(gender_option)

    tabs = TabContainer.new()
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(tabs)

    body_box = _new_tab("Тело")
    _section(body_box, "РОСТ И СИЛУЭТ")
    _slider(body_box, "Рост (за счёт длины ног)", "height", -0.10, 0.10)
    _section(body_box, "ВЕРХНЯЯ ЧАСТЬ")
    _slider(body_box, "Ширина плеч", "shoulders", -1.0, 1.0)
    _slider(body_box, "Объём грудной клетки", "chest", -1.0, 1.0)
    _slider(body_box, "Размер груди", "bust", -1.0, 1.0)
    _slider(body_box, "Объём рук", "arms", -1.0, 1.0)
    _slider(body_box, "Толщина шеи", "neck", -1.0, 1.0)
    _section(body_box, "ТАЛИЯ И НИЖНЯЯ ЧАСТЬ")
    _slider(body_box, "Ширина талии", "waist", -1.0, 1.0)
    _slider(body_box, "Объём живота", "abdomen", -1.0, 1.0)
    _slider(body_box, "Ширина бёдер", "hips", -1.0, 1.0)
    _slider(body_box, "Объём ягодиц", "glutes", -1.0, 1.0)
    _slider(body_box, "Объём бёдер / ног", "thighs", -1.0, 1.0)
    _slider(body_box, "Объём икр", "calves", -1.0, 1.0)

    face_box = _new_tab("Лицо")
    _section(face_box, "ФОРМА ЛИЦА")
    _slider(face_box, "Ширина головы", "head_width", -1.0, 1.0)
    _slider(face_box, "Ширина челюсти", "jaw_width", -1.0, 1.0)
    _slider(face_box, "Объём щёк", "cheeks", -1.0, 1.0)
    _slider(face_box, "Выступ носа", "nose", -1.0, 1.0)
    _slider(face_box, "Ширина носа", "nose_width", -1.0, 1.0)
    _slider(face_box, "Размер глаз", "eye_size", -1.0, 1.0)
    _slider(face_box, "Расстояние между глазами", "eye_spacing", -1.0, 1.0)
    _slider(face_box, "Объём губ", "lips_fullness", -1.0, 1.0)
    _slider(face_box, "Форма подбородка", "chin", -1.0, 1.0)
    var face_note := Label.new()
    face_note.text = "Формы создаются непосредственно на сетке. Это базовый процедурный скульптинг; полноценная мимика потребует отдельного лицевого рига."
    face_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    face_note.add_theme_font_size_override("font_size", 10)
    face_note.add_theme_color_override("font_color", Color("#899ab0"))
    face_box.add_child(face_note)

    hair_box = _new_tab("Волосы")
    _section(hair_box, "ЦВЕТ ВОЛОС")
    for key in HAIR_COLOR_KEYS:
        _hair_color_button(hair_box, HAIR_COLOR_LABELS[key], key)
    var hair_note := Label.new()
    hair_note.text = "Цвет перекрашивает только участки волос в UV-текстуре и сохраняет исходную детализацию прядей. Смена причёсок и физика отдельных волос — отдельная задача."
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
    preview_note.text = "В спокойной стойке герой дышит, переносит вес, слегка двигает плечами и головой."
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
    morph_meshes.clear()
    hair_materials.clear()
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
    _build_character_morphs()
    _prepare_hair_materials()
    _set_preview_mode("idle")
    _apply_customization()
    _apply_hair_color()
    _update_model_details()
    if gender_option:
        gender_option.select(0 if current_gender == "Женский" else 1)
    status_label.text = current_gender + " персонаж загружен · %d морфов" % MORPH_KEYS.size()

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

func _build_character_morphs() -> void:
    if current_model == null:
        return
    var stack: Array[Node] = [current_model]
    var model_height := 1.68 if current_gender == "Женский" else 1.80
    while not stack.is_empty():
        var node: Node = stack.pop_back()
        if node is MeshInstance3D:
            var mesh_instance := node as MeshInstance3D
            if mesh_instance.mesh is ArrayMesh:
                var source := mesh_instance.mesh as ArrayMesh
                if source.get_blend_shape_count() == 0:
                    var rebuilt := _make_morph_mesh(source, model_height)
                    if rebuilt:
                        mesh_instance.mesh = rebuilt
                        morph_meshes.append(mesh_instance)
                else:
                    # Keep imported morphs if the asset is upgraded later.
                    morph_meshes.append(mesh_instance)
        for child in node.get_children():
            stack.append(child)

func _make_morph_mesh(source: ArrayMesh, model_height: float) -> ArrayMesh:
    if source.get_surface_count() == 0:
        return null

    var result := ArrayMesh.new()
    result.resource_name = source.resource_name
    result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
    for key in MORPH_KEYS:
        result.add_blend_shape(StringName(key))

    for surface in range(source.get_surface_count()):
        var arrays: Array = source.surface_get_arrays(surface)
        if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
            continue
        var base_vertices := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
        var base_normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
        var base_tangents := arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array
        var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
        if indices.is_empty():
            indices = PackedInt32Array()
            for i in range(base_vertices.size()):
                indices.append(i)

        var blend_surfaces: Array[Array] = []
        for key in MORPH_KEYS:
            var target_vertices := PackedVector3Array()
            target_vertices.resize(base_vertices.size())
            for i in range(base_vertices.size()):
                target_vertices[i] = _morph_delta(base_vertices[i], key, model_height)

            var shape_arrays: Array = []
            shape_arrays.resize(Mesh.ARRAY_MAX)
            shape_arrays[Mesh.ARRAY_VERTEX] = target_vertices

            if not base_normals.is_empty():
                var normal_delta := PackedVector3Array()
                normal_delta.resize(base_normals.size())
                # Detailed normal correction is most important for the bust
                # and upper chest, so keep the costly pass limited to those.
                if key == "bust" or key == "chest":
                    var target_normals: PackedVector3Array = _calculate_normals(base_vertices, target_vertices, indices, base_normals)
                    for n in range(base_normals.size()):
                        normal_delta[n] = target_normals[n] - base_normals[n]
                shape_arrays[Mesh.ARRAY_NORMAL] = normal_delta

            if not base_tangents.is_empty():
                var tangent_delta := PackedFloat32Array()
                tangent_delta.resize(base_tangents.size())
                shape_arrays[Mesh.ARRAY_TANGENT] = tangent_delta

            blend_surfaces.append(shape_arrays)

        result.add_surface_from_arrays(
            source.surface_get_primitive_type(surface),
            arrays,
            blend_surfaces
        )
        result.surface_set_material(surface, source.surface_get_material(surface))

    result.custom_aabb = source.get_aabb().grow(0.18)
    return result

func _morph_delta(p: Vector3, key: String, model_height: float) -> Vector3:
    var y: float = clampf(p.y / model_height, 0.0, 1.0)
    var side: float = 1.0 if p.x >= 0.0 else -1.0
    var front: float = smoothstep(-0.02, 0.055, p.z)
    var ax: float = absf(p.x)
    var d := Vector3.ZERO

    match key:
        "height":
            # A restrained leg-length adjustment; keep the feet anchored.
            d.y = 0.060 * smoothstep(0.025, 0.52, y)
        "shoulders":
            d.x = side * 0.034 * _bell(y, 0.775, 0.080) * smoothstep(0.07, 0.15, ax)
        "chest":
            var zone := _bell(y, 0.725, 0.088) * smoothstep(0.035, 0.10, ax)
            d.x = side * 0.024 * zone
            d.z = front * 0.010 * _bell(y, 0.725, 0.082) * _bell(ax, 0.0, 0.22)
        "bust":
            # Two broad, overlapping ellipsoidal fields create a soft rounded
            # volume. A wide falloff avoids the sharp isolated peaks of v0.3.
            var center_y := model_height * 0.735
            var left_r := sqrt(pow((p.x + 0.086) / 0.095, 2.0) + pow((p.y - center_y) / 0.073, 2.0))
            var right_r := sqrt(pow((p.x - 0.086) / 0.095, 2.0) + pow((p.y - center_y) / 0.073, 2.0))
            var left_weight := 1.0 - smoothstep(0.42, 1.48, left_r)
            var right_weight := 1.0 - smoothstep(0.42, 1.48, right_r)
            var bust_weight := (left_weight + right_weight) * front
            var bust_strength := 0.034 if current_gender == "Женский" else 0.012
            d.z = bust_strength * bust_weight
            d.x = side * 0.004 * bust_weight
            d.y = -0.002 * bust_weight
        "arms":
            d.x = side * 0.022 * _bell(y, 0.635, 0.160) * smoothstep(0.16, 0.23, ax)
            d.z = sign(p.z) * 0.006 * _bell(y, 0.64, 0.15) * smoothstep(0.17, 0.25, ax)
        "neck":
            d.x = side * 0.012 * _bell(y, 0.835, 0.050) * _bell(ax, 0.045, 0.055)
        "waist":
            d.x = side * 0.027 * _bell(y, 0.610, 0.060) * smoothstep(0.025, 0.075, ax)
        "abdomen":
            d.z = front * 0.028 * _bell(y, 0.590, 0.080) * _bell(ax, 0.0, 0.155)
        "hips":
            d.x = side * 0.036 * _bell(y, 0.530, 0.085) * smoothstep(0.035, 0.080, ax)
        "glutes":
            d.z = -0.034 * (1.0 - front) * _bell(y, 0.525, 0.075) * _bell(ax, 0.105, 0.105)
        "thighs":
            d.x = side * 0.026 * _bell(y, 0.345, 0.120) * _bell(ax, 0.105, 0.100)
        "calves":
            d.x = side * 0.019 * _bell(y, 0.175, 0.080) * _bell(ax, 0.080, 0.080)
        "head_width":
            d.x = side * 0.017 * _bell(y, 0.930, 0.065) * smoothstep(0.015, 0.050, ax)
        "jaw_width":
            d.x = side * 0.014 * _bell(y, 0.880, 0.034) * smoothstep(0.012, 0.045, ax)
        "cheeks":
            var zone := _bell(y, 0.915, 0.030) * _bell(ax, 0.067, 0.045) * front
            d.x = side * 0.009 * zone
            d.z = 0.007 * zone
        "nose":
            d.z = 0.013 * front * _bell(y, 0.910, 0.020) * _bell(p.x, 0.0, 0.032)
        "eye_size":
            var eye_pair := _bell(p.x, -0.060, 0.032) + _bell(p.x, 0.060, 0.032)
            var eye_zone := eye_pair * _bell(y, 0.932, 0.020) * front
            d.x = side * 0.004 * eye_zone
            d.y = sign(p.y - model_height * 0.932) * 0.003 * eye_zone
            d.z = 0.002 * eye_zone
        "eye_spacing":
            var eye_pair := (_bell(p.x, -0.060, 0.034) + _bell(p.x, 0.060, 0.034)) * _bell(y, 0.932, 0.021) * front
            d.x = side * 0.008 * eye_pair
        "nose_width":
            d.x = side * 0.006 * front * _bell(y, 0.905, 0.015) * _bell(p.x, 0.0, 0.032)
        "lips_fullness":
            d.z = 0.008 * front * _bell(y, 0.882, 0.013) * _bell(p.x, 0.0, 0.038)
        "chin":
            d.z = 0.008 * front * _bell(y, 0.858, 0.026) * _bell(p.x, 0.0, 0.052)
    return d

func _bell(value: float, center: float, width: float) -> float:
    var q := (value - center) / width
    return exp(-q * q)

func _calculate_normals(base_vertices: PackedVector3Array, target_vertices: PackedVector3Array, indices: PackedInt32Array, fallback: PackedVector3Array) -> PackedVector3Array:
    var accum := PackedVector3Array()
    accum.resize(target_vertices.size())
    for i in range(0, indices.size() - 2, 3):
        var a: int = indices[i]
        var b: int = indices[i + 1]
        var c: int = indices[i + 2]
        var face := (target_vertices[b] - target_vertices[a]).cross(target_vertices[c] - target_vertices[a])
        accum[a] += face
        accum[b] += face
        accum[c] += face
    for i in range(accum.size()):
        if accum[i].length_squared() > 0.0000001:
            accum[i] = accum[i].normalized()
            if accum[i].dot(fallback[i]) < 0.0:
                accum[i] = -accum[i]
        else:
            accum[i] = fallback[i]
    return accum

func _apply_customization() -> void:
    for mesh_instance in morph_meshes:
        if mesh_instance.mesh == null:
            continue
        var mesh := mesh_instance.mesh
        for index in range(MORPH_KEYS.size()):
            var key: String = MORPH_KEYS[index]
            if index < mesh.get_blend_shape_count():
                mesh_instance.set_blend_shape_value(index, float(values[key]))
    if model_details:
        _update_model_details()

func _prepare_hair_materials() -> void:
    if current_model == null:
        return
    var stack: Array[Node] = [current_model]
    while not stack.is_empty():
        var node: Node = stack.pop_back()
        if node is MeshInstance3D:
            var mesh_instance := node as MeshInstance3D
            if mesh_instance.mesh == null:
                continue
            for surface in range(mesh_instance.mesh.get_surface_count()):
                var source := mesh_instance.mesh.surface_get_material(surface)
                if source is StandardMaterial3D:
                    var material := (source as StandardMaterial3D).duplicate() as StandardMaterial3D
                    material.albedo_color = Color.WHITE
                    mesh_instance.set_surface_override_material(surface, material)
                    hair_materials.append(material)
        for child in node.get_children():
            stack.append(child)

func _apply_hair_color() -> void:
    if hair_materials.is_empty():
        return
    var gender_key := "woman" if current_gender == "Женский" else "man"
    var path := "res://assets/hair_colours/%s_%s.jpg" % [gender_key, hair_color_key]
    var texture := hair_texture_cache.get(path) as Texture2D
    if texture == null:
        if not ResourceLoader.exists(path):
            status_label.text = "Не найден вариант цвета волос: " + hair_color_key
            return
        texture = load(path) as Texture2D
        if texture == null:
            status_label.text = "Не удалось загрузить текстуру волос."
            return
        hair_texture_cache[path] = texture
    for material in hair_materials:
        material.albedo_texture = texture
        material.albedo_color = Color.WHITE
    if status_label:
        status_label.text = "Цвет волос применён: " + HAIR_COLOR_LABELS[hair_color_key]

func _set_preview_mode(mode: String) -> void:
    preview_mode = mode
    if animation_player:
        animation_player.stop()
    if skeleton:
        for index in base_bone_rotations:
            skeleton.set_bone_pose_rotation(int(index), base_bone_rotations[index])
    if mode == "walk" or mode == "run":
        if animation_player == null:
            status_label.text = "В модели нет AnimationPlayer."
            preview_mode = "idle"
            return
        for clip in animation_player.get_animation_list():
            if clip.to_lower() == mode:
                var animation := animation_player.get_animation(clip)
                animation.loop_mode = Animation.LOOP_LINEAR
                animation_player.play(clip)
                status_label.text = "Циклическая анимация: " + clip
                return
        status_label.text = "Не найдена анимация: " + mode
        preview_mode = "idle"
    elif status_label:
        status_label.text = "Активна живая спокойная стойка."

func _update_idle_pose() -> void:
    if skeleton == null:
        return
    var breath := sin(idle_clock * 1.55)
    var sway := sin(idle_clock * 0.58)
    var settle := sin(idle_clock * 0.29 + 1.1)
    _rotate_bone("Hips", Vector3(0.0, 0.0, sway * 0.010))
    _rotate_bone("Spine02", Vector3(breath * 0.014, 0.0, sway * 0.004))
    _rotate_bone("Spine01", Vector3(breath * 0.008, 0.0, -sway * 0.003))
    _rotate_bone("Spine", Vector3(breath * 0.005, 0.0, 0.0))
    _rotate_bone("neck", Vector3(settle * 0.009, sway * 0.005, 0.0))
    _rotate_bone("Head", Vector3(sin(idle_clock * 0.48) * 0.009, sin(idle_clock * 0.36) * 0.010, 0.0))
    _rotate_bone("LeftShoulder", Vector3(0.0, 0.0, sin(idle_clock * 0.9) * 0.007))
    _rotate_bone("RightShoulder", Vector3(0.0, 0.0, -sin(idle_clock * 0.9) * 0.007))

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
    var active_morphs := 0
    for mesh_instance in morph_meshes:
        if mesh_instance.mesh:
            active_morphs = max(active_morphs, mesh_instance.mesh.get_blend_shape_count())
    model_details.text = "Скелет: %d костей\nАнимации: %s\nРабочие формы сетки: %d\nМатериалы с заменяемым цветом волос: %d" % [bones, ", ".join(clips), active_morphs, hair_materials.size()]

func _on_gender(index: int) -> void:
    _load_model("Женский" if index == 0 else "Мужской")

func _slider(parent: VBoxContainer, title: String, key: String, min_value: float, max_value: float) -> void:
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
    value_label.custom_minimum_size.x = 58
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value_label.add_theme_font_size_override("font_size", 10)
    row.add_child(value_label)
    var slider := HSlider.new()
    slider.min_value = min_value
    slider.max_value = max_value
    slider.step = 0.01
    slider.value = float(values[key])
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.custom_minimum_size.y = 19
    _update_value_label(value_label, key, float(values[key]))
    slider.value_changed.connect(func(value: float) -> void:
        values[key] = value
        _update_value_label(value_label, key, value)
        _apply_customization()
    )
    block.add_child(slider)
    slider_controls[key] = {"slider": slider, "label": value_label}

func _update_value_label(label: Label, key: String, value: float) -> void:
    if key == "height":
        label.text = "%+.0f см" % (value * 100.0)
    else:
        label.text = "%+.0f%%" % (value * 100.0)

func _section(parent: VBoxContainer, title: String) -> void:
    var label := Label.new()
    label.text = title
    label.add_theme_font_size_override("font_size", 10)
    label.add_theme_color_override("font_color", Color("#91a8c4"))
    parent.add_child(label)

func _hair_color_button(parent: VBoxContainer, title: String, key: String) -> void:
    var button := _button(title)
    button.pressed.connect(func() -> void:
        hair_color_key = key
        _apply_hair_color()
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
        "hair_color": hair_color_key,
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
    hair_color_key = str(parsed.get("hair_color", "chestnut"))
    if not HAIR_COLOR_KEYS.has(hair_color_key):
        hair_color_key = "chestnut"
    var saved_values = parsed.get("values", {})
    if typeof(saved_values) == TYPE_DICTIONARY:
        for key in saved_values:
            if values.has(key):
                values[key] = float(saved_values[key])
    yaw = float(parsed.get("yaw", PI))

func _reset_values() -> void:
    values = DEFAULTS.duplicate(true)
    hair_color_key = "chestnut"
    for key in slider_controls:
        var entry: Dictionary = slider_controls[key]
        var slider := entry.slider as HSlider
        slider.set_value_no_signal(float(values[key]))
        _update_value_label(entry.label as Label, key, float(values[key]))
    _apply_customization()
    _apply_hair_color()
    status_label.text = "Настройки сброшены."

func _run_self_test() -> void:
    var original_gender := current_gender
    var success := true
    for gender in ["Женский", "Мужской"]:
        if current_gender != gender:
            _load_model(gender)
        if morph_meshes.is_empty():
            push_error("SELF TEST: no morph mesh for " + gender)
            success = false
            continue
        for mesh_instance in morph_meshes:
            if mesh_instance.mesh == null or mesh_instance.mesh.get_blend_shape_count() != MORPH_KEYS.size():
                push_error("SELF TEST: wrong blend-shape count for " + gender)
                success = false
                continue
            for key in ["height", "bust", "hips", "glutes", "jaw_width"]:
                var index := MORPH_KEYS.find(key)
                mesh_instance.set_blend_shape_value(index, 0.8)
                if abs(mesh_instance.get_blend_shape_value(index) - 0.8) > 0.001:
                    push_error("SELF TEST: value did not apply: " + key)
                    success = false
                mesh_instance.set_blend_shape_value(index, 0.0)
        if hair_materials.is_empty():
            push_error("SELF TEST: no material for " + gender)
            success = false
        _apply_hair_color()
        print("NIGHT CITY SELF TEST: ", gender, " morphs=", MORPH_KEYS.size(), " materials=", hair_materials.size())
    if current_gender != original_gender:
        _load_model(original_gender)
    if success:
        print("NIGHT CITY SELF TEST: PASS — geometry morphs and hair textures are available.")
    else:
        push_error("NIGHT CITY SELF TEST: FAILED.")
        get_tree().quit(1)
