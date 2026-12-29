extends Node3D

const SAVE_PATH := "user://night_city_character.json"
const MODEL_PATHS := {
    "Женский": "res://assets/woman_base_rigged.glb",
    "Мужской": "res://assets/man_base_rigged.glb"
}
const BODY_DEFAULTS := {
    "height": 1.0, "shoulders": 1.0, "torso": 1.0,
    "waist": 1.0, "hips": 1.0, "arms": 1.0, "legs": 1.0
}

var current_gender := "Женский"
var body_values: Dictionary = BODY_DEFAULTS.duplicate(true)
var hair_color := Color("#39251f")
var current_model: Node3D
var pivot: Node3D
var camera: Camera3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var base_bone_scales: Dictionary = {}
var morph_entries: Array[Dictionary] = []
var mesh_nodes: Array[MeshInstance3D] = []
var drag_view := false
var previous_mouse := Vector2.ZERO
var yaw := PI
var status_label: Label
var model_details: Label
var face_box: VBoxContainer

func _ready() -> void:
    _make_world()
    _make_ui()
    _load_preset()
    _load_model(current_gender)

func _process(_delta: float) -> void:
    if pivot:
        pivot.rotation.y = lerp_angle(pivot.rotation.y, yaw, 0.12)

func _input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            var press_pos := get_viewport().get_mouse_position()
            var viewport_width := get_viewport().get_visible_rect().size.x
            drag_view = press_pos.x > 400 and press_pos.x < viewport_width - 300
            previous_mouse = press_pos
        else:
            drag_view = false
    elif event is InputEventMouseMotion and drag_view:
        var motion_pos := get_viewport().get_mouse_position()
        yaw += (motion_pos.x - previous_mouse.x) * 0.009
        previous_mouse = motion_pos
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_LEFT:
            yaw -= 0.22
        elif event.keycode == KEY_RIGHT:
            yaw += 0.22

