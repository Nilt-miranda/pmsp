extends "res://vida/pontos.gd"
## Casa: cama com despertador, geladeira, fogão, chuveiro, TV, guarda-roupa e a mesa das contas.

const Despertador := preload("res://vida/telas/despertador.gd")
const Banco := preload("res://vida/telas/banco.gd")


func ligar_pontos(id: String) -> void:
	if id != "casa":
		return
	ligar("cama", "Dormir", deitar)
	ligar("geladeira", "Abrir a geladeira", abrir_geladeira)
	ligar("fogao", "Cozinhar", cozinhar)
	ligar("chuveiro", "Tomar banho", tomar_banho)
	ligar("tv", "Ver TV", ver_tv)
	ligar("guarda_roupa", "Trocar de roupa", trocar_roupa)
	ligar("mesa", "Ver as contas", ver_contas)


# --- Cama ---

## O que o despertador propõe: {"alvo": minuto total, "inicio": início do próximo turno ou -1}.
func sugestao() -> Dictionary:
	var s: Dictionary = Vida.regras().sono
	var agora := Relogio.minutos
	var inicio := int(Vida.sistema("Quartel").proximo_turno().get("inicio", -1))
	var dia_folga := Relogio.dia() + (0 if Relogio.hora() < int(s.hora_folga) - 2 else 1)
	var alvo := dia_folga * 1440 + int(s.hora_folga) * 60
	if inicio > agora:
		var para_turno := inicio - int(s.antecedencia_turno_min)
		if para_turno <= agora + 15:
			para_turno = maxi(agora + 15, inicio - 30)
		alvo = mini(alvo, para_turno)
	return {"alvo": alvo, "inicio": inicio if inicio > agora else -1}


static func hora_de(minutos: int) -> String:
	return "%02d:%02d" % [minutos % 1440 / 60, minutos % 60]


func deitar() -> void:
	var s := sugestao()
	var alvo := int(s.alvo)
	var descanso := int(Vida.horas_para_descansar() * 60.0)
	var turno := "Sem turno marcado."
	if s.inicio >= 0:
		turno = "Próximo turno: %s, %s." % [Vida.academia.texto_dia_relativo(s.inicio), hora_de(s.inicio)]
	# Estimativa: arredonda para a meia hora mais próxima.
	var acorda := int(roundf((Relogio.minutos + descanso) / 30.0)) * 30
	var perde: bool = s.inicio >= 0 and Relogio.minutos + descanso > int(s.inicio)
	var r := await Interface.escolher("Cama", "São %s. %s" % [Relogio.texto_hora(), turno], [
		{"texto": "Dormir até %s" % hora_de(alvo), "dica": "Despertador ligado, %s de sono." % Vida.texto_duracao(alvo - Relogio.minutos)},
		{"texto": "Dormir sem despertador", "dica": "Acorda descansado, lá pelas %s.%s" % [hora_de(acorda), " Vai perder a hora." if perde else ""]},
		{"texto": "Cochilar uma hora"},
		{"texto": "Acertar o despertador"}], 0.0, true)
	if r < 0 or r > 3 or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	if r == 3:
		var escolhido: Variant = await perguntar(Despertador.new(alvo, s.inicio))
		if not escolhido is int or Jogo.estado != Jogo.Estado.JOGANDO:
			return
		alvo = escolhido
	posicionar("cama", "dormir")
	await dormir_com(["despertador", "livre", "cochilo", "despertador"][r], alvo, s.inicio)
	levantar("cama")


## modo: "despertador" (até `alvo`), "livre" (acorda descansado) ou "cochilo" (1 h).
func dormir_com(modo: String, alvo: int, inicio_turno: int) -> void:
	var s: Dictionary = Vida.regras().sono
	var foi_deitar := Relogio.minutos
	match modo:
		"despertador":
			await Vida.dormir_ate(alvo)
			await _sonecas(s)
		"livre":
			await Vida.dormir(Vida.horas_para_descansar())
		"cochilo":
			await Vida.dormir(1.0)
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	var agora := Relogio.minutos
	if inicio_turno > foi_deitar and agora > inicio_turno - int(s.margem_atraso_min):
		Vida.mudar_estresse(s.estresse_perdeu_hora)
		Vida.mudar_atributo("disciplina", s.disciplina_perdeu_hora)
		if agora >= inicio_turno:
			Interface.notificar("Você perdeu a hora. O turno começou às %s." % hora_de(inicio_turno), "ruim")
		else:
			Interface.notificar("Em cima da hora: faltam %d min para o turno." % (inicio_turno - agora), "ruim")
	else:
		Interface.notificar("%s. %s" % [Relogio.texto_hora(), _como_acordou()])


