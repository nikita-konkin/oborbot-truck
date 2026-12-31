shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled;

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float day;
uniform float storm;
instance uniform int kind = 0;
instance uniform float slope = 0.0;
varying flat float phase;
varying flat float gain;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 line = origin - CAMERA_POSITION_WORLD;
	vec3 across = normalize(cross(line, vec3(0.0, 1.0, 0.0)));
	float width = length(MODEL_MATRIX[0].xyz);
	float height = length(MODEL_MATRIX[1].xyz);
	phase = origin.z * 0.173;
	vec3 spot = origin + across * VERTEX.x * width + vec3(0.0, VERTEX.y * height, 0.0);
	if (kind == 5) {
		vec3 aim = -normalize(MODEL_MATRIX[2].xyz);
		spot = origin + aim * (1.0 - UV.y) * 18.0 + normalize(cross(line, aim)) * VERTEX.x * 7.0;
	} else if (kind == 1 || kind == 2) {
		spot.y += height * 0.5;
		spot.z += (slope + 0.031 * sin(TIME * 0.21 + phase)) * height * (1.0 - UV.y);
	}
	gain = (1.0 - day * 0.82) * (1.0 - storm * smoothstep(10.0, 1600.0, length(line)) * 0.97);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(spot, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float r = dot(p, p);
	vec3 light = vec3(1.0, 0.49, 0.16);
	float halo = exp(-r * 5.6);
	float core = exp(-r * 118.0);
	if (kind == 5) {
		float x = p.x / (0.055 + y);
		float beam = exp(-x * x * 5.1) * UV.y * UV.y;
		light = vec3(0.65, 0.581, 0.431) * beam * UV.y;
	} else if (kind == 6) {
		light = vec3(1.0, 0.902, 0.719) * (0.32 * halo + 5.2 * core);
	} else if (kind == 1) {
		float x = p.x / (0.11 + y);
		float beam = exp(-x * x * 5.6) * smoothstep(0.0, 0.09, y) * pow(max(UV.y, 0.0), 1.55);
		light = vec3(0.218, 0.205, 0.169) * beam * (0.91 + 0.24 * sin(phase));
	} else if (kind == 2) {
		vec2 uv = vec2(p.x * 0.3 + phase, y * 0.54 - TIME * 0.012);
		float steam = texture(clouds, uv).r;
		float x = (p.x + y * 0.77 + (steam - 0.5) * 0.38) / (0.18 + y * 0.42);
		float plume = exp(-x * x * 2.5) * smoothstep(0.0, 0.08, y) * pow(max(UV.y, 0.0), 1.5);
		light = vec3(0.073, 0.053, 0.038) * smoothstep(0.2, 0.75, steam) * plume;
	} else if (kind == 3) {
		light = vec3(1.0, 0.063, 0.023) * (0.29 * halo + 3.9 * core);
	} else if (kind == 4) {
		light *= halo * (0.054 + 0.025 * sin(phase));
	} else {
		light *= (0.24 * halo + 2.8 * core) * (0.84 + 0.24 * sin(phase));
	}
	ALBEDO = light * gain;
	ALPHA = 1.0;
}
