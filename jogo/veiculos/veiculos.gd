extends Node
## CONTRATO do agente `veiculos`: carros, motos, viaturas, trânsito, placas, roubados do dia.
##
## Nó de veículo: VehicleBody3D (ou CharacterBody3D para trânsito leve) no grupo "veiculo", com:
##   ficha: Dictionary (ver nova_ficha), motorista: Node3D|null, ocupantes: Array
##   entrar(quem: Node3D, assento: String) -> bool ; sair(quem: Node3D) -> void
##   mandar_encostar() -> void   # obedece ou foge conforme o motorista
##   parado() -> bool ; velocidade_kmh() -> float ; ligar_sirene(sim: bool) -> void

## placa -> ficha
var registro := {}


## situacao: "regular","roubado","furtado","licenciamento_vencido"
func nova_ficha(modelo: String = "hatch") -> Dictionary:
	return {"placa": "ABC1D23", "modelo": modelo, "cor": "prata", "ano": 2020, "proprietario": "", "situacao": "regular"}


## Consulta usada pelo COPOM. {} se a placa não existe.
func consultar_placa(placa: String) -> Dictionary:
	return registro.get(placa.to_upper(), {})


## Cria veículo em jogo. tipo: "hatch","sedan","suv","pickup","van","moto","viatura_sw4"/"viatura_duster","moto_rocam".
func criar(tipo: String, onde: Transform3D, ficha: Dictionary = {}) -> Node3D:
	return null


func perto(pos: Vector3, raio: float) -> Array:
	return get_tree().get_nodes_in_group("veiculo").filter(func(v): return v.global_position.distance_to(pos) <= raio)


## Rota pelas ruas (lista de Vector3 na faixa da direita).
func rota(de: Vector3, para: Vector3) -> PackedVector3Array:
	return PackedVector3Array([de, para])


func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	pass
