extends RefCounted
## Sorteio de quem é a pessoa. A aparência é sorteada sem olhar papel, antecedentes nem temperamento:
## aparência nunca é pista de culpa.

const NOMES_M := ["João", "José", "Antônio", "Francisco", "Carlos", "Paulo", "Lucas", "Mateus", "Gabriel", "Rafael",
	"Marcos", "Luiz", "Felipe", "Bruno", "Diego", "Rodrigo", "Anderson", "Wellington", "Edson", "Cícero", "Severino",
	"Vinícius", "Thiago", "Leandro", "Fábio", "Ricardo", "Kleber", "Osvaldo", "Hiroshi", "Samuel", "Caio", "Jonas",
	"Everton", "Gilberto", "Nelson", "Renato", "Ígor", "Davi", "Murilo", "Valdir", "Ailton", "Emerson"]
const NOMES_F := ["Maria", "Ana", "Francisca", "Antônia", "Adriana", "Juliana", "Márcia", "Fernanda", "Patrícia", "Aline",
	"Camila", "Bruna", "Jéssica", "Letícia", "Amanda", "Vanessa", "Luciana", "Sônia", "Rosângela", "Cláudia", "Débora",
	"Beatriz", "Larissa", "Tatiane", "Simone", "Priscila", "Raquel", "Helena", "Yumi", "Ivone", "Marlene", "Zilda",
	"Cristiane", "Eliane", "Mariana", "Isabela", "Renata", "Sueli", "Neusa", "Michele", "Talita", "Lívia"]
const SOBRENOMES := ["Silva", "Santos", "Oliveira", "Souza", "Rodrigues", "Ferreira", "Alves", "Pereira", "Lima", "Gomes",
	"Costa", "Ribeiro", "Martins", "Carvalho", "Almeida", "Lopes", "Soares", "Fernandes", "Vieira", "Barbosa", "Rocha",
	"Dias", "Nascimento", "Andrade", "Moreira", "Nunes", "Marques", "Machado", "Mendes", "Freitas", "Cardoso", "Ramos",
	"Teixeira", "Araújo", "Batista", "Campos", "Tanaka", "Rossi", "Bezerra", "Cavalcante", "Haddad", "Moura", "Xavier"]
const NOMES_GUERRA := ["ANDRADE", "MOREIRA", "TAVARES", "NOGUEIRA", "BARROS", "PRADO", "SIQUEIRA", "CAMARGO", "VIANA",
	"AZEVEDO", "FARIAS", "PACHECO", "QUEIROZ", "MACEDO", "TOLEDO", "SAMPAIO", "BRAGA", "DUARTE"]
const TEMPERAMENTOS := {"calmo": 46, "nervoso": 20, "folgado": 14, "agressivo": 6, "assustado": 14}
const COOPERACAO := {"calmo": 76.0, "nervoso": 58.0, "folgado": 38.0, "agressivo": 24.0, "assustado": 66.0}
const OFICIOS := ["ajudante de pedreiro", "auxiliar de limpeza", "vendedor", "motorista de aplicativo", "estudante",
	"atendente", "porteiro", "autônomo", "cozinheiro", "técnico de enfermagem", "eletricista", "desempregado",
	"entregador", "costura", "auxiliar administrativo", "mecânico", "professor", "manicure", "operador de caixa"]
const BOLSO := ["carteira", "celular", "chaves de casa", "bilhete de ônibus", "maço de cigarro", "isqueiro", "fone de ouvido",
	"cartão do banco", "guarda-chuva dobrável", "garrafa de água", "receita médica", "marmita", "carregador de celular",
	"terço", "caderneta", "bala de hortelã", "recibo do mercado", "R$ 40 em dinheiro", "R$ 120 em dinheiro"]
const ANTECEDENTES := ["furto simples", "receptação", "lesão corporal leve", "ameaça", "porte de droga para uso",
	"dirigir sem habilitação", "desacato", "tráfico de drogas", "roubo", "dano ao patrimônio"]
const MOTIVOS := ["roubo", "furto qualificado", "tráfico de drogas", "pensão alimentícia em atraso", "receptação",
	"não voltou da saída temporária", "lesão corporal"]
## Combinado com `abordagem`: qualquer outro texto em ficha.itens é item lícito.
const ILICITOS := ["porcao_consumo", "porcoes_venda", "celular_roubado", "objeto_furtado", "chave_micha", "documento_falso"]
const PALETA := {"pele": 7, "cabelo": 8, "cima": 14, "baixo": 8, "calcado": 5}


