# Equipe — 15 agentes

Nome do agente = endereço no SendMessage. Cada um é dono da sua pasta em `jogo/` e em `fontes_3d/`, escreve o próprio teste, revisa o próprio código e grava o próprio commit.

| Agente | Pasta | Entrega da 0.1 (pronto quando...) |
|---|---|---|
| `pm` | docs, nucleo, cenas, testes comuns | Acompanha todos, resolve conflitos de contrato, mantém `docs/ANDAMENTO.md`, escreve `teste_rotina.gd` (um ciclo completo casa → turno → casa) e mede FPS |
| `jogador` | jogador | Policial com animação fluida (parado/andar/correr misturados), 3ª pessoa com braço de câmera que não atravessa parede, 1ª pessoa, interação com dica na tela, agachar, pular, roupa civil e farda, entrar/sair de veículo |
| `mundo` | mundo | O distrito inteiro: ruas, calçadas, quarteirões com 4 bairros distintos, fachadas dos lugares, praça, comunidade, postes, fiação, placas de rua, ciclo de dia e noite, malha para pedestres |
| `interiores` | interiores | 8 interiores mobiliados com os pontos nomeados e iluminação própria |
| `veiculos` | veiculos | Hatch, sedan, SUV, pickup, van, moto, viatura (SW4 e Duster) e moto ROCAM; direção boa de guiar; trânsito com faróis e faixas; placas Mercosul legíveis; roubados do dia; sirene e giroflex |
| `npcs` | populacao | Corpos civis variados (homem, mulher, idades, tons de pele, roupas) no mesmo esqueleto, pedestres andando pelas calçadas, suspeito, colega PM, todas as reações do contrato |
| `rotina` | vida | Necessidades, atributos, sono, comida, banho, academia, judô/jiu-jitsu com faixas, compras, contas do mês |
| `quartel` | quartel | Escala, calendário, atraso e falta, vestiário, armaria, preleção, colegas com escala própria e convívio, saída com viatura, fim de turno |
| `copom` | copom | Tela do rádio, escolha dos códigos Q, alfabeto fonético, placa, despacho, apoio com efetivo por hora e bairro, pontuação da comunicação |
| `abordagem` | abordagem | Abordar pessoa e veículo, conversa conforme temperamento e atributos, busca, documentos, algema, decisão, excessos |
| `ocorrencias` | ocorrencias | Gerador por bairro e hora, os 9 tipos do GDD jogáveis do começo ao fim, condução ao DP, BO |
| `combate` | combate | Pistola e fuzil (modelo, mira, recuo, recarga), dano, luta corpo a corpo com faixas, refém, avaliação da força, pronto-socorro |
| `carreira` | carreira, audio | Pontos, funções, punições e prisão administrativa, reputação e exposição, ameaça e suborno, padaria e bar, Corregedoria; e todos os sons sintetizados por script |
| `interface` | interface | Menu, HUD, pausa, opções, salvar/carregar, mapa, celular, ficha, painel de escolha, tema visual único, tela de fim de jogo |
| `operacoes` | operacoes | Blitz completa e ROCAM com perseguição |

## Combinados
- Comece já com os contratos provisórios; não espere ninguém. Troque a dependência provisória pela real quando o dono avisar.
- Fale direto com o agente certo por SendMessage, curto e concreto (o que preciso, em qual função, por quê). Só o que mudar o trabalho do outro. Decisão que afeta três ou mais: `pm`.
- Revise o próprio diff antes do commit: caso de borda, nó liberado (`is_instance_valid`), `await` que volta depois de a partida acabar, salvar no meio.
- Um `await` depois do qual `Jogo.estado` mudou precisa sair limpo.
- Ao terminar, mande ao `pm`: o que funciona, como testar, o que falta. Diga a verdade; o que não foi testado, diga que não foi.
