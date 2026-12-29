extends Node
## CONTRATO do agente `npcs`: pedestres, suspeitos, vítimas, colegas (corpo e comportamento).
##
## Nó de NPC: CharacterBody3D no grupo "npc", camada 3, com:
##   ficha: Dictionary (ver nova_ficha) ; estado: String ; saude: float ; algemado: bool
##   ir_para(pos: Vector3, correndo := false) ; seguir(alvo: Node3D) ; parar() ; olhar_para(pos)
##   mandar_parar(autor) -> String   # "obedeceu","ignorou","fugiu","reagiu"
##   render() ; fugir_de(pos) ; agredir(alvo) ; algemar() ; soltar()
##   levar_dano(qtd: float, tipo: String, autor: Node, parte := "tronco")
##   falar(texto: String, segundos := 3.0) ; animar(nome: String)
##   sinais: chegou(), caiu(), rendeu()
## Papel na ficha: "civil","suspeito","vitima","testemunha","policial","comerciante".


func nova_ficha(papel: String = "civil") -> Dictionary:
	return {"id": randi(), "nome": "João da Silva", "idade": 30, "genero": "m", "documento": "", "papel": papel,
		"temperamento": "calmo", # calmo, nervoso, folgado, agressivo, assustado
		"procurado": false, "motivo_procurado": "", "antecedentes": [], "armado": "", # "", "faca", "revolver", "pistola"
		"embriaguez": 0.0, "itens": [], "cooperacao": 60.0, "conhece_jogador": false}


## Cria um NPC em pessoas/. Se dono != "", não é reciclado pelo gerador de pedestres até liberar(npc).
func criar(ficha: Dictionary, onde: Vector3, dono: String = "") -> Node3D:
	return null


func liberar(npc: Node3D) -> void:
	pass


func perto(pos: Vector3, raio: float, papel: String = "") -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(n):
		return n.global_position.distance_to(pos) <= raio and (papel == "" or n.ficha.papel == papel))


func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	pass
