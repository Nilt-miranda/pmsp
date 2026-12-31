extends "res://vida/pontos.gd"
## Academia Ferro Velho: plano, aparelhos com minijogo, aulas de judô e jiu-jitsu e troca de faixa.

const Treino := preload("res://vida/telas/treino.gd")
const Cerimonia := preload("res://vida/telas/cerimonia.gd")

## Minuto total em que o plano vence; 0 = sem plano.
var plano_ate := 0
var plano_luta := false
var renovar := false
var _diaria_no_dia := -1
var aulas := {"judo": 0, "jiu_jitsu": 0}
var pontos := {"judo": 0.0, "jiu_jitsu": 0.0}
## Início (minuto total) da última aula feita por arte, para não repetir a mesma aula.
var _ultima_aula := {"judo": -1, "jiu_jitsu": -1}


func _ready() -> void:
	super()
	Relogio.dia_passou.connect(_dia)


func regras() -> Dictionary:
	return Dados.ler("res://vida/dados/treino.json")


func novo_jogo() -> void:
	plano_ate = 0
	plano_luta = false
	renovar = false
	_diaria_no_dia = -1
	aulas = {"judo": 0, "jiu_jitsu": 0}
	pontos = {"judo": 0.0, "jiu_jitsu": 0.0}
	_ultima_aula = {"judo": -1, "jiu_jitsu": -1}


func ligar_pontos(id: String) -> void:
	if id != "academia":
		return
	ligar("recepcao", "Falar na recepção", recepcao)
	for exercicio: String in regras().exercicios:
		ligar(exercicio, regras().exercicios[exercicio].nome, treinar.bind(exercicio))
	ligar("tatame", _texto_tatame, ir_ao_tatame)


# --- Plano ---

func tem_plano() -> bool:
	return plano_ate > Relogio.minutos


func pode_treinar() -> bool:
	return tem_plano() or _diaria_no_dia == Relogio.dia()


func pode_lutar() -> bool:
	return tem_plano() and plano_luta


func aberta() -> bool:
	return Relogio.entre(regras().academia.abre, regras().academia.fecha)


func recepcao() -> void:
	var a: Dictionary = regras().academia
	var dias := int(a.dias)
	var opcoes: Array[Dictionary] = [
		{"texto": "Musculação, %s por %d dias" % [Vida.reais(a.plano), dias], "bloqueada": "Seu plano já inclui." if tem_plano() else _sem_saldo(a.plano)},
		{"texto": "Musculação e luta, %s por %d dias" % [Vida.reais(a.plano_luta), dias], "dica": "Judô e jiu-jitsu no tatame.",
			"bloqueada": "Seu plano já inclui." if pode_lutar() else _sem_saldo(_preco_luta())},
		{"texto": "Diária, %s" % Vida.reais(a.diaria), "bloqueada": "Você já pode treinar hoje." if pode_treinar() else _sem_saldo(a.diaria)}]
	if tem_plano() and not plano_luta:
		opcoes[1].texto = "Incluir luta no plano, mais %s" % Vida.reais(_preco_luta())
	if tem_plano():
		opcoes.append({"texto": "Cancelar a renovação" if renovar else "Renovar todo mês", "dica": "Vence em %s." % Vida.contas.texto_dia(plano_ate / 1440)})
	var r := await Interface.escolher("Academia Ferro Velho", "Judô: seg, qua e sex, 9h e 20h. Jiu-jitsu: ter, qui e sáb, 10h e 20h.", opcoes, 0.0, true)
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	match r:
		0: assinar(false)
		1: assinar(true)
		2:
			if Vida.pagar(a.diaria, "Diária da academia"):
				_diaria_no_dia = Relogio.dia()
				Audio.tocar("maquina_cartao")
				Interface.notificar("Diária paga. Bom treino.", "bom")
		3:
			renovar = not renovar
			Interface.notificar("O plano renova sozinho." if renovar else "O plano não renova mais.")


func _sem_saldo(valor: float) -> String:
	return "" if Vida.dinheiro >= valor else "Seu saldo é %s." % Vida.reais(Vida.dinheiro)


func _preco_luta() -> float:
	var a: Dictionary = regras().academia
	return a.plano_luta - a.plano if tem_plano() else a.plano_luta


func assinar(com_luta: bool) -> bool:
	var a: Dictionary = regras().academia
	if tem_plano() and (plano_luta or not com_luta):
		return false
	if not Vida.pagar(_preco_luta() if com_luta else a.plano, "Academia"):
		return false
	if not tem_plano():
		plano_ate = Relogio.minutos + int(a.dias) * 1440
		renovar = true
	plano_luta = com_luta
	Audio.tocar("maquina_cartao")
	Interface.notificar("Plano ativo até %s." % Vida.contas.texto_dia(plano_ate / 1440), "bom")
	return true


