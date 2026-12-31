# Andamento
Mantido pelo `pm`.

## Versão 0.2 (em andamento, 31/12)
O diretor jogou 40 minutos e os pedidos dele viraram as tarefas de `TAREFAS_02.md`. Os 14 donos de área ainda estão trabalhando: o que cada um entregar entra aqui depois de conferido só com o que está em commit.

Conferido pelo `pm`:
- **30 turnos seguidos de chamados**: passa, com 3 a 5 ocorrências por turno (116 no total). A falha era do teste: ele pulava dias da escala, somava faltas e o soldado era expulso perto do 15º turno. No jogo a regra continua a mesma: faltar várias vezes leva à Corregedoria e pode dar expulsão.
- **Ciclo completo casa → turno → casa**: passa. A falha também era do teste: um chamado sorteado no fim do turno ficava aberto, a armaria não encerrava (certo) e o teste abria o calendário da escala sem fechar.

Falta na 0.2: todas as áreas juntas só com commits (`tudo`), FPS com os modelos novos e uma partida do diretor.

## Versão 0.1 (retrato de 31/12, 01h40)
"Funciona" é o que o `pm` viu rodar só com o que estava em commit.

**Para jogar:** dois cliques em `D:\pmsp\Jogar.bat`. O `pm` abriu o jogo até o menu, sem erro; do menu em diante, quem cobre é o teste da `interface`. Ninguém jogou ainda do começo ao fim com teclado e mouse.

| Área | Funciona (verificado) | Falta | Defeitos abertos |
|---|---|---|---|
| núcleo (`pm`) | Partida, interiores, salvar e carregar, volta no tempo, saves ao lado do jogo | Testar a pasta de saves no jogo exportado | — |
| mundo | 4 bairros distintos, praça, comunidade, postes, fiação e noite legível, vistos por foto (6 testes) | — | — |
| interiores | 8 lugares mobiliados, vistos por foto de dia e de noite | Barra do supino e do agachamento solta do suporte; corpo mais atrás no sofá da TV | Ponto da esteira longe do aparelho: corrigido pelo dono em b6fbe33, falta repetir |
| veiculos | Direção, assentos, placas, roubados, trânsito, encostar e fugir; modelos definitivos em commit, viatura e moto vistas por foto (o dono relata 13 de 13) | Medir o FPS com os modelos novos | Traseira da SW4: prefixo escrito por cima de "POLÍCIA MILITAR". Cabine escura em 1ª pessoa |
| npcs | Corpos civis próprios, pedestres nas calçadas, reações, colega fardado | — | — |
| jogador | A pé, 1ª e 3ª pessoa, gestos, roupas, arma na mão, ao volante e na moto (13 testes) | Capacete na ROCAM; mãos na barra da academia; som de passo na grama | — |
| rotina | Casa, academia, mercado, contas, apagão de cansaço, simulação de 14 dias (o dono relata 14 de 14) | Conferir o estresse com turnos jogados de verdade | — |
| quartel | Turno do começo ao fim, 4 escalas por 60 dias, faltas, hora extra (o dono relata 20 de 20) | Teste da ROCAM além do embarque | — |
| copom | Rádio, códigos Q, placa, despacho, apoio (19 testes) | — | — |
| abordagem | Conversa, busca, documentos, algema, decisão (22 de 24) | — | 2 testes falham por causa do boneco falso do próprio teste, que não tem `seguir()` |
| ocorrencias | Perturbação de sossego do despacho ao BO, no ciclo completo | Varredura dos 9 tipos, rodando com o dono | — |
| combate | Tiro, luta, refém, avaliação da força, pronto-socorro; visto por foto (o dono relata 16 de 16 com a pasta dele) | Repetir as 3 áreas só com commits | A fala cobre as barras de fôlego durante a luta |
| carreira / áudio | Pontos, cursos, disciplina, padaria, bar (20 testes) e sons (6 testes) | — | **Ninguém ouviu os sons: falta ouvido humano** |
| interface | Menu, pausa, opções, salvar, mapa, celular, ficha, fim de jogo (9 testes) | — | — |
| operacoes | Blitz, perseguição e ROCAM (15 testes); blitz e perseguição vistas por foto | Repetir as fotos com os carros novos | — |

### Ciclo completo (`testar --gravado rotina`)
Passa inteiro e todas as etapas são obrigatórias: acordar, comer, sair, batalhão, farda, armaria, preleção, viatura, ocorrência com conversa e BO, placa pelo rádio, encerrar o turno, tirar a farda, casa, dormir, salvar e carregar.
Atalhos do teste: o jogador é levado de um lugar a outro sem andar, a viatura volta ao pátio sem dirigir, os chamados sorteados ficam desligados e o despacho da ocorrência é aceito sem passar pelas perguntas do rádio.

### Desempenho (GTX 1650, 1920x1080, alvo 60 médio e 45 no pior 1%)
| Quando | O que havia na cena | Dia (médio / pior 1%) | Noite |
|---|---|---|---|
| 28/12 | Só o distrito provisório | 292 / 57 | 280 / 149 |
| 30/12 | Prédios, trânsito e pedestres | 219 / 124 | 210 / 124 |
| 31/12 | Distrito completo, sombra melhor, 21 pedestres e 15 carros provisórios | 170 / 84 | 146 / 94 |

Alvo atingido com folga, ainda sem os modelos definitivos dos carros. Um engasgo de 75 ms de dia, num passo de física de 69 ms, na Rua das Palmeiras; causa a descobrir.
