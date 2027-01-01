extends RefCounted
## Casos presos a um lugar do mapa (posto, estacionamento, quadra, farmácia): onde e quando cada variação cabe.
## O roteiro que tem casos assim declara const LUGARES := {variação: [ids]}; o resto das variações nasce em qualquer calçada.

## [abre, fecha] e, se houver, [abre, fecha] de sábado e domingo.
const HORAS := {"posto": [[0, 24]], "estacionamento": [[7, 22]], "quadra": [[17, 22], [14, 22]], "farmacia": [[7, 22]]}
## Mais perto que isso a cena nasceria na frente do jogador.
const LONGE := 110.0


static func da_variacao(script: GDScript, variacao: String) -> Array:
	return script.get_script_constant_map().get("LUGARES", {}).get(variacao, [])


static func aberto(id: String) -> bool:
	var fim_de_semana: bool = int(Relogio.data().weekday) in [0, 6]
	var h: Array = HORAS[id][-1 if fim_de_semana else 0]
	return Relogio.hora() >= int(h[0]) and Relogio.hora() < int(h[1])


## Calçada em frente à porta: é o endereço da ocorrência.
static func calcada(id: String) -> Vector3:
	var l := Dados.lugar(id)
	return Mundo.calcada_perto(Dados.vetor(l.porta) + Dados.vetor(l.frente) * 2.0)


static func longe_do_jogador(id: String) -> bool:
	return Jogo.jogador == null or Mundo.em_interior() or Jogo.jogador.global_position.distance_to(calcada(id)) > LONGE


## Aberto agora, naquele bairro ("" = qualquer um) e, se `longe`, sem o jogador por perto?
static func cabe(id: String, bairro: String, longe: bool) -> bool:
	return aberto(id) and (bairro == "" or Mundo.bairro_em(calcada(id)) == bairro) and (not longe or longe_do_jogador(id))


## Pesos das variações que cabem agora naquele bairro. `longe`: só lugares onde o jogador não está.
static func pesos(script: GDScript, bairro: String, longe := false) -> Dictionary:
	var r := {}
	for v: String in script.VARIACOES:
		var ids := da_variacao(script, v)
		if ids.is_empty() or ids.any(func(id: String) -> bool: return cabe(id, bairro, longe)):
			r[v] = script.VARIACOES[v]
	return r


## Lugar da variação: o mais perto de `pos`, se for dada; senão um do bairro, aberto e longe do jogador; senão qualquer um.
## "" se ela não tem lugar.
static func escolher(script: GDScript, variacao: String, bairro: String, pos: Variant) -> String:
	var ids := da_variacao(script, variacao).duplicate()
	if ids.is_empty():
		return ""
	if pos is Vector3:
		ids.sort_custom(func(a: String, b: String) -> bool: return calcada(a).distance_to(pos) < calcada(b).distance_to(pos))
		return ids[0]
	for de_onde: String in [bairro, ""]:
		var bons := ids.filter(func(id: String) -> bool: return cabe(id, de_onde, true))
		if not bons.is_empty():
			return bons.pick_random()
	return ids.pick_random()
