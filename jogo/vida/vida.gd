extends Node
## CONTRATO do agente `rotina`: necessidades, atributos, dinheiro, sono, treino, artes marciais.
## Números em vida/dados/*.json. Casa, academia, mercado e farmácia ligam os pontos dos interiores e são filhos deste nó.

const CasaVida := preload("res://vida/casa.gd")
const AcademiaVida := preload("res://vida/academia.gd")
const MercadoVida := preload("res://vida/mercado.gd")
const FarmaciaVida := preload("res://vida/farmacia.gd")
const ContasVida := preload("res://vida/contas.gd")
const AbaCondicao := preload("res://vida/telas/aba_condicao.gd")
const TelaBanco := preload("res://vida/telas/banco.gd")
const TelaAulas := preload("res://vida/telas/aulas.gd")

## 0–100. Necessidades: energia, fome (100 = alimentado), estresse (100 = no limite), saude.
var energia := 80.0
var fome := 70.0
var estresse := 15.0
var saude := 100.0
var dinheiro := 350.0
## Atributos 0–100.
var atributos := {"comunicacao": 30.0, "controle_emocional": 35.0, "forca": 30.0, "resistencia": 35.0,
	"defesa_pessoal": 20.0, "disciplina": 50.0, "percepcao": 30.0}
## Save da 0.1: o judô usava as 5 faixas do jiu-jitsu. Índice = faixa antiga; a nova tem o mesmo bônus.
const JUDO_DE_5_PARA_7: Array[int] = [0, 1, 3, 5, 6, 7]
## Graduação por arte: 0 nenhuma, 1 branca, até a preta (7 no judô, 5 no jiu-jitsu). Nomes, pontos e bônus em
## dados/treino.json. O número NÃO é o bônus: na luta use bonus_luta().
var faixas := {"judo": 0, "jiu_jitsu": 0}
## Cansaço muscular 0–100: treinar em cima dele rende pouco.
var fadiga := 0.0
## Geladeira e despensa: {id do item: porções}. Itens em dados/comida.json.
var estoque := {}
var marmitas_na_mochila := 0
var dormindo := false

var casa: CasaVida
var academia: AcademiaVida
var mercado: MercadoVida
var farmacia: FarmaciaVida
var contas: ContasVida

var _ultimo_banho := 0
## Dia em que cada atributo foi praticado pela última vez, e quanto já subiu hoje.
var _ultima_pratica := {}
var _ganho_hoje := {}
var _avisos_dados := {}
var _segundos_correndo := 0.0
var _em_abordagem := false
var _apagao_pendente := false
var _r: Dictionary
var _l: Dictionary


func _ready() -> void:
	_r = regras().por_hora
	_l = regras().limites
	contas = ContasVida.new()
	casa = CasaVida.new()
	academia = AcademiaVida.new()
	mercado = MercadoVida.new()
	farmacia = FarmaciaVida.new()
	for n: Node in [contas, casa, academia, mercado, farmacia]:
		add_child(n)
	novo_jogo()
	Relogio.minuto_passou.connect(_minuto)
	Relogio.dia_passou.connect(_dia)
	Eventos.servico_iniciado.connect(_servico_iniciado)
	Eventos.falta_no_servico.connect(_faltou)
	Eventos.abordagem_iniciada.connect(func(_a: Node3D) -> void: _em_abordagem = true)
	Eventos.abordagem_encerrada.connect(func(_a: Node3D, _res: Dictionary) -> void: _em_abordagem = false)
	Interface.registrar_aba_ficha("condicao", "Condição", func() -> Control: return AbaCondicao.new())
	Interface.registrar_aba_ficha("contas", "Contas", func() -> Control: return TelaBanco.new())
	Interface.registrar_app("banco", "Banco", func() -> Control: return TelaBanco.new())
	Interface.registrar_app("aulas", "Academia", func() -> Control: return TelaAulas.new())


func regras() -> Dictionary:
	return Dados.ler("res://vida/dados/vida.json")


