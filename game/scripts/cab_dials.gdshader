shader_type spatial;

// The imported faces and pointers are separate surfaces of Instruments.
// Keep the original hubs, needles and depth relative to the chrome bezels.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 dials[4]; // local center xy, radius, original clockwise needle angle
uniform vec4 scales; // atlas tiles in left-to-right order
uniform vec4 readings; // speed, revs, tank/charge, throttle, normalized
uniform bool pointers;
uniform bool lights;
uniform bool round_face;
uniform bool ivory;
uniform float speed_scale = 160.0;
varying vec2 face_pos;
uniform vec3 ink : source_color;

void vertex() {
	for (int i = 0; i < 4; i++) {
		vec4 dial = dials[i];
		vec2 offset = VERTEX.xy - dial.xy;
		// The radio tuner shares the pointer surface in the ZiL and Ural.
		if (dial.z > 0.0 && abs(offset.x) <= dial.z + 0.0001) {
			int tile = int(scales[i]);
			if (pointers) {
				float fraction = readings[tile == 4 ? 2 : tile];
				float angle = radians(mix(-130.0, 130.0, fraction)) - dial.w;
				float c = cos(angle);
				float s = sin(angle);
				mat2 turn = mat2(vec2(c, -s), vec2(s, c));
				// The fleet builder uses one rod length on three different
				// dial sizes. Extend the tip to the ticks without widening it.
				if (length(offset) > 0.02) {
					vec2 axis = vec2(sin(dial.w), cos(dial.w));
					offset += axis * (0.87 * dial.z - dot(offset, axis));
				}
				VERTEX.xy = dial.xy + turn * offset;
				NORMAL.xy = turn * NORMAL.xy;
			} else {
				face_pos = offset / dial.z;
				vec2 uv = face_pos * vec2(0.495, -0.495) + 0.5;
				if (tile == 0 && speed_scale < 160.0) {
					UV = vec2(speed_scale == 120.0 ? 0.75 : 0.875, 0.75) + uv * vec2(0.125, 0.25);
				} else {
					UV = (uv + vec2(float(tile % 4), float(tile / 4))) / vec2(4.0, 2.0);
				}
			}
			break;
		}
	}
}

void fragment() {
	if (pointers) {
		ALBEDO = vec3(0.94, 0.083, 0.015);
		EMISSION = ALBEDO * (lights ? 1.15 : 0.32);
	} else {
		if (round_face && length(face_pos) > 1.0) { discard; }
		vec3 face = texture(atlas, UV).rgb;
		ALBEDO = face * mix(vec3(1.0), ink, face.g);
		if (ivory) {
			ALBEDO = vec3(0.9, 0.74, 0.47) * (1.0 - face.r);
		}
		EMISSION = ALBEDO * (lights ? (ivory ? 0.51 : 1.2) : 0.22);
	}
	ROUGHNESS = 0.56;
}
