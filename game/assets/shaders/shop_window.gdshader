shader_type spatial;
#include "street_beam.gdshaderinc"
// A street-facing pane with a recessed display, back wall, strip lighting
// and reflected shops across the carriageway. All coordinates are local.
varying vec3 ray;
varying vec2 pane;
varying float shop;
varying vec2 size_m;
varying vec2 fit;
uniform float night_light = 0.0;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ray = eye * mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	pane = VERTEX.xy + vec2(0.5);
	shop = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.319)));
	size_m = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	fit = INSTANCE_CUSTOM.xy;
}

float joint(float x, float w) {
	float span = max(fwidth(x), 0.002);
	return 1.0 - smoothstep(w - span, w + span, abs(x));
}

void fragment() {
	vec2 p = pane * size_m;
	vec2 view = ray.xy/max(.55,abs(ray.z)+.08*abs(ray.x));
	float aa = max(fwidth(p.x), .002);
	float near = 1.0 - smoothstep(.09, .46, aa);
	float door = fit.y;
	float w = size_m.x/(door>.5 ? 1.0 : ceil(size_m.x / 1.20));
	float bottom = p.y - (door>.5 ? .27 : 0.0);
	float edge = joint(mod(p.x+w*.5,w)-w*.5,.026);
	float lip = max(joint(p.y,.075),joint(p.y-size_m.y,.067));
	float transom = joint(p.y-size_m.y+.37,.024);
	float steel = max(max(edge,lip),transom);
	if(door>.5) steel=max(steel,max(joint(p.y-.288,.057),joint(p.y-1.0,.038)));
	// Parallax planes for the rear wall, shelving and front counter. The
	// angle at a passing window exposes the return, not a repeated shelf.
	vec2 room = vec2(p.x,bottom) - view*.65;
	vec2 rear = vec2(p.x,bottom) - view*1.85;
	vec2 close = vec2(p.x,bottom) - view*.239;
	float side = smoothstep(.1,.47,abs(rear.x-size_m.x*.5)-size_m.x*.5);
	float section = fract((rear.x+shop)*.54);
	float sockets = 1.0-smoothstep(.088,.15,abs(section-.5));
	float glow = (1.0-smoothstep(.04,.49,length(vec2(section-.5,rear.y-1.52))));
	float pendants = sockets * (1.0-smoothstep(.043,.082,abs(rear.y-1.53))) + glow*.39;
	vec3 light = fit.x < .5 ? vec3(1.,.50,.19) : (fit.x < 1.5 ? vec3(1.,.76,.47) :
	             (fit.x < 2.5 ? vec3(.42,.77,1.) : vec3(1.,.69,.39)));
	vec3 interior = vec3(.057,.039,.025)+light*(.068+.112*smoothstep(.19,1.7,rear.y));
	if(fit.x<.5) {
		float wood = 1.0-smoothstep(.052,.095,abs(fract(room.x*2.01)-.5));
		float plaster = 1.0-smoothstep(.44,.5,abs(fract(rear.y*.94)-.5));
		interior = mix(light*(.24+plaster*.34),vec3(.145,.069,.035),wood*.83);
		float bar = 1.0-smoothstep(.56,.62,close.y);
		interior = mix(interior,vec3(.22,.086,.025),bar);
		interior += light*(.24*joint(close.y-.609,.032)+pendants*.76);
	} else if(fit.x<1.5) {
		// Glass café with pendants and a bench across the back.
		interior+=vec3(.036,.077,.084)+light*(pendants*1.94+.16*glow);
		interior*=1.0-.67*joint(rear.y-1.80,.033);
		float banquette = 1.0-smoothstep(.48,.54,room.y);
		interior=mix(interior,vec3(.085,.101,.058),banquette*.91);
		interior+=light*.47*joint(close.y-.955,.027);
	} else if(fit.x<2.5) {
		// Blue fluorescent workshop with broad cabinets and roller ribs.
		interior=vec3(.064,.098,.127)*(1.0+.39*step(.5,section));
		interior+=vec3(.99,.81,.51)*.49*joint(room.y-.744,.054);
		interior+=vec3(.69,.88,1.)*1.38*joint(rear.y-1.26,.049);
		interior*=1.0-.31*joint(fract(rear.y*2.47)-.5,.041);
	} else {
		// Crates and uneven stock in the market, with a cooler rear wall.
		vec2 item=floor(room*vec2(5.7,2.6));
		float seed=fract(dot(item,vec2(.373,.689))+shop*2.1);
		float stock=step(.16,seed)*(1.0-smoothstep(.26,.84,fract(room.y*2.6)));
		vec3 tint=mix(COLOR.rgb,light,seed);
		interior+=tint*(.05+.31*stock)+light*joint(rear.y-1.53,.041);
		interior*=1.0-.74*joint(fract(room.y*2.6)-.5,.067);
	}
	interior=mix(interior,interior*.19+vec3(.060,.049,.034),side*.78);
	float grazing=1.0-clamp(abs(ray.z)/max(.1,length(ray)),0.0,1.0);
	vec2 across = p + view*5.65;
	float facade=smoothstep(.15,.34,fract(across.x*.268))*smoothstep(.14,.43,fract(across.y*.44));
	float sky=smoothstep(.32,3.34,across.y);
	vec3 reflected = vec3(.039,.073,.118)+vec3(.107,.145,.183)*sky+facade*vec3(.092,.081,.059);
	vec3 display=mix(light*.27,interior,near)*(1.0-.26*door)*(.93+.86*night_light);
	display=mix(display,reflected*(1.0-.53*night_light),.126+(.63-.23*night_light)*grazing*grazing);
	EMISSION=display*(1.0-steel*.94*near);
	ALBEDO=mix(vec3(.037,.051,.072),vec3(.086,.079,.066),steel);
	METALLIC=.34;
	ROUGHNESS=.232+steel*.34;
}
