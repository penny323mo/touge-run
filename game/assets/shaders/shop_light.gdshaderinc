// Baked once when entering the street. Coordinates come from the actual
// poles for this direction, not a row at a fixed interval in screen space.
uniform sampler2D street_halo : filter_linear, repeat_disable;
uniform vec3 lamp_return = vec3(0.0);

vec3 lamp_wash(vec2 chart, float altitude) {
	float power = textureLod(street_halo,chart,0.).r;
	float above = 1.0-smoothstep(5.7,8.1,altitude);
	return lamp_return * power * above;
}
