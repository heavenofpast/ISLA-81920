shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 deep : source_color = vec3(.14,.33,.44);
uniform vec3 coast : source_color = vec3(.34,.61,.62);
uniform vec3 horizon : source_color = vec3(.96,.74,.53);
uniform vec3 light_ink : source_color = vec3(1.,.81,.46);
uniform vec3 sun_dir = vec3(.48,.108,.871);
uniform float night = 0.;
uniform float coast_time = 0.;
varying vec3 world_point;
float h21(vec2 p){
    vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    q += dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float ink(vec2 p){
    vec2 i=floor(p),f=fract(p); f = f*f*(3.-2.*f);
    return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),
               mix(h21(i+vec2(0,1)),h21(i+vec2(1)),f.x),f.y);
}
float wave_height(vec2 p,float t){
    float group=.83+.17*cos(.079*p.x-.04*p.y-.22*t);
    float soft=.31+.69*smoothstep(12.,18.,max(abs(p.x-43.),abs(p.y-87.)));
    return soft*(group*.149*sin(.312*p.x+.455*p.y-1.14*t+.35*sin(p.x*.075-.17*t))
      +.065*sin(-.505*p.x+.33*p.y-1.38*t)+.028*sin(.20*p.x+.753*p.y-1.63*t));
}
float reef_gap(vec2 p, vec2 center,float r){
    vec2 delta=p-center;
    float aa=length(delta*vec2(.93,1.2))-r*1.09;
    float bb=length((delta-vec2(r,-r*.24))*vec2(.93,1.2))-r*.78;
    return min(aa,bb);
}
float band_ink(vec2 uv){
    vec2 footprint=fwidth(uv);
    return mix(.5,ink(uv),1.-smoothstep(.20,1.15,max(footprint.x,footprint.y)));
}
void vertex() {
    vec3 original=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    VERTEX.y += wave_height(original.xz,coast_time);
    world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
    vec2 p=world_point.xz;
    // Below the final platform a small optical well is open for the true
    // duplicate sculpture; it must not be occluded by the outside ocean.
    if(max(abs(p.x-43.),abs(p.y-87.))<11.995){ discard; }
    vec3 to_eye=CAMERA_POSITION_WORLD-world_point;
    float dist=length(to_eye);
    vec3 eye=normalize(to_eye);
    vec3 s=normalize(sun_dir);
    vec2 h=normalize(s.xz+vec2(.00001));
    vec2 side=vec2(-h.y,h.x);
    vec2 uv=vec2(dot(p,side),dot(p,h));
    float t=coast_time*.63;
    float swell=ink(p*.083+vec2(.04*t,.031*t));
    float wave=band_ink(uv*vec2(.62,3.54)+vec2(.15*t,.46*t+.52*swell));
    float grain=band_ink(uv*vec2(1.61,9.16)+vec2(-.41*t,.92*t)+swell);
    float chop=band_ink(uv*vec2(.22,1.42)-vec2(.055*t,.30*t));
    float stroke=mix(mix(wave,grain,.45),chop,.33);
    float crown=wave_height(p,coast_time);
    float shoulder=smoothstep(-.095,.154,crown);
    float roll=mix(swell,stroke,.53);
    float near_shore=1.-smoothstep(23.,57.,p.y+6.*swell);
    vec3 sea=mix(deep,coast,.39*near_shore+.49*smoothstep(.32,.67,roll));
    float dxh=(wave_height(p+vec2(.204,0.),coast_time)-wave_height(p-vec2(.204,0.),coast_time))*2.45098;
    float dzh=(wave_height(p+vec2(0.,.204),coast_time)-wave_height(p-vec2(0.,.204),coast_time))*2.45098;
    vec3 normal=normalize(vec3(-dxh,1.,-dzh));
    float slant=1.-clamp(dot(eye,normal),.0,1.);
    float near_wave=1.-smoothstep(72.,185.,dist);
    sea=mix(sea,coast,.22*shoulder*near_wave)*(1.+.15*(shoulder-.5)*near_wave);
    float crest=smoothstep(.110,.178,crown+.038*(stroke-.5))*smoothstep(.42,.76,chop);
    sea=mix(sea,mix(coast,light_ink,.21),.34*crest*near_wave);
    sea=mix(sea,horizon,(.025+.35*pow(slant,5.))*(1.-night*.59));
    float line=smoothstep(.53,.69,stroke)*(1.-smoothstep(24.,147.,dist));
    sea+=line*mix(vec3(.13,.17,.16),vec3(.04,.067,.093),night);
    // Light pours outward into many separate, foreshortened brush strokes.
    vec2 azimuth=normalize(-eye.xz+vec2(.00001));
    float dx=length(h-azimuth);
    float align=exp(-6.5*dx)*exp(-2.1*abs(eye.y-s.y));
    float fleck=smoothstep(.53,.66,stroke)*exp(-17.*dx);
    float marker=smoothstep(.62,.68,mix(grain,chop,.31));
    float glaze=(.14+.52*stroke)*align+fleck*1.31+marker*(.41*align+.075);
    sea+=light_ink*glaze*mix(1.08,.67,night);
    // Rough streaks break at the actual near reef groups. These marks fade
    // independently in depth and avoid a wire-thin, perfectly round contour.
    float reef=20.;
    reef=min(reef,reef_gap(p,vec2(9.7,105.6),1.96));
    reef=min(reef,reef_gap(p,vec2(12.9,107.4),1.29));
    reef=min(reef,reef_gap(p,vec2(5.4,109.3),2.75));
    reef=min(reef,reef_gap(p,vec2(21.,43.),2.5));
    reef=min(reef,reef_gap(p,vec2(25.,44.1),1.62));
    reef=min(reef,reef_gap(p,vec2(51.,38.2),3.91));
    reef=min(reef,reef_gap(p,vec2(51.,44.9),3.16));
    reef=min(reef,reef_gap(p,vec2(64.,51.3),2.7));
    reef=min(reef,reef_gap(p,vec2(-16.51,38.7),1.89));
    reef=min(reef,reef_gap(p,vec2(-12.52,35.7),1.37));
    reef=min(reef,reef_gap(p,vec2(-15.68,64.25),1.93));
    reef=min(reef,reef_gap(p,vec2(68.3,133.),4.3));
    reef=min(reef,reef_gap(p,vec2(73.,138.6),2.76));
    reef=min(reef,reef_gap(p,vec2(43.,117.),1.39));
    reef=min(reef,reef_gap(p,vec2(-49.,105.14),2.62));
    float irregular=(swell-.50)*.67+(wave-.50)*.38;
    float edge=reef+irregular;
    float envelope=1.-smoothstep(.05,2.8,max(edge,0.));
    float breaker=.5+.5*sin(edge*5.5+coast_time*2.05+.7*swell);
    float filigree=smoothstep(.32,.69,grain+.12*chop);
    float foam=envelope*smoothstep(.37,.96,breaker)*(.18+.82*filigree);
    sea=mix(sea,mix(coast,vec3(.91,.95,.91),.69-.22*night),foam*.83*near_wave);
    // At large distances merge into haze, but do not erase the low skyline.
    float shroud=.87*smoothstep(146.,262.,dist);
    sea=mix(sea,horizon,shroud);
    ALBEDO=max(sea,vec3(.0));
}