static func gerar(papel: String, bairro: String) -> Dictionary:
	var genero := "f" if randf() < (0.2 if papel == "suspeito" else 0.5) else "m"
	var temperamento: String = _pesado(TEMPERAMENTOS)
	var idade := _idade(papel)
	var f := {"id": randi(), "nome": nome(genero), "idade": idade, "genero": genero,
		"documento": documento() if randf() < 0.9 else "", "papel": papel, "oficio": OFICIOS.pick_random(),
		"temperamento": temperamento, "procurado": false, "motivo_procurado": "", "antecedentes": [], "armado": "",
		"embriaguez": 0.0, "itens": [], "sinais": [],
		"cooperacao": clampf(COOPERACAO[temperamento] + randf_range(-14, 14), 0, 100), "conhece_jogador": false,
		"bairro": bairro, "reacao_forcada": "", "aparencia": {}}
	if f.oficio == "estudante" and idade > 34:
		f.oficio = "autônomo"
	if idade > 66:
		f.oficio = "aposentadoria"
	f.embriaguez = _embriaguez(bairro)
	for i in randi_range(1, 4):
		var coisa: String = BOLSO.pick_random()
		if not f.itens.has(coisa):
			f.itens.append(coisa)
	match papel:
		"suspeito":
			_ficha_suspeito(f)
		"policial":
			f.nome_guerra = NOMES_GUERRA.pick_random()
			f.nome = f.nome.get_slice(" ", 0) + " " + String(f.nome_guerra).capitalize()
			f.merge({"documento": documento(), "oficio": "policial militar", "armado": "pistola", "embriaguez": 0.0, "cooperacao": 90.0, "itens": []}, true)
		"comerciante":
			f.oficio = "comerciante"
			f.embriaguez = 0.0
		"civil":
			# Gente comum: poucos com passagem antiga, raríssimos com pendência.
			if randf() < 0.07:
				f.antecedentes.append(_passagem())
			if randf() < 0.012:
				_procurar(f)
			if randf() < 0.02:
				f.itens.append("porcao_consumo")
	return f


static func _ficha_suspeito(f: Dictionary) -> void:
	f.cooperacao = clampf(f.cooperacao - 12.0, 0, 100)
	if randf() < 0.55:
		for i in randi_range(1, 3):
			f.antecedentes.append(_passagem())
	if randf() < 0.2:
		_procurar(f)
	if randf() < 0.28:
		f.armado = ["faca", "faca", "revolver", "pistola"].pick_random()
	if randf() < 0.45:
		f.itens.append(ILICITOS.pick_random())


static func _procurar(f: Dictionary) -> void:
	f.procurado = true
	f.motivo_procurado = MOTIVOS.pick_random()


static func _passagem() -> String:
	return "%s (%d)" % [ANTECEDENTES.pick_random(), randi_range(2019, 2029)]


static func nome(genero: String) -> String:
	var a: String = SOBRENOMES.pick_random()
	var b: String = SOBRENOMES.pick_random()
	var n: String = (NOMES_F if genero == "f" else NOMES_M).pick_random()
	return "%s %s" % [n, a] if a == b else "%s %s %s" % [n, a, b]


## Registro inventado do distrito ("VA"); não segue o formato de nenhum documento real.
static func documento() -> String:
	return "VA-%04d-%s%d" % [randi_range(0, 9999), char(65 + randi() % 26), randi_range(10, 99)]


static func _idade(papel: String) -> int:
	if papel == "policial":
		return randi_range(23, 48)
	if papel == "suspeito":
		return clampi(int(randfn(29, 9)), 18, 62)
	return clampi(int(randfn(38, 16)), 18, 82)


static func _embriaguez(bairro: String) -> float:
	var h := Relogio.hora_decimal()
	var chance := 0.02
	if h >= 20.0 or h < 5.0:
		chance = 0.22
	elif h >= 17.0:
		chance = 0.09
	if Relogio.data().weekday in [0, 5, 6]:
		chance *= 1.6
	if bairro == "vila_operaria":
		chance *= 1.3 # onde fica o bar
	return snappedf(randf_range(0.2, 0.9), 0.01) if randf() < chance else 0.0


## Só olha idade, gênero e id: a mesma pessoa sai sempre com a mesma cara.
## Quem precisar de roupa certa (padeiro, enfermeira) preenche "roupa" antes de criar.
static func aparencia(genero: String, idade: int, id: Variant) -> Dictionary:
	var s := RandomNumberGenerator.new()
	s.seed = hash(id)
	var um := func(lista: Array) -> Variant: return lista[s.randi() % lista.size()]
	var a := {"mochila": s.randf() < (0.3 if idade < 35 else 0.12), "oculos": s.randf() < 0.18 + maxf(0.0, idade - 45) * 0.01,
		"bone": false, "barba": genero == "m" and s.randf() < 0.4, "largura": s.randf_range(0.95, 1.09)}
	for parte in PALETA:
		a["cor_" + parte] = s.randi() % PALETA[parte]
	a.cor_cabelo = s.randi() % 3 if a.cor_pele >= 4 else mini(s.randi() % 6, s.randi() % 6)
	a.rosto = s.randi() % 12
	if genero == "f":
		a.altura = s.randf_range(0.9, 0.98)
		a.roupa = um.call(["camiseta_calca", "camiseta_calca", "social", "vestido", "camiseta_bermuda", "uniforme"])
		a.cabelo = um.call(["longo", "longo", "rabo", "coque", "chanel", "cacheado", "curto"])
	else:
		a.altura = s.randf_range(0.95, 1.03)
		a.roupa = um.call(["camiseta_calca", "camiseta_calca", "camiseta_bermuda", "camiseta_bermuda", "social", "uniforme"])
		a.cabelo = um.call(["curto", "curto", "raspado", "medio", "cacheado", "calvo" if idade > 40 else "curto"])
		a.bone = s.randf() < 0.22
	if idade >= 58 and s.randf() < 0.85:
		a.cor_cabelo = 6 + s.randi() % 2 # grisalho ou branco
	return a


static func _pesado(pesos: Dictionary) -> String:
	var total := 0
	for k in pesos:
		total += pesos[k]
	var r := randi() % total
	for k in pesos:
		r -= pesos[k]
		if r < 0:
			return k
	return pesos.keys()[0]
