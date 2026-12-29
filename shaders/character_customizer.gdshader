shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2D base_color_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D hair_tint_mask : filter_linear_mipmap, repeat_enable;
uniform sampler2D hair_motion_mask : filter_linear, repeat_enable;

uniform vec4 hair_color : source_color = vec4(0.24, 0.13, 0.08, 1.0);
uniform float hair_motion_strength : hint_range(0.0, 1.0) = 0.35;
uniform float roughness_fallback : hint_range(0.0, 1.0) = 0.68;
uniform float metallic_fallback : hint_range(0.0, 1.0) = 0.0;

uniform float character_height = 1.8;
uniform float is_female = 0.0;
uniform float height_offset : hint_range(-0.1, 0.1) = 0.0;
uniform float shoulders : hint_range(-1.0, 1.0) = 0.0;
uniform float chest_volume : hint_range(-1.0, 1.0) = 0.0;
uniform float bust_volume : hint_range(-1.0, 1.0) = 0.0;
uniform float waist_width : hint_range(-1.0, 1.0) = 0.0;
uniform float abdomen_volume : hint_range(-1.0, 1.0) = 0.0;
uniform float hip_width : hint_range(-1.0, 1.0) = 0.0;
uniform float glute_volume : hint_range(-1.0, 1.0) = 0.0;
uniform float thigh_volume : hint_range(-1.0, 1.0) = 0.0;
uniform float calf_volume : hint_range(-1.0, 1.0) = 0.0;
uniform float arm_volume : hint_range(-1.0, 1.0) = 0.0;
uniform float neck_width : hint_range(-1.0, 1.0) = 0.0;
uniform float head_width : hint_range(-1.0, 1.0) = 0.0;
uniform float jaw_width : hint_range(-1.0, 1.0) = 0.0;
uniform float cheek_fullness : hint_range(-1.0, 1.0) = 0.0;
uniform float nose_projection : hint_range(-1.0, 1.0) = 0.0;

float bell(float x, float center, float width) {
    float q = (x - center) / width;
    return exp(-q * q);
}

void vertex() {
    vec3 p = VERTEX;
    float yn = clamp(p.y / character_height, 0.0, 1.0);
    float front = smoothstep(-0.015, 0.055, p.z);
    float back = smoothstep(-0.015, 0.055, -p.z);
    float side = sign(p.x);

    // Height adds length from the legs upward; it does not scale the whole body.
    p.y += height_offset * smoothstep(0.04, 0.62, yn);

    float shoulder_zone = bell(yn, 0.765, 0.075);
    float chest_zone = bell(yn, 0.735, 0.085);
    float waist_zone = bell(yn, 0.605, 0.060);
    float abdomen_zone = bell(yn, 0.595, 0.095);
    float hip_zone = bell(yn, 0.525, 0.080);
    float glute_zone = bell(yn, 0.535, 0.085);
    float thigh_zone = bell(yn, 0.365, 0.115);
    float calf_zone = bell(yn, 0.19, 0.075);
    float arm_zone = bell(yn, 0.625, 0.16) * smoothstep(0.14, 0.24, abs(p.x));
    float neck_zone = bell(yn, 0.825, 0.052);
    float head_zone = smoothstep(0.83, 0.89, yn);

    p.x += side * shoulders * 0.040 * shoulder_zone;
    p.x += side * chest_volume * 0.022 * chest_zone;
    p.z += front * chest_volume * 0.022 * chest_zone;

    float waist_factor = 1.0 + waist_width * 0.13 * waist_zone;
    p.x *= waist_factor;
    p.z += front * abdomen_volume * 0.042 * abdomen_zone;

    p.x += side * hip_width * 0.047 * hip_zone;
    p.z -= back * glute_volume * 0.052 * glute_zone;

    p.x += side * thigh_volume * 0.030 * thigh_zone;
    p.z += thigh_volume * 0.010 * thigh_zone;
    p.x += side * calf_volume * 0.018 * calf_zone;

    p.x += side * arm_volume * 0.018 * arm_zone;
    p.x += side * neck_width * 0.014 * neck_zone;

    p.x += side * head_width * 0.022 * head_zone;
    float jaw_zone = bell(yn, 0.865, 0.030);
    p.x += side * jaw_width * 0.020 * jaw_zone;
    float cheek_zone = bell(yn, 0.915, 0.025) * front;
    p.x += side * cheek_fullness * 0.010 * cheek_zone;
    p.z += cheek_fullness * 0.008 * cheek_zone;
    float nose_zone = bell(yn, 0.905, 0.015) * bell(p.x, 0.0, 0.035) * front;
    p.z += nose_projection * 0.018 * nose_zone;

    // Female bust morph: two soft volume zones rather than scaling the torso.
    float left_bust = bell(p.x, -0.105, 0.075);
    float right_bust = bell(p.x, 0.105, 0.075);
    float bust_zone = (left_bust + right_bust) * bell(yn, 0.735, 0.040) * front;
    p.z += bust_volume * is_female * 0.040 * bust_zone;
    p.x += side * bust_volume * is_female * 0.007 * bust_zone;

    // Small secondary motion only on UV-masked hair strands.
    float hair = textureLod(hair_motion_mask, UV, 0.0).r;
    float wave = sin(TIME * 1.35 + p.y * 8.0 + p.x * 5.0) * 0.0018;
    p.x += wave * hair * hair_motion_strength;
    p.z += cos(TIME * 1.1 + p.y * 6.0) * 0.0013 * hair * hair_motion_strength;

    VERTEX = p;
}

void fragment() {
    vec4 base = texture(base_color_texture, UV);
    float hair = texture(hair_tint_mask, UV).r;
    float luminance = dot(base.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 dyed_hair = hair_color.rgb * (0.42 + luminance * 1.25);
    base.rgb = mix(base.rgb, dyed_hair, hair);
    ALBEDO = base.rgb;

    vec3 orm = texture(orm_texture, UV).rgb;
    AO = orm.r;
    ROUGHNESS = max(roughness_fallback * 0.65, orm.g);
    METALLIC = max(metallic_fallback, orm.b);
    NORMAL_MAP = texture(normal_texture, UV).rgb;
    SPECULAR = 0.48;
}
