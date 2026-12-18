shader_type spatial;
render_mode cull_disabled;
uniform vec4 body_tint : source_color;
varying vec3 wp;
float noise1(vec2 p){
    vec2 a=floor(p),u=fract(p); u=u*u*(3.-2.*u);
    vec3 k=vec3(0.,.1031,.11369);
    vec4 q=vec4(dot(a,vec2(.1271,.3117)));
    q+=vec4(0.,.1271,.3117,.4388); q=fract(q)*137.663; q=fract(q*(q+11.67));
    return mix(mix(q.x,q.y,u.x),mix(q.z,q.w,u.x),u.y);
}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
    vec2 lith=wp.xz*.32+vec2(.31,-.27)*wp.y;
    float bed=wp.y*2.3+wp.x*.17-wp.z*.12+.54*noise1(lith)+.13*noise1(lith*3.2);
    float fade=1.-smoothstep(.03,.38,fwidth(bed));
    float seam=(1.-smoothstep(.01,.085,abs(fract(bed)-.5)))*fade;
    float sediment=noise1(lith*2.4)*.50+noise1(lith*.62)*.50;
    float wet=1.-smoothstep(.20+.10*sediment,.66+.10*sediment,wp.y);
    vec3 stone=body_tint.rgb*mix(.83,1.15,sediment)*mix(1.,.68,seam);
    ALBEDO=mix(stone,stone*vec3(.58,.67,.71),wet*.65);
    ROUGHNESS=mix(.88,.45,wet);SPECULAR=.29+.09*wet;
}
