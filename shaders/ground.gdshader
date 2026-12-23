shader_type spatial;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = n(wp.xz * 0.12) * 0.6 + n(wp.xz * 0.55) * 0.4;
	vec3 col = mix(vec3(0.17, 0.36, 0.12), vec3(0.30, 0.49, 0.17), a);
	// Müşterilerin yürüdüğü yol ve kapıya giden patika
	float w = n(wp.xz * 0.4) * 0.7;
	float road = smoothstep(3.3, 2.7, abs(wp.z - 74.0) + w);
	float path = smoothstep(2.4, 1.8, abs(wp.z - 58.0) + w) * step(-9.0, wp.x) * step(wp.x, 144.0);
	col = mix(col, mix(vec3(0.60, 0.46, 0.27), vec3(0.68, 0.55, 0.34), a), max(road, path * 0.85));
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
