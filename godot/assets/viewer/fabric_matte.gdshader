shader_type spatial;
render_mode cull_disabled, unshaded;

// Linear vertex pigments were painted for this particular family of static
// exhibits. Work in display colours deliberately; no PBR specular on cloth,
// no point-light nose shadows or highlights added to the drawn irises.
uniform int region = 0; // cloth, face/skin, eye/ink detail, hair
uniform bool studio = false;
uniform bool white_garment = false;
uniform int museum_light = 2;
uniform vec3 key_direction = vec3(-.44,.52,-.85);
uniform vec3 fill_direction = vec3(.58,.21,-.58);
uniform vec3 edge_direction = vec3(.42,.51,.89);
uniform float strength : hint_range(.35,1.8) = 1.;
uniform float warmth : hint_range(-1.,1.) = 0.;
uniform float fill_strength = .30;
uniform float edge_strength = .78;
uniform float ink_weight : hint_range(0.,1.75) = 1.;
uniform float tone_weight : hint_range(0.,1.65) = 1.;
uniform float gloss_weight : hint_range(0.,1.8) = 1.;

vec3 to_srgb(vec3 rgb) {
    return mix(1.055*pow(max(rgb,vec3(0.)),vec3(.41666667))-.055,
               12.92*rgb,lessThanEqual(rgb,vec3(.0031308)));
}
vec3 output_colour(vec3 rgb) {
    if(OUTPUT_IS_SRGB){ return rgb; }
    return mix(pow((rgb+vec3(.055))/1.055,vec3(2.4)),
               rgb/12.92,lessThanEqual(rgb,vec3(.04045)));
}

// Local-space fibres: stay on the same prop under world/photostudio motion,
// switch off with a pixel footprint below one thread. No normal-map sparkle.
uniform int fabric_family = 1;
varying vec3 textile_pos;
void vertex() {
    textile_pos=VERTEX;
}
float fibre_level(vec2 p, float frequency, float bias) {
    vec2 q=p*vec2(frequency,frequency*bias);
    float pix=max(length(dFdx(q)),length(dFdy(q)));
    float visible=1.-smoothstep(.255,.738,pix);
    return (sin(q.x*6.2831853)*sin((q.y+q.x*.16)*6.2831853)) * visible;
}
vec3 textile_grade(vec3 shade,vec3 paint,float ndl,float rise,float contour_value,
                   float ivory,float temp,vec3 n,vec3 key,vec3 eye){
    vec3 xyz=textile_pos;
    float dry=fibre_level(xyz.xy,757.,.832)*.49+fibre_level(xyz.zy,733.,.882)*.34
                +fibre_level(xyz.xz,734.,.898)*.17;
    float lift=smoothstep(.115,.786,ndl);
    float nap=smoothstep(.090,.633,1.-contour_value);
    float cloth_grain=.53*sin(xyz.x*63.+xyz.y*31.+xyz.z*44.)
                +.28*sin(xyz.x*33.-xyz.y*61.+xyz.z*37.);
    vec3 c=shade;
    if (fabric_family == 1) {
        // Poplin: brighten the broad cleaned white, not the geometric ridges.
        c=mix(c,paint*(.901+.081*lift),.21+.10*ivory);
        c+=vec3(.004,.002,-.003)*ivory*rise;
        c*=1.+.0072*dry+.0064*cloth_grain;
    } else if (fabric_family == 2) {
        // Linen stays dry, with fine irregular crossing yarn only in close shots.
        c=mix(c,paint*(.857+.138*lift),.29);
        c*=1.+.0121*dry+.010*cloth_grain*(.35+.65*lift);
        c+=vec3(.006,.002,-.004)*lift;
    } else if (fabric_family == 3) {
        // Wool gradually falls into diffuse dark folds and a small broad fuzz.
        c=mix(c,paint*(.842+.142*lift)+.017*paint*nap,.32);
        c*=1.+.0155*dry+.012*cloth_grain;
    } else if (fabric_family == 4) {
        // Knit outer layer: let the *existing* ribs and cuffs carry most shape.
        float slip=fibre_level(xyz.xy,314.,.46)*.52+fibre_level(xyz.zy,310.,.47)*.48;
        c=mix(c,paint*(.860+.123*lift)+.013*paint*nap,.30);
        c*=1.+.016*slip+.008*dry+.012*cloth_grain;
    } else if (fabric_family == 5) {
        // Velvet broad subdued nap, with a lifted loss of chroma at the grazing fold.
        c=mix(c,paint*(.792+.158*lift)+.017*vec3(.48,.51,.66)*nap,.39);
        c*=1.+.010*dry+.009*cloth_grain;
    } else if (fabric_family == 6) {
        // Satin bias cut catches a slight long shoulder, not point reflections.
        float broad=smoothstep(.06,.88,dot(normalize(reflect(-key,n)),normalize(eye)));
        c=mix(c,paint*(.850+.129*lift)+.025*broad*mix(vec3(.67,.72,.75),paint,.54),.44);
        c*=1.+.007*dry;
    } else if (fabric_family == 7) {
        // Weather twill: seam cuts read distinctly, no reflective vinyl coating.
        c=mix(c,paint*(.849+.117*smoothstep(-.10,.58,ndl))+.014*paint*rise,.35);
        c*=1.+.009*dry+.007*cloth_grain;
    }
    return c;
}