func _make_world() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("#10151d")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#91a1bb")
    env.ambient_light_energy = 0.58
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world.environment = env
    add_child(world)

    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-38, -28, 0)
    key.light_color = Color("#ffe4ce")
    key.light_energy = 1.35
    key.shadow_enabled = true
    add_child(key)

    var fill := OmniLight3D.new()
    fill.position = Vector3(-2.2, 2.4, 1.4)
    fill.light_color = Color("#8db6ed")
    fill.light_energy = 2.2
    fill.omni_range = 7.0
    add_child(fill)

    var rim := OmniLight3D.new()
    rim.position = Vector3(1.7, 2.0, -1.6)
    rim.light_color = Color("#efa89d")
    rim.light_energy = 2.6
    rim.omni_range = 6.0
    add_child(rim)

    var floor := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(30, 30)
    floor.mesh = plane
    var floor_mat := StandardMaterial3D.new()
    floor_mat.albedo_color = Color("#202834")
    floor_mat.roughness = 0.82
    floor.material_override = floor_mat
    floor.position.y = -0.10
    add_child(floor)

    var dais := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 1.12
    cylinder.bottom_radius = 1.18
    cylinder.height = 0.16
    cylinder.radial_segments = 96
    dais.mesh = cylinder
    var dais_mat := StandardMaterial3D.new()
    dais_mat.albedo_color = Color("#333e50")
    dais_mat.metallic = 0.25
    dais_mat.roughness = 0.35
    dais.material_override = dais_mat
    dais.position.y = -0.015
    add_child(dais)

    var ring := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = 1.15
    torus.outer_radius = 1.19
    ring.mesh = torus
    var ring_mat := StandardMaterial3D.new()
    ring_mat.albedo_color = Color("#91b4db")
    ring_mat.emission_enabled = true
    ring_mat.emission = Color("#53799f")
    ring_mat.emission_energy_multiplier = 0.4
    ring.material_override = ring_mat
    ring.position.y = 0.07
    add_child(ring)

    pivot = Node3D.new()
    pivot.position.y = 0.07
    add_child(pivot)

    camera = Camera3D.new()
    camera.position = Vector3(0, 1.02, 4.3)
    camera.fov = 34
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
    header.anchor_left = 0
    header.anchor_right = 1
    header.offset_left = 22
    header.offset_right = -22
    header.offset_top = 18
    header.offset_bottom = 76
    _panel_style(header, Color("#171f2b", 0.96), 14)
    root.add_child(header)
    var header_row := HBoxContainer.new()
    header_row.add_theme_constant_override("separation", 14)
    header.add_child(header_row)
    var logo := Label.new()
    logo.text = "NIGHT CITY"
    logo.add_theme_font_size_override("font_size", 22)
    logo.add_theme_color_override("font_color", Color("#f0f3f8"))
    header_row.add_child(logo)
    var tag := Label.new()
    tag.text = "CHARACTER STUDIO  /  MILESTONE 01"
    tag.add_theme_font_size_override("font_size", 10)
    tag.add_theme_color_override("font_color", Color("#94a1b4"))
    tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    header_row.add_child(tag)
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header_row.add_child(spacer)
    var save := _button("СОХРАНИТЬ ОБРАЗ")
    save.pressed.connect(_save_preset)
    header_row.add_child(save)

    var panel := PanelContainer.new()
    panel.anchor_top = 0
    panel.anchor_bottom = 1
    panel.offset_left = 22
    panel.offset_top = 94
    panel.offset_right = 386
    panel.offset_bottom = -22
    _panel_style(panel, Color("#171f2b", 0.97), 16)
    root.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 9)
    panel.add_child(column)

    var title := Label.new()
    title.text = "СОЗДАНИЕ ПЕРСОНАЖА"
    title.add_theme_font_size_override("font_size", 16)
    title.add_theme_color_override("font_color", Color("#f2f4f8"))
    column.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "Настрой внешность и сохрани свой образ"
    subtitle.add_theme_font_size_override("font_size", 11)
    subtitle.add_theme_color_override("font_color", Color("#91a0b5"))
    column.add_child(subtitle)

    var gender := OptionButton.new()
    gender.add_item("Женский персонаж")
    gender.add_item("Мужской персонаж")
    gender.item_selected.connect(_on_gender)
    column.add_child(gender)

    var tabs := TabContainer.new()
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(tabs)

    var body_scroll := ScrollContainer.new()
    body_scroll.name = "Тело"
    body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var body_box := VBoxContainer.new()
    body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body_box.add_theme_constant_override("separation", 8)
    body_scroll.add_child(body_box)
    tabs.add_child(body_scroll)
    _section(body_box, "ПРОПОРЦИИ ТЕЛА")
    _slider(body_box, "Рост", "height", 0.90, 1.10)
    _slider(body_box, "Ширина плеч", "shoulders", 0.88, 1.15)
    _slider(body_box, "Объём корпуса", "torso", 0.90, 1.12)
    _slider(body_box, "Талия", "waist", 0.90, 1.12)
    _slider(body_box, "Бёдра", "hips", 0.90, 1.12)
    _slider(body_box, "Руки", "arms", 0.90, 1.12)
    _slider(body_box, "Ноги", "legs", 0.90, 1.12)

    var face_scroll := ScrollContainer.new()
    face_scroll.name = "Лицо"
    face_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    face_box = VBoxContainer.new()
    face_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    face_box.add_theme_constant_override("separation", 7)
    face_scroll.add_child(face_box)
    tabs.add_child(face_scroll)
    _section(face_box, "ДЕТАЛИ ЛИЦА")
    var face_info := Label.new()
    face_info.name = "FaceInfo"
    face_info.text = "Проверяю доступные Blend Shapes модели…"
    face_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    face_info.add_theme_font_size_override("font_size", 11)
    face_info.add_theme_color_override("font_color", Color("#a8b4c5"))
    face_box.add_child(face_info)

    var hair_scroll := ScrollContainer.new()
    hair_scroll.name = "Волосы"
    hair_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var hair_box := VBoxContainer.new()
    hair_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hair_box.add_theme_constant_override("separation", 8)
    hair_scroll.add_child(hair_box)
    tabs.add_child(hair_scroll)
    _section(hair_box, "ЦВЕТ ВОЛОС")
    _color_button(hair_box, "Каштановый", Color("#39251f"))
    _color_button(hair_box, "Шатен", Color("#684a35"))
    _color_button(hair_box, "Блонд", Color("#b89b68"))
    _color_button(hair_box, "Чёрный", Color("#17181d"))
    _color_button(hair_box, "Пепельный", Color("#888581"))
    var hair_note := Label.new()
    hair_note.text = "Список причёсок и длина волос — следующий этап. Здесь доступен перекрас исходного материала, если в модели он выделен отдельно."
    hair_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hair_note.add_theme_font_size_override("font_size", 10)
    hair_note.add_theme_color_override("font_color", Color("#8b9ab0"))
    hair_box.add_child(hair_note)

    var info_scroll := ScrollContainer.new()
    info_scroll.name = "Модель"
    info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var info_box := VBoxContainer.new()
    info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info_box.add_theme_constant_override("separation", 8)
    info_scroll.add_child(info_box)
    tabs.add_child(info_scroll)
    _section(info_box, "ПРЕДПРОСМОТР")
    var help := Label.new()
    help.text = "Зажми левую кнопку мыши в области персонажа и двигай мышь, чтобы вращать модель. Также работают стрелки ← →."
    help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    help.add_theme_font_size_override("font_size", 11)
    help.add_theme_color_override("font_color", Color("#a8b4c5"))
    info_box.add_child(help)
    var anim := _button("ПРОИГРАТЬ ХОДЬБУ / БЕГ")
    anim.pressed.connect(_play_animation)
    info_box.add_child(anim)
    model_details = Label.new()
    model_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    model_details.add_theme_font_size_override("font_size", 10)
    model_details.add_theme_color_override("font_color", Color("#91a1b6"))
    info_box.add_child(model_details)

    var footer := PanelContainer.new()
    _panel_style(footer, Color("#222d3b"), 9)
    column.add_child(footer)
    status_label = Label.new()
    status_label.text = "Загрузка модели…"
    status_label.add_theme_font_size_override("font_size", 11)
    status_label.add_theme_color_override("font_color", Color("#b9c9df"))
    footer.add_child(status_label)

