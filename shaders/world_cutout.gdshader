shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// House-mode world material (D-025). Fragments above cut_params.x that sit between the iso camera and
// the baby are dropped (dithered edge), and the south/east walls of the baby's room are cut to a stub,
// so the baby stays visible. WebGL2-safe: no transparency sorting, only discard.

global uniform vec3 cut_focus;
global uniform vec3 cut_to_camera;
global uniform vec4 cut_room;
global uniform vec4 cut_params;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float use_tex = 0.0;
uniform float use_vcol = 0.0;
uniform float roughness_v = 0.9;
uniform float alpha_scissor = 0.0;
// 1.0 on house walls: every wall in front of the baby's room (south/east of it) drops to a stub.
uniform float wall_mode = 0.0;
// Room models with baked walls: everything in front of the baby's room above this height is cut.
uniform float front_cut_h = 100000.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	if (cut_params.w > 0.5 && world_pos.y > cut_params.x) {
		float s = cut_params.z;
		bool in_front = world_pos.z > cut_room.w - s || world_pos.x > cut_room.z - s;
		if (in_front && (wall_mode > 0.5 || world_pos.y > front_cut_h)) {
			discard;
		}
		vec3 rel = world_pos - cut_focus;
		float along = dot(rel, cut_to_camera);
		if (along > 0.2) {
			vec3 perp = rel - cut_to_camera * along;
			float r = cut_params.y;
			float d = length(perp);
			// Hard core plus a thin ordered-dither rim, so the hole reads as a clean circle.
			if (d < r * 0.88 || (d < r && bayer4(FRAGCOORD.xy) > (d - r * 0.88) / (r * 0.12))) {
				discard;
			}
		}
		bool in_x = world_pos.x > cut_room.x - s && world_pos.x < cut_room.z + s;
		bool in_z = world_pos.z > cut_room.y - s && world_pos.z < cut_room.w + s;
		bool south = abs(world_pos.z - cut_room.w) < s;
		bool east = abs(world_pos.x - cut_room.z) < s;
		if (in_x && in_z && (south || east)) {
			discard;
		}
	}
	vec4 c = albedo_color;
	if (use_tex > 0.5) {
		c *= texture(albedo_tex, UV);
	}
	if (use_vcol > 0.5) {
		c *= COLOR;
	}
	if (alpha_scissor > 0.0 && c.a < alpha_scissor) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = roughness_v;
}
