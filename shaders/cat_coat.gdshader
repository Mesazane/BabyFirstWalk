shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Mochi the cat (D-030). The supplied model has no texture, so the coat is painted from the skinned
// world normal: up-facing fur (back, head, tail top) gets back_color, the rest belly_color, with a soft
// blend, plus faint tabby stripes across the back. Lighting model matches world_cutout (WebGL2-safe).

uniform vec4 back_color : source_color = vec4(0.91, 0.63, 0.36, 1.0);
uniform vec4 belly_color : source_color = vec4(1.0, 0.95, 0.88, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.78, 0.47, 0.24, 1.0);
uniform float blend_lo = -0.05;
uniform float blend_hi = 0.45;
uniform float stripe_freq = 34.0;  // stripes per model unit along the body (model space x)
uniform float stripe_amount = 0.35;

varying float v_up;
varying float v_along;

void vertex() {
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	v_along = VERTEX.x;
}

void fragment() {
	float back = smoothstep(blend_lo, blend_hi, v_up);
	vec3 coat = mix(belly_color.rgb, back_color.rgb, back);
	float stripe = smoothstep(0.55, 0.9, sin(v_along * stripe_freq) * 0.5 + 0.5) * back * stripe_amount;
	ALBEDO = mix(coat, stripe_color.rgb, stripe);
	ROUGHNESS = 0.95;
}
