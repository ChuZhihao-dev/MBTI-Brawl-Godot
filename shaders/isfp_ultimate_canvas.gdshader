shader_type canvas_item;

uniform sampler2D slash_atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D paint_splats : source_color, filter_linear, repeat_disable;
uniform int slash_count = 0;
uniform bool face_left = false;
uniform float burst_progress = 0.0;
uniform vec2 impact = vec2(0.5);

float tear_outline(float angle) {
	float phase = angle / 6.2831853;
	float teeth = 1.0 - abs(fract(phase * 9.0 + 0.17) * 2.0 - 1.0);
	float fibers = 1.0 - abs(fract(phase * 173.0) * 2.0 - 1.0);
	return 0.84 + 0.16 * sin(angle * 5.0 + 0.7)
		+ 0.11 * sin(angle * 7.0 - 0.4) + 0.21 * teeth * teeth
		+ 0.015 * fibers;
}

void fragment() {
	float tear = smoothstep(0.39, 0.87, burst_progress);
	vec2 center = mix(vec2(0.5), impact, 0.65);
	vec2 radial = (UV - center) / vec2(1.24, 0.93);
	float angle = atan(radial.y, radial.x + 0.00001);
	float edge_distance = length(radial) - tear * 0.49 * tear_outline(angle);
	if (tear > 0.0 && edge_distance < 0.0) {
		discard;
	}
	float peel_width = tear * (0.019 + 0.035 * pow(0.5 + 0.5 * sin(angle * 8.0 + 0.6), 2.0));
	vec2 direction = radial / max(length(radial), 0.001);
	float curl = 1.0 - smoothstep(0.0, max(peel_width, 0.001), edge_distance);
	vec2 paper_uv = clamp(UV + direction * peel_width * curl * 0.6, vec2(0.0), vec2(1.0));

	vec3 pigment = texture(TEXTURE, paper_uv).rgb;
	vec2 stroke_uv = vec2(face_left ? 1.0 - paper_uv.x : paper_uv.x, paper_uv.y);
	vec2 atlas_texel = 1.0 / vec2(textureSize(slash_atlas, 0));
	for (int i = 0; i < slash_count; i++) {
		vec2 grid = vec2(2.0, 3.0);
		vec2 cell = vec2(float(i % 2), float(i / 2)) / grid;
		vec2 uv = cell + mix(0.5 * atlas_texel, 1.0 / grid - 0.5 * atlas_texel, stroke_uv);
		vec3 stroke = texture(slash_atlas, uv).rgb;
		float high = max(stroke.r, max(stroke.g, stroke.b));
		float low = min(stroke.r, min(stroke.g, stroke.b));
		float color_strength = (high - low) / max(high, 0.01);
		pigment = mix(pigment, stroke, smoothstep(0.35, 0.62, color_strength));
	}

	if (burst_progress > 0.0) {
		float arrival = 1.0 - pow(1.0 - clamp(burst_progress / 0.24, 0.0, 1.0), 3.0);
		float reach = mix(0.17, 1.0, arrival);
		reach += 0.035 * sin(clamp((burst_progress - 0.18) / 0.14, 0.0, 1.0) * 3.1415927);
		float settle = smoothstep(0.08, 0.35, burst_progress);
		vec2 fall = vec2(0.015, 0.052) * settle;
		vec2 splat_uv = impact + (paper_uv - impact - fall) / reach;
		if (all(greaterThanEqual(splat_uv, vec2(0.0))) && all(lessThanEqual(splat_uv, vec2(1.0)))) {
			vec4 splat = texture(paint_splats, splat_uv);
			float contact = smoothstep(0.02, 0.16, burst_progress);
			float shadow = texture(paint_splats, splat_uv - vec2(0.005, 0.009)).a;
			pigment *= 1.0 - 0.30 * contact * shadow * (1.0 - splat.a);
			vec3 saturated_paint = mix(vec3(dot(splat.rgb, vec3(0.21, 0.72, 0.07))), splat.rgb, 1.24);
			pigment = mix(pigment, clamp(saturated_paint, vec3(0.0), vec3(1.0)),
				clamp(splat.a * 1.42, 0.0, 1.0) * contact);
		}
	}

	if (tear > 0.0) {
		float band = edge_distance / max(peel_width, 0.001);
		float shadow_band = smoothstep(0.65, 0.99, band) * (1.0 - smoothstep(1.0, 1.65, band));
		pigment *= 1.0 - 0.42 * shadow_band;
		float underside = 1.0 - smoothstep(0.62, 1.0, band);
		vec3 folded_paper = mix(vec3(0.56, 0.38, 0.24), vec3(1.0, 0.95, 0.84),
			1.0 - smoothstep(0.06, 0.86, band));
		pigment = mix(pigment, folded_paper, underside);
		float frayed_edge = 1.0 - smoothstep(0.001, 0.004, edge_distance);
		pigment = mix(pigment, vec3(1.0, 0.97, 0.87), frayed_edge * 0.85);
	}
	COLOR = vec4(pigment, 1.0 - smoothstep(0.88, 1.0, burst_progress));
}
