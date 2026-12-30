extends RefCounted
## Calendário de serviço. Tudo em minutos totais do Relogio.
## A escala é uma lista de trechos: cada troca abre um trecho novo e o passado não muda.

const TIPOS := {"12x36": [12, 36], "12x24": [12, 24], "12x48": [12, 48], "24x48": [24, 48]}
const DIA := 1440
const MESES := ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro",
	"outubro", "novembro", "dezembro"]
const BLITZ_INICIO := 21 * 60
const BLITZ_DURACAO := 4 * 60
## Depois disso sem assumir o serviço, é falta.
const TOLERANCIA_FALTA := 120
const HISTORICO_MAX := 200

## [{"tipo", "ancora", "ate"}] em ordem; o trecho vale até "ate" (ausente no último).
var trechos: Array = []
## Serviços fora da escala: [{"inicio","fim","posto","ponto","motivo"}]
var extras: Array = []
## Inícios de turnos dispensados (tenente liberou ou colega cobriu).
var dispensas: Array = []
## [{"inicio","fim","posto","situacao","atraso","extra_min"}]; situacao: cumprido, falta, dispensado, abandono.
var historico: Array = []
## Início do último turno já resolvido (cumprido, faltado ou dispensado).
var ultimo_tratado := -1
## Sobe a cada mudança; quem guarda contas prontas sabe quando refazer.
var versao := 0


func _init() -> void:
	zerar()


func zerar() -> void:
	versao += 1
	trechos = [{"tipo": "12x36", "ancora": 7 * 60}]
	extras = []
	dispensas = []
	historico = []
	ultimo_tratado = -1


func tipo_em(minuto: int) -> String:
	var r: String = trechos[0].tipo
	for t: Dictionary in trechos:
		if t.ancora <= minuto:
			r = t.tipo
	return r


func tipo_vigente() -> String:
	return trechos.back().tipo


## Turnos que começam em [de, ate), em ordem. Inclui os dispensados (marcados).
func turnos_entre(de: int, ate: int) -> Array:
	var r := []
	for t: Dictionary in trechos:
		var fim_trecho: int = t.get("ate", ate)
		var h: Array = TIPOS[t.tipo]
		var ciclo: int = (h[0] + h[1]) * 60
		var k: int = maxi(0, ceili(float(de - t.ancora) / ciclo))
		var inicio: int = t.ancora + k * ciclo
		while inicio < mini(ate, fim_trecho):
			r.append(_turno(inicio, inicio + h[0] * 60))
			inicio += ciclo
	for e: Dictionary in extras:
		if e.inicio >= de and e.inicio < ate:
			r.append(e.duplicate())
	r.sort_custom(func(a, b): return a.inicio < b.inicio)
	for t: Dictionary in r:
		t.dispensado = dispensas.has(t.inicio)
	return r


func _turno(inicio: int, fim: int) -> Dictionary:
	var t := {"inicio": inicio, "fim": fim, "posto": "patrulha", "ponto": "", "motivo": "escala"}
	var b := blitz_no_turno(inicio, fim)
	if b >= 0:
		t.blitz_em = b
		t.ponto = ponto_blitz(b)
	return t


## Próximo turno a cumprir, inclusive o já começado em que ainda dá para chegar atrasado.
## afastado_ate: turnos que começam antes disso não contam (hospital, prisão administrativa).
func proximo(agora: int, afastado_ate: int = 0) -> Dictionary:
	var de := maxi(maxi(ultimo_tratado + 1, agora - TOLERANCIA_FALTA), afastado_ate)
	for t: Dictionary in turnos_entre(de, de + 30 * DIA):
		if not t.dispensado:
			return t
	return {}


## Minuto em que a blitz de sexta/sábado começa dentro do turno, ou -1.
static func blitz_no_turno(inicio: int, fim: int) -> int:
	for d in range(inicio / DIA, fim / DIA + 1):
		var m := d * DIA + BLITZ_INICIO
		if m >= inicio and m + BLITZ_DURACAO <= fim and e_noite_de_blitz(d) and hash("blitz%d" % d) % 10 < 6:
			return m
	return -1


static func e_noite_de_blitz(dia: int) -> bool:
	return semana(dia) in [5, 6]


static func semana(dia: int) -> int:
	return data(dia * DIA).weekday


static func ponto_blitz(minuto: int) -> String:
	var pontos: Array = Dados.mapa().blitz
	return pontos[hash("ponto%d" % minuto) % pontos.size()].id


