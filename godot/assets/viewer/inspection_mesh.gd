extends RefCounted
## Freeze a small authored MultiMesh into its own standalone GPU surfaces. The
## large or custom-shader path keeps its exact source instead of whitening it.
const MAX_VERTICES:=96000
static func bake(mm:MultiMesh, override:Material) -> ArrayMesh:
    if mm==null or mm.mesh==null or mm.transform_format!=MultiMesh.TRANSFORM_3D or mm.use_custom_data:return null
    var count:=mm.instance_count if mm.visible_instance_count<0 else mm.visible_instance_count
    if count<=0:return null
    var input:=mm.mesh
    var total:=0
    var arrays:Array[Array]=[]
    for slot in input.get_surface_count():
        var material:=override if override else input.surface_get_material(slot)
        if material!=null and not material is BaseMaterial3D:return null
        if input is ArrayMesh and (input as ArrayMesh).surface_get_primitive_type(slot)!=Mesh.PRIMITIVE_TRIANGLES:return null
        var x:=input.surface_get_arrays(slot)
        if x.size()!=Mesh.ARRAY_MAX or x[Mesh.ARRAY_VERTEX]==null or x[Mesh.ARRAY_VERTEX].is_empty():return null
        for attribute in [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
            if x[attribute]!=null and not x[attribute].is_empty():return null
        var f: Variant=x[Mesh.ARRAY_INDEX]
        if ((f.size() if f!=null and not f.is_empty() else x[Mesh.ARRAY_VERTEX].size())%3)!=0:return null
        total+=x[Mesh.ARRAY_VERTEX].size()*count
        if total>MAX_VERTICES:return null
        arrays.append(x)
    if arrays.is_empty():return null
    var frames:Array[Transform3D]=[]
    var normal_frames:Array[Basis]=[]
    var tints:=PackedColorArray()
    var authoritative:Variant=mm.get_meta("_lens_xforms",[])
    var authored_ink:Variant=mm.get_meta("_lens_colors",[])
    for i in count:
        var t:Transform3D=authoritative[i] if i<authoritative.size() else mm.get_instance_transform(i)
        if not t.is_finite() or absf(t.basis.determinant())<.0000001:return null
        frames.append(t)
        normal_frames.append(t.basis.inverse().transposed())
        if mm.use_colors:tints.append(authored_ink[i] if i<authored_ink.size() else mm.get_instance_color(i))
    var output:=ArrayMesh.new()
    for id in arrays.size():
        var a:=arrays[id]
        var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
        var has_n:bool=a[Mesh.ARRAY_NORMAL]!=null and not a[Mesh.ARRAY_NORMAL].is_empty()
        var has_t:bool=a[Mesh.ARRAY_TANGENT]!=null and not a[Mesh.ARRAY_TANGENT].is_empty()
        var has_c:bool=a[Mesh.ARRAY_COLOR]!=null and not a[Mesh.ARRAY_COLOR].is_empty()
        var has_uv:bool=a[Mesh.ARRAY_TEX_UV]!=null and not a[Mesh.ARRAY_TEX_UV].is_empty()
        var has_uv2:bool=a[Mesh.ARRAY_TEX_UV2]!=null and not a[Mesh.ARRAY_TEX_UV2].is_empty()
        var has_i:bool=a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty()
        var mat:=override if override else input.surface_get_material(id)
        var blend_tint:=mm.use_colors and (mat==null or (mat as BaseMaterial3D).vertex_color_use_as_albedo)
        var positions:=PackedVector3Array()
        var normals:=PackedVector3Array()
        var tan:=PackedFloat32Array()
        var rgb:=PackedColorArray()
        var uv:=PackedVector2Array()
        var uv2:=PackedVector2Array()
        var faces:=PackedInt32Array()
        for i in count:
            var xform:=frames[i]
            var nform:=normal_frames[i]
            var inverted:=xform.basis.determinant()<0.
            var start:=positions.size()
            for j in verts.size():
                positions.append(xform*verts[j])
                if has_n:normals.append((nform*a[Mesh.ARRAY_NORMAL][j]).normalized())
                if has_t:
                    var k:=j*4
                    var v:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
                    var tang:Vector3=(xform.basis*Vector3(v[k],v[k+1],v[k+2])).normalized()
                    tan.append_array(PackedFloat32Array([tang.x,tang.y,tang.z,v[k+3]*(-1. if inverted else 1.)]))
                if has_c or blend_tint:
                    var paint:Color=a[Mesh.ARRAY_COLOR][j] if has_c else Color.WHITE
                    rgb.append(paint*tints[i] if blend_tint else paint)
            if has_uv:uv.append_array(a[Mesh.ARRAY_TEX_UV])
            if has_uv2:uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
            var source_index:PackedInt32Array=a[Mesh.ARRAY_INDEX] if has_i else PackedInt32Array()
            var length:=source_index.size() if has_i else verts.size()
            for j in range(0,length,3):
                var i0:=source_index[j] if has_i else j
                var i1:=source_index[j+1] if has_i else j+1
                var i2:=source_index[j+2] if has_i else j+2
                faces.append(start+i0)
                faces.append(start+(i2 if inverted else i1))
                faces.append(start+(i1 if inverted else i2))
        var out:=[]
        out.resize(Mesh.ARRAY_MAX)
        out[Mesh.ARRAY_VERTEX]=positions
        out[Mesh.ARRAY_INDEX]=faces
        if has_n:out[Mesh.ARRAY_NORMAL]=normals
        if has_t:out[Mesh.ARRAY_TANGENT]=tan
        if has_c or blend_tint:out[Mesh.ARRAY_COLOR]=rgb
        if has_uv:out[Mesh.ARRAY_TEX_UV]=uv
        if has_uv2:out[Mesh.ARRAY_TEX_UV2]=uv2
        output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
        output.surface_set_material(id,input.surface_get_material(id))
    return output
