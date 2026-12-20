shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

// The car is on a real XZ floor, inside this open-sided photographic bay.
// The turntable, strip lights and wall all stay fixed when the car turns.
varying vec3 room;
uniform bool parked = false;
uniform vec2 car_right = vec2(1.,0.);
uniform vec2 half_body = vec2(.93,2.23);
uniform vec2 tyre_at = vec2(.78,1.34);
void vertex(){
	room = VERTEX + vec3(0.0, 4.8, -4.0);
}
float stroke(float x, float radius, float aa){
	return 1.0 - smoothstep(radius-aa, radius+aa, abs(x));
}
float grid(float x, float w, float aa){
	return stroke(fract(x+0.5)-0.5,w,aa);
}
float rect_mask(vec2 p, vec2 size, float blur){
	vec2 q = smoothstep(size - blur, size + blur, abs(p));
	return (1.0-q.x)*(1.0-q.y);
}
float fleck(vec2 p){
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec3 p=room;
	vec2 q=p.xz;
	float r=length(q);
	float wall=abs(p.x);
	float footprint=clamp(length(fwidth(q)),.002,.13);
	float aa=clamp(length(fwidth(p.xy)),.002,.07);
	vec3 cool=vec3(.51,.68,.87);
	vec3 warm=vec3(1.,.76,.53);
	float noise = fleck(floor(p.xz*179.))-.5;
	if (p.y<.001) {
		// Polished dark concrete, a recessed turntable and its machined rim.
		float light=1.-smoothstep(.2,7.4,r);
		float edge=1.-smoothstep(3.06-footprint,3.06+footprint,r);
		vec3 floor_base=mix(vec3(.098,.116,.149),vec3(.224,.242,.262),edge);
		vec3 floor_col=floor_base*(.61+.74*light);
		float warm_strip=rect_mask(q-vec2(3.46,.82),vec2(.72,3.36),1.35);
		float cool_strip=rect_mask(q-vec2(-3.56,.82),vec2(1.06,3.02),1.46);
		floor_col+=.136*warm*warm_strip+.16*cool*cool_strip;
		// Wide, filtered reflection of the ceiling panels on the slab.
		float bounce = exp(-abs(q.y-2.22)*1.24) * (.6+.4*cos(1.3*q.x));
		floor_col+=cool*(bounce*.105);
		floor_col+=noise*.017*(1.-smoothstep(.02,.064,footprint));
		float slots=max(grid(q.x/2.,.004,footprint*.42),grid(q.y/2.,.004,footprint*.42));
		floor_col*=1.-.3*slots*(1.-edge);
		floor_col*=1.-.74*stroke(r-3.05,.032,footprint);
		floor_col+=vec3(.21,.218,.216)*stroke(r-3.0,.011,footprint);
		floor_col+=vec3(.073,.079,.082)*stroke(r-2.896,.005,footprint);
		float a=atan(q.x,q.y)/6.2831853;
		float ticks=grid(a*48.,.042,min(.26,footprint*1.23));
		floor_col+=vec3(.29)*ticks*stroke(r-2.936,.026,footprint);
		float mark=stroke(abs(a)-.124,.018,footprint*.08);
		floor_col+=vec3(.72,.313,.051)*mark*stroke(r-2.958,.025,footprint);
		// The light panels wrap around the chassis. Only the floor directly
		// under the overhangs and contact patches stays in full occlusion.
		vec2 local=abs(vec2(dot(q,car_right),dot(q,vec2(-car_right.y,car_right.x))));
		float d=length(max(local-half_body*vec2(.79,.81),vec2(0.)));
		float occlusion=1.-smoothstep(.02,.63,d);
		float contact=1.-smoothstep(.19,1.,length((local-tyre_at)/vec2(.275,.445)));
		ALBEDO=parked ? floor_col*(1.-max(.62*occlusion,.97*contact)) : floor_col;
	} else if (p.y > 9.599) {
		// Long portrait views see the roof. Do not project a wall luminaire
		// straight across the top, which made a bright kink above the car.
		float bounce=exp(-abs(abs(p.x)-2.28)*.81)*exp(-abs(p.z+.2)*.24);
		ALBEDO=vec3(.052,.068,.094)+cool*(.18*bounce);
	} else {
		// Satin wall panels with narrow reveals and angled side skylights.
		float x=p.x, y=p.y;
		vec2 uv=vec2(x,y);
		float grad=1.-smoothstep(.0,4.6,y);
		vec3 paint=mix(vec3(.052,.068,.094),vec3(.184,.224,.252),grad);
		float key=rect_mask(uv-vec2(3.64,2.32),vec2(1.07,1.36),2.32);
		float rim=rect_mask(uv-vec2(-4.05,2.64),vec2(1.29,1.46),2.52);
		paint+=.138*warm*key+.169*cool*rim;
		float join=max(grid((x+.91)/1.82,.0033,aa*.51),grid((y-.30)/2.72,.0023,aa*.39));
		paint*=1.-.28*join;
		float rail=stroke(y-.294,.094,aa)*smoothstep(3.92,5.21,wall);
		paint=mix(paint,vec3(.029,.04,.051),rail);
		paint+=vec3(.59,.622,.66)*stroke(y-.316,.024,aa)*smoothstep(4.28,5.52,wall);
		float edge=abs(wall+.19*y-6.41);
		paint+=.55*cool*exp(-edge*2.09);
		paint+=vec3(.86,.94,1.)*stroke(edge,.095,aa);
		paint*=1.-.41*stroke(edge-.68,.097,aa);
		float wash=rect_mask(uv-vec2(0.,4.31),vec2(4.98,.045),.022);
		paint+=vec3(.84,.889,.946)*wash;
		paint+=vec3(.19,.227,.24)*exp(-abs(y-4.31)*2.4);
		paint+=vec3(.75,.219,.059)*stroke(edge-.884,.033,aa)*smoothstep(1.22,1.24,y);
		ALBEDO=mix(paint,vec3(.052,.068,.094),smoothstep(6.36,9.59,y));
	}
}
