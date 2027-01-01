# Versão 0.4 — quatro lugares novos
Pedido do diretor em 31/12, ok dado em 01/01. Etapa 2 de `PROPOSTA_LUGARES.md`. **Só estes quatro.** Oficina, escola, terminal e banco ficam para depois.

## Regra
O mapa não cresce: cada lugar ocupa o terreno de prédios comuns, já marcado em `dados/mapa.json` (só o PM mexe nele). Lugar sem função não entra. Sem recurso baixado da internet, sem marca real: nomes e placas inventados.

| id | Nome | Onde | Serve para |
|---|---|---|---|
| `posto` | Posto Sabiá | Vila Aurora, Av. Nove de Julho Nova, esquina com a Rua Sabará | Abastecer a viatura; quem foge sem pagar; roubo ao caixa |
| `estacionamento` | Estacionamento Lisboa | Centro, Rua Coronel Lisboa | Ronda de placas (um roubado pode estar ali); furto de dentro do carro |
| `quadra` | Quadra da Vila | Vila Operária, Rua das Palmeiras, de frente para o Morro do Sabiá | Jogo à noite e no fim de semana; briga, som alto, conversa com moradores |
| `farmacia` | Farmácia Boa Hora | Centro, Av. Nove de Julho Nova, ao lado do pronto-socorro | Interior pequeno; compras com efeito; furto, roubo, cliente exaltado |

## Contrato (assinaturas fixas; o dono faz o miolo)
| Dono | Função | Promessa |
|---|---|---|
| `mundo` | `Mundo.vagas_do_lugar(id) -> Array[Transform3D]` | Vagas de dentro do terreno, com -Z para a frente do carro: estacionamento de 10 a 14, posto 4 (ao lado das bombas). `[]` para os outros |
| `mundo` | `Mundo.pontos_do_lugar(id) -> Dictionary` | Posições nomeadas no piso: posto `{caixa, bomba_1, bomba_2, entrada, saida}`; estacionamento `{guarita, entrada}`; quadra `{centro, gol_a, gol_b, arquibancada, portao}`; farmácia `{porta}`. `entrada` e `saida` ficam na guia rebaixada |
| `veiculos` | `viatura.combustivel: float` (0 a 1) e `Veiculos.abastecer(v)` | Só viaturas e moto ROCAM. Gasta pela distância: tanque cheio dura uns 3 turnos. **Nunca para o veículo na rua**: na reserva só avisa. Vai no save |
| `veiculos` | `Veiculos.no_lugar(id) -> Array` | Carros parados em cena naquele lugar |
| `npcs` | `Populacao.no_lugar(id) -> Array` | Pessoas daquele lugar em cena agora |
| `ocorrencias` | variações novas (abaixo) por `Ocorrencias.presenciar` e pelo rádio | Cada uma com roteiro, BO e nota |
| `rotina` | `Vida.farmacia` | Balcão da farmácia |

## Primeira leva
| Agente | Tarefa |
|---|---|
| `mundo` | Modelar e montar os quatro no Blender, no estilo da cidade. Posto: cobertura, 2 ilhas de bomba, lojinha fechada com caixa na janela, totem de preço, luz forte à noite. Estacionamento: piso, faixas das vagas, guarita, cancela aberta, muro baixo, placa de preço. Quadra: piso pintado, alambrado com portão aberto, 2 gols/tabelas, arquibancada, refletores acesos à noite. Farmácia: fachada com vitrine e cruz luminosa. Guias rebaixadas onde entra carro, sem poste, árvore ou ponto de ônibus no caminho. Colisão certa. Publicar `vagas_do_lugar` e `pontos_do_lugar`. **O resto da cidade deve ficar o mais igual possível**: evite que o sorteio das outras frentes mude. Medir triângulos e chamadas de desenho antes e depois. |
| `interiores` | Interior da farmácia, uns 9 x 8 m: gôndolas, balcão com caixa, prateleira de remédios atrás, pontos `balcao`, `gondolas`, `gerente` (e os que já são padrão). Avisar o PM quando a cena existir: **é o PM quem liga `interior: true` no mapa**. Até lá teste chamando a cena direto. |
| `veiculos` | Combustível e medidor no painel. Carros parados no estacionamento (menos à noite) e 0 a 2 nas bombas, criados e retirados fora da vista, dentro do limite de carros de hoje. Incluir `estacionamento`, `posto` e `farmacia` nos lugares do roubado parado: no estacionamento ele fica numa vaga de dentro. Carro que sai do posto entra na rua sem bater. |
| `npcs` | Frentista no posto (dia e noite), atendente na guarita (7h às 22h), 4 a 6 pessoas jogando na quadra (17h às 22h e fim de semana à tarde) com bola e movimento simples, 1 ou 2 na arquibancada, balconista e 0 a 2 clientes na farmácia. Só existem com o jogador perto, dentro do limite de pessoas de hoje. Quem joga para e olha quando a viatura encosta. Ninguém vira suspeito pela aparência. |
| `ocorrencias` | `furto_comercio`: variações `posto_sem_pagar` (carro sai da bomba sem pagar; placa vista em parte) e `farmacia`. Tipo novo `roubo_comercio` (posto e farmácia): autor já saiu, ou ainda lá dentro e se entrega/foge; sem refém. `furto_veiculo` no estacionamento: vidro quebrado, autor por perto ou já longe, às vezes o dono só esqueceu onde parou. `briga_bar` e `perturbacao` na quadra. `perturbacao`: cliente exaltado na farmácia por falta de remédio, que se resolve na conversa. 3 denúncias de rua novas ligadas aos lugares, uma delas sem crime. Nada novo pode tirar a variedade do que já existe: ajuste os pesos. |

## Segunda leva (depois que a primeira gravar o básico)
| Agente | Tarefa |
|---|---|
| `quartel` | Abastecer com a viatura parada na bomba: 5 min, com uma fala. Colega sugere abaixo de um quarto. Entregar a viatura na reserva rende só um comentário do próximo turno. Cartão de patrulha passa a usar os lugares novos. |
| `rotina` | Balcão da farmácia: 4 ou 5 itens sem receita, com preço e efeito pequeno e claro (curativo depois de machucado, analgésico, soro, vitamina). Nada de estimulante nem remédio controlado. Horário de funcionamento. |
| `interface` | Lugares novos no mapa e no minimapa, com a letra/cor certas; medidor de combustível junto da velocidade; lista de lugares cabendo na tela. |
| `pm` | Por último: teste de um turno passando pelos quatro, as ocorrências novas de ponta a ponta, CONTRATOS, GDD, ANDAMENTO. |

## Como trabalhar
- **Grave primeiro o contrato funcionando no caso simples**, em commit, e avise quem depende por SendMessage. Endereços em `capturas/enderecos.txt`. Depois aprofunde.
- O PC tem pouca memória livre e o diretor pode estar usando: uma chamada do `jogo.py` por vez por agente, nunca `tudo` nem `desempenho`, nunca encerre processo que você não abriu.
- Não edite arquivo de outro dono. Aparência se confere olhando foto, de dia e de noite. Commit só dos seus arquivos, com `jogo.py salvar`, sem linha de coautoria.
- Teste que falha uma vez e passa na outra **não é acaso até provar**: ache a causa antes de repetir.
- Os testes antigos da sua área continuam passando, sem afrouxar. O diretor joga a cópia fechada da 0.3: nada do que você fizer atrapalha a partida dele.
- Resposta final em até 12 linhas: o que ficou pronto, testes com resultado, o que NÃO foi conferido, defeitos abertos.
