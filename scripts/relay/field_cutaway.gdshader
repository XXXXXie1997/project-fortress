shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 actors[16];
uniform vec2 openings[16];
uniform int actor_count;
uniform vec4 side_door;
uniform bool clean_edge;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (side_door.z > side_door.x && world.x > side_door.x && world.x < side_door.z &&
			world.z > side_door.y && world.z < side_door.w && world.y > .11 && world.y < 2.39) {
		discard;
	}
	// The same 96 x 48 projection as MapGeometry. Leave the floor intact.
	if (world.y > 0.18) {
		float cell = clean_edge ? 0.6 : fract(dot(floor(world * 8.0), vec3(0.339, 0.573, 0.723)));
		for (int i = 0; i < actor_count; i++) {
			vec3 rel = world - actors[i].xyz;
			vec2 d = vec2(48.0 * (rel.x - rel.z), 24.0 * (rel.x + rel.z) - 58.78775 * rel.y);
			vec2 path = openings[i];
			float span = dot(path, path);
			if (span > 0.01 && rel.x + rel.z > -0.12) {
				vec2 spine = d + vec2(0.0, actors[i].w * 0.45);
				float t = clamp(dot(spine, path) / span, 0.0, 1.0);
				if (length(spine - t * path) < actors[i].w * 0.50 + cell * 9.0) {
					discard;
				}
			}
			d.y -= clamp(d.y, -actors[i].w, -1.0);
			float margin = i == 0 ? 32.0 : actors[i].w * 0.29;
			if (rel.x + rel.z > -0.12 && length(d) < margin + cell * 13.0) {
				discard;
			}
		}
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.88;
}
