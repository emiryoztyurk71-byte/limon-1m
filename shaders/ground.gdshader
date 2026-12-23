shader_type spatial;
render_mode specular_disabled;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass2 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap, repeat_enable;
// R: toprak, B: renk oynaması (World._mask)
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 area;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; TANGENT = vec3(1, 0, 0); BINORMAL = vec3(0, 0, 1); }
void fragment() {
	vec2 p = wp.xz;
	vec3 k = texture(mask, (p - area.xy) / area.zw).rgb;
	vec3 g = mix(texture(grass, p * 0.33).rgb, texture(grass, p.yx * 0.071).rgb, 0.4) * vec3(0.52, 0.64, 0.34);
	vec3 g2 = texture(grass2, p * 0.27).rgb * vec3(0.60, 0.68, 0.42);
	vec3 d = texture(dirt, p * 0.36).rgb;
	float m = smoothstep(0.38, 0.62, k.r + (d.g - 0.3) * 0.5 * step(0.02, k.r));
	ALBEDO = mix(mix(g, g2, smoothstep(0.35, 0.7, k.b)) * mix(0.78, 1.15, k.b), d * vec3(1.12, 1.06, 0.98), m);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(dirt_n, p * 0.36).rgb, m);
	ROUGHNESS = 1.0;
}