func _load_model(gender: String) -> void:
    current_gender = gender
    if pivot == null:
        return
    if current_model:
        pivot.remove_child(current_model)
        current_model.queue_free()
    skeleton = null
    animation_player = null
    base_bone_scales.clear()
    mesh_nodes.clear()
    morph_entries.clear()
    var path: String = MODEL_PATHS[gender]
    if not ResourceLoader.exists(path):
        status_label.text = "Модель не найдена: " + path
        return
    var packed := load(path) as PackedScene
    if packed == null:
        status_label.text = "Не удалось импортировать GLB."
        return
    current_model = packed.instantiate() as Node3D
    pivot.add_child(current_model)
    current_model.position = Vector3.ZERO
    current_model.rotation.y = 0
    current_model.scale = Vector3.ONE
    _scan_model(current_model)
    _scan_morphs(current_model)
    _apply_body()
    _apply_hair()
    _set_first_animation()
    _refresh_face()
    _update_model_details()
    status_label.text = gender + " персонаж загружен"

func _scan_model(node: Node) -> void:
    if node is Skeleton3D and skeleton == null:
        skeleton = node as Skeleton3D
    if node is AnimationPlayer and animation_player == null:
        animation_player = node as AnimationPlayer
    if node is MeshInstance3D:
        mesh_nodes.append(node as MeshInstance3D)
    for child in node.get_children():
        _scan_model(child)
    if skeleton and base_bone_scales.is_empty():
        for i in range(skeleton.get_bone_count()):
            base_bone_scales[i] = skeleton.get_bone_pose_scale(i)

func _scan_morphs(node: Node) -> void:
    if node is MeshInstance3D:
        var mi := node as MeshInstance3D
        if mi.mesh:
            for i in range(mi.mesh.get_blend_shape_count()):
                morph_entries.append({"mesh": mi, "index": i, "name": mi.mesh.get_blend_shape_name(i)})
    for child in node.get_children():
        _scan_morphs(child)

func _refresh_face() -> void:
    for child in face_box.get_children():
        if child.name != "FaceInfo":
            face_box.remove_child(child)
            child.queue_free()
    var note := face_box.get_node("FaceInfo") as Label
    if morph_entries.is_empty():
        note.text = "В этой базовой модели лицевые Blend Shapes не предусмотрены. Сейчас лицо берётся из исходной модели. Следующий этап — отдельный лицевой риг и детальные морфы."
        return
    note.text = "Найдено форм: %d" % morph_entries.size()
    for entry in morph_entries:
        var mi: MeshInstance3D = entry.mesh
        var index: int = entry.index
        var caption := Label.new()
        caption.text = str(entry.name)
        caption.add_theme_font_size_override("font_size", 10)
        face_box.add_child(caption)
        var slider := HSlider.new()
        slider.min_value = 0.0
        slider.max_value = 1.0
        slider.step = 0.01
        slider.value = mi.get_blend_shape_value(index)
        slider.value_changed.connect(func(value: float) -> void:
            mi.set_blend_shape_value(index, value)
        )
        face_box.add_child(slider)

func _apply_body() -> void:
    if current_model == null:
        return
    current_model.scale = Vector3(1.0, float(body_values.height), 1.0)
    if skeleton == null:
        return
    for i in range(skeleton.get_bone_count()):
        var n := skeleton.get_bone_name(i).to_lower()
        var factor := Vector3.ONE
        if "shoulder" in n or "clavicle" in n:
            factor.x = float(body_values.shoulders)
        elif "spine" in n or "chest" in n:
            factor.x = float(body_values.torso)
            factor.z = float(body_values.torso)
        elif "pelvis" in n or "hips" in n:
            factor.x = float(body_values.waist)
            factor.z = float(body_values.waist)
        elif "arm" in n:
            factor.x = float(body_values.arms)
            factor.z = float(body_values.arms)
        elif "leg" in n or "thigh" in n or "calf" in n:
            factor.x = float(body_values.legs)
            factor.z = float(body_values.legs)
        var base_scale: Vector3 = base_bone_scales.get(i, Vector3.ONE)
        skeleton.set_bone_pose_scale(i, base_scale * factor)

