shader_type canvas_item;

uniform sampler2D slash_atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D paint_splats : source_color, filter_linear, repeat_disable;
uniform int slash_count = 0;
uniform bool face_left = false;
uniform bool foreground = false;
uniform float slash_age = 1.0;
uniform float burst_progress = 0.0;
uniform float world_opacity = 1.0;
uniform vec2 impact = vec2(0.5);

vec4 slash_ink(int index, vec2 uv) {
	vec2 grid = vec2(2.0, 3.0);
	vec2 cell = vec2(float(index % 2), float(index / 2)) / grid;
	vec2 inset = 0.5 / vec2(textureSize(slash_atlas, 0));
	return texture(slash_atlas, cell + mix(inset, 1.0 / grid - inset, uv));
}

vec4 burst_layer(vec2 uv, float delay, float end_scale, float opacity) {
	float age = clamp((burst_progress - delay) / (0.48 - delay), 0.0, 1.0);
	float scale = mix(0.025, end_scale, age * age);
	vec2 offset = uv - impact;
	vec2 tex_uv = vec2(0.5) + offset / scale;
	if (any(lessThan(tex_uv, vec2(0.0))) || any(greaterThan(tex_uv, vec2(1.0)))) {
		return vec4(0.0);
	}
	vec4 ink = texture(paint_splats, tex_uv);
	ink.a *= opacity * smoothstep(0.0, 0.12, age);
	return ink;
}

void fragment() {
	vec2 uv = vec2(face_left ? 1.0 - UV.x : UV.x, UV.y);
	vec4 result = vec4(0.0);
	if (!foreground) {
		result = texture(TEXTURE, UV);
		for (int i = 0; i < slash_count; i++) {
			vec4 mark = slash_ink(i, uv);
			result.rgb = mix(result.rgb, mark.rgb, mark.a * 0.23);
		}
	} else if (burst_progress > 0.0) {
		vec4 far_ink = burst_layer(UV, 0.06, 0.64, 0.52);
		vec4 near_ink = burst_layer(UV, 0.0, 1.28, 1.0);
		float far_visible = far_ink.a * (1.0 - near_ink.a);
		float alpha = near_ink.a + far_visible;
		result = vec4((near_ink.rgb * near_ink.a + far_ink.rgb * far_visible) / max(alpha, 0.001), alpha);
	} else if (slash_count > 0 && slash_age < 1.0) {
		float zoom = mix(0.66, 1.48, 1.0 - pow(1.0 - slash_age, 3.0));
		vec2 projected = (uv - vec2(0.5)) / zoom + vec2(0.5);
		if (all(greaterThanEqual(projected, vec2(0.0))) && all(lessThanEqual(projected, vec2(1.0)))) {
			result = slash_ink(slash_count - 1, projected);
			result.a *= (1.0 - smoothstep(0.24, 1.0, slash_age)) * 0.86;
		}
	}
	COLOR = vec4(result.rgb, result.a * world_opacity);
}
