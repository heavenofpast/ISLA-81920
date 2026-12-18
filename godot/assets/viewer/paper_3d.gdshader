shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled, shadows_disabled;

// A quiet, unanimated cyclorama. The alpha backdrop is not part of the export.
uniform int finish = 1;
uniform float frame_aspect = 1.7778;

float h21(vec2 q){
    vec3 p = fract(vec3(q.xyx) * vec3(.1031,.1030,.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
float stars(vec2 p, float density, float threshold){
    vec2 cell = floor(p*density);
    vec2 offset = vec2(h21(cell+4.5),h21(cell+107.11))*.68+.16;
    float radius = length(fract(p*density)-offset);
    float size = .022+.075*h21(cell+44.1);
    return step(threshold, h21(cell))*(1.0 - smoothstep(.001, size, radius))*(.3+.7*h21(cell+3.5));
}
void fragment(){
    vec2 frame_uv = SCREEN_UV;
    vec2 p=(frame_uv-.5)*vec2(frame_aspect,1.);
    float falloff = exp(-2.1*dot(p,p));
    float halo = exp(-5.*dot(p-vec2(-.31,-.1),p-vec2(-.31,-.1)));
    vec3 col;
    if(finish==8){
        col=vec3(.305,.325,.358);
    }else if(finish==6){
        // A quiet printed coast, without borrowing show footage or artwork.
        float u=p.x;
        float shore=.59+.008*sin(7.*u);
        col=mix(vec3(.29,.36,.57),vec3(1.,.78,.68),smoothstep(.0,.59,frame_uv.y));
        vec2 sun=p-vec2(-.28,-.095);
        col+=.28*vec3(1.,.74,.40)*exp(-9.*length(sun));
        col=mix(col,vec3(1.,.932,.76),1.-smoothstep(.066,.069,length(sun)));
        float hill=.554+.018*sin(u*11.)+.012*sin(26.*u+1.)+.016*sin(18.*u+.33);
        col=mix(col,vec3(.55,.47,.596),smoothstep(hill-.002,hill+.002,frame_uv.y)*.76);
        vec3 sea=mix(vec3(.67,.59,.65),vec3(.19,.30,.48),smoothstep(shore,1.,frame_uv.y));
        float glitter=pow(max(0.,sin(frame_uv.y*269.+.72*sin(u*23.+frame_uv.y*44.))),7.);
        float path=exp(-12.*abs(sun.x+.024*sin(frame_uv.y*141.)));
        sea+=vec3(.92,.63,.31)*path*(.44+.51*glitter);
        sea+=vec3(.05,.082,.08)*glitter;
        col=mix(col,sea,smoothstep(shore-.002,shore+.002,frame_uv.y));
    }else if(finish==7){
        col=mix(vec3(.061,.088,.19),vec3(.63,.39,.48),smoothstep(.1,.73,frame_uv.y));
        col+=vec3(.26,.22,.21)*stars(p,32.,.85);
        for(int k=0;k<3;k++){
            float layer=float(k);
            float x=p.x*(14.+layer*6.)+layer*9.21;
            float block=floor(x);
            float roof=.74+layer*.069-h21(vec2(block,layer))*.32;
            float across=step(.04,fract(x))*step(fract(x),.973);
            float win=step(.77,h21(vec2(floor(x*4.),floor(frame_uv.y*52.))));
            win*=step(.3,fract(x*4.))*step(.4,fract(frame_uv.y*52.));
            vec3 ink=mix(vec3(.24,.24,.37),vec3(.058,.068,.14),layer*.37);
            ink+=win*vec3(.57,.37,.13)*(.48+.26*layer);
            col=mix(col,ink,across*smoothstep(roof,roof+.003,frame_uv.y));
        }
        col+=vec3(.054,.061,.103)*falloff;
    }else if(finish==2){
        col=mix(vec3(.45,.41,.56),vec3(1.,.77,.66),smoothstep(.12,1.,frame_uv.y));
        col += .20 * halo * vec3(.96,.62,.40) + .085*falloff;
    }else if(finish==3){
        col=mix(vec3(.033,.057,.12),vec3(.105,.185,.29),frame_uv.y)+vec3(.048,.063,.088)*falloff;
        col+=.033*vec3(.5,.56,.71)*exp(-26.*pow(abs(p.y+.35*p.x-.09),2.));
        col+=(stars(p,28.,.83)+stars(p,54.,.925)*.64)*vec3(.78,.91,1.);
    }else if(finish==4){
        col=vec3(1.);
    }else if(finish==5){
        float f=mod(floor(FRAGCOORD.x/15.)+floor(FRAGCOORD.y/15.),2.);
        col=mix(vec3(.095,.12,.16),vec3(.128,.153,.195),f);
    }else{
        col=mix(vec3(.59,.70,.78),vec3(.79,.84,.84),frame_uv.y)+.115*falloff+.048*halo;
    }
    if(finish>0 && finish<4){ col+=(h21(floor(FRAGCOORD.xy))-.5)/255.; }
    ALBEDO=clamp(col,vec3(0.),vec3(1.));
}