## Autoload pelo nome, para a Vida carregar mesmo com outro sistema quebrado na mesa de trabalho.
func sistema(nome: String) -> Node:
	return get_node("/root/" + nome)


func em_servico() -> bool:
	return sistema("Quartel").em_servico


func comidas() -> Dictionary:
	return Dados.ler("res://vida/dados/comida.json")


func novo_jogo() -> void:
	var i: Dictionary = regras().inicio
	energia = i.energia
	fome = i.fome
	estresse = i.estresse
	saude = i.saude
	dinheiro = i.dinheiro
	atributos = i.atributos.duplicate()
	faixas = {"judo": 0, "jiu_jitsu": 0}
	fadiga = 0.0
	estoque = {}
	for k: String in comidas().inicio:
		estoque[k] = int(comidas().inicio[k])
	marmitas_na_mochila = 0
	dormindo = false
	_ultimo_banho = Relogio.minutos
	_ultima_pratica = {}
	for nome: String in atributos:
		_ultima_pratica[nome] = Relogio.dia()
	_ganho_hoje = {}
	_avisos_dados = {}
	_segundos_correndo = 0.0
	_em_abordagem = false
	_apagao_pendente = false
	contas.novo_jogo()
	academia.novo_jogo()
	mercado.novo_jogo()
	farmacia.novo_jogo()


# --- Atributos ---

func atributo(nome: String) -> float:
	return atributos.get(nome, 0.0)


## Mudança direta. Para prática com ritmo controlado, use praticar().
func mudar_atributo(nome: String, delta: float) -> void:
	if delta > 0.0:
		_ultima_pratica[nome] = Relogio.dia()
	atributos[nome] = clampf(atributos.get(nome, 0.0) + delta, 0.0, 100.0)
	Eventos.atributo_mudou.emit(nome, atributos[nome])


## Prática: qualidade 0..1 sobe (cada vez mais devagar quanto maior o atributo e quanto mais já subiu hoje);
## negativa = errou feio, desce um pouco. `peso` multiplica o ganho base. Devolve o quanto mudou.
func praticar(nome: String, qualidade: float, peso: float = 1.0) -> float:
	var p: Dictionary = regras().pratica
	var q := clampf(qualidade, -1.0, 1.0)
	var antes := atributo(nome)
	if q < 0.0:
		mudar_atributo(nome, q * p.erro * peso)
	else:
		var hoje: float = _ganho_hoje.get(nome, 0.0)
		var freio := maxf(p.minimo, 1.0 - hoje / p.limite_dia)
		mudar_atributo(nome, p.base * peso * q * (1.0 - antes / 100.0) * freio)
		_ganho_hoje[nome] = hoje + atributo(nome) - antes
	return atributo(nome) - antes


func dias_sem_praticar(nome: String) -> int:
	return maxi(0, Relogio.dia() - int(_ultima_pratica.get(nome, Relogio.dia())))


## Verdadeiro quando o atributo já está caindo por abandono.
func em_queda(nome: String) -> bool:
	var a: Dictionary = regras().abandono
	return a.has(nome) and dias_sem_praticar(nome) > int(a[nome].carencia) and atributo(nome) > a[nome].piso


## 0 sem faixa; de 1 a 5 conforme a melhor das duas artes (o judô tem meios pontos).
func bonus_luta() -> float:
	var melhor := 0.0
	for arte: String in faixas:
		melhor = maxf(melhor, academia.bonus(arte, faixas[arte]))
	return melhor


# --- Multiplicadores ---
# 1,0 = atributo 50, descansado e alimentado. Já juntam atributo e condição do momento.

## Notar volume, nervosismo, mentira, placa. 0,5–1,3.
func fator_percepcao() -> float:
	return clampf(_base("percepcao", 0.3) * _cond_energia(0.65) * _cond_fome(0.92), 0.5, 1.3)


## Convencer e acalmar. Estresse, cansaço e falta de banho atrapalham. 0,5–1,3.
func fator_comunicacao() -> float:
	var higiene := 0.9 if precisa_banho() else 1.0
	return clampf(_base("comunicacao", 0.3) * _cond_energia(0.85) * _cond_estresse(0.75) * higiene, 0.5, 1.3)


