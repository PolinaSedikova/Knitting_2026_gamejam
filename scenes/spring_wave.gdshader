shader_type canvas_item;

uniform bool is_ground = false;
uniform vec2 wave_origin;
uniform float wave_radius = 0.0;
uniform float wave_highlight = 0.0;
uniform bool wave_finished = false;

// Для деревьев волна сначала доходит до основания, затем меняется вся крона.
instance uniform float root_distance = -1.0;

varying vec2 world_position;
varying float tree_spring;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	tree_spring = smoothstep(root_distance, root_distance + 42.0, wave_radius);
}

vec2 wave_blend() {
	if (wave_radius <= 0.0) {
		return vec2(0.0);
	}
	if (wave_finished) {
		return vec2(1.0, 0.0);
	}
	if (root_distance >= 0.0) {
		return vec2(tree_spring, 0.0);
	}

	vec2 from_wheel = world_position - wave_origin;
	float distance_to_edge = wave_radius - length(from_wheel);
	// Рябь сдвигает фронт максимум на 9 пикселей. Вдали от края цвет уже известен.
	if (distance_to_edge <= -9.0) {
		return vec2(0.0);
	}
	if (distance_to_edge >= 24.0) {
		return vec2(1.0, 0.0);
	}
	float ripple = 6.0 * sin(from_wheel.x * 0.058 + sin(from_wheel.y * 0.041));
	ripple += 3.0 * sin(from_wheel.y * 0.091 - from_wheel.x * 0.075);
	float behind_edge = min(distance_to_edge - ripple, wave_radius);
	float spring = smoothstep(0.0, 15.0, behind_edge);
	float golden_edge = 1.0 - smoothstep(0.0, 4.0, abs(behind_edge - 6.0));
	return vec2(spring, golden_edge);
}

void fragment() {
	vec2 blend = wave_blend();
	if (blend.x > 0.0) {
		vec3 spring_color;
		if (is_ground) {
			float grass = 0.5 + 0.25 * sin(world_position.x * 0.039 + world_position.y * 0.061);
			grass += 0.25 * sin(world_position.y * 0.096 - world_position.x * 0.073);
			spring_color = mix(vec3(0.64, 0.76, 0.45), vec3(0.80, 0.85, 0.57), grass);
		} else {
			// Сохраняем светлые мазки и тёмные складки зимней акварели.
			float brightness = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
			spring_color = mix(vec3(0.11, 0.30, 0.22), vec3(0.59, 0.74, 0.39), brightness);
		}
		COLOR.rgb = mix(COLOR.rgb, spring_color, blend.x);
		COLOR.rgb = mix(COLOR.rgb, vec3(0.98, 0.79, 0.46), blend.y * wave_highlight);
	}
}
