"""Gera materiais (.tres), parâmetros de importação e as cenas .tscn a partir de plantas.py e colisoes/*.json.
uso: D:/pmsp_ferramentas/venv/Scripts/python cenas.py   (depois: jogo.py importar)"""
import json, math, pathlib, re, time
from malha import cor
from plantas import PLANTAS, LUZES, QUEDA, NOMES, T

AQUI = pathlib.Path(__file__).resolve().parent
J = AQUI.parents[1] / "jogo/interiores"
(J / "materiais").mkdir(exist_ok=True)


def gravar(p, texto):
    """Só grava se mudou e insiste se outro processo estiver lendo (há Godot de outros agentes aberto)."""
    if p.exists() and p.read_text("utf8") == texto:
        return
    for _ in range(40):
        try:
            return p.write_text(texto, "utf8", newline="\n")
        except PermissionError:
            time.sleep(0.25)
    raise SystemExit(f"não consegui gravar {p}")


# nome: (rugosidade, metálico, textura, normal, período em metros, extras)
MATS = {
    "pintura": (.82, 0, None, None, 1, ""), "brilho": (.38, 0, None, None, 1, ""),
    "metal": (.36, .85, None, None, 1, ""), "inox": (.22, 1, None, None, 1, ""), "espelho": (.02, 1, None, None, 1, ""),
    "tecido": (.95, 0, "tecido", "tecido_n", .25, ""), "madeira": (.5, 0, "madeira", None, 1.0, ""),
    "parede": (.9, 0, "parede", "parede_n", 1.6, "normal_scale = 0.22\n"), "ceramica": (.3, 0, "ceramica", "ceramica_n", .9, ""),
    "azulejo": (.18, 0, "azulejo", "azulejo_n", .6, "normal_scale = 0.6\n"), "granilite": (.34, 0, "granilite", None, 1.0, ""),
    "taco": (.42, 0, "taco", "taco_n", 1.0, ""), "cimento": (.7, 0, "cimento", "cimento_n", 2.4, "normal_scale = 0.5\n"),
    "borracha": (.88, 0, "borracha", "borracha_n", 1.0, ""), "vinilico": (.35, 0, "vinilico", None, 1.8, ""),
    "impresso": (.75, 0, "impresso", None, 0, ""),
    "tela": (.4, 0, "impresso", None, 0, "shading_mode = 0\n"),
    "bandeira_sp": (.9, 0, "/comum/institucional/bandeira_sp", None, 0, ""),
    "logomarca": (.7, 0, "/comum/institucional/logomarca_pmesp", None, 0, "transparency = 2\nalpha_scissor_threshold = 0.5\n"),
    "vidro": (.06, .1, None, None, 1, "transparency = 1\ncull_mode = 2\n"),
}
for nome, (rug, met, tex, nor, per, extra) in MATS.items():
    r = []
    if tex:
        r.append(f'[ext_resource type="Texture2D" path="res:/{tex if tex[0] == "/" else "/interiores/texturas/" + tex}.png" id="t"]')
    if nor:
        r.append(f'[ext_resource type="Texture2D" path="res://interiores/texturas/{nor}.png" id="n"]')
    t = "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n" + "\n".join(r) + "\n\n[resource]\n" + extra
    t += "vertex_color_use_as_albedo = true\nvertex_color_is_srgb = true\n"
    if nome == "vidro":
        t += "albedo_color = Color(0.86, 0.95, 0.96, 0.1)\n"
    if tex:
        t += 'albedo_texture = ExtResource("t")\n'
    if nor:
        t += 'normal_enabled = true\nnormal_texture = ExtResource("n")\n'
    t += f"roughness = {rug}\nmetallic = {met}\n"
    if per:
        t += f"uv1_scale = Vector3({1 / per:.4f}, {1 / per:.4f}, 1)\n"
    gravar(J / "materiais" / f"{nome}.tres", t)
for nome in ("luz", "janela"):
    s = f'[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://interiores/materiais/{nome}.gdshader" id="s"]\n'
    if nome == "janela":
        s += "".join(f'[ext_resource type="Texture2D" path="res://interiores/texturas/rua_{d}.png" id="{d}"]\n' for d in ("dia", "noite"))
    s += '\n[resource]\nshader = ExtResource("s")\n'
    if nome == "janela":
        s += 'shader_parameter/dia = ExtResource("dia")\nshader_parameter/noite = ExtResource("noite")\nshader_parameter/claridade = 1.0\n'
    gravar(J / "materiais" / f"{nome}.tres", s)
