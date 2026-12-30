shader_type spatial;
#include "guia_light.gdshaderinc"

uniform vec3 paint : source_color;
uniform bool glazing;
uniform bool crowd;
uniform bool night;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	if (crowd) {
		float phase = INSTANCE_CUSTOM.a * 6.283185;
		float lean = INSTANCE_CUSTOM.g-.5;
		if (abs(UV.y) > .5) {
			// Two rigid arm pivots, with a different gesture for each seat.
			float lift = UV.y < 0.0 ? INSTANCE_CUSTOM.r : INSTANCE_CUSTOM.g;
			float angle = .17 + .55*(lift-.5);
			if (lift>.82) {
				angle = 1.91+.54*sin(TIME*(2.4+INSTANCE_CUSTOM.b*1.7)+phase);
			} else if (lift>.66) {
				angle = 1.33;
			}
			float c = cos(angle);
			float s = sin(angle);
			mat2 turn = mat2(vec2(c,-s),vec2(s,c));
			vec2 shoulder = vec2(-.063,.398);
			VERTEX.xy = shoulder + turn*(VERTEX.xy-shoulder);
			NORMAL.xy = turn*NORMAL.xy;
		}
		VERTEX.x += lean*.15*VERTEX.y;
		if (UV.x > 1.5) {
			COLOR.rgb = INSTANCE_CUSTOM.g>.74 ? sqrt(COLOR.rgb) : mix(vec3(.061,.046,.032),vec3(.24,.167,.098),INSTANCE_CUSTOM.r);
		} else if (UV.x > .5) {
			COLOR.rgb = mix(vec3(.54,.31,.204),vec3(.98,.772,.595),INSTANCE_CUSTOM.b);
		} else {
			COLOR.rgb = pow(max(COLOR.rgb,vec3(.0)),vec3(.66));
		}
	}
	wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float cover, height;
	vec3 lamps;
	vec3 n = normalize(wn);
	vec3 light = city_irradiance(wp,n,cover,height,lamps);
	vec3 base = crowd ? COLOR.rgb : paint;
	float soffit = smoothstep(-.85,.01,n.y);
	ALBEDO = base * light * (.54+.46*soffit);
	ROUGHNESS = glazing ? .2 : .72;
	SPECULAR = glazing ? .48 : .24;
	EMISSION = base * (lamps*.43 + vec3(.025,.038,.057)*(1.0-soffit));
	if (crowd) {
		// Warm bounce from the seating and canopy, on shaded faces too.
		float wrap = clamp(.66+.29*n.y+.14*n.z,.2,1.);
		EMISSION += base*mix(vec3(.28,.26,.24),vec3(.43,.31,.204),cover)*wrap*(night?.28:1.);
	}
	if (glazing) {
		vec3 ray = reflect(normalize(wp-CAMERA_POSITION_WORLD),n);
		float rim = pow(1.0-clamp(dot(n,normalize(CAMERA_POSITION_WORLD-wp)),.0,1.),3.);
		float sky = smoothstep(-.18,.25,ray.y);
		ALBEDO *= .41;
		EMISSION += mix(vec3(.064,.079,.09),vec3(.26,.41,.53),sky) * (.38+.53*rim) * (night?.23:1.0);
	}
}
