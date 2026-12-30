"""Folha de inspeção: o policial separado por material (frente, costas, partes)."""
import bpy, sys, math
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath="D:/pmsp/jogo/jogador/modelos/policial.glb", bone_heuristic='BLENDER')
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
arm.data.pose_position = 'REST'
obj = next(o for o in bpy.data.objects if o.type == 'MESH' and o.vertex_groups)
print("objs", [(o.name, o.type) for o in bpy.data.objects], "verts", len(obj.data.vertices))
print("bones", [(b.name, [round(x, 3) for x in b.head_local], [round(x, 3) for x in b.tail_local]) for b in arm.data.bones])
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT')
partes = {o.data.materials[0].name if len(o.data.materials) == 1 else o.active_material.name: o for o in bpy.data.objects if o.type == 'MESH' and o.vertex_groups}
for n, o in partes.items():
    # ilhas soltas
    import bmesh
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    vis = set(); ilhas = []
    for v in bm.verts:
        if v in vis: continue
        pilha = [v]; vis.add(v); g = []
        while pilha:
            a = pilha.pop(); g.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in vis: vis.add(b); pilha.append(b)
        c = [sum(x.co[i] for x in g) / len(g) for i in range(3)]
        lo = [min(x.co[i] for x in g) for i in range(3)]; hi = [max(x.co[i] for x in g) for i in range(3)]
        ilhas.append((len(g), [round(x, 2) for x in lo], [round(x, 2) for x in hi]))
    print(n, len(ilhas), sorted(ilhas, reverse=True)[:9])
    bm.free()
sc = bpy.context.scene
sc.render.engine = 'BLENDER_WORKBENCH'
sc.display.shading.light = 'STUDIO'; sc.display.shading.color_type = 'MATERIAL'; sc.display.shading.show_cavity = True
for m in bpy.data.materials:
    b = m.node_tree.nodes.get('Principled BSDF') if m.node_tree else None
    if b: m.diffuse_color = [min(1, x * 1.6 + 0.02) for x in b.inputs['Base Color'].default_value[:3]] + [1]
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'
def foto(nome, visiveis, dir, alvo=(0, 0, 0.92), esc=2.0, res=(900, 1000)):
    for n, o in partes.items(): o.hide_render = n not in visiveis
    d = Vector(dir).normalized(); cam.location = Vector(alvo) + d * 5
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = esc
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = "D:/pmsp/capturas/npcs/base_%s.png" % nome; bpy.ops.render.render(write_still=True)
civil = ["Pele", "Cabelo", "Olho", "Iris", "Pupila", "Labios", "Boca", "Camisa", "Calca"]
foto("civil_frente", civil, (0.35, -1, 0.1)); foto("civil_costas", civil, (-0.35, 1, 0.1))
foto("rosto", civil, (0.4, -1, 0.05), (0, 0, 1.68), 0.42, (900, 900))
foto("pele", ["Pele", "Couro", "Sola"], (0.35, -1, 0.1))
