shader_type spatial;
uniform float cell = 0.3;
uniform vec2 origin;
uniform vec3 base : source_color = vec3(1.0, 0.8, 0.1);
uniform float stripes = 0.0;
uniform float near_fade = 24.0;
varying vec3 wp;
varying vec3 wn;
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { wp = VERTEX; wn = NORMAL; }
void fragment() {
	vec2 p = (wp.xz - origin) / cell + 0.5;
	vec2 id = floor(p);
	float r = h21(id);
	vec2 f = fract(p) - 0.5 + (vec2(r, h21(id + 7.0)) - 0.5) * 0.3;
	float ang = r * 6.28;
	f = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * f * vec2(1.15, 0.9);
	float d = length(f) * 1.8;
	float px = max(fwidth(p.x), fwidth(p.y));
	float detail = 1.0 - smoothstep(0.3, 1.1, px);
	float dist = length(VERTEX);
	float dome = sqrt(max(0.0, 1.0 - d * d));
	vec3 n = normalize(wn + vec3(f.x, 0.0, f.y) * 2.6 * detail);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = base * mix(vec3(0.82, 0.95, 0.7), vec3(1.15, 0.98, 1.0), r);
	if (stripes > 0.5) col = mix(col, vec3(0.02, 0.06, 0.02), mix(0.5, smoothstep(-0.2, 0.3, sin((f.x + f.y * (r - 0.5)) * 18.0 + r * 6.0)), detail));
	// Büyük ölçekli renk oynaması, dağ tek renk durmasın
	col *= 0.86 + 0.28 * h21(floor(p / 9.0 + r * 0.8));
	col *= mix(0.62, mix(0.16, 1.0, dome), detail);
	col *= mix(mix(0.34, 0.12, stripes), 1.0, smoothstep(near_fade * 0.75, near_fade * 1.15, dist));
	ALBEDO = col;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3 * smoothstep(near_fade * 0.75, near_fade * 1.15, dist);
}
