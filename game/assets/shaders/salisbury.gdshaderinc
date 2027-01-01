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

vec3 salisbury_sky(vec3 surface, float sky, float dusk, float grazing, float cover) {
	vec3 return_tint = mix(vec3(.105,.15,.23),vec3(.21,.105,.09),dusk);
	vec3 diffuse = vec3(.21,.226,.247)*surface;
	return (diffuse+return_tint*(.31*grazing))*(sky*(1.-.63*cover)*(1.-.6*dusk));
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

// Indirect illumination on the dry deck, shared by both carriageways.
// Broad warm-white tubes over the wheel paths, amber fittings at the walls.
vec3 salisbury_deck(float lateral, float pool) {
	float rows = 1.-smoothstep(.12,1.94,abs(abs(lateral)-1.8));
	float flank = smoothstep(1.28,3.45,abs(lateral));
	vec3 tube = vec3(1.,.895,.735)*(.142+.104*rows);
	return tube+vec3(1.,.601,.243)*(.041+.228*pool*(.36+.64*flank));
}
