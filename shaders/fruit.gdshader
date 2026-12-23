shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D nor : hint_normal, filter_linear_mipmap;
uniform sampler2D arm : filter_linear_mipmap;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float radius = 0.17;
uniform float stripes = 0.0;
uniform float detail = 1.0;
varying vec3 loc;
varying float lift;
varying float tint;
varying float gold;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	loc = VERTEX;
	lift = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - c.y) / radius;
	tint = fract(sin(dot(c.xz, vec2(12.9898, 78.233))) * 43758.5453);
	gold = step(1.25, length(MODEL_MATRIX[0].xyz)) * (1.0 - stripes);
}
void fragment() {
	vec3 col;
	float rough = 0.45;
	if (stripes > 0.5) {
		float t = atan(loc.z, loc.x);
		vec2 nuv = vec2(t * 0.3183, loc.y * 2.2);
		float w = texture(noise, nuv).r;
		float a = t * 5.0 + (w - 0.5) * 6.0;
		float band = smoothstep(0.05, 0.42, sin(a));
		vec3 pale = mix(vec3(0.19, 0.30, 0.075), vec3(0.30, 0.40, 0.13), texture(noise, nuv * 2.0).r);
		col = mix(pale, vec3(0.018, 0.058, 0.016), band);
		float pole = smoothstep(0.36, 0.40, abs(loc.y));
		col = mix(col, vec3(0.22, 0.17, 0.07), pole);
		col *= mix(0.8, 1.15, tint);
		rough = 0.32;
	} else {
		col = texture(tex, UV).rgb * mix(vec3(1.02, 1.0, 0.8), vec3(1.16, 1.0, 1.0), tint);
		if (detail > 0.5) {
			NORMAL_MAP = texture(nor, UV).rgb;
			NORMAL_MAP_DEPTH = 1.1;
			rough = texture(arm, UV).g * 0.9;
		}
	}
	float ao = mix(0.22, 1.0, smoothstep(-1.0, 0.75, lift));
	col *= ao;
	ALBEDO = mix(col, vec3(1.0, 0.52, 0.08), gold);
	EMISSION = vec3(1.0, 0.45, 0.04) * gold * (0.12 + 0.1 * sin(TIME * 4.0));
	METALLIC = gold;
	ROUGHNESS = mix(rough, 0.22, gold);
	SPECULAR = 0.45 * ao;
	BACKLIGHT = vec3(0.10, 0.07, 0.0) * (1.0 - stripes);
}
