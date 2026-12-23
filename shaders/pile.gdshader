shader_type spatial;
uniform float cell = 0.3;
uniform vec2 origin;
uniform vec3 base : source_color = vec3(1.0, 0.8, 0.1);
uniform float stripes = 0.0;
varying vec3 wp;
varying vec3 wn;
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { wp = VERTEX; wn = NORMAL; }
void fragment() {
	vec2 p = (wp.xz - origin) / cell + 0.5;
	vec2 id = floor(p);
	float r = h21(id);
	vec2 f = fract(p) - 0.5 + (vec2(r, h21(id + 7.0)) - 0.5) * 0.25;
	float d = length(f) * 1.75;
	float px = max(fwidth(p.x), fwidth(p.y));
	float detail = 1.0 - smoothstep(0.25, 0.9, px);
	float dist = length(VERTEX);
	float dome = sqrt(max(0.0, 1.0 - d * d));
	vec3 n = normalize(wn + vec3(f.x, 0.0, f.y) * 2.4 * detail);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = base * mix(vec3(0.90, 0.97, 0.8), vec3(1.05, 0.96, 1.0), r);
	if (stripes > 0.5) col = mix(col, vec3(0.04, 0.16, 0.04), mix(0.5, smoothstep(-0.2, 0.3, sin((f.x + f.y * (r - 0.5)) * 22.0 + r * 6.0)), detail));
	col *= mix(0.80, mix(0.42, 1.0, dome), detail);
	// Gerçek meyvelerin arasından görünen dip karanlık kalsın.
	col *= mix(0.55, 1.0, smoothstep(14.0, 40.0, dist));
	ALBEDO = col;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
}
