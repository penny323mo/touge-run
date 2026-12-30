// World XZ in metres, shared by podiums, hillside, grandstand and road.
// Unlike a flat shadow texture, each sun channel contains the absolute
// height of the shadow boundary. Upper floors can emerge into the sun.
uniform vec4 city_uv;
uniform sampler2D city_horizon : filter_linear, repeat_disable;
uniform sampler2D city_roofs : filter_linear, repeat_disable;
uniform sampler2D city_lamps : filter_linear, repeat_disable;
uniform vec3 lamp_tint = vec3(0.0);
uniform vec3 sun_channel = vec3(0.0);

vec2 city_coord(vec2 p) {
	return (p - city_uv.xy) * city_uv.zw;
}

vec3 city_irradiance(vec3 p, vec3 normal, out float cover, out float height, out vec3 lamps) {
	// Read just outside the wall to avoid self-shadowing by its own roof.
	vec2 uv = city_coord(p.xz + normal.xz * 2.05);
	vec4 horizon = textureLod(city_horizon,uv,0.0);
	float ground = textureLod(city_roofs,uv,0.0).b * 127.5;
	height = max(0.0,p.y-ground);
	float boundary = dot(horizon.gba,sun_channel)*255.0;
	cover = smoothstep(0.35,3.2,boundary-p.y) * step(0.5,boundary);
	float cavity = horizon.r * (1.0-smoothstep(0.6,25.0,height));
	float foot = 1.0-smoothstep(0.0,1.85,height);
	lamps = vec3(0.0);
	if (lamp_tint.r > 0.0) {
		float pool = textureLod(city_lamps,uv,0.0).r;
		lamps = lamp_tint * pool * (1.0-smoothstep(2.0,10.0,height));
	}
	// Sky is still visible in the shade, especially on upward faces.
	vec3 daylight = mix(vec3(1.0),vec3(.61,.69,.79),cover);
	return daylight * (1.0-.24*cavity-.105*foot);
}
