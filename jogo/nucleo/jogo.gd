extends Node
## Estado geral da partida e referência ao jogador.

enum Estado { MENU, JOGANDO, PAUSADO, FIM }

var estado := Estado.MENU
## Nó CharacterBody3D do jogador (null no menu). Ver docs/CONTRATOS.md.
var jogador: Node3D
## Raiz da cena principal; contêineres: exterior, interior, pessoas, veiculos (Node3D).
var principal: Node3D
var nome_guerra := "SOUZA"
var preferencias := {"tutorial": true}
## Travas do controle do jogador (diálogo, cutscene...). Use travar/destravar.
var _travas := {}


func novo_jogo(nome: String = "SOUZA") -> void:
	nome_guerra = nome.to_upper()
	Relogio.reiniciar(5, 30)
	for s in Salvamento.SISTEMAS:
		var n := get_node("/root/" + s)
		if n.has_method("novo_jogo") and n != self:
			n.novo_jogo()
	await _comecar(true)


func carregar_jogo(vaga: int = 0) -> bool:
	if not Salvamento.carregar(vaga):
		return false
	await _comecar(false)
	return true


## Volta a partida a um Salvamento.capturar(), de qualquer estado (jogando, pausado ou fim de jogo).
func restaurar(d: Dictionary) -> bool:
	if not Salvamento.aplicar(d):
		return false
	await _comecar(false)
	return true


func _comecar(novo: bool) -> void:
	_travas.clear()
	get_tree().paused = false
	await principal.montar_partida(novo)
	estado = Estado.JOGANDO
	Relogio.acelerador = 1.0
	Relogio.correndo = true
	Eventos.jogo_iniciado.emit(novo)


func voltar_ao_menu() -> void:
	Relogio.correndo = false
	estado = Estado.MENU
	get_tree().paused = false
	await principal.desmontar_partida()


func pausar(sim: bool) -> void:
	if estado == Estado.FIM or estado == Estado.MENU:
		return
	estado = Estado.PAUSADO if sim else Estado.JOGANDO
	get_tree().paused = sim


func travar(quem: String) -> void:
	_travas[quem] = true


func destravar(quem: String) -> void:
	_travas.erase(quem)


## O jogador só lê entrada quando isto é verdadeiro.
func controle_livre() -> bool:
	return estado == Estado.JOGANDO and _travas.is_empty()


func terminar(motivo: String) -> void:
	if estado == Estado.FIM:
		return
	estado = Estado.FIM
	Relogio.correndo = false
	Eventos.fim_de_jogo.emit(motivo)


func exportar() -> Dictionary:
	var d := {"nome": nome_guerra, "preferencias": preferencias}
	if jogador and jogador.has_method("exportar"):
		d.jogador = jogador.exportar()
	return d


## Os dados do jogador ficam guardados até principal.montar_partida criar o nó.
var dados_jogador := {}


func importar(d: Dictionary) -> void:
	nome_guerra = d.get("nome", "SOUZA")
	preferencias = d.get("preferencias", preferencias)
	dados_jogador = d.get("jogador", {})
