extends "res://comum/componentes/interativo.gd"
## Porta de um veículo: entrar por ela leva ao assento daquele lado.

var veiculo: Node3D
var assento := "motorista"


func pode_interagir(jogador: Node3D) -> bool:
	return ativo and is_instance_valid(veiculo) and veiculo.pode_entrar(jogador, assento)


func texto_interacao(_jogador: Node3D) -> String:
	var nome: String = veiculo.nome_exibido()
	match assento:
		"motorista":
			return ("Pilotar: " if veiculo.eh_moto() else "Dirigir: ") + nome
		"passageiro":
			return ("Subir na garupa: " if veiculo.eh_moto() else "Entrar na frente: ") + nome
	return "Entrar atrás: " + nome


func interagir(jogador: Node3D) -> void:
	veiculo.entrar(jogador, assento)
	acionado.emit(jogador)
