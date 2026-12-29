import bpy,bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=r'D:\pmsp\policial-pm.glb')
o=bpy.data.objects['Corpo'];me=o.data;names=[m.name for m in me.materials]
fi=names.index('BandeiraSP');ci=names.index('Camisa')
# direita: bandeira nova
mt=me.materials[fi];tx=next(n for n in mt.node_tree.nodes if n.type=='TEX_IMAGE')
tx.image=bpy.data.images.load(r'D:\pmsp_ferramentas\tmp\arte\bandeira_sp.png');tx.image.name='bandeira_sp';tx.image.pack()
# esquerda: logomarca
ml=mt.copy();ml.name='LogoPMESP';me.materials.append(ml);li=len(me.materials)-1
t2=next(n for n in ml.node_tree.nodes if n.type=='TEX_IMAGE');t2.image=bpy.data.images.load(r'D:\pmsp_ferramentas\tmp\arte\logomarca_pmesp.png');t2.image.name='logomarca_pmesp';t2.image.pack()
bs=next(n for n in ml.node_tree.nodes if n.type=='BSDF_PRINCIPLED');nt=ml.node_tree
mr=nt.nodes.new('ShaderNodeMath');mr.operation='GREATER_THAN';mr.inputs[1].default_value=.5
nt.links.new(t2.outputs['Alpha'],mr.inputs[0]);nt.links.new(mr.outputs[0],bs.inputs['Alpha'])
bm=bmesh.new();bm.from_mesh(me);uv=bm.loops.layers.uv.active;dl=bm.verts.layers.deform.active
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index==fi and f.calc_center_median().x>0],context='FACES')
bm.verts.ensure_lookup_table();bm.faces.ensure_lookup_table()
sh=[f for f in bm.faces if f.material_index==ci]
tree=BVHTree.FromPolygons([v.co.copy() for v in bm.verts],[[v.index for v in f.verts] for f in sh])
N=12;T=.078;cy,cz=.005,1.372;G=[]
for j in range(N+1):
  r=[]
  for i in range(N+1):
    y=cy+(i/N-.5)*T;z=cz+(j/N-.5)*T
    h,n,k,_=tree.ray_cast(Vector((.6,y,z)),Vector((-1,0,0)))
    assert h,(y,z)
    src=min(sh[k].verts,key=lambda v:(v.co-h).length);w=dict(src[dl].items())
    r.append((h+n*.0025,w))
  G.append(r)
V=[]
for r in G:
  R=[]
  for co,w in r:
    v=bm.verts.new(co)
    for a,b in w.items(): v[dl][a]=b
    R.append(v)
  V.append(R)
for j in range(N):
  for i in range(N):
    f=bm.faces.new((V[j][i],V[j][i+1],V[j+1][i+1],V[j+1][i]));f.material_index=li;f.smooth=True
    for l,(a,b) in zip(f.loops,((i,j),(i+1,j),(i+1,j+1),(i,j+1))): l[uv].uv=(a/N,b/N)
    f.normal_update()
    if f.normal.x<0:f.normal_flip()
bm.to_mesh(me);bm.free()
print('ACOES',[a.name for a in bpy.data.actions])
bpy.ops.wm.save_as_mainfile(filepath=r'D:\pmsp_ferramentas\tmp\modelo\policial.blend')
bpy.ops.export_scene.gltf(filepath=r'D:\pmsp_ferramentas\tmp\modelo\policial.glb',export_animation_mode='ACTIONS',export_yup=True)
# render de conferencia
sc=bpy.context.scene;sc.render.engine='BLENDER_EEVEE';sc.render.resolution_x=640;sc.render.resolution_y=760
w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.45,.5,.56,1)
l=bpy.data.lights.new('s','SUN');l.energy=2.5;lo=bpy.data.objects.new('s',l);lo.rotation_euler=(.8,.2,.5);sc.collection.objects.link(lo)
c=bpy.data.cameras.new('c');c.lens=70;co=bpy.data.objects.new('c',c);sc.collection.objects.link(co);sc.camera=co
for nm,p in(('dir',(-2.6,-1.6,1.45)),('esq',(2.6,-1.6,1.45)),('frente',(.3,-5,1.1))):
  co.location=p;t=Vector((0,0,1.3 if nm!='frente' else .92));co.rotation_euler=(t-co.location).to_track_quat('-Z','Y').to_euler()
  sc.render.filepath=rf'D:\pmsp_ferramentas\tmp\modelo\{nm}.png';bpy.ops.render.render(write_still=True)
