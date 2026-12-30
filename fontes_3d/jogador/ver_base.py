"""Conferência do modelo original: mãos de perto e ciclos de andar/correr."""
import bpy, math
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='D:/pmsp/jogo/jogador/modelos/policial.glb', bone_heuristic='BLENDER')
arm=bpy.data.objects['PolicialPM']; sc=bpy.context.scene
ico=bpy.data.objects.get('Icosphere')
if ico: bpy.data.objects.remove(ico)
for b in arm.data.bones: print(b.name,'x',[round(x,2) for x in b.x_axis],'y',[round(x,2) for x in b.y_axis],'z',[round(x,2) for x in b.z_axis])
def usar(n):
    a=bpy.data.actions[n]; arm.animation_data.action=a; arm.animation_data.action_slot=a.slots[0]
for t in arm.animation_data.nla_tracks: t.mute=True
for n in ('Andar','Correr'):
    usar(n); f0,f1=[int(x) for x in bpy.data.actions[n].frame_range]
    print(n)
    for f in range(f0,f1+1):
        sc.frame_set(f)
        P=arm.pose.bones
        print(f,*(f'{s[0]} tornz y{P[s+"Foot"].head.y:+.2f} z{P[s+"Foot"].head.z:.2f} ponta y{P[s+"Toes"].head.y:+.3f} z{P[s+"Toes"].head.z:.3f} |' for s in('Left','Right')),'quadril %.3f'%P['Hips'].head.z)
sc.render.engine='BLENDER_WORKBENCH';sc.display.shading.color_type='MATERIAL';sc.display.shading.show_cavity=True
for m in bpy.data.materials:
    bs=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
    if bs: c=bs.inputs['Base Color'].default_value; m.diffuse_color=(c[0]**.6,c[1]**.6,c[2]**.6,1)
c=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',c);sc.collection.objects.link(co);sc.camera=co;c.clip_start=.01
sc.render.resolution_x=480;sc.render.resolution_y=480
def foto(nome,p,t,lens=70):
    c.lens=lens;co.location=p;co.rotation_euler=(Vector(t)-Vector(p)).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath='D:/pmsp/capturas/jogador/'+nome;bpy.ops.render.render(write_still=True)
arm.data.pose_position='REST'
foto('mao1.png',(-1.2,-.6,.85),(-.40,0,.85),120)
foto('mao2.png',(-.40,-1,.85),(-.40,0,.85),120)
foto('mao3.png',(.4,-.4,.80),(-.40,0,.85),120)
foto('mao4.png',(-.40,1,.85),(-.40,0,.85),120)
arm.data.pose_position='POSE'
for n in ('Andar','Correr'):
    usar(n);f1=int(bpy.data.actions[n].frame_range[1])
    for i in range(4):
        sc.frame_set(round(i*f1/4));foto(f'{n}{i}.png',(4,-1.2,1),(0,0,.95),55)
