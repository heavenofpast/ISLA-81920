shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;

// Isolated studio only. A real camera-space depth read; construction lines,
// HUD, alpha checkerboard and visitor are outside this world. On transparent
// output this pass is removed altogether, preserving the original alpha.
uniform sampler2D image_map : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform float ev = 0.;
uniform float vignette = 0.;
uniform float focus_distance = 2.;
uniform float subject_height = 1.6;
uniform float aperture = 0.;
uniform float depth_ink = 0.;

void vertex(){
    POSITION=vec4(VERTEX.xy,1.,1.);
}
float view_depth(vec2 uv,mat4 inv_proj) {
    float depth=textureLod(depth_map,uv,0.).r;
    vec3 q=vec3(uv*2.-1.,mix(CLIP_SPACE_FAR,1.,depth));
    vec4 v=inv_proj*vec4(q,1.);
    return max(.00001,-v.z/max(v.w,.00001));
}
// Directional second differences distinguish a real overhang from a
// smooth surface. Return the offset toward the opposite layer so the
// blend checks local contrast instead of outlining every mesh seam.
vec3 pen_tip(vec2 uv, vec2 u, vec2 v, mat4 inv_proj, float z, float ref) {
    float l=view_depth(uv-u,inv_proj)-z;
    float r=view_depth(uv+u,inv_proj)-z;
    float t=view_depth(uv-v,inv_proj)-z;
    float b=view_depth(uv+v,inv_proj)-z;
    float jump=max(max(l,r),max(t,b));
    float curve=max(l+r,t+b);
    float stroke=smoothstep(.53,2.15,min(curve,jump)/ref);
    return vec3((l==jump ? -u : (r==jump ? u : (t==jump ? -v : v))),stroke);
}
vec3 ink_pass(vec2 uv,vec3 colour,mat4 inv_proj,vec2 size,float z){
    vec2 px=vec2(1.)/size;
    // The same image resolution can frame a whole figure or an eye.
    // Estimate subject coverage from the camera's vertical projection.
    float span=2.*abs(inv_proj[1][1]);
    if(abs(inv_proj[2][3])>.0001)span*=focus_distance;
    float portrait=1.-smoothstep(.27,.89,span/max(.02,subject_height));
    float nominal=clamp(max(size.x,size.y)*mix(.00079,.00151,portrait),.62,4.15);
    float width=max(1.,floor(nominal));
    vec2 u=vec2(px.x*width,0.);
    vec2 v=vec2(0.,px.y*width);
    float ref=max(.00008,subject_height*.0042);
    float outer=1.+1./width;
    vec3 outside=pen_tip(uv,u*outer,v*outer,inv_proj,z,ref);
    vec3 diagonal=pen_tip(uv,u+v,v-u,inv_proj,z,ref);
    if(max(outside.z,diagonal.z)<.001)return colour;
    vec3 inner=pen_tip(uv,u,v,inv_proj,z,ref);
    float shoulder=clamp(nominal-width,0.,1.);
    float edge=mix(inner.z,outside.z,shoulder);
    float mark=mix(edge,diagonal.z,.32)*min(nominal,1.);
    vec2 beyond=uv+((outside.z>=diagonal.z)?outside.xy:diagonal.xy)*1.29;
    vec3 adjacent=textureLod(image_map,beyond,0.).rgb;
    float contrast=length(adjacent-colour);
    float warm=smoothstep(.028,.115,colour.r-colour.b);
    mark*=mix(.035,1.,smoothstep(.012,.080,contrast));
    vec3 pigment=mix(vec3(.164,.139,.233),vec3(.263,.144,.185),warm);
    float luminance=dot(colour,vec3(.22,.69,.09));
    float ratio=clamp(depth_ink*mark*(.68+.135*portrait-.048*warm)*(.76+.24*luminance),0.,.92);
    return mix(colour,min(colour*.81,pigment+.062*colour),ratio);
}
void fragment() {
    vec2 uv=SCREEN_UV;
    vec3 c=textureLod(image_map,uv,0.).rgb;
    float z=view_depth(uv,INV_PROJECTION_MATRIX);
    if(depth_ink>.001)c=ink_pass(uv,c,INV_PROJECTION_MATRIX,VIEWPORT_SIZE,z);
    if(aperture>.001){
        float coc=clamp(abs(z-focus_distance)/max(subject_height*.29,.001),0.,1.);
        float rad=coc*aperture*.0095;
        if(rad>.00023){
            vec2 ray=vec2(1.,0.);
            mat2 turn=mat2(vec2(-.737369,.675491),vec2(-.675491,-.737369));
            vec2 axis=vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.);
            float amount=1.;
            for(int j=0;j<16;j++){
                ray=turn*ray;
                vec2 p=uv+ray*axis*rad*sqrt((float(j)+.5)/16.);
                float here=view_depth(p,INV_PROJECTION_MATRIX);
                float weight=mix(.16,1.,smoothstep(.0,.035,abs(here-focus_distance)/max(subject_height,.001)));
                c+=textureLod(image_map,p,0.).rgb*weight;
                amount+=weight;
            }
            c/=amount;
        }
    }
    vec2 d=uv*2.-1.;
    float dark=smoothstep(.19,1.99,dot(d,d));
    vec3 graded=c*exp2(ev*(OUTPUT_IS_SRGB ? .454545 : 1.))*(1.-dark*vignette);
    ALBEDO=clamp(graded,vec3(0.),vec3(1.));
}
