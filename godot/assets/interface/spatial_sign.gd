extends RefCounted
## The same inks as the guide, adapted to solid, opaque materials in the halls.
const PANEL:="0e1727"
const GOLD:="efc989"
const LIGHT:="f7eee2"
const QUIET:="b1bed1"
const INK:="162235"
const FACE:=64
const FONT:=preload("res://assets/fonts/IslaSansV12.otf")
static func set_face(node:Label3D, value:String, metres:float, color:String, width:=0., visible_for:=0.)->void:
	node.text=value
	node.font=FONT
	node.font_size=FACE
	var step:=metres/float(FACE)
	if width>0.:
		var line_width:=0.
		for line:String in value.split("\n"):
			line_width=maxf(line_width,FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,FACE).x)
		step=minf(step,width/maxf(1.,line_width))
	node.pixel_size=step
	node.modulate=Color(color)
	node.shaded=false
	node.outline_size=0
	node.double_sided=false
	node.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=visible_for if visible_for>0. else clampf(metres*150.,8.,44.)
	if width>0.:
		node.name="GuideMark"
		node.set_meta("guide_readable_width",width)
		node.set_meta("guide_readable_face_m",step*FACE)
