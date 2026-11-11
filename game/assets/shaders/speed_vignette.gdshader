shader_type canvas_item;
// Darkens the screen edges; strength is driven by speed (SpeedFx).
uniform float strength = 0.0;

void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d * vec2(1.0, 0.82)) * 2.0;
	COLOR = vec4(0.0, 0.0, 0.0, strength * smoothstep(0.62, 1.25, r));
}
