shader_type sky;
// A painted maritime sky in the exhibition's world frame. Broad cloud masses,
// broken silver linings, tuned colours at the disc and a quiet ribbon of stars.
// No TIME or camera-position input: the radiance atlas is stable while walking.
uniform vec3 zenith : source_color = vec3(.21,.34,.66);
uniform vec3 middle : source_color = vec3(.87,.46,.52);
uniform vec3 horizon : source_color = vec3(1.,.75,.54);
uniform vec3 cloud_lit : source_color = vec3(1.,.92,.73);
uniform vec3 cloud_shade : source_color = vec3(.46,.38,.55);
uniform vec3 sun_dir = vec3(.48,.108,.871);
uniform float twilight = 1.0;
uniform float night = 0.0;
float h21(vec2 p) {
    vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    q += dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float n2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.0-2.0*f);
    float a = mix(h21(i),h21(i+vec2(1,0)),f.x);
    float b = mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x);
    return mix(a,b,f.y);
}
float cumulus(vec2 uv) {
    mat2 spun = mat2(vec2(.84,.54),vec2(-.54,.84));
    float x = .54*n2(uv);
    uv = spun*uv*2.11+11.27;
    x += .25*n2(uv);
    uv = spun*uv*2.18-3.092;
    x += .131*n2(uv);
    x += .079*n2(spun*uv*2.51+7.791);
    return x;
}
float stars(vec2 q) {
    vec2 p = floor(q);
    float h = h21(p);
    vec2 uv = fract(q)-.5+.55*(vec2(h21(p+36.49),h21(p-17.073))-.5);
    float r = .035+.076*h21(p-31.28);
    float point = 1.0-smoothstep(.0,r,length(uv));
    float a = min(abs(uv.x),abs(uv.y));
    float b = max(abs(uv.x),abs(uv.y));
    float flare = (1.0-smoothstep(.0,.025,a))*(1.0-smoothstep(.0,.33,b));
    return smoothstep(.918,.998,h)*(point+flare*smoothstep(.996,1.,h));
}
void sky() {
    vec3 v = normalize(EYEDIR);
    vec3 s = normalize(sun_dir);
    float y = max(v.y,.0);
    float day = 1.0-night;
    float sd = length(s-v);
    float glow = exp(-2.6*sd);
    float line = 1.0-exp(-10.0*y);
    vec3 c = mix(horizon,middle,line);
    c = mix(c,zenith,1.0-exp(-2.85*y));
    vec3 sun_tint = mix(vec3(1.,.89,.78),vec3(.66,.83,1.),night);
    c = mix(c,sun_tint,glow*(.42+.24*twilight)*(1.0-.67*night));
    // Translucent cirrus and denser, rim-lit lower cloud banks; soft arced bands.
    vec2 drift = v.xz/(y+.078);
    float broad = cumulus(drift*vec2(.49,1.08)+vec2(1.967,-2.32));
    float cirrus = n2(drift*vec2(1.78,12.46)+broad*2.07);
    c = mix(c,cloud_lit,smoothstep(.68,.91,cirrus)*smoothstep(.08,.48,y)*.15*day);
    float top = smoothstep(.005,.11,y)*(1.0-smoothstep(.40,.97,y));
    float edge = broad+.028*(cirrus-.5);
    float bank = smoothstep(.472,.571,edge)*top*(1.0-.59*night);
    float silver = (1.0-smoothstep(.0,.085,abs(edge-.513)))*.36;
    float light = .32+.60*glow+.18*broad+silver+.16*cirrus;
    vec3 clouds = mix(cloud_shade,cloud_lit,clamp(light-2.5*max(edge-.563,.0),.0,1.));
    c = mix(c,clouds,bank*(.75+.12*twilight)*(1.0-.56*glow));
    // The use of a polar projection avoids the seam of an equirectangular sky.
    if(night>.001) {
        vec2 a = v.xz/(1.03+y);
        float dust = cumulus(a*10.8+2.89);
        float strand = exp(-14.*abs(dot(a,vec2(.73,-.68))+.066+.079*dust));
        c += vec3(.19,.24,.38)*dust*strand*night;
        float starfield = stars(a*105.5)+.63*stars(a*164.7+19.2);
        c += vec3(.79,.89,1.)*starfield*night*smoothstep(.015,.21,y)*(1.0-.60*bank);
    }
    float radius = .0135+.0115*twilight;
    float disc = 1.0-smoothstep(radius-.0013,radius+.0013,sd);
    float corona = .31*exp(-8.*sd)+.84*exp(-31.*sd)+.97*exp(-68.*sd);
    c += sun_tint*(disc*1.66+corona*mix(1.,.61,night));
    // Barely visible champagne horizontal bloom sticks to the light, not the lens.
    float streak = exp(-abs(s.y-v.y)*127.)*exp(-6.8*sd);
    c += sun_tint*streak*(.18+.33*twilight);
    c = mix(horizon,c,smoothstep(-.02,.0015,v.y));
    COLOR = max(c,vec3(.0));
}
