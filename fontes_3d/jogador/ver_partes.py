"""Mostra o modelo sem colete/cinto para saber o que existe por baixo; lista as ilhas de malha por material."""
import bpy, bmesh
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='D:/pmsp/jogo/jogador/modelos/policial.glb', bone_heuristic='BLENDER')
arm=bpy.data.objects['PolicialPM'];sc=bpy.context.scene;arm.data.pose_position='REST'
bpy.data.objects.remove(bpy.data.objects['Icosphere'])
o=bpy.data.objects['Corpo'];me=o.data
bm=bmesh.new();bm.from_mesh(me);bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5);bm.faces.ensure_lookup_table()
vis=set();n=[m.name for m in me.materials]
for f in bm.faces:
    if f in vis: continue
    p=[f];vis.add(f);il=[]
    while p:
        g=p.pop();il.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h not in vis: vis.add(h);p.append(h)
    c=[v.co for g in il for v in g.verts];mats={}
    for g in il: mats[n[g.material_index]]=mats.get(n[g.material_index],0)+1
    ab=sum(1 for g in il for e in g.edges if e.is_boundary)
    if len(il)>150: print(len(il),mats,'x[%.2f %.2f] y[%.2f %.2f] z[%.2f %.2f]'%tuple(k(getattr(a,x) for a in c) for x in 'xyz' for k in(min,max)),'borda',ab)
sc.render.engine='BLENDER_WORKBENCH';sc.display.shading.color_type='MATERIAL';sc.display.shading.show_cavity=True
for m in bpy.data.materials:
    bs=next((x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED'),None)
    if bs: c=bs.inputs['Base Color'].default_value; m.diffuse_color=(c[0]**.6,c[1]**.6,c[2]**.6,1)
sc.world=bpy.data.worlds.new('w');sc.display.shading.background_type='VIEWPORT';sc.display.shading.background_color=(.5,.55,.6)
c=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',c);sc.collection.objects.link(co);sc.camera=co;c.clip_start=.01
sc.render.resolution_x=480;sc.render.resolution_y=640
def foto(nome,p,t,lens=70):
    c.lens=lens;co.location=p;co.rotation_euler=(Vector(t)-Vector(p)).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath='D:/pmsp/capturas/jogador/'+nome;bpy.ops.render.render(write_still=True)
fora={n.index(x) for x in('Colete','Webbing','Polimero','TxFrente','TxCostas','TxNome','BandeiraSP','LogoPMESP','Couro')}
bm=bmesh.new();bm.from_mesh(me)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index in fora],context='FACES');bm.to_mesh(me)
foto('p1.png',(.8,-4.5,1.2),(0,0,1.0),60);foto('p2.png',(-1,4.5,1.2),(0,0,1.0),60);foto('p3.png',(.5,-1.6,1.9),(0,0,1.5),60)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index in{n.index('Camisa'),n.index('Calca')}],context='FACES');bm.to_mesh(me)
foto('p4.png',(.8,-4.5,1.2),(0,0,1.0),60)
