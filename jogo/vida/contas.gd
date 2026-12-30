extends Node
## Salário no 5º dia útil, aluguel, luz com consumo e corte, e o extrato do banco.

## [{"id","nome","valor","vence": dia do Relogio,"multada": bool}]
var abertas: Array[Dictionary] = []
var debito_automatico := false
var luz_cortada := false
## Consumo do mês em reais, somado por banho, TV e fogão.
var consumo := 0.0
var descontos_extra: Array = []
## Movimentos mais recentes primeiro: [{"dia","motivo","valor"}]
var extrato: Array[Dictionary] = []


func _ready() -> void:
	Relogio.dia_passou.connect(_dia)


func regras() -> Dictionary:
	return Dados.ler("res://vida/dados/contas.json")


func novo_jogo() -> void:
	abertas = []
	debito_automatico = false
	luz_cortada = false
	consumo = 0.0
	descontos_extra = []
	extrato = []


func anotar(valor: float, motivo: String) -> void:
	extrato.push_front({"dia": Relogio.dia(), "motivo": motivo, "valor": valor})
	if extrato.size() > int(regras().extrato_max):
		extrato.resize(int(regras().extrato_max))


func gastar_luz(qual: String, quantidade: float = 1.0) -> void:
	consumo += regras().luz[qual] * quantidade


func data_do_dia(dia: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(Relogio.INICIO_UNIX + dia * 86400)


func texto_dia(dia: int) -> String:
	var d := data_do_dia(dia)
	return "%02d/%02d" % [d.day, d.month]


func dia_util(dia: int) -> bool:
	var d := data_do_dia(dia)
	return d.weekday != 0 and d.weekday != 6 and not regras().feriados.has("%02d-%02d" % [d.day, d.month])


## Dia do Relogio em que cai o próximo pagamento (depois de hoje; o de hoje já entrou à meia-noite).
func proximo_salario() -> int:
	var dia := Relogio.dia() + 1
	while not _e_dia_de_salario(dia):
		dia += 1
	return dia


func _e_dia_de_salario(dia: int) -> bool:
	if not dia_util(dia):
		return false
	var uteis := 0
	for i in int(data_do_dia(dia).day):
		uteis += int(dia_util(dia - i))
	return uteis == int(regras().salario.dia_util)


func salario_liquido() -> float:
	var s: Dictionary = regras().salario
	var v: float = s.bruto
	for desconto: Array in s.descontos + descontos_extra:
		v -= desconto[1]
	return maxf(0.0, v)


func conta(id: String) -> Dictionary:
	for c in abertas:
		if c.id == id:
			return c
	return {}


func _dia(dia: int) -> void:
	if Jogo.estado == Jogo.Estado.MENU:
		return
	if _e_dia_de_salario(dia):
		var liquido := salario_liquido()
		Vida.receber(liquido, "Salário")
		Interface.notificar("Salário na conta: %s." % Vida.reais(liquido), "bom")
		descontos_extra.clear()
	var hoje := int(data_do_dia(dia).day)
	var r := regras()
	if hoje == int(r.aluguel.emite):
		_emitir("aluguel", r.aluguel.valor, dia + int(r.aluguel.vence) - hoje)
	if hoje == int(r.luz.emite):
		_emitir("luz", snappedf(r.luz.base + consumo, 0.01), dia + int(r.luz.vence) - hoje)
		consumo = 0.0
	for c: Dictionary in abertas.duplicate():
		if debito_automatico and dia >= int(c.vence) and pagar(c):
			Interface.notificar("%s em débito automático: %s." % [c.nome, Vida.reais(c.valor)])
			continue
		_cobrar(c, dia)


func _emitir(id: String, valor: float, vence: int) -> void:
	var nome: String = regras()[id].nome
	abertas.append({"id": id, "nome": nome, "valor": valor, "vence": vence, "multada": false})
	Interface.notificar("%s: %s, vence %s." % [nome, Vida.reais(valor), texto_dia(vence)])


func _cobrar(c: Dictionary, dia: int) -> void:
	var atraso := dia - int(c.vence)
	if atraso <= 0:
		return
	var r: Dictionary = regras()[c.id]
	if not c.multada:
		c.multada = true
		c.valor = snappedf(c.valor * (1.0 + r.multa), 0.01)
		Interface.notificar("%s venceu. Com multa: %s." % [c.nome, Vida.reais(c.valor)], "ruim")
	if c.id == "aluguel" and atraso % int(r.cobranca_dias) == 0:
		Vida.mudar_estresse(r.estresse_cobranca)
		Interface.notificar("Dona Cida cobrou o aluguel de novo.", "ruim")
	if c.id == "luz" and atraso >= int(r.corte_dias) and not luz_cortada:
		luz_cortada = true
		c.valor += r.religacao
		Interface.notificar("Cortaram a luz da sua casa.", "ruim")


func pagar(c: Dictionary) -> bool:
	if not abertas.has(c) or not Vida.pagar(c.valor, c.nome):
		return false
	abertas.erase(c)
	if c.id == "luz" and conta("luz").is_empty():
		luz_cortada = false
	return true


func exportar() -> Dictionary:
	return {"abertas": abertas.duplicate(true), "debito_automatico": debito_automatico, "luz_cortada": luz_cortada,
		"consumo": consumo, "descontos_extra": descontos_extra.duplicate(true), "extrato": extrato.duplicate(true)}


func importar(d: Dictionary) -> void:
	novo_jogo()
	debito_automatico = d.get("debito_automatico", false)
	luz_cortada = d.get("luz_cortada", false)
	consumo = float(d.get("consumo", 0.0))
	descontos_extra = d.get("descontos_extra", []).duplicate(true)
	for c: Dictionary in d.get("abertas", []):
		abertas.append(c.duplicate())
	for m: Dictionary in d.get("extrato", []):
		extrato.append(m.duplicate())
