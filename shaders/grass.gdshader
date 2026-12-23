shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// Otlar kamerayı takip eder: konumlar 40 m'lik karoda döner.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 area;
const float L = 40.0;
varying float tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 c = CAMERA_POSITION_WORLD.xz;
	vec2 q = mod(o.xz - c, L) - L * 0.5 + c;
	float k = 1.0 - smoothstep(L * 0.32, L * 0.5, distance(q, c));
	k *= textureLod(mask, (q - area.xy) / area.zw, 0.0).g;
	tint = fract(o.x * 7.31 + o.z * 3.17);
	vec3 w = mat3(MODEL_MATRIX) * VERTEX * k;
	w.x += sin(TIME * 1.8 + q.x * 0.6 + q.y * 0.4) * 0.09 * VERTEX.y * k;
	vec3 world = vec3(q.x, 0.0, q.y) + w - vec3(0.0, 0.012, 0.0);
	VERTEX = inverse(mat3(MODEL_MATRIX)) * (world - o);
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.35) discard;
	ALBEDO = c.rgb * mix(vec3(1.5, 1.4, 0.85), vec3(1.15, 1.35, 0.75), tint) * mix(0.45, 1.15, 1.0 - UV.y);
	BACKLIGHT = vec3(0.10, 0.14, 0.03);
	ROUGHNESS = 1.0;
}
