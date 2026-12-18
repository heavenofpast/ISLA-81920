shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// A studio treatment on the original linear glTF vertex pigments. No texture
// downloads and no time-dependent inputs: hatching stays put during a still.
uniform vec3 key_direction = vec3(-.4, .44, -.8);
uniform float strength:hint_range(0.35,1.8) = 1.;
uniform float warmth:hint_range(-1.,1.) = 0.;
uniform float fill_strength = .30;
uniform float edge_strength = .78;

float tooth(vec2 q){
    vec3 p = fract(vec3(q.xyx) * vec3(.1031,.1030,.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
vec3 to_srgb(vec3 x){
    return mix(1.055*pow(max(x,vec3(0.)),vec3(.4166667))-.055,
               12.92*x,lessThanEqual(x,vec3(.0031308)));
}
vec3 from_srgb(vec3 x){
    return mix(pow((x+vec3(.055))/1.055,vec3(2.4)),
               x/12.92,lessThanEqual(x,vec3(.04045)));
}
void fragment(){
    vec3 normal_view=normalize(NORMAL);
    if(dot(normal_view,VIEW)<0.){ normal_view=-normal_view; }
    vec3 n = mat3(INV_VIEW_MATRIX)*normal_view;
    float d = dot(n,normalize(key_direction));
    vec3 c = to_srgb(clamp(COLOR.rgb,vec3(0.),vec3(1.)));
    float dark = 1.0-smoothstep(-.04,.04,d);
    float middle = 1.0-smoothstep(.59,.68,d);
    float silhouette = 1.-smoothstep(.0,.34,abs(dot(normal_view,VIEW)));
    float grey = dot(c,vec3(.28,.61,.11));
    vec3 paper = vec3(1.,.98,.94);
    vec3 tint = mix(vec3(.83,.84,.96),vec3(.99,.98,.96),1.-middle*.47-dark*.53);
    tint += warmth*vec3(.047,.002,-.058)*(1.-.45*dark);
    c = mix(c,vec3(grey),.086);
    c = mix(c*tint, paper, .072 + .038*grey);
    c *= clamp(.95+.08*(strength-1.)+.12*fill_strength,.82,1.09);
    // Broad soft strokes and a finer shadow hatch; grain is added in display space.
    vec2 f = FRAGCOORD.xy;
    float noise = tooth(floor(f));
    float stroke = sin((f.x*.84+f.y*.55)*1.20 + .52*sin(f.y*.083)+noise*.45);
    float cross_stroke = sin((f.x*-.67+f.y*.74)*1.62 + .28*sin(f.x*.13));
    float hatch = smoothstep(.54,.94,stroke)*(.011+.018*middle+.053*dark)
                + smoothstep(.59,.93,cross_stroke)*dark*.034;
    c -= vec3(.93,.91,.84)*hatch;
    c += vec3((noise-.5)*.044);
    c = mix(c, vec3(.17,.15,.23),silhouette*.41);
    c += vec3(.019,.013,.024)*edge_strength*silhouette;
    c = clamp(c,vec3(.0),vec3(1.));
    ALBEDO = OUTPUT_IS_SRGB ? c : from_srgb(c);
}