## Segurar a provocação. 0,4–1,3.
func fator_controle() -> float:
	return clampf(_base("controle_emocional", 0.3) * _cond_estresse(0.55) * _cond_energia(0.85) * _cond_fome(0.9), 0.4, 1.3)


## Multiplica o tempo limite das conversas. 1,0 calmo, 0,4 no limite do estresse.
func fator_paciencia() -> float:
	return clampf(1.0 - 0.6 * smoothstep(30.0, 100.0, estresse), 0.4, 1.0)


## Chance (0–0,35) de a reação sair mais dura do que a escolhida. Zero com estresse até 60.
func chance_descontrole() -> float:
	var pressao := clampf((estresse - _l.estresse_alto) / (100.0 - _l.estresse_alto), 0.0, 1.0)
	return 0.35 * pressao * clampf(1.4 - atributo("controle_emocional") / 100.0, 0.4, 1.0)


## Golpe, agarrão, segurar. 0,5–1,35.
func fator_forca() -> float:
	var musculo: float = 1.0 - Dados.ler("res://vida/dados/treino.json").fadiga.perda_forca * fadiga / 100.0
	return clampf(_base("forca", 0.35) * _cond_energia(0.75) * _cond_fome(0.85) * musculo, 0.5, 1.35)


## Esquiva e bloqueio. 0,5–1,35.
func fator_defesa() -> float:
	return clampf(_base("defesa_pessoal", 0.35) * _cond_energia(0.75) * _cond_estresse(0.9), 0.5, 1.35)


## Fôlego máximo na corrida e na luta. 0,45–1,3.
func fator_folego() -> float:
	return clampf(_base("resistencia", 0.3) * _cond_energia(0.65) * _cond_fome(0.85) * _cond_saude(0.8), 0.45, 1.3)


## Velocidade de corrida. 0,75–1,1.
func fator_corrida() -> float:
	return clampf(_base("resistencia", 0.1) * _cond_energia(0.8) * _cond_saude(0.85), 0.75, 1.1)


## Firmeza da mira: divida o balanço por isto. 0,55–1,1.
func fator_mira() -> float:
	return clampf(_base("percepcao", 0.1) * _cond_energia(0.75) * _cond_estresse(0.75), 0.55, 1.1)


## Velocidade de recuperar saúde e fôlego. Cai com fome. 0,3–1,0.
func fator_recuperacao() -> float:
	return clampf(_cond_fome(0.35) * _cond_estresse(0.85), 0.3, 1.0)


func _base(nome: String, amplitude: float) -> float:
	return 1.0 + amplitude * (atributo(nome) - 50.0) / 50.0


func _cond_energia(pior: float) -> float:
	return lerpf(pior, 1.0, clampf(energia / _l.cansado, 0.0, 1.0))


func _cond_fome(pior: float) -> float:
	return lerpf(pior, 1.0, clampf(fome / _l.fome, 0.0, 1.0))


func _cond_estresse(pior: float) -> float:
	return lerpf(1.0, pior, clampf((estresse - 35.0) / 65.0, 0.0, 1.0))


func _cond_saude(pior: float) -> float:
	return lerpf(pior, 1.0, clampf(saude / 60.0, 0.0, 1.0))


# --- Necessidades ---

func mudar_energia(d: float) -> void:
	energia = clampf(energia + d, 0.0, 100.0)


func mudar_fome(d: float) -> void:
	fome = clampf(fome + d, 0.0, 100.0)


func mudar_estresse(d: float) -> void:
	estresse = clampf(estresse + d, 0.0, 100.0)


func mudar_saude(d: float) -> void:
	saude = clampf(saude + d, 0.0, 100.0)


func mudar_fadiga(d: float) -> void:
	fadiga = clampf(fadiga + d, 0.0, 100.0)


func precisa_banho() -> bool:
	return minutos_desde_banho() > int(_l.banho_vencido_horas) * 60


