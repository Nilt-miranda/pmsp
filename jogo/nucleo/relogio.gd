extends Node
## Relógio e calendário do jogo. Tempo guardado em minutos corridos desde 01/01/ANO_BASE 00:00.

signal minuto_passou(minutos_totais: int)
signal hora_passou(hora: int)
signal dia_passou(dia: int)

const MINUTOS_DIA := 1440
const INICIO_UNIX := 1893456000 # 01/01/2030, terça-feira
const DIAS_SEMANA := ["domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado"]

## Segundos de jogo por segundo real (30 = dia de 48 min reais).
var escala := 30.0
## Multiplicador temporário (dormir, esperar). 1 = normal.
var acelerador := 1.0
var correndo := false
var minutos := 0

var _fracao := 0.0


func _process(delta: float) -> void:
	if not correndo:
		return
	_fracao += delta * escala * acelerador / 60.0
	var inteiros := int(_fracao)
	if inteiros > 0:
		_fracao -= inteiros
		avancar(inteiros)


## Avança emitindo todos os sinais; sistemas podem confiar que nenhuma hora é pulada.
func avancar(quantos: int) -> void:
	for i in quantos:
		minutos += 1
		minuto_passou.emit(minutos)
		if minutos % 60 == 0:
			hora_passou.emit(hora())
		if minutos % MINUTOS_DIA == 0:
			dia_passou.emit(dia())


func reiniciar(hora_inicial: int = 5, minuto_inicial: int = 30) -> void:
	minutos = hora_inicial * 60 + minuto_inicial
	_fracao = 0.0


func dia() -> int:
	return minutos / MINUTOS_DIA


func hora() -> int:
	return (minutos % MINUTOS_DIA) / 60


func minuto() -> int:
	return minutos % 60


## Hora do dia com fração, 0.0–24.0 (para sol, iluminação etc.).
func hora_decimal() -> float:
	return fmod(minutos + _fracao, MINUTOS_DIA) / 60.0


func texto_hora() -> String:
	return "%02d:%02d" % [hora(), minuto()]


func data() -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(INICIO_UNIX + minutos * 60)


func texto_data() -> String:
	var d := data()
	return "%s, %02d/%02d" % [DIAS_SEMANA[d.weekday], d.day, d.month]


func entre(hora_inicio: float, hora_fim: float) -> bool:
	var h := hora_decimal()
	if hora_inicio <= hora_fim:
		return h >= hora_inicio and h < hora_fim
	return h >= hora_inicio or h < hora_fim


func exportar() -> Dictionary:
	return {"minutos": minutos, "escala": escala}


func importar(d: Dictionary) -> void:
	minutos = int(d.get("minutos", 330))
	escala = float(d.get("escala", 30.0))
	_fracao = 0.0
