shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;

// A distant tree is one picture turned to the camera around its trunk.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float kinds;
uniform float column = 0.0;
uniform float near;
varying flat vec2 pick;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 gaze = CAMERA_POSITION_WORLD - root;
	gaze.y = 0.0;
	float away = length(gaze);
	gaze /= max(away, 0.01);
	vec3 side = vec3(gaze.z, 0.0, -gaze.x);
	float shown = step(near, distance(CAMERA_POSITION_WORLD, root + INSTANCE_CUSTOM.yzw));
	vec3 at = root + (side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + VERTEX.y * MODEL_MATRIX[1].xyz) * shown;
	pick = vec2(INSTANCE_CUSTOM.x + column / kinds, MODEL_MATRIX[2].z);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(gaze * 0.6 + vec3(0.0, 0.8, 0.0) + side * sign(VERTEX.x) * 0.3), 0.0)).xyz);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec2 at = vec2(pick.x + (pick.y < 0.0 ? 1.0 - UV.x : UV.x) / kinds, UV.y);
	vec4 tree = texture(atlas, at);
	ALBEDO = tree.rgb * vec3(1.15, 1.10, 1.04);
	ALPHA = tree.a;
	ALPHA_SCISSOR_THRESHOLD = 0.30;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
