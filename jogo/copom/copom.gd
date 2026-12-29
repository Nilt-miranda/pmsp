extends Node
## CONTRATO do agente `copom`: rádio, códigos Q, consulta de placa, apoio, despacho.


## Fala no rádio com registro no histórico e legenda. quem: "COPOM", prefixo da viatura...
func transmitir(quem: String, texto: String) -> void:
	Eventos.radio_transmitido.emit(quem, texto)


## Oferece a ocorrência ao jogador pelo rádio; devolve true se aceitou (QSL).
func despachar(oc: Dictionary) -> bool:
	return true


## Abre a tela do rádio (tecla Q).
func abrir_radio() -> void:
	pass


## Pede apoio. Demora conforme distância, efetivo, horário e qualidade do QTH informado.
func pedir_apoio(motivo: String, prioridade: int = 1) -> void:
	Eventos.apoio_solicitado.emit({"motivo": motivo, "prioridade": prioridade, "pos": Jogo.jogador.global_position})


## Consulta falada: resultado também sai por Eventos.placa_consultada.
func consultar_placa(placa: String) -> Dictionary:
	var r: Dictionary = Veiculos.consultar_placa(placa)
	Eventos.placa_consultada.emit(placa, r)
	return r


## "ABC1D23" -> "Alfa Bravo Charlie uno Delta dois três"
func fonetico(placa: String) -> String:
	return placa


func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	pass
