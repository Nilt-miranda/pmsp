extends RefCounted
## Tabela das armas e montagem do modelo na mão.

## disp_* em radianos; dano no tronco; recarga e cadencia em segundos.
const DADOS := {
	"pistola": {"nome": "Pistola", "capacidade": 16, "dano": 42.0, "cadencia": 0.17, "recarga": 1.8, "recuo": 0.024,
		"disp_mira": 0.009, "disp_solta": 0.055, "som": "tiro_pistola", "som_recarga": "recarga_pistola", "pose": "mirar", "pose_baixa": "arma_baixa"},
	"fuzil": {"nome": "Fuzil", "capacidade": 30, "dano": 66.0, "cadencia": 0.14, "recarga": 2.5, "recuo": 0.014,
		"disp_mira": 0.0045, "disp_solta": 0.065, "som": "tiro_fuzil", "som_recarga": "recarga_fuzil", "pose": "mirar_fuzil", "pose_baixa": "fuzil_baixo"},
	"revolver": {"nome": "Revólver", "capacidade": 6, "dano": 40.0, "cadencia": 0.5, "som": "tiro_revolver"},
	"faca": {"nome": "Faca", "capacidade": 0, "dano": 24.0, "cadencia": 1.0, "som": ""}}
const PARTES := {"cabeca": 3.0, "tronco": 1.0, "braco": 0.45, "perna": 0.55}


static func modelo(tipo: String) -> Node3D:
	if not DADOS.has(tipo):
		return null
	var n: Node3D = load("res://combate/modelos/%s.glb" % tipo).instantiate()
	n.name = "Arma"
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 60.0
	return n


## Parte do corpo pela altura do acerto (origem do NPC no chão) e pela distância ao eixo do corpo.
static func parte_do_corpo(npc: Node3D, ponto: Vector3) -> String:
	var local := npc.to_local(ponto)
	var alt := 1.76
	if "ficha" in npc:
		alt *= float(npc.ficha.get("aparencia", {}).get("altura", 1.0))
	var h := local.y / alt
	if h > 0.86:
		return "cabeca"
	if h < 0.47:
		return "perna"
	return "braco" if absf(local.x) > 0.21 else "tronco"