gravar(J / "materiais/luz.gdshader", """shader_type spatial;
render_mode unshaded;
// Superfície acesa; `energia` é por instância para cada sala ter o próprio interruptor.
instance uniform float energia = 1.0;

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(0.35, 1.7, energia);
}
""")
gravar(J / "materiais/janela.gdshader", """shader_type spatial;
render_mode unshaded;
// Vista falsa da rua: mistura dia e noite; interior.gd ajusta `claridade` pelo Relogio.
uniform sampler2D dia : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noite : source_color, filter_linear_mipmap, repeat_enable;
uniform float claridade : hint_range(0.0, 1.0) = 1.0;
uniform vec3 tom : source_color = vec3(1.0);

void fragment() {
	ALBEDO = mix(texture(noite, UV).rgb * 0.8, texture(dia, UV).rgb * tom * 1.15, claridade);
}
""")


def importar_textura(p):
    n = p.stem.endswith("_n")
    alvo = p.with_name(p.name + ".import")
    antes = alvo.read_text("utf8") if alvo.exists() else ""
    if "compress/mode=2" in antes and "mipmaps/generate=true" in antes:
        return
    gravar(alvo, f"""[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://interiores/texturas/{p.name}"

[params]

compress/mode=2
compress/high_quality={"true" if p.stem == "impresso" else "false"}
compress/lossy_quality=0.7
compress/normal_map={1 if n else 0}
mipmaps/generate=true
detect_3d/compress_to=0
""")


for p in (J / "texturas").glob("*.png"):
    importar_textura(p)

TODOS = list(MATS) + ["luz", "janela"]
SUB = "{\n\"materials\": {\n" + ",\n".join(
    f'"{m}": {{\n"use_external/enabled": true,\n"use_external/path": "res://interiores/materiais/{m}.tres"\n}}' for m in TODOS) + "\n}\n}"


def importar_modelo(id):
    alvo = J / "modelos" / f"{id}.glb.import"
    atual = alvo.read_text("utf8") if alvo.exists() else ""
    # Já importado com todos os materiais: não mexe (sem a linha path= a cena só abre depois de reimportar).
    if "\npath=" in atual and all(f'"use_external/path": "{m}"' in atual for m in re.findall(r'"use_external/path": "([^"]+)"', SUB)):
        return
    uid = re.search(r'uid="[^"]+"', atual)
    gravar(alvo, f"""[remap]

importer="scene"
importer_version=1
type="PackedScene"
{uid.group(0) if uid else ""}

[deps]

source_file="res://interiores/modelos/{id}.glb"

[params]

nodes/root_type=""
nodes/root_name="Modelo"
meshes/ensure_tangents=true
meshes/generate_lods=false
meshes/create_shadow_meshes=true
meshes/light_baking=0
animation/import=false
_subresources={SUB}
gltf/naming_version=2
gltf/embedded_image_handling=1
""")


def f(x):
    return f"{x:.4f}".rstrip("0").rstrip(".") if abs(x) > 1e-5 else "0"


def trans(x, y, z, ry=0.0, rx=0.0):
    a, b = math.radians(ry), math.radians(rx)
    c, s, d, e = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
    m = (c, s * e, s * d, 0, d, -e, -s, c * e, c * d, x, y, z)
    return "Transform3D(" + ", ".join(f(v) for v in m) + ")"


def rgb(h):
    return "Color(" + ", ".join(f(v) for v in cor(h)) + ", 1)"


