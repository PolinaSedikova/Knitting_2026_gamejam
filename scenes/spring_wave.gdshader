shader_type canvas_item;

uniform bool is_ground = false;
uniform vec2 wave_origin;
uniform float wave_radius = 0.0;
uniform float wave_highlight = 0.0;

// Для деревьев волна сначала доходит до основания, затем меняется вся крона.
instance uniform float root_distance = -1.0;

varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	if (wave_radius > 0.0) {
		float spring;
		float golden_edge = 0.0;
		if (root_distance >= 0.0) {
			spring = smoothstep(root_distance, root_distance + 42.0, wave_radius);
		} else {
			vec2 from_wheel = world_position - wave_origin;
			float ripple = 6.0 * sin(from_wheel.x * 0.058 + sin(from_wheel.y * 0.041));
			ripple += 3.0 * sin(from_wheel.y * 0.091 - from_wheel.x * 0.075);
			float behind_edge = wave_radius - max(length(from_wheel) + ripple, 0.0);
			spring = smoothstep(0.0, 15.0, behind_edge);
			golden_edge = 1.0 - smoothstep(0.0, 4.0, abs(behind_edge - 6.0));
		}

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
		COLOR.rgb = mix(COLOR.rgb, spring_color, spring);
		COLOR.rgb = mix(COLOR.rgb, vec3(0.98, 0.79, 0.46), golden_edge * wave_highlight);
	}
}
