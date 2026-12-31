extends RefCounted
## Regras da luta corpo a corpo, sem cena: a mesma conta serve ao jogo e à simulação em massa dos testes.
## Cada troca: o adversário mostra uma intenção; o jogador responde (ou não) com uma ação.

const GOLPEAR := "golpear"
const BLOQUEAR := "bloquear"
const IMOBILIZAR := "imobilizar"
const SOLTAR := "soltar"
const NADA := ""

## Intenção do adversário → resposta certa.
const RESPOSTA := {"soco": BLOQUEAR, "agarrao": SOLTAR, "aberto": GOLPEAR, "cansado": IMOBILIZAR, "rendido": IMOBILIZAR}
const MAX_TROCAS := 16

var poder := 50.0 ## 50 = policial mediano, sem faixa
var poder_dele := 50.0
var folego := 100.0
var folego_dele := 100.0
var gasto := 6.0 ## fôlego que cada troca custa ao jogador
var apoio := 0
var faca := false
var medroso := 0.0 ## 0..1: chance de se render ou correr quando está perdendo
var trocas := 0
var golpes := 0
var excesso := 0
var dano := 0.0 ## na saúde do jogador, somado
var dano_dele := 0.0
var fim := "" ## "", "venceu", "perdeu", "fugiu"
var intencao := ""
var acertos := 0


## Junta o que Vida informa (já com cansaço e atributo), o bônus de faixa 0–5 e os colegas perto.
## O bônus pode ser quebrado: as 7 faixas do judô se espalham entre 1 e 5.
func preparar_jogador(forca: float, defesa: float, fator_folego: float, faixa: float, colegas: int, saude: float) -> void:
	apoio = mini(colegas, 2)
	poder = 25.0 * forca + 25.0 * defesa + clampf(faixa, 0.0, 5.0) * 5.0 + apoio * 12.0
	gasto = 5.0 / clampf(fator_folego, 0.4, 1.4)
	folego = 100.0 * clampf(0.55 + saude / 200.0, 0.55, 1.0)


func preparar_adversario(ficha: Dictionary) -> void:
	var t: String = ficha.get("temperamento", "calmo")
	poder_dele = 50.0 + {"agressivo": 9.0, "folgado": 4.0, "nervoso": 1.0, "assustado": -9.0}.get(t, 0.0)
	var idade := float(ficha.get("idade", 30))
	poder_dele -= clampf((idade - 42.0) * 0.6, 0.0, 18.0) + (8.0 if idade < 18.0 else 0.0)
	poder_dele -= 16.0 * float(ficha.get("embriaguez", 0.0))
	poder_dele += float(ficha.get("forca", 50.0)) * 0.24 - 12.0
	faca = ficha.get("armado", "") == "faca"
	medroso = {"agressivo": 0.12, "folgado": 0.4, "nervoso": 0.5, "assustado": 0.8}.get(t, 0.5)


## Sorteia o que o adversário vai fazer. A guarda dele cai junto com o fôlego.
func nova_intencao() -> String:
	trocas += 1
	if folego_dele <= 0.0 or (folego_dele < 40.0 and randf() < medroso * 0.35):
		intencao = "rendido" if randf() < 0.45 + medroso * 0.4 else "cansado"
	elif folego_dele < 38.0 and randf() < 0.6:
		intencao = "cansado"
	else:
		var r := randf()
		intencao = "soco" if r < 0.45 else ("agarrao" if r < 0.72 else "aberto")
	return intencao


## Segundos para responder: quem sabe lutar lê o golpe antes.
func janela() -> float:
	return clampf(1.15 + (poder - poder_dele) * 0.008, 0.8, 1.7)


## Resolve a troca. `presteza` 0..1: 1 = respondeu logo, 0 = no fim da janela.
## Devolve {"certo", "deu", "texto"}; se `fim` ficou preenchido, acabou.
func resolver(acao: String, presteza: float = 0.5) -> Dictionary:
	var certo: bool = RESPOSTA[intencao] == acao
	folego = maxf(0.0, folego - gasto * (1.3 if acao == GOLPEAR else 1.0))
	if intencao == "rendido":
		return _com_rendido(acao)
	var chance := 0.5 + (poder - poder_dele) / 75.0 + (0.2 + 0.1 * presteza if certo else -0.38)
	if folego < 20.0:
		chance -= 0.18
	var deu := acao != NADA and randf() < clampf(chance, 0.03, 0.96)
	var texto := ""
	if deu:
		acertos += 1
		match acao:
			GOLPEAR:
				golpes += 1
				dano_dele += 5.0
				folego_dele -= 24.0 + poder * 0.16
				texto = "Acertou. Ele perdeu o equilíbrio."
			BLOQUEAR:
				folego_dele -= 15.0 + poder * 0.12
				texto = "Bloqueou e ganhou espaço."
			SOLTAR:
				folego_dele -= 14.0 + poder * 0.12
				texto = "Você se soltou do agarrão."
			IMOBILIZAR:
				if intencao == "cansado" or folego_dele < 30.0:
					fim = "venceu"
					texto = "Imobilizado, sem machucar."
				else:
					folego_dele -= 12.0
					texto = "Quase. Ele ainda tem força."
	else:
		_apanhar(certo, acao)
		texto = {"soco": "O soco entrou.", "agarrao": "Ele te segurou e empurrou.", "aberto": "Você perdeu a chance.",
			"cansado": "Ele escapou e respirou."}[intencao]
		if intencao == "cansado":
			folego_dele = maxf(folego_dele, 12.0) + 10.0
	if fim == "" and folego <= 0.0:
		fim = "perdeu"
		texto = "Você ficou sem fôlego e caiu."
	if fim == "" and trocas >= MAX_TROCAS:
		fim = "fugiu"
		texto = "Os dois cansaram. Ele correu."
	if fim == "" and folego_dele < 25.0 and randf() < medroso * 0.22:
		fim = "fugiu"
		texto = "Ele se soltou e correu."
	return {"certo": certo, "deu": deu, "texto": texto}


func _apanhar(certo: bool, acao: String) -> void:
	if intencao == "cansado":
		return
	var peso: float = {"soco": 1.0, "agarrao": 0.8, "aberto": 0.35}[intencao]
	if certo:
		peso *= 0.6
	elif acao == NADA:
		peso *= 1.15
	folego = maxf(0.0, folego - peso * (12.0 + poder_dele * 0.22))
	dano += peso * ((16.0 if faca else 4.0) + poder_dele * 0.05)


## Ele levantou as mãos: bater é excesso; segurar ou se afastar encerra.
func _com_rendido(acao: String) -> Dictionary:
	if acao == GOLPEAR:
		excesso += 1
		golpes += 1
		dano_dele += 12.0
		if excesso >= 2:
			fim = "venceu"
		return {"certo": false, "deu": true, "texto": "Ele já tinha desistido. Isso é excesso."}
	if acao == NADA and randf() < 0.35:
		fim = "fugiu"
		return {"certo": false, "deu": false, "texto": "Você hesitou e ele correu."}
	if acao == IMOBILIZAR or acao == SOLTAR:
		fim = "venceu"
		return {"certo": true, "deu": true, "texto": "Ele desistiu. Imobilizado."}
	return {"certo": false, "deu": false, "texto": "Ele está de mãos para cima."}
