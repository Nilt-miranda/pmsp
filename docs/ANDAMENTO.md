# Andamento — versão 0.1
Mantido pelo `pm`. Só entra como "funciona" o que rodou. Última rodada: 28/12, sobre o commit 18090de.

| Área | Funciona (verificado) | Falta | Defeitos abertos |
|---|---|---|---|
| núcleo (`pm`) | Partida nova, entrar e sair de interior, salvar e carregar, voltar a uma fotografia da partida (4 testes) | — | — |
| mundo | Ruas, calçadas, semáforo, malha de pedestres, portas, bairros (6 testes) | Prédios de verdade (hoje são volumes provisórios) | — |
| interiores | Porta de entrada e de saída da casa e do batalhão, usadas no ciclo completo | Mobília; conferir os 8 por foto | — |
| npcs | O dono relata os métodos do contrato prontos; o `pm` ainda não rodou o teste | Corpos civis próprios, pedestres andando sozinhos | Passagem para interiores em investigação pelo dono |
| carreira / áudio | Sons no commit | Carreira; **ninguém ouviu os sons ainda, falta ouvido humano** | — |
| rotina, interface, combate, jogador, veiculos, quartel, copom, abordagem, ocorrencias, operacoes | — | Em trabalho, sem versão verificada pelo `pm` | — |

## Ciclo completo (`testar --gravado rotina`)
Passa nas 5 etapas já exigidas: acordar, sair de casa, entrar no batalhão, voltar para casa, salvar e carregar.
Pendentes, à espera dos donos: comer, dormir (`rotina`); farda, armaria, preleção, saída com viatura, fim de turno (`quartel`); embarcar, roubados do dia (`veiculos`); ocorrência (`ocorrencias`, `copom`); resposta de menu pelo texto (`interface`).

## Desempenho (GTX 1650, 1920x1080, alvo 60 médio e 45 no pior 1%)
| Quando | O que havia na cena | Dia | Noite |
|---|---|---|---|
| 28/12 | Só o distrito provisório, **sem trânsito nem pedestres** | 292 / 57 | 280 / 149 |

Ainda não vale como resultado: falta a carga de verdade. Houve um engasgo de 117 ms no começo do trajeto de dia; causa não investigada.