func minutos_desde_banho() -> int:
	return Relogio.minutos - _ultimo_banho


func tomou_banho() -> void:
	_ultimo_banho = Relogio.minutos


## O que está ruim agora, do pior para o melhor: [{"id","texto","grave"}]. Vazio = tudo certo.
func alertas() -> Array[Dictionary]:
	var a: Array[Dictionary] = []
	if energia < _l.exausto:
		a.append({"id": "energia", "texto": "Exausto", "grave": true})
	if fome < _l.faminto:
		a.append({"id": "fome", "texto": "Faminto", "grave": true})
	if estresse > 85.0:
		a.append({"id": "estresse", "texto": "No limite", "grave": true})
	if energia >= _l.exausto and energia < _l.cansado:
		a.append({"id": "energia", "texto": "Cansado", "grave": false})
	if fome >= _l.faminto and fome < _l.fome:
		a.append({"id": "fome", "texto": "Com fome", "grave": false})
	if estresse > _l.estresse_alto and estresse <= 85.0:
		a.append({"id": "estresse", "texto": "Estressado", "grave": false})
	return a


## O jogador avisa enquanto corre a pé: gasta energia e treina resistência devagar.
func registrar_corrida(delta: float) -> void:
	var c: Dictionary = regras().corrida
	_segundos_correndo += delta
	mudar_energia(c.energia * delta / c.segundos_pratica)
	if _segundos_correndo >= c.segundos_pratica:
		_segundos_correndo -= c.segundos_pratica
		praticar("resistencia", c.qualidade)


## Aplica energia, fome, estresse e saúde de um prato, receita ou item (dados/comida.json) e passa o tempo da refeição.
func comer(id: String, passar_tempo: bool = true) -> bool:
	var c := comidas()
	var d: Dictionary = c.pratos.get(id, c.receitas.get(id, c.itens.get(id, {})))
	if not d.has("fome"):
		push_error("Vida.comer: prato desconhecido: " + id)
		return false
	if passar_tempo:
		Relogio.avancar(int(d.get("minutos", 5)))
	mudar_fome(d.fome)
	mudar_energia(d.get("energia", 0.0))
	mudar_estresse(d.get("estresse", 0.0))
	mudar_saude(d.get("saude", 0.0))
	return true


func comer_marmita_da_mochila() -> bool:
	if marmitas_na_mochila <= 0:
		return false
	marmitas_na_mochila -= 1
	return comer("marmita")


func _minuto(_total: int) -> void:
	var h := 1.0 / 60.0
	if dormindo:
		var qualidade := qualidade_sono()
		mudar_energia(_r.energia_sono * qualidade * h)
		mudar_fome(_r.fome_sono * h)
		mudar_saude(_r.saude_sono * fator_recuperacao() * h)
		mudar_fadiga(_r.fadiga_sono * h)
		_relaxar(_r.estresse_sono * qualidade * h, 0.0)
		return
	var servico := em_servico()
	mudar_energia((_r.energia_acordado + (_r.energia_servico if servico else 0.0)) * h)
	mudar_fome(_r.fome_acordado * h)
	mudar_fadiga(_r.fadiga_acordado * h)
	if fome < _l.faminto:
		if saude > _l.saude_minima_fome:
			mudar_saude(_r.saude_faminto * h)
	else:
		mudar_saude(_r.saude_acordado * fator_recuperacao() * h)
	var pressao := 0.0
	if servico:
		pressao += _r.estresse_servico
	if fome < _l.faminto:
		pressao += _r.estresse_com_fome
	if energia < _l.exausto:
		pressao += _r.estresse_exausto
	if pressao > 0.0:
		mudar_estresse(pressao * h)
	else:
		_relaxar(_r.estresse_folga * h, _l.estresse_repouso)
	_avisar("cansado", energia < 25.0, energia > 45.0, "Os olhos pesam. Hora de dormir.")
	_avisar("exausto", energia < 8.0, energia > 25.0, "Você está no fim das forças.")
	_avisar("fome", fome < _l.fome, fome > 45.0, "Barriga roncando.")
	_avisar("faminto", fome < _l.faminto, fome > 25.0, "Fraco de fome. Coma alguma coisa.")
	_avisar("estresse", estresse > 75.0, estresse < 55.0, "Cabeça quente. Qualquer coisa vira briga.")
	if energia <= 0.0 and not _apagao_pendente and _pode_apagar():
		_apagao_pendente = true
		_apagar.call_deferred()