def cena(id):
    p = PLANTAS[id]
    sub, nos, formas = [], [], {}

    def no(nome, tipo, pai, **k):
        nos.append(f'[node name="{nome}" type="{tipo}" parent="{pai}"]\n' + "".join(f"{a} = {v}\n" for a, v in k.items()))
    salas = list(p["salas"])
    camada = {s: 11 + i for i, s in enumerate(salas)}
    alt = p["altura"]
    nos.append('[node name="Modelo" parent="." instance=ExtResource("modelo")]\n')
    no("Colisao", "StaticBody3D", ".", collision_mask=0)
    dados = json.loads((AQUI / "colisoes" / f"{id}.json").read_text("utf8"))
    for i, (c, t, g) in enumerate(dados["colisoes"]):
        k = tuple(round(v, 3) for v in t)
        if k not in formas:
            formas[k] = f"f{len(formas)}"
            sub.append(f'[sub_resource type="BoxShape3D" id="{formas[k]}"]\nsize = Vector3({f(k[0])}, {f(k[1])}, {f(k[2])})\n')
        no(f"C{i}", "CollisionShape3D", "Colisao", transform=trans(*c, g), shape=f'SubResource("{formas[k]}")')
    x, z = p["entrada"]
    no("Entrada", "Marker3D", ".", transform=trans(x, 0, z))
    no("Pontos", "Node3D", ".")
    for n, (x, z, g) in p["pontos"].items():
        no(n, "Marker3D", "Pontos", transform=trans(x, 0, z, g))
    for n, v in {**p.get("extras", {}), **p.get("usos", {})}.items():
        x, y, z, g = v if len(v) == 4 else (v[0], 0, v[1], v[2])
        no(n, "Marker3D", "Pontos", transform=trans(x, y, z, g))
    no("Marcas", "Node3D", ".")
    for n, x, y, z, g in dados["marcas"]:
        no(n, "Marker3D", "Marcas", transform=trans(x, y, z, g))
    x, z = p["porta"]
    no("Porta", "Area3D", ".", transform=trans(x, 1.1, z - 0.15), script='ExtResource("interativo")', texto=f'"{NOMES[id]}"', raio="0.75")
    no("Luzes", "Node3D", ".")
    for i, (s, modelo, x, z, c, en, al, so, g) in enumerate(LUZES[id]):
        no(f"Lampada{i}", "OmniLight3D", "Luzes", transform=trans(x, alt - QUEDA[modelo] - .16, z), light_color=rgb(c), light_energy=f(en),
           light_specular="0.4", light_cull_mask=1 | 1 << (camada[s] - 1), shadow_enabled="true" if so else "false", shadow_bias="0.07", shadow_normal_bias="2.5",
           shadow_blur="1.6", omni_range=f(al), omni_attenuation="0.9", omni_shadow_mode="0", **{"metadata/sala": f'"{s}"'})
    k = 0
    for v in p["vaos"]:
        if v[6] not in ("janela", "vitrine", "vitrine_porta"):
            continue
        for s, d in p["salas"].items():
            x0, z0, x1, z1 = d["r"]
            for fixo, ori, a0, a1, ry in ((z0, "h", x0, x1, 180), (z1, "h", x0, x1, 0), (x0, "v", z0, z1, -90), (x1, "v", z0, z1, 90)):
                if ori != v[0] or abs(fixo - v[1]) > .02 or not a0 < v[2] < a1:
                    continue
                px, pz = (v[2], fixo) if ori == "h" else (fixo, v[2])
                area = v[3] * (v[5] - v[4])
                no(f"Janela{k}", "SpotLight3D", "Luzes", transform=trans(px, (v[4] + v[5]) / 2 + .1, pz, ry, -24), light_color=rgb("#DCE9F5"),
                   light_energy=f(min(5.0, 1.6 + area * .7)), light_specular="0.2", light_cull_mask=1 | 1 << (camada[s] - 1),
                   spot_range="7.5", spot_attenuation="0.8", spot_angle="68", spot_angle_attenuation="0.6")
                k += 1
    no("Reflexos", "Node3D", ".")
    for s, d in p["salas"].items():
        x0, z0, x1, z1 = d["r"]
        no(f"Reflexo_{s}", "ReflectionProbe", "Reflexos", transform=trans((x0 + x1) / 2, alt / 2, (z0 + z1) / 2),
           size=f"Vector3({f(x1 - x0 + .1)}, {f(alt + .1)}, {f(z1 - z0 + .1)})", box_projection="true", interior="true",
           ambient_mode="2", ambient_color_energy="0.3", blend_distance="0.05", max_distance="18", cull_mask=1 | 1 << (camada[s] - 1))
    cab = f'''[gd_scene format=3]

[ext_resource type="Script" path="res://interiores/interior.gd" id="script"]
[ext_resource type="Script" path="res://comum/componentes/interativo.gd" id="interativo"]
[ext_resource type="PackedScene" path="res://interiores/modelos/{id}.glb" id="modelo"]

'''
    raiz = f'[node name="Interior" type="Node3D"]\nscript = ExtResource("script")\nid = "{id}"\ncamadas = ' + json.dumps(camada) + "\n"
    gravar(J / f"{id}.tscn", cab + "\n".join(sub) + "\n" + raiz + "\n" + "\n".join(nos))
    importar_modelo(id)


for id in PLANTAS:
    cena(id)
print("cenas prontas")
