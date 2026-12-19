shader_type spatial;
// D-047: Bean's albedo with the mint-green shirt recoloured, so the playgroup kids share Bean's model
// and look but wear their own colour. Pixels with a green hue (shirt_hue_min..max) and some saturation
// take `shirt_hue`; skin, white stripes and the blue jeans keep their colours.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float shirt_hue = 0.95;
uniform float shirt_hue_min = 0.33;
uniform float shirt_hue_max = 0.52;
uniform float min_sat = 0.12;
uniform float roughness_v = 0.85;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	vec3 hsv = rgb2hsv(c.rgb);
	float in_band = step(shirt_hue_min, hsv.x) * step(hsv.x, shirt_hue_max) * smoothstep(min_sat, min_sat + 0.08, hsv.y);
	vec3 shifted = hsv2rgb(vec3(shirt_hue, hsv.y, hsv.z));
	ALBEDO = mix(c.rgb, shifted, in_band);
	ROUGHNESS = roughness_v;
}
