shader_type canvas_item;
render_mode unshaded, blend_mix;

// Color grading cinematográfico limpo para Forward+:
// sem UV warping, sem aberração cromática e sem SCREEN_TEXTURE (preserva 100% da nitidez 3D e MSAA).
// Aplica apenas grão fino de película (0.025) e vinheta ótica suave nas bordas (radius 0.35).

uniform float grain_intensity : hint_range(0.0, 0.1) = 0.025;
uniform float vignette_radius : hint_range(0.1, 0.8) = 0.35;
uniform float vignette_softness : hint_range(0.1, 0.8) = 0.42;
uniform float vignette_opacity : hint_range(0.0, 0.85) = 0.48;
uniform vec3 vignette_color : source_color = vec3(0.01, 0.018, 0.024);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float dist = length(UV - vec2(0.5));
	float vignette = smoothstep(vignette_radius, vignette_radius + vignette_softness, dist) * vignette_opacity;

	vec2 grain_seed = floor(FRAGCOORD.xy) + vec2(fract(TIME * 24.0) * 173.0, fract(TIME * 19.0) * 291.0);
	float noise = hash12(grain_seed) - 0.5;
	float grain_alpha = abs(noise) * grain_intensity;
	vec3 grain_rgb = noise > 0.0 ? vec3(0.82, 0.90, 0.94) : vec3(0.0);

	float out_alpha = clamp(vignette + grain_alpha, 0.0, 0.85);
	vec3 out_rgb = mix(grain_rgb, vignette_color, clamp(vignette / max(out_alpha, 0.0001), 0.0, 1.0));
	COLOR = vec4(out_rgb, out_alpha);
}
