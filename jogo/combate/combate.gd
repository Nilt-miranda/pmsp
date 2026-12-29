extends Node
## CONTRATO do agente `combate`: armas, tiro, luta, ferimento, refém, avaliação do uso da força.

var arma_atual := "" ## "", "pistola", "fuzil"
var municao := {"pistola": [0, 0], "fuzil": [0, 0]} ## [no carregador, reserva]
var armas_cauteladas := [] ## armas retiradas na armaria do batalhão


func sacar(arma: String) -> void:
	arma_atual = arma
	Eventos.arma_sacada.emit(arma)


func guardar() -> void:
	sacar("")


## Armaria chama ao cautelar/devolver.
func receber_arma(arma: String, carregador: int, reserva: int) -> void:
	municao[arma] = [carregador, reserva]
	if not armas_cauteladas.has(arma):
		armas_cauteladas.append(arma)


func devolver_armas() -> void:
	armas_cauteladas.clear()
	guardar()


## Luta corpo a corpo com NPC. Devolve "venceu","perdeu","fugiu".
func lutar(npc: Node3D) -> String:
	return "venceu"


## Dano no jogador: atualiza Vida.saude, emite jogador_ferido; em 0 → pronto-socorro.
func ferir_jogador(qtd: float, tipo: String, autor: Node) -> void:
	Vida.mudar_saude(-qtd)
	Eventos.jogador_ferido.emit(qtd, autor)


## O uso de força letal contra este alvo é legítimo agora? {"legitimo": bool, "motivo": String}
func avaliar_forca(npc: Node3D) -> Dictionary:
	return {"legitimo": false, "motivo": ""}


func exportar() -> Dictionary:
	return {"municao": municao, "armas_cauteladas": armas_cauteladas}


func importar(d: Dictionary) -> void:
	municao = d.get("municao", municao)
	armas_cauteladas = d.get("armas_cauteladas", [])
