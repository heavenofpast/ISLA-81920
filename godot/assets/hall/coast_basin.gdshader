shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 deep : source_color = vec3(.19,.32,.47);
uniform vec3 coast : source_color = vec3(.66,.81,.88);
uniform vec3 horizon : source_color = vec3(.94,.80,.69);
uniform vec3 light_ink : source_color = vec3(1.,.88,.67);
uniform vec3 sun_dir = vec3(.48,.108,.871);
uniform float night = 0.;
uniform float coast_time = 0.;
varying vec3 world_point;

void vertex() {
    world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
    vec3 wp=world_point;
    float end=1.-step(5.,wp.y);
    vec2 p=wp.xz-vec2(43.,87.)*end;
    vec3 eye=normalize(CAMERA_POSITION_WORLD-wp);
    float face=clamp(eye.y,.0,1.);
    float dis=length(p);
    float t=coast_time;
    float wave=sin(13.60*p.y+2.42*p.x+sin(p.x*.81-.17*t)+.69*sin(23.59*p.y-.66*t)+.73*t);
    float ring=sin(20.81*dis+1.12*sin(2.04*p.y-1.13*t)+.68*sin(p.x*3.21)-.41*t);
    float pattern=(.63*wave+.37*ring)*(.53+.47*smoothstep(.42,2.8,dis));
    float f=smoothstep(.05,.67,face);
    vec3 shallow=mix(horizon,coast,.52+.41*f);
    vec3 dark=mix(coast,deep,.52+.44*f);
    vec3 water=mix(shallow,dark,.23+end*.56+.19*night)*(.92+.046*pattern);
    vec2 az=normalize(-eye.xz+vec2(.00001));
    float spec=exp(-16.*length(az-normalize(sun_dir.xz)))*exp(-5.*abs(sun_dir.y-eye.y));
    water+=light_ink*spec*(.26+.23*pattern);
    water+=(vec3(.039,.051,.059)+.031*end)*smoothstep(.74,.94,pattern);
    ALBEDO=water;
    ALPHA=clamp(.33+.27*f+.039*pattern+.06*end,.29,.74);
}
