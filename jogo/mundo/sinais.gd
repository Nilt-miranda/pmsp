extends RefCounted
## Semáforos: ciclo único em tempo real, calculado, sem estado para salvar.

const Planta := preload("res://mundo/planta.gd")
const VERDE := 14.0
const AMARELO := 3.0
const LIMPA := 1.5 ## Todos no vermelho.


static func estado(cruz: Vector2i, norte_sul: bool, segundos: float) -> String:
	if not Planta.SEMAFOROS.has(cruz):
		return ""
	var fase := VERDE + AMARELO + LIMPA
	# Defasagem entre cruzamentos para a avenida "andar".
	var t := fposmod(segundos - (cruz.x + cruz.y) * 6.0 - (0.0 if norte_sul else fase), fase * 2.0)
	if t < VERDE:
		return "verde"
	return "amarelo" if t < VERDE + AMARELO else "vermelho"
