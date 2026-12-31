shader_type canvas_item;

uniform float elapsed = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	vec2 p = (UV - vec2(0.5, 0.346)) / vec2(0.203, 0.144);
	if (max(abs(p.x), abs(p.y)) < 1.0) {
		float spread = smoothstep(0.29, 0.73, elapsed);
		float trace = exp(-abs(p.y) * 65.0) * (1.0 - smoothstep(0.2, 0.5, elapsed));
		trace *= 1.0 - smoothstep(0.0, 0.11, abs(p.x) - smoothstep(0.08, 0.28, elapsed));
		float power = smoothstep(abs(p.y), abs(p.y) + 0.12, spread * 1.15);
		float sweep = exp(-abs(p.y - mod(elapsed * 1.6, 3.4) + 1.7) * 8.0);
		vec3 light = paint.rgb * (0.97 + 0.03 * sin(elapsed * 15.0)) + vec3(0.08, 0.25, 0.17) * sweep;
		paint.rgb = mix(vec3(0.03, 0.103, 0.1), light, power) + vec3(0.6, 1.0, 0.84) * trace;
	}
	paint.a *= UV.y > 0.75 ? smoothstep(0.58, 1.05, elapsed) : smoothstep(0.0, 0.24, elapsed);
	COLOR = paint * tint;
}