func _como_acordou() -> String:
	if Vida.energia >= 85.0:
		return "Dormiu bem."
	return "Dormiu pouco." if Vida.energia < 55.0 else "Dá para o gasto."


## Quem dormiu pouco ganha a tentação da soneca, e ela custa disciplina e tempo.
func _sonecas(s: Dictionary) -> void:
	for i in int(s.sonecas_max):
		if Vida.energia >= s.energia_soneca or Jogo.estado != Jogo.Estado.JOGANDO:
			return
		var r := await Interface.escolher("Despertador, %s" % Relogio.texto_hora(), "O corpo pede cama.",
			[{"texto": "Levantar"}, {"texto": "Mais %d minutos" % int(s.soneca_min)}])
		if r != 1 or Jogo.estado != Jogo.Estado.JOGANDO:
			return
		Vida.mudar_atributo("disciplina", s.disciplina_soneca)
		await Vida.dormir_ate(Relogio.minutos + int(s.soneca_min))


# --- Cozinha ---

func tem(id: String) -> int:
	return int(Vida.estoque.get(id, 0))


func gastar(id: String, quantos: int = 1) -> void:
	Vida.estoque[id] = maxi(0, tem(id) - quantos)
	if Vida.estoque[id] == 0:
		Vida.estoque.erase(id)


func abrir_geladeira() -> void:
	var itens: Dictionary = Vida.comidas().itens
	var ids: Array[String] = []
	var opcoes: Array[Dictionary] = []
	for id: String in itens:
		if not itens[id].has("fome") or tem(id) <= 0:
			continue
		var sem_luz: bool = itens[id].get("usa_luz", false) and Vida.contas.luz_cortada
		ids.append(id)
		opcoes.append({"texto": "%s (%d)" % [itens[id].nome, tem(id)], "dica": _efeito(itens[id]),
			"bloqueada": "Sem luz para esquentar." if sem_luz else ""})
	if tem("marmita") > 0:
		ids.append("levar")
		opcoes.append({"texto": "Levar uma marmita na mochila", "dica": "Para comer no serviço, pela ficha (Tab)."})
	if ids.is_empty():
		Interface.notificar("Nada pronto na geladeira. O Mercado Bom Dia fica na avenida.", "ruim")
		return
	var ingredientes := _ingredientes()
	var r := await Interface.escolher("Geladeira", "Para cozinhar: %s." % ingredientes if ingredientes != "" else "", opcoes, 0.0, true)
	if r < 0 or r >= ids.size() or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	if ids[r] == "levar":
		gastar("marmita")
		Vida.marmitas_na_mochila += 1
		Interface.notificar("Marmita na mochila.", "bom")
		return
	gastar(ids[r])
	Audio.tocar("comer")
	await Interface.transicao(func() -> void: Vida.comer(ids[r]))


func _ingredientes() -> String:
	var itens: Dictionary = Vida.comidas().itens
	var nomes: PackedStringArray = []
	for id: String in itens:
		if not itens[id].has("fome") and tem(id) > 0:
			nomes.append("%s (%d)" % [itens[id].nome.to_lower(), tem(id)])
	return ", ".join(nomes)


func _efeito(d: Dictionary) -> String:
	var tamanho := "Um belisco" if d.fome < 12 else ("Um lanche" if d.fome < 30 else "Uma refeição")
	return "%s, %d min." % [tamanho, int(d.minutos)]


func falta_para(receita: Dictionary) -> PackedStringArray:
	var falta: PackedStringArray = []
	for id: String in receita.usa:
		if tem(id) < int(receita.usa[id]):
			falta.append(Vida.comidas().itens[id].nome.to_lower())
	return falta


