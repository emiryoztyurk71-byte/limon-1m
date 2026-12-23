shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float cut = 0.4;
varying float tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	tint = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	VERTEX.x += sin(TIME * 1.3 + o.x + VERTEX.y) * 0.006 * VERTEX.y * VERTEX.y;
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < cut) discard;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c.rgb * mix(vec3(0.74, 0.70, 0.50), vec3(0.54, 0.66, 0.48), tint);
	BACKLIGHT = vec3(0.03, 0.04, 0.01);
	ROUGHNESS = 1.0;
}
