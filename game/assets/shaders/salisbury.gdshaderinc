// The side streets, ramps and the closed race lanes are paved with
// the same aggregate. Only the closed lanes carry rubber and gutter wear.
vec3 salisbury_asphalt(vec3 base, float aggregate, float grit) {
	return mix(base,vec3(.285,.291,.293)*(.71+.78*aggregate+.13*grit),.42);
}

// The city atlas includes ambient occlusion at the base of walls. Open
// pavement receives sky from above instead. Retain the measured roof shadow,
// including its colder colour, and the twilight of the same weather preset.
vec3 salisbury_daylight(vec3 energy, float cover) {
	vec3 day = mix(vec3(1.),vec3(.61,.69,.79),cover);
	return mix(energy,day,.78)*vec3(1.16,1.13,1.07);
}

vec3 salisbury_sky(vec3 surface, float sky_level, float dusk, float grazing, float cover) {
	vec3 return_tint = mix(vec3(.105,.15,.23),vec3(.21,.105,.09),dusk);
	vec3 diffuse = vec3(.21,.226,.247)*surface;
	return (diffuse+return_tint*(.31*grazing))*(sky_level*(1.-.63*cover)*(1.-.6*dusk));
}

// The screen is still exposed to the bright street until the camera
// passes the opening. Use its distance to the roof in either direction.
// The luminous lamps, navigation, dry paint and night exposures stay fixed.
uniform vec4 salisbury_portals = vec4(0.);
float salisbury_adaptation(vec2 camera, bool night, float dusk) {
	if (night) return 1.;
	float station = dot(camera,salisbury_portals.xy);
	float depth = min(station+salisbury_portals.z,salisbury_portals.w-station);
	float inside = smoothstep(-10.,15.,depth);
	return 1.-.44*(1.-inside)*(1.-.69*dusk);
}

// The surveyed roof covers TD 235.75 to 364.25. Metres increase in
// the original direction on both sides of the median, also in reverse.
float salisbury_cover(float metres) {
	return smoothstep(-4.,3.,metres)*smoothstep(-4.,3.,128.5-metres);
}

// Fixtures are 0.8 m long, starting 1.6 m after the portal and repeating
// every 12 m. Resolve the pool to its mean as a full period falls in a pixel.
float salisbury_pool(float metres, float footprint) {
	float phase = cos((metres-2.)*.5235987756);
	return mix(.25*(1.+phase)*(1.+phase),.375,smoothstep(1.5,7.,footprint));
}

// Sky visible through the nearer opening of the finite deck. The ratio
// rolls off with depth, independent of which end the camera looks at.
float salisbury_mouth(float metres) {
	float depth = max(0.,min(metres,128.5-metres))*.082;
	return 1./(1.+depth*depth);
}

vec3 salisbury_apron(float metres, bool night, float dusk) {
	if (night) return vec3(0.);
	vec3 daylight = mix(vec3(.331,.527,.782),vec3(.532,.336,.248),dusk);
	return daylight*salisbury_mouth(metres);
}

// One bank of neutral fluorescent lights per carriageway. The smaller
// recessed amber lamps spread toward the outboard edge of each lane.
vec3 salisbury_deck(float lateral, float pool, vec3 aperture) {
	float centre = 1.-smoothstep(.24,3.27,abs(lateral));
	float flank = smoothstep(1.16,3.48,abs(lateral));
	vec3 tube = vec3(1.,.914,.81)*(.134+.131*centre);
	return tube+vec3(1.,.614,.286)*(.062+.196*pool*(.45+.55*flank))
			+ aperture*(.32+.12*centre);
}