## No último dia, renova se combinado e houver saldo; senão deixa vencer.
func _dia(_numero: int) -> void:
	if plano_ate == 0 or plano_ate > Relogio.minutos + 1440:
		return
	var a: Dictionary = regras().academia
	if renovar and Vida.pagar(a.plano_luta if plano_luta else a.plano, "Academia"):
		plano_ate += int(a.dias) * 1440
		Interface.notificar("Academia renovada até %s." % Vida.contas.texto_dia(plano_ate / 1440))
	elif plano_ate <= Relogio.minutos:
		plano_ate = 0
		plano_luta = false
		Interface.notificar("O plano da academia venceu.", "ruim")


# --- Aparelhos ---

## Motivo para não treinar agora; "" = pode.
func impedimento(luta: bool = false) -> String:
	if not aberta():
		return "Academia fechada. Abre às 5h30."
	if luta and not pode_lutar():
		return "O tatame pede o plano com luta. Fale na recepção."
	if not luta and not pode_treinar():
		return "Acerte o plano ou a diária na recepção."
	if Vida.energia < 12.0:
		return "Sem energia para treinar. Durma primeiro."
	if Vida.fome < 8.0:
		return "Treinar de barriga vazia não dá."
	if Vida.fadiga >= regras().fadiga.bloqueio:
		return "O corpo não responde mais. Descanse até amanhã."
	return ""


func treinar(id: String) -> void:
	var motivo := impedimento()
	if motivo != "":
		Interface.notificar(motivo, "ruim")
		return
	var ex: Dictionary = regras().exercicios[id]
	var inicio := Relogio.minutos
	posicionar(id, ex.animacao)
	if id == "esteira":
		Audio.tocar("esteira")
	var r: Variant = await perguntar(Treino.new(ex, Vida.fadiga))
	if id == "esteira":
		Audio.parar("esteira")
	levantar(id)
	if not r is float or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	var ganhos := aplicar_treino(ex, r)
	await Interface.transicao(func() -> void: Relogio.avancar(maxi(0, int(ex.minutos) - (Relogio.minutos - inicio))))
	Interface.notificar("%s: %s. %s" % [ex.nome, nota(r), _texto_ganhos(ganhos)], "bom" if r >= 0.5 else "info")


static func nota(desempenho: float) -> String:
	if desempenho >= 0.85:
		return "excelente"
	if desempenho >= 0.6:
		return "bom"
	return "irregular" if desempenho >= 0.35 else "fraco"


func _texto_ganhos(ganhos: Dictionary) -> String:
	var partes: PackedStringArray = []
	for a: String in ganhos:
		if ganhos[a] >= 0.05:
			partes.append("%s +%s" % [Vida.regras().nomes_atributos[a], ("%.1f" % ganhos[a]).replace(".", ",")])
	if partes.is_empty():
		return "Com o corpo cansado, quase não rendeu."
	return ", ".join(partes) + "."


## Aplica ganhos, gasto e fadiga de um exercício ou aula. Músculo cansado rende pouco.
func aplicar_treino(ex: Dictionary, desempenho: float) -> Dictionary:
	var r := regras()
	var q := maxf(r.piso_desempenho, desempenho)
	var rende: float = r.fadiga.ganho_cansado if Vida.fadiga > r.fadiga.alerta else 1.0
	var ganhos := {}
	for a: String in ex.ganhos:
		ganhos[a] = Vida.praticar(a, q, ex.ganhos[a] * rende)
	Vida.mudar_energia(ex.energia)
	Vida.mudar_fome(ex.fome)
	Vida.mudar_estresse(ex.estresse)
	Vida.mudar_fadiga(ex.fadiga)
	return ganhos


# --- Tatame ---

## Próxima aula da arte que ainda dá para pegar (minuto total de início).
func proxima_aula(arte: String) -> int:
	var a: Dictionary = regras().artes[arte]
	var tolerancia := int(regras().aula.tolerancia_min)
	for d in 8:
		var dia := Relogio.dia() + d
		if not a.dias.has(float(Vida.contas.data_do_dia(dia).weekday)):
			continue
		for h: float in a.horas:
			var inicio := dia * 1440 + int(h * 60.0)
			if inicio + tolerancia >= Relogio.minutos and inicio != int(_ultima_aula[arte]):
				return inicio
	return -1


## Arte com aula começando agora (ou em até 1 h); "" se não há.
func aula_da_vez() -> String:
	for arte: String in regras().artes:
		var inicio := proxima_aula(arte)
		if inicio >= 0 and inicio - Relogio.minutos <= int(regras().aula.chega_antes_min):
			return arte
	return ""


