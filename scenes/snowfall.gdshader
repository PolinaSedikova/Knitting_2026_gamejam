shader_type canvas_item;
render_mode unshaded;

varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float random_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float snow_layer(vec2 position, float spacing, vec2 drift, vec2 radii) {
	vec2 grid = (position - drift) / spacing;
	vec2 cell = floor(grid);
	vec2 jitter = vec2(random_cell(cell + vec2(4.0, 9.0)), random_cell(cell + vec2(7.0, 2.0)));
	vec2 center = vec2(0.18) + jitter * 0.64;
	float seed = random_cell(cell);
	float radius = mix(radii.x, radii.y, seed);
	float distance_to_center = length(fract(grid) - center) * spacing;
	float circle = 1.0 - smoothstep(radius - 0.18, radius + 0.18, distance_to_center);
	return circle * step(0.17, seed);
}

void fragment() {
	vec2 distant_drift = vec2(TIME * 2.0 + sin(TIME * 0.8) * 2.25, TIME * 7.75);
	vec2 near_drift = vec2(TIME * 3.75 + sin(TIME * 1.1 + 1.0) * 3.25, TIME * 13.5);
	float distant = snow_layer(world_position, 26.0, distant_drift, vec2(0.45, 0.8)) * 0.62;
	float near = snow_layer(world_position + vec2(12.0, 18.0), 43.0, near_drift, vec2(0.75, 1.25));
	COLOR.a *= max(distant, near);
}