void fragment() {
    vec3 paint = to_srgb(clamp(COLOR.rgb,vec3(0.),vec3(1.)));
    vec3 vn=normalize(NORMAL);
    if(dot(vn,VIEW)<0.) vn=-vn;
    vec3 n=mat3(INV_VIEW_MATRIX)*vn;
    float facing=clamp(dot(vn,VIEW),0.,1.);
    vec3 key=normalize(key_direction);
    vec3 edge=normalize(edge_direction);
    vec3 fill=normalize(fill_direction);
    float temp=warmth;
    float intensity=strength;
    float fill_power=fill_strength;
    float kick=edge_strength;
    // A graphic front fill keeps the museum face readable, while the rim
    // agrees with the sun vector in the sea and sky shaders.
    if(!studio) {
        edge=normalize(museum_light==0 ? vec3(-.42,.16,.91) :
               (museum_light==1 ? vec3(.40,.60,.69) :
               (museum_light==2 ? vec3(.48,.108,.871) : vec3(.86,.32,.41))));
        // key_direction follows the room's front fill or its manual offset.
        temp=museum_light==0 ? .19 : (museum_light==1 ? -.06 : (museum_light==2 ? .66 : -.81));
        intensity=museum_light==3 ? .86 : 1.;
        kick=museum_light==2 ? 1.05 : .74;
    }
    float incidence=dot(n,key);
    float band=1.-smoothstep(.045,.155,incidence);
    float soft=1.-smoothstep(.46,.59,incidence);
    float wrap=clamp(fill_power*(.34+.66*max(dot(n,fill),0.)),0.,1.);
    float dark=(.78*band+.22*soft)*(1.-.65*wrap)*tone_weight;
    float facing_rate=clamp(fwidth(facing),0.,.45);
    float contour=1.-smoothstep(.008,clamp(.038+.95*facing_rate,.038,.19),facing);
    float rim=(1.-smoothstep(.04,.53,facing))*smoothstep(-.15,.65,dot(n,edge))*kick;
    vec3 key_tint=vec3(.053,.009,-.056)*temp;
    vec3 edge_tint=mix(vec3(.64,.87,1.),vec3(1.,.79,.47),.5+.5*temp);
    vec3 ink=vec3(.17,.13,.23);
    vec3 c=paint;
    float pen=0.;
    if(region==1) {
        // The facial value range is intentionally narrow and shadow-free
        // over the centre. Draw a fine jaw rather than a photoreal terminator.
        c*=1.-vec3(.008,.029,.036)*dark*smoothstep(.09,.74,1.-facing);
        c+=key_tint*.22 + .016*edge_tint*rim;
        c*=1.+(intensity-1.)*.08;
        pen=contour*.48;
        ink=vec3(.43,.23,.27);
    } else if(region==2) {
        // Iris, eyelash, eyebrow, lips: never shade a drawn highlight twice.
        c=paint;
    } else if(region==3) {
        float pale=smoothstep(.43,.83,max(paint.r,max(paint.g,paint.b)));
        // The tapered glints travel with the individual sculpted locks:
        // their painted peaks are the mask. A local reflection of the key
        // modulates those peaks but never draws a stripe across the crown.
        vec3 eye=mat3(INV_VIEW_MATRIX)*VIEW;
        float bright=smoothstep(.905,.961,min(paint.r,min(paint.g,paint.b)));
        float flash=smoothstep(-.38,.86,dot(reflect(-key,n),eye));
        float glint=clamp(.13+.87*gloss_weight*mix(.52,1.,flash),0.,1.);
        c=mix(c,vec3(.883,.893,.939),bright*(1.-glint)*pale);
        c*=1.-vec3(.123,.113,.079)*dark*pale;
        c+=key_tint*(.27+.18*max(incidence,0.))*pale;
        c+=pale*(1.-c)*.063*smoothstep(.54,.75,incidence)*gloss_weight;
        c+=pale*rim*edge_tint*.066*gloss_weight;
        c*=1.+(intensity-1.)*.115;
        c=mix(c,min(c,vec3(.966,.970,.989)),pale*.82);
        pen=contour*.58;
        ink=vec3(.235,.204,.335);
    } else {
        // Matte uniform. Limit changes in the ivory channels especially;
        // preserve navy piping and the painted sleeve and short seams.
        float ivory=smoothstep(.65,.92,min(paint.r,min(paint.g,paint.b)));
        // Project the pearl paint onto two broad values without
        // erasing the woven seams or orange binding. Highly polished
        // angular highlights are reserved for glass, not this weave.
        float value = dot(paint,vec3(.22,.69,.09));
        float fold = smoothstep(.848,.918,value);
        vec3 weave = vec3(.794,.814,.848)+vec3(.095,.087,.072)*fold;
        c=mix(c,weave+.23*(paint-vec3(value)),.80*ivory);
        vec3 shadow=mix(vec3(.190,.164,.117),vec3(.169,.144,.110),ivory);
        c*=1.-shadow*dark;
        c*=1.+(intensity-1.)*(.23-.12*ivory);
        c+=key_tint*.38*paint;
        c+=rim*edge_tint*(.038-.032*ivory);
        c=mix(c,min(c,vec3(.943,.951,.960)),ivory);
        vec3 eye_world=mat3(INV_VIEW_MATRIX)*VIEW;
        c=textile_grade(c,paint,incidence,clamp(rim,0.,1.),facing,ivory,temp,n,key,eye_world);
        pen=mix(.35,.42,smoothstep(.3,.70,ivory))*contour;
    }
    // A museum portrait belongs to its room. Keep red irises and the
    // graphic linework in the original paint; grade reflective ivory
    // and silver a little more strongly than skin. Separate skylight
    // from the grazing sun so the evening side-light stays directional.
    if (!studio && region == 2 && museum_light == 3) {
        // Neutral whites reflect moonlight too. Keep the jewel reds
        // and the fine lid edge independent of the ambient shift.
        float silver = smoothstep(.58,.91,min(c.r,min(c.g,c.b)));
        c *= mix(vec3(1.),vec3(.893,.922,.974),silver);
    }
    if (!studio && region != 2) {
        float glaze = smoothstep(.10,.85,max(paint.r,max(paint.g,paint.b)));
        float past_skin = region==1 ? .139 : 1.;
        float glow = smoothstep(-.49,.60,dot(n,edge));
        float reach = clamp(.14+.72*glow+.37*rim,0.,1.);
        if (museum_light==2) {
            vec3 dusk = mix(vec3(.933,.846,.933),vec3(1.128,.946,.734),reach);
            if (region==3) {
                // Keep the local silver of the fringe and roots even
                // where the oblique sunset tints the neighbouring locks.
                float pearl = smoothstep(.62,.95,min(c.r,min(c.g,c.b)));
                float neutral = mix(.18,.31,pearl)*(1.-.72*rim);
                float value = dot(dusk,vec3(.22,.69,.09));
                dusk = mix(dusk,vec3(value+.049*pearl),neutral);
            }
            vec3 soft_sun = vec3(.989,.969,.975)+vec3(.008,.001,-.007)*reach;
            c *= mix(soft_sun,dusk,past_skin);
            c += glaze*past_skin*rim*vec3(.055,.078,.027);
        } else if (museum_light==3) {
            vec3 moon = mix(vec3(.746,.794,.891),vec3(.910,.990,1.096),reach);
            vec3 soft_moon = vec3(.925,.949,.991);
            c *= mix(soft_moon,moon,past_skin);
            c += glaze*past_skin*rim*vec3(.044,.064,.088);
        } else if (museum_light==0) {
            vec3 mist = mix(vec3(.903,.929,.996),vec3(1.004,.969,.912),reach);
            c *= mix(vec3(1.),mist,past_skin);
        }
        // A soft shoulder retains the pale lock highlights and the weave
        // in the cuffs rather than clipping either to the sky's white.
        vec3 over = max(c-vec3(.938),vec3(0.));
        c = min(c,vec3(.938))+over/(vec3(1.)+over*14.);
    }
    // Keep ivory readable in the evening without whitening navy, sage, or skin.
    // Lit folds are left alone; the room still gives the shadow its hue.
    if (!studio && white_garment && region == 0 && museum_light >= 2) {
        float low_pigment = min(paint.r, min(paint.g, paint.b));
        float chroma = max(paint.r, max(paint.g, paint.b)) - low_pigment;
        float neutral = smoothstep(.64,.86,low_pigment) * (1.-smoothstep(.09,.20,chroma));
        float shadow_fill = (museum_light == 3 ? .37 : .36) + .065*dark;
        c = mix(c, max(c,vec3(.938,.947,.962)), clamp(neutral*shadow_fill,0.,.45));
    }
    // Weak neutral bounce for low-key portrait presets. Work on neutral dyed
    // white cloth only, after its existing tint, weave and stylized folds.
    // The live exhibit, regular softbox, outlines and highlight peaks stay put.
    if (studio && white_garment && region == 0) {
        float low_pigment = min(paint.r, min(paint.g, paint.b));
        float chroma = max(paint.r, max(paint.g, paint.b)) - low_pigment;
        float white_cloth = smoothstep(.705,.885,low_pigment) *
                            (1.-smoothstep(.075,.155,chroma));
        float low_key = 1.-smoothstep(.80,1.0,intensity);
        float cold = smoothstep(.24,.76,-temp);
        float assist = max(low_key,cold*.88);
        float y = dot(c,vec3(.22,.69,.09));
        float shadow_space = 1.-smoothstep(.808,.925,y);
        float boost = .057*shadow_space*white_cloth*assist;
        c *= 1. + min(boost,max(0.,.965-max(c.r,max(c.g,c.b)))) / max(y,.03);
    }
    c=mix(c,min(c*.79,ink+.11*paint),clamp(ink_weight*pen,0.,.86));
    ALBEDO=output_colour(clamp(c,vec3(0.),vec3(1.)));
}