func texto_dia_relativo(minutos: int) -> String:
	var dia := minutos / 1440
	match dia - Relogio.dia():
		0: return "hoje"
		1: return "amanhã"
	return Relogio.DIAS_SEMANA[Vida.contas.data_do_dia(dia).weekday]


func texto_aula(inicio: int) -> String:
	return "%s às %dh" % [texto_dia_relativo(inicio), inicio % 1440 / 60]


func _texto_tatame() -> String:
	var arte := aula_da_vez()
	if arte != "":
		return "Aula de %s, %s" % [_nome_arte(arte), texto_aula(proxima_aula(arte))]
	return "Ver horários do tatame"


func _nome_arte(arte: String) -> String:
	return regras().artes[arte].nome.to_lower()


func ir_ao_tatame() -> void:
	var arte := aula_da_vez()
	if arte == "":
		Interface.notificar("Judô: %s. Jiu-jitsu: %s." % [texto_aula(proxima_aula("judo")), texto_aula(proxima_aula("jiu_jitsu"))])
		return
	var motivo := impedimento(true)
	if motivo != "":
		Interface.notificar(motivo, "ruim")
		return
	var a: Dictionary = regras().artes[arte]
	var inicio := proxima_aula(arte)
	# Espera começar, aquece e treina técnica; a luta do fim da aula é o minijogo.
	var luta := maxi(Relogio.minutos, inicio) + int(a.minutos) - 15
	await Interface.transicao(func() -> void: Relogio.avancar(maxi(0, luta - Relogio.minutos)), "Aula de " + _nome_arte(arte))
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	posicionar("tatame", "parado")
	var r: Variant = await perguntar(Treino.new(a, Vida.fadiga))
	levantar("tatame")
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	# Quem larga a luta no meio leva só a presença.
	var desempenho: float = r if r is float else 0.0
	_ultima_aula[arte] = inicio
	var subiu := registrar_aula(arte, desempenho)
	Interface.notificar("Aula de %s: %s." % [_nome_arte(arte), nota(desempenho)], "bom")
	if subiu:
		await perguntar(Cerimonia.new(arte, Vida.faixas[arte]))


## Número da faixa preta da arte.
func faixa_maxima(arte: String) -> int:
	return regras().faixas[arte].size() - 1


## Bônus na luta (0 a 5) da faixa dada.
func bonus(arte: String, nivel: int) -> float:
	return regras().faixas[arte][nivel].bonus


func texto_bonus(arte: String, nivel: int) -> String:
	return "+" + ("%.1f" % bonus(arte, nivel)).trim_suffix(".0").replace(".", ",")


## Soma presença e desempenho; devolve true se trocou de faixa (uma por aula).
func registrar_aula(arte: String, desempenho: float) -> bool:
	var r := regras()
	aplicar_treino(r.artes[arte], desempenho)
	aulas[arte] += 1
	pontos[arte] += r.aula.presenca + r.aula.desempenho * clampf(desempenho, 0.0, 1.0)
	var atual := int(Vida.faixas[arte])
	if atual < faixa_maxima(arte) and pontos[arte] >= r.faixas[arte][atual + 1].pontos:
		Vida.faixas[arte] = atual + 1
		return true
	return false


## 0..1 do caminho até a próxima faixa.
func progresso(arte: String) -> float:
	var f: Array = regras().faixas[arte]
	var atual := int(Vida.faixas[arte])
	if atual >= faixa_maxima(arte):
		return 1.0
	if atual == 0:
		return 0.0
	return clampf((pontos[arte] - f[atual].pontos) / (f[atual + 1].pontos - f[atual].pontos), 0.0, 1.0)


func exportar() -> Dictionary:
	return {"plano_ate": plano_ate, "plano_luta": plano_luta, "renovar": renovar, "diaria": _diaria_no_dia,
		"aulas": aulas.duplicate(), "pontos": pontos.duplicate(), "ultima_aula": _ultima_aula.duplicate()}


func importar(d: Dictionary) -> void:
	novo_jogo()
	plano_ate = int(d.get("plano_ate", 0))
	plano_luta = d.get("plano_luta", false)
	renovar = d.get("renovar", false)
	_diaria_no_dia = int(d.get("diaria", -1))
	for arte: String in aulas:
		aulas[arte] = int(d.get("aulas", {}).get(arte, 0))
		pontos[arte] = float(d.get("pontos", {}).get(arte, 0.0))
		_ultima_aula[arte] = int(d.get("ultima_aula", {}).get(arte, -1))
