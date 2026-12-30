import bpy, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='D:/pmsp/jogo/jogador/modelos/policial.glb')
for o in bpy.data.objects:
    print(o.type,o.name,o.parent and o.parent.name,tuple(round(x,3) for x in o.location),tuple(round(x,2) for x in o.rotation_euler),tuple(o.scale))
    if o.type=='MESH':
        me=o.data
        print('  verts',len(me.vertices),'tris',sum(len(p.vertices)-2 for p in me.polygons))
        from mathutils import Vector
        for i,m in enumerate(me.materials):
            vs={v for p in me.polygons if p.material_index==i for v in p.vertices}
            if not vs: print('  ',m.name,'vazio');continue
            c=[me.vertices[v].co for v in vs]
            bs=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
            print('  ',i,m.name,sum(1 for p in me.polygons if p.material_index==i),'x[%.2f %.2f] y[%.2f %.2f] z[%.2f %.2f]'%(min(a.x for a in c),max(a.x for a in c),min(a.y for a in c),max(a.y for a in c),min(a.z for a in c),max(a.z for a in c)),[round(x,3) for x in bs.inputs['Base Color'].default_value] if bs else '')
    if o.type=='ARMATURE':
        for b in o.data.bones:
            print('  B',b.name,b.parent and b.parent.name,'h',[round(x,3) for x in b.head_local],'t',[round(x,3) for x in b.tail_local],'x',[round(x,2) for x in b.x_axis],'y',[round(x,2) for x in b.y_axis],'z',[round(x,2) for x in b.z_axis])
for a in bpy.data.actions:
    print('ACAO',a.name,a.frame_range[:],len(a.layers))
    for l in a.layers:
        for s in l.strips:
            for cb in s.channelbags:
                print(len(cb.fcurves),sorted({f.data_path for f in cb.fcurves}))
print(bpy.context.scene.render.fps)