func cozinhar() -> void:
	var receitas: Dictionary = Vida.comidas().receitas
	# O que dá para fazer agora vem primeiro.
	var ids: Array[String] = []
	var depois: Array[String] = []
	for id: String in receitas:
		(ids if falta_para(receitas[id]).is_empty() else depois).append(id)
	ids.append_array(depois)
	var opcoes: Array[Dictionary] = []
	for id in ids:
		var falta := falta_para(receitas[id])
		var sobra := int(receitas[id].rende) - 1
		opcoes.append({"texto": receitas[id].nome,
			"dica": _efeito(receitas[id]) + ("" if sobra == 0 else " Sobra para %d %s." % [sobra, "marmita" if sobra == 1 else "marmitas"]),
			"bloqueada": "" if falta.is_empty() else "Falta %s." % ", ".join(falta)})
	var r := await Interface.escolher("Fogão", "", opcoes, 0.0, true)
	if r < 0 or r >= ids.size() or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	Audio.tocar("talher")
	await Interface.transicao(fazer_receita.bind(ids[r]), receitas[ids[r]].nome)


func fazer_receita(id: String) -> bool:
	var receita: Dictionary = Vida.comidas().receitas[id]
	if not falta_para(receita).is_empty():
		return false
	for item: String in receita.usa:
		gastar(item, int(receita.usa[item]))
	Vida.contas.gastar_luz("fogao")
	Vida.comer(id)
	if int(receita.rende) > 1:
		Vida.estoque["marmita"] = tem("marmita") + int(receita.rende) - 1
	return true


# --- Banho, TV, roupa, contas ---

func tomar_banho() -> void:
	posicionar("chuveiro", "parado")
	Audio.tocar("chuveiro")
	await Interface.transicao(banho_rapido, "Banho gelado" if Vida.contas.luz_cortada else "Banho")
	Audio.parar("chuveiro")
	levantar("chuveiro")


func banho_rapido() -> void:
	var b: Dictionary = Vida.regras().banho
	var vale: bool = Vida.minutos_desde_banho() >= int(b.intervalo_horas) * 60
	Relogio.avancar(int(b.minutos))
	if vale:
		Vida.mudar_energia(b.energia)
		Vida.mudar_estresse(b.estresse * (0.2 if Vida.contas.luz_cortada else 1.0))
	if not Vida.contas.luz_cortada:
		Vida.contas.gastar_luz("banho")
	Vida.tomou_banho()


func ver_tv() -> void:
	if Vida.contas.luz_cortada:
		Interface.notificar("A TV não liga. Cortaram a luz.", "ruim")
		return
	var opcoes: Array[Dictionary] = [{"texto": "Meia hora"}, {"texto": "Uma hora"}, {"texto": "Um filme, duas horas"}]
	var r := await Interface.escolher("TV", "Descansa a cabeça, não o corpo.", opcoes, 0.0, true)
	if r < 0 or r > 2 or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	var minutos: int = [30, 60, 120][r]
	posicionar("tv", "sentar" if marcador("tv_uso") else "parado")
	await Interface.transicao(assistir.bind(minutos), Vida.texto_duracao(minutos) + " de TV")
	levantar("tv")


func assistir(minutos: int) -> void:
	var t: Dictionary = Vida.regras().tv
	Relogio.avancar(minutos)
	Vida.contas.gastar_luz("tv_hora", minutos / 60.0)
	if Vida.estresse > t.piso:
		Vida.mudar_estresse(maxf(t.piso - Vida.estresse, t.estresse_por_hora * minutos / 60.0))


func trocar_roupa() -> void:
	var j := Jogo.jogador
	var nomes: Array = j.ROUPAS_CIVIS if "ROUPAS_CIVIS" in j else []
	if nomes.is_empty():
		if j.fardado:
			await Interface.transicao(func() -> void: j.vestir(false))
		else:
			Interface.notificar("Você já está à paisana.")
		return
	var opcoes: Array[Dictionary] = []
	for i in nomes.size():
		var atual: bool = not j.fardado and j.roupa_civil == i
		opcoes.append({"texto": str(nomes[i]), "bloqueada": "Já está vestido assim." if atual else ""})
	var r := await Interface.escolher("Guarda-roupa", "", opcoes, 0.0, true)
	if r < 0 or r >= nomes.size() or Jogo.estado != Jogo.Estado.JOGANDO or not is_instance_valid(j):
		return
	await Interface.transicao(func() -> void:
		Relogio.avancar(5)
		if is_instance_valid(j):
			j.escolher_roupa(r))


func ver_contas() -> void:
	Audio.tocar("papel")
	await perguntar(Banco.em_folha())
