shader_type spatial;
uniform vec3 base : source_color = vec3(1.0, 0.8, 0.1);
uniform float radius = 0.17;
uniform float stripes = 0.0;
uniform float ao = 0.62;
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
	vec3 col = base * mix(vec3(0.90, 0.97, 0.8), vec3(1.05, 0.96, 1.0), tint);
	if (stripes > 0.5) {
		float a = atan(loc.z, loc.x) * 8.0 + sin(loc.y * 22.0) * 0.7;
		col = mix(col, vec3(0.03, 0.13, 0.03), smoothstep(-0.1, 0.35, sin(a)));
	}
	col *= mix(1.0 - ao, 1.0, smoothstep(-0.9, 0.7, lift));
	ALBEDO = mix(col, vec3(1.0, 0.55, 0.05), gold);
	EMISSION = vec3(1.0, 0.5, 0.05) * gold * (0.6 + 0.4 * sin(TIME * 4.0));
	METALLIC = gold * 0.5;
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
}
