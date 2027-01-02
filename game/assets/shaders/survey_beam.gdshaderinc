// Lens pose after suspension. Height clipping follows the pitch of
// each vehicle, independent of camera, sector and driving direction.
uniform vec4 beam_lens = vec4(0.);
uniform vec3 beam_up = vec3(0.,1.,0.);
uniform vec4 beam_axis = vec4(0.);
uniform float beam_reach = 0.;
uniform vec4 rival_beam_lens = vec4(0.);
uniform vec3 rival_beam_up = vec3(0.,1.,0.);
uniform vec4 rival_beam_axis = vec4(0.);
uniform float rival_beam_reach = 0.;

vec3 dipped_lamp(vec3 world, vec3 n, vec4 lens, vec4 axis, vec3 up, float reach, vec2 cutoff) {
	vec3 ray = world-lens.xyz;
	float span = length(ray);
	if (lens.w<=0. || span>=reach) return vec3(0.);
	vec3 dir = ray/max(span,.01);
	float cone = smoothstep(axis.w,.96,dot(dir,axis.xyz));
	float dipped = 1.-smoothstep(cutoff.x,cutoff.y,dot(dir,up));
	float falloff = 1.-smoothstep(7.,reach,span);
	float incidence = max(0.,-dot(n,dir));
	return vec3(1.,.95,.84)*(.16+.84*incidence)
			*(cone*dipped*falloff*falloff*lens.w*.096);
}

vec3 survey_lamps(vec3 world, vec3 n, vec2 cutoff) {
	vec3 light = vec3(0.);
	if (beam_lens.w>0.) {
		light = dipped_lamp(world,n,beam_lens,beam_axis,beam_up,beam_reach,cutoff);
	}
	if (rival_beam_lens.w>0.) {
		light += dipped_lamp(world,n,rival_beam_lens,rival_beam_axis,rival_beam_up,rival_beam_reach,cutoff);
	}
	return light;
}