## Estresse só baixa sozinho até o piso; nunca sobe por estar abaixo dele.
func _relaxar(d: float, piso: float) -> void:
	if estresse > piso:
		estresse = maxf(piso, estresse + d)


## Avisa uma vez por crise: rearma quando a condição melhora.
func _avisar(id: String, ruim: bool, melhorou: bool, texto: String) -> void:
	if ruim and not _avisos_dados.has(id):
		_avisos_dados[id] = true
		if Jogo.estado == Jogo.Estado.JOGANDO:
			Interface.notificar(texto, "ruim")
	elif melhorou:
		_avisos_dados.erase(id)


func _dia(_numero: int) -> void:
	_ganho_hoje.clear()
	var a: Dictionary = regras().abandono
	for nome: String in a:
		if not em_queda(nome):
			continue
		var parado := dias_sem_praticar(nome)
		var novo := maxf(a[nome].piso, atributo(nome) - a[nome].queda)
		mudar_atributo(nome, novo - atributo(nome))
		if parado == int(a[nome].carencia) + 1 and nome in ["forca", "resistencia"] and Jogo.estado == Jogo.Estado.JOGANDO:
			Interface.notificar("%d dias sem treinar. %s caindo." % [parado, regras().nomes_atributos[nome]], "ruim")


func _servico_iniciado(turno: Dictionary) -> void:
	if turno.has("inicio") and Relogio.minutos <= int(turno.inicio):
		praticar("disciplina", regras().servico.pontual_disciplina)


func _faltou(_turno: Dictionary) -> void:
	mudar_estresse(regras().servico.falta_estresse)
	mudar_atributo("disciplina", regras().servico.falta_disciplina)


# --- Sono ---

## 1,0 = sono bom. Fome ou estresse alto atrapalham.
func qualidade_sono() -> float:
	return (0.8 if fome < _l.sono_ruim_fome else 1.0) * (0.8 if estresse > _l.sono_ruim_estresse else 1.0)


## Horas até acordar sozinho, descansado.
func horas_para_descansar() -> float:
	return clampf((98.0 - energia) / (_r.energia_sono * qualidade_sono()), 1.0, regras().sono.maximo_horas)


## Dorme N horas de jogo (tela de transição, recupera energia, avança o relógio). Use com await.
func dormir(horas: float) -> void:
	await dormir_ate(Relogio.minutos + int(roundf(horas * 60.0)))


## Dorme até o minuto total do Relogio. Use com await.
func dormir_ate(alvo: int, texto: String = "") -> void:
	if dormindo or alvo <= Relogio.minutos:
		return
	dormindo = true
	Jogo.travar("sono")
	if Jogo.jogador:
		Jogo.jogador.animar("dormir")
	if texto == "":
		texto = "%s depois" % texto_duracao(alvo - Relogio.minutos)
	await Interface.transicao(_noite.bind(alvo), texto)
	dormindo = false
	Jogo.destravar("sono")
	if Jogo.jogador:
		Jogo.jogador.animar("parado")
	if Jogo.estado == Jogo.Estado.JOGANDO:
		Eventos.acordou.emit()


func _noite(alvo: int) -> void:
	var inicio := Relogio.minutos
	while Relogio.minutos < alvo and Jogo.estado == Jogo.Estado.JOGANDO:
		Relogio.avancar(mini(15, alvo - Relogio.minutos))
	Eventos.dormiu.emit((Relogio.minutos - inicio) / 60.0)


static func texto_duracao(minutos: int) -> String:
	if minutos < 60:
		return "%d min" % minutos
	var resto := "" if minutos % 60 == 0 else " %02d" % (minutos % 60)
	return "%d h%s" % [minutos / 60, resto]


