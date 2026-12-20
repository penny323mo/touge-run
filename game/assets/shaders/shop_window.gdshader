shader_type spatial;
// A shallow display behind glass. Local pane coordinates keep the frame fixed
// while the shelves slide past at a different rate as the car approaches.
varying vec3 local_eye;
varying float shop;
void vertex() {
	vec3 to_eye = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_eye = to_eye * mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	shop = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.319)));
}
void fragment() {
	vec2 pane = vec2(UV.x, 1.0 - UV.y);
	// Limit the shelf displacement at grazing angles so the display
	// stays behind its frame when approaching another block.
	vec2 interior = pane - 0.14 * local_eye.xy / max(1.0, abs(local_eye.z) + 0.22 * abs(local_eye.x));
	float detail = 1.0 - smoothstep(0.06, 0.23, fwidth(pane.x));
	vec2 rack = interior * vec2(12.0, 4.0);
	float shelf = smoothstep(0.015, 0.15, fract(rack.y)) * (1.0 - smoothstep(0.83, 0.99, fract(rack.y)));
	float stock = fract(dot(floor(rack), vec2(0.63, 0.31)) + shop);
	float mullion = 1.0 - smoothstep(0.01, 0.027, abs(pane.x - 0.5));
	float edge = min(min(pane.x, 1.0 - pane.x), min(pane.y, 1.0 - pane.y));
	float frame = max(mullion, 1.0 - smoothstep(0.01, 0.04, edge));
	float strip = smoothstep(0.8, 0.86, interior.y) * (1.0 - smoothstep(0.89, 0.95, interior.y));
	vec3 hue = mix(vec3(1.0, 0.68, 0.36), vec3(0.66, 0.83, 1.0), smoothstep(0.56, 0.73, shop));
	float light = mix(0.34, 0.1 + shelf * (0.1 + stock * 0.52) + strip * 1.6, detail);
	float head = smoothstep(0.53, 1.0, pane.y);
	float lateral = clamp(abs(local_eye.x) / max(1.0, length(local_eye)), 0.0, 1.0);
	vec3 display = hue * light * (0.32 + 0.74 * pane.y);
	// Reflected sky on glass and a coloured pool below the canopy.
	// Both fade into the averaged window colour at a distance.
	vec3 canopy = COLOR.rgb * (0.11 + 0.82 * head) * (0.5 + 0.5 * detail);
	vec3 sky = vec3(0.035, 0.073, 0.155) * lateral * lateral;
	EMISSION = (display + canopy + sky) * (1.0 - frame * detail);
	ALBEDO = vec3(0.075, 0.09, 0.12);
	ROUGHNESS = 0.16 + 0.37 * frame;
	METALLIC = 0.54;
}