func _apply_hair() -> void:
    var found := false
    for mi in mesh_nodes:
        var mesh_name := mi.name.to_lower()
        if "hair" not in mesh_name and "brow" not in mesh_name:
            continue
        if mi.mesh == null:
            continue
        found = true
        for s in range(mi.mesh.get_surface_count()):
            var source := mi.mesh.surface_get_material(s)
            if source is StandardMaterial3D:
                var mat := (source as StandardMaterial3D).duplicate() as StandardMaterial3D
                mat.albedo_color = hair_color
                mi.set_surface_override_material(s, mat)
    if not found and status_label:
        status_label.text = "Исходная модель не выделяет волосы отдельным материалом."

func _set_first_animation() -> void:
    if animation_player == null:
        return
    for clip in animation_player.get_animation_list():
        if "idle" in clip.to_lower():
            animation_player.play(clip)
            return
    for clip in animation_player.get_animation_list():
        if "walk" in clip.to_lower():
            animation_player.play(clip)
            return

func _play_animation() -> void:
    if animation_player == null:
        status_label.text = "В модели не найден AnimationPlayer."
        return
    for clip in animation_player.get_animation_list():
        if "walk" in clip.to_lower() or "run" in clip.to_lower():
            animation_player.play(clip)
            status_label.text = "Анимация: " + clip
            return
    status_label.text = "Анимация ходьбы/бега не найдена."

func _update_model_details() -> void:
    var bones := skeleton.get_bone_count() if skeleton else 0
    var clips := animation_player.get_animation_list() if animation_player else PackedStringArray()
    model_details.text = "Скелет: %d костей\nАнимации: %s\nФормы лица: %d" % [bones, ", ".join(clips), morph_entries.size()]

func _on_gender(index: int) -> void:
    _load_model("Женский" if index == 0 else "Мужской")

func _slider(parent: VBoxContainer, title: String, key: String, min_v: float, max_v: float) -> void:
    var line := HBoxContainer.new()
    parent.add_child(line)
    var label := Label.new()
    label.text = title
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.add_theme_font_size_override("font_size", 11)
    line.add_child(label)
    var value_label := Label.new()
    value_label.text = "1.00×"
    value_label.add_theme_font_size_override("font_size", 10)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value_label.custom_minimum_size.x = 45
    line.add_child(value_label)
    var slider := HSlider.new()
    slider.min_value = min_v
    slider.max_value = max_v
    slider.step = 0.01
    slider.value = float(body_values[key])
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.custom_minimum_size.y = 19
    slider.value_changed.connect(func(value: float) -> void:
        body_values[key] = value
        value_label.text = "%.2f×" % value
        _apply_body()
    )
    parent.add_child(slider)

func _section(parent: VBoxContainer, text_value: String) -> void:
    var label := Label.new()
    label.text = text_value
    label.add_theme_font_size_override("font_size", 10)
    label.add_theme_color_override("font_color", Color("#8ea6c7"))
    parent.add_child(label)

func _color_button(parent: VBoxContainer, text_value: String, color: Color) -> void:
    var b := _button(text_value)
    b.pressed.connect(func() -> void:
        hair_color = color
        _apply_hair()
        status_label.text = "Выбран цвет: " + text_value
    )
    parent.add_child(b)

func _button(text_value: String) -> Button:
    var b := Button.new()
    b.text = text_value
    b.custom_minimum_size.y = 34
    b.add_theme_font_size_override("font_size", 11)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color("#34465e")
    normal.set_corner_radius_all(7)
    b.add_theme_stylebox_override("normal", normal)
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color("#49627f")
    b.add_theme_stylebox_override("hover", hover)
    return b

func _panel_style(panel: PanelContainer, color: Color, radius: int) -> void:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.set_corner_radius_all(radius)
    s.set_border_width_all(1)
    s.border_color = Color("#3d4a5e", 0.78)
    s.content_margin_left = 14
    s.content_margin_right = 14
    s.content_margin_top = 10
    s.content_margin_bottom = 10
    panel.add_theme_stylebox_override("panel", s)

func _save_preset() -> void:
    var data := {
        "gender": current_gender,
        "body": body_values,
        "hair": hair_color.to_html(),
        "yaw": yaw
    }
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        status_label.text = "Ошибка сохранения пресета."
        return
    file.store_string(JSON.stringify(data, "\t"))
    file.close()
    status_label.text = "Образ сохранён."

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
    var saved = parsed.get("body", {})
    if typeof(saved) == TYPE_DICTIONARY:
        for key in saved:
            if body_values.has(key):
                body_values[key] = float(saved[key])
    hair_color = Color.from_string(str(parsed.get("hair", "#39251f")), Color("#39251f"))
    yaw = float(parsed.get("yaw", PI))
