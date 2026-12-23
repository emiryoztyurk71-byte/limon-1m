shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform vec3 col : source_color;
uniform sampler2D nor : hint_normal, filter_linear_mipmap, repeat_enable;
void vertex() { VERTEX.y += sin(TIME * 1.7 + UV.x * 9.0) * 0.012 * step(0.05, UV.y); }
void fragment() {
	float s = step(0.5, fract(UV.x * 8.0));
	ALBEDO = mix(vec3(0.80, 0.77, 0.68), col, s) * (0.9 + 0.1 * sin(UV.y * 40.0 + UV.x * 13.0) * 0.3);
	NORMAL_MAP = texture(nor, UV * vec2(12.0, 7.0)).rgb;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = ALBEDO * 0.35;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
