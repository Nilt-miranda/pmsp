extends Node
## Barramento de sinais. Sistemas se comunicam por aqui em vez de se referenciarem direto.
## Só o PM acrescenta sinais. `oc` = Dictionary de ocorrência; `npc`/`veiculo` = nós dos contratos.

signal jogo_iniciado(novo: bool)
signal fim_de_jogo(motivo: String)
signal jogador_pronto(jogador: Node3D)
# Lugares
signal interior_entrou(id: String)
signal interior_saiu(id: String)
signal bairro_mudou(id: String)
# Vida
signal acordou()
signal dormiu(horas: float)
signal atributo_mudou(nome: String, valor: float)
signal dinheiro_mudou(valor: float)
# Serviço
signal servico_iniciado(turno: Dictionary)
signal servico_encerrado(resumo: Dictionary)
signal falta_no_servico(turno: Dictionary)
signal farda_mudou(fardado: bool)
# Ocorrências
signal ocorrencia_criada(oc: Dictionary)
signal ocorrencia_aceita(oc: Dictionary)
signal ocorrencia_chegada(oc: Dictionary)
signal ocorrencia_encerrada(oc: Dictionary, resultado: Dictionary)
# Rádio
signal radio_transmitido(quem: String, texto: String)
signal placa_consultada(placa: String, resultado: Dictionary)
signal apoio_solicitado(pedido: Dictionary)
signal apoio_chegou(pedido: Dictionary)
# Abordagem e pessoas
signal abordagem_iniciada(alvo: Node3D)
signal abordagem_encerrada(alvo: Node3D, resultado: Dictionary)
signal npc_detido(npc: Node3D)
signal npc_ferido(npc: Node3D, autor: Node, contexto: Dictionary)
signal npc_morto(npc: Node3D, autor: Node, contexto: Dictionary)
# Combate
signal arma_sacada(arma: String)
signal tiro_disparado(autor: Node, origem: Vector3)
signal jogador_ferido(dano: float, autor: Node)
signal jogador_caiu(motivo: String)
# Veículos
signal veiculo_entrou(veiculo: Node3D)
signal veiculo_saiu(veiculo: Node3D)
signal colisao_veiculo(veiculo: Node3D, com: Node, forca: float)
# Carreira
signal pontos_mudaram(delta: int, motivo: String, total: int)
signal punicao_aplicada(punicao: Dictionary)
signal promovido(funcao: String)
signal reputacao_mudou(bairro: String, valor: float)
signal operacao_iniciada(tipo: String)
signal operacao_encerrada(tipo: String, resumo: Dictionary)