static func data(minuto: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(Relogio.INICIO_UNIX + minuto * 60)


## A troca vale a partir do primeiro turno ainda não resolvido. noite: null mantém o horário em que cair.
func trocar(tipo: String, agora: int, noite: Variant = null) -> Dictionary:
	if not TIPOS.has(tipo):
		return {}
	var base := -1
	var de := maxi(ultimo_tratado, agora) + 1
	for t: Dictionary in turnos_entre(de, de + 30 * DIA):
		if t.motivo == "escala":
			base = t.inicio
			break
	if base < 0:
		return {}
	# 24 horas sempre das 7h às 7h; nas outras, só muda se a pessoa pediu dia ou noite.
	var corte := base
	var hora := -1
	if tipo == "24x48" or (noite is bool and not noite):
		hora = 7 * 60
	elif noite is bool:
		hora = 19 * 60
	if hora >= 0:
		base += posmod(hora - base, DIA)
	trechos = trechos.filter(func(t): return t.ancora < corte)
	if not trechos.is_empty() and not trechos.back().has("ate"):
		trechos.back().ate = corte
	trechos.append({"tipo": tipo, "ancora": base})
	versao += 1
	var perdidos := extras.filter(func(e): return e.inicio > agora and _choca_com_escala(e.inicio, e.fim))
	extras = extras.filter(func(e): return not perdidos.has(e))
	return {"inicio": base, "extras_cancelados": perdidos.size()}


func _choca_com_escala(inicio: int, fim: int) -> bool:
	return turnos_entre(inicio - DIA, fim).any(func(t):
		return t.motivo == "escala" and not t.dispensado and t.inicio < fim and t.fim > inicio)


func esta_livre(inicio: int, fim: int) -> bool:
	return not turnos_entre(inicio - DIA, fim).any(func(t):
		return not t.dispensado and t.inicio < fim and t.fim > inicio)


func acrescentar(inicio: int, fim: int, posto: String, motivo: String) -> bool:
	if not esta_livre(inicio, fim):
		return false
	versao += 1
	extras.append({"inicio": inicio, "fim": fim, "posto": posto, "motivo": motivo,
		"ponto": ponto_blitz(inicio) if posto == "blitz" else ""})
	return true


## Próximas noites de blitz livres para serviço voluntário.
func vagas_de_blitz(agora: int, quantas: int = 3) -> Array:
	var r := []
	for d in range(agora / DIA, agora / DIA + 21):
		var i := d * DIA + BLITZ_INICIO
		if i > agora + 60 and e_noite_de_blitz(d) and esta_livre(i, i + BLITZ_DURACAO):
			r.append(i)
			if r.size() == quantas:
				break
	return r


func dispensar(inicio: int) -> void:
	versao += 1
	if not dispensas.has(inicio):
		dispensas.append(inicio)


func registrar(turno: Dictionary, situacao: String, atraso: int = 0, extra_min: int = 0) -> void:
	versao += 1
	ultimo_tratado = maxi(ultimo_tratado, turno.inicio)
	historico.append({"inicio": turno.inicio, "fim": turno.fim, "posto": turno.posto, "situacao": situacao,
		"atraso": atraso, "extra_min": extra_min})
	if historico.size() > HISTORICO_MAX:
		historico = historico.slice(-HISTORICO_MAX)
	# O que já passou há muito tempo não precisa mais ficar no save.
	var corte: int = turno.inicio - 90 * DIA
	extras = extras.filter(func(e): return e.inicio > corte)
	dispensas = dispensas.filter(func(i): return i > corte)


func contar(situacao: String, agora: int, dias: int) -> int:
	return historico.filter(func(h): return h.situacao == situacao and h.inicio >= agora - dias * DIA).size()


func contar_atrasos(agora: int, dias: int) -> int:
	return historico.filter(func(h): return h.atraso > 10 and h.inicio >= agora - dias * DIA).size()


## Mês pronto para desenhar. desloc: 0 = mês atual, 1 = próximo...
## dias: [{"dia", "minuto", "semana", "hoje", "turnos": [turno + "situacao"]}]
func mes(agora: int, desloc: int = 0) -> Dictionary:
	var d := data(agora)
	var total: int = d.year * 12 + d.month - 1 + desloc
	var ano := total / 12
	var m := total % 12 + 1
	var primeiro: int = (Time.get_unix_time_from_datetime_dict({"year": ano, "month": m, "day": 1, "hour": 0,
		"minute": 0, "second": 0}) - Relogio.INICIO_UNIX) / 60
	var resolvidos := {}
	for h: Dictionary in historico:
		resolvidos[h.inicio] = h.situacao
	var dias := []
	var ini := primeiro
	while data(ini).month == m:
		var turnos := turnos_entre(ini, ini + DIA)
		for t: Dictionary in turnos:
			t.situacao = resolvidos.get(t.inicio,
				"dispensado" if t.dispensado or t.fim <= agora else "previsto")
		dias.append({"dia": data(ini).day, "minuto": ini, "semana": data(ini).weekday,
			"hoje": agora >= ini and agora < ini + DIA, "turnos": turnos})
		ini += DIA
	return {"ano": ano, "mes": m, "nome": MESES[m - 1], "dias": dias}


static func texto_turno(t: Dictionary) -> String:
	var a := data(t.inicio)
	var b := data(t.fim)
	return "%s, %02d/%02d, %02d:%02d às %02d:%02d" % [Relogio.DIAS_SEMANA[a.weekday], a.day, a.month, a.hour, a.minute,
		b.hour, b.minute]


func exportar() -> Dictionary:
	return {"trechos": trechos, "extras": extras, "dispensas": dispensas, "historico": historico,
		"ultimo_tratado": ultimo_tratado}


func importar(d: Dictionary) -> void:
	zerar()
	if d.is_empty():
		return
	trechos = d.trechos
	extras = d.extras
	dispensas = d.dispensas
	historico = d.historico
	ultimo_tratado = d.ultimo_tratado
