extends Node
## Fotografias da partida em memória: o começo do dia e os últimos minutos de uma ocorrência.
## Nunca grava nas vagas de save do jogador.

const INTERVALO := 3 ## minutos de jogo entre fotos durante ocorrência
const GUARDAR := 6
const VOLTA := 10

var dia := {}
var recentes: Array[Dictionary] = []
var voltando := false
var fotografando := false
var _quer_dia := false
var _ultima := -100000


func _ready() -> void:
	Eventos.acordou.connect(func(): _quer_dia = true)
	Eventos.jogo_iniciado.connect(_ao_iniciar)
	Eventos.ocorrencia_aceita.connect(func(_oc): _ultima = -100000)


func _ao_iniciar(novo: bool) -> void:
	if voltando:
		return
	recentes.clear()
	_ultima = -100000
	if novo:
		dia = {}
	_quer_dia = dia.is_empty()


func _process(_delta: float) -> void:
	if voltando or Jogo.jogador == null or not Jogo.controle_livre() or Combate.ocupado():
		return
	if _quer_dia:
		_quer_dia = false
		dia = tirar()
	elif not Ocorrencias.ativa.is_empty() and Relogio.minutos - _ultima >= INTERVALO:
		_ultima = Relogio.minutos
		recentes.append(tirar())
		if recentes.size() > GUARDAR:
			recentes.pop_front()


func tirar() -> Dictionary:
	fotografando = true
	var f := Salvamento.capturar()
	fotografando = false
	return f


## A foto mais nova com pelo menos `VOLTA` minutos; se a ocorrência é mais curta, a mais antiga; sem nenhuma, o começo do dia.
func escolher_recente() -> Dictionary:
	var melhor := {}
	for f in recentes:
		if melhor.is_empty() or int(f.sistemas.Relogio.minutos) <= Relogio.minutos - VOLTA:
			melhor = f
	return dia if melhor.is_empty() else melhor


func voltar(foto: Dictionary) -> bool:
	if foto.is_empty() or voltando:
		return false
	voltando = true
	var do_dia := dia
	var ok: bool = await Jogo.restaurar(foto)
	dia = do_dia
	recentes = recentes.filter(func(f): return int(f.sistemas.Relogio.minutos) <= Relogio.minutos)
	_ultima = Relogio.minutos
	voltando = false
	return ok