## Só apaga de cansaço quem está de folga, a pé e sem nada acontecendo.
func _pode_apagar() -> bool:
	return Jogo.controle_livre() and not dormindo and not em_servico() and not _em_abordagem \
		and Jogo.jogador != null and Jogo.jogador.veiculo == null and sistema("Combate").arma_atual == ""


## Chamado uma vez por crise: um salto longo do relógio passa por centenas de minutos sem energia no mesmo quadro.
func _apagar() -> void:
	_apagao_pendente = false
	if energia > 0.0 or not _pode_apagar():
		return
	var s: Dictionary = regras().sono
	await dormir_ate(Relogio.minutos + int(s.apagao_horas) * 60, "Você apagou de cansaço")
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	mudar_estresse(s.apagao_estresse)
	mudar_saude(s.apagao_saude)
	Interface.notificar("Você dormiu onde caiu. O corpo reclama.", "ruim")


# --- Dinheiro ---

## Débito devolve false (sem cobrar) se não houver saldo.
func pagar(valor: float, motivo: String) -> bool:
	if dinheiro < valor:
		return false
	receber(-valor, motivo)
	return true


func receber(valor: float, motivo: String) -> void:
	dinheiro = snappedf(dinheiro + valor, 0.01)
	contas.anotar(valor, motivo)
	Eventos.dinheiro_mudou.emit(dinheiro)


## Desconto no próximo salário (suspensão, dano ao patrimônio...).
func descontar_salario(valor: float, motivo: String) -> void:
	contas.descontos_extra.append([motivo, valor])


static func reais(v: float) -> String:
	var centavos := int(roundf(absf(v) * 100.0))
	var inteiro := str(centavos / 100)
	var i := inteiro.length() - 3
	while i > 0:
		inteiro = inteiro.insert(i, ".")
		i -= 3
	return "%sR$ %s,%02d" % ["-" if v < 0.0 else "", inteiro, centavos % 100]


# --- Salvar ---

func exportar() -> Dictionary:
	return {"energia": energia, "fome": fome, "estresse": estresse, "saude": saude, "dinheiro": dinheiro,
		"atributos": atributos.duplicate(), "faixas": faixas.duplicate(), "faixas_judo": academia.faixa_maxima("judo"), "fadiga": fadiga, "estoque": estoque.duplicate(),
		"marmitas": marmitas_na_mochila, "ultimo_banho": _ultimo_banho, "ultima_pratica": _ultima_pratica.duplicate(),
		"ganho_hoje": _ganho_hoje.duplicate(), "contas": contas.exportar(), "academia": academia.exportar(),
		"farmacia": farmacia.exportar()}


func importar(d: Dictionary) -> void:
	novo_jogo()
	for k: String in ["energia", "fome", "estresse", "saude", "dinheiro", "fadiga"]:
		set(k, float(d.get(k, get(k))))
	for k: String in d.get("atributos", {}):
		atributos[k] = float(d.atributos[k])
	for k: String in d.get("faixas", {}):
		faixas[k] = int(d.faixas[k])
	# O save novo traz a marca "faixas_judo"; sem ela, o judô ainda está no sistema de 5.
	if not d.has("faixas_judo"):
		faixas.judo = JUDO_DE_5_PARA_7[clampi(faixas.judo, 0, 5)]
	if d.has("estoque"):
		estoque.clear()
		for k: String in d.estoque:
			estoque[k] = int(d.estoque[k])
	for k: String in d.get("ultima_pratica", {}):
		_ultima_pratica[k] = int(d.ultima_pratica[k])
	_ganho_hoje = d.get("ganho_hoje", {}).duplicate()
	marmitas_na_mochila = int(d.get("marmitas", 0))
	_ultimo_banho = int(d.get("ultimo_banho", Relogio.minutos))
	contas.importar(d.get("contas", {}))
	academia.importar(d.get("academia", {}))
	farmacia.importar(d.get("farmacia", {}))
