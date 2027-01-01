# Andamento
Mantido pelo `pm`.

## Versão 0.3 (31/12): rua viva
Denúncia na calçada, flagrante, roubado parado e aviso de câmera, como em `TAREFAS_03.md`. Também: viatura mais aberta por dentro, trânsito que passa pelo carro estacionado, baixa na queixa quando o condutor do roubado é preso.

**Medido no automático**
- 12 pedaços de patrulha de 2 h, das 7h às 19h: nenhuma viatura presa (maior parada 17 min, o cartão dura 15), nada sobrou na rua.
- Mistura em blocos de 4 turnos: 19 a 23 acontecimentos por bloco (quatro blocos): 8 a 12 denúncias, 3 a 6 flagrantes, 2 a 5 câmeras, 3 ou 4 roubados parados.
- De ponta a ponta: denúncia e roubado parado até o BO; câmera e flagrante com prisão até a delegacia; salvar e carregar com roubado parado do dia.
- Fila de três carros colados atrás da viatura parada se desfaz sozinha (maior tempo parado 9 s). Esquina: nenhum par com a vez em caminhos que se cortam, em 3 sorteios de 1 min.
- Teste geral só com o que estava em commit: 62 áreas de 63; a que faltou foi o procurado que correu no meio da abordagem (regra do jogo), e passou nas três repetições.

**Falta**
- Tudo o que está em "Falta" da 0.2 (FPS com o PC livre, partida do diretor, sons, cores das viaturas).
- Salvar durante a condução de um preso com carro apreendido: não conferido.
- Cabine nova à noite: não conferida. Carros civis ainda têm a coluna grossa por dentro.

## Versão 0.2 (31/12, pronta para o diretor jogar; falta medir o FPS)
Os 15 agentes entregaram o que está em `TAREFAS_02.md`. Teste geral só com o que estava em commit: **44 áreas de 44**. O teste de trânsito não cabia em 90 s, foi dividido em dois e passou na pasta de trabalho.

Visto por foto: viaturas novas (frente, lados, trás), pulo, camiseta e roupas dos civis, minimapa e barras, rádio, folha do BO, quadros da academia, placas e orelhões.

**Falta**
- **FPS com o PC livre.** O diretor avisa quando puder deixar o PC parado. A medição de 31/12, 16h, não vale: outro jogo e o papel de parede animado usavam cerca de 70% da placa. Deu 79 médio e 33 no pior 1% de dia, 70 e 37 à noite.
- **Engasgo a investigar** nessa medição: um passo de física de 151 ms de dia e 79 ms à noite (já havia um de 69 ms na 0.1). Criar carro (até 6 ms) ou pessoa (menos de 1 ms) não é a causa. Percorrendo o trajeto sem janela, os quadros lentos mudam de lugar a cada volta e uma volta inteira saiu sem nenhum: pode ser disputa de processador.
- **Uma partida do diretor.** Ninguém jogou a 0.2 à mão nem ouviu os sons.
- Conferir com o diretor: tons de cinza e vermelho das viaturas, traseira da Duster, cor da moto da ROCAM.

**Defeitos pequenos abertos**
- Barra da camiseta do jogador ondula ao correr; de bermuda, um ponto de pele no tênis dos civis; alça do avental feminino solta na nuca.
- `jogo.py checar` diz "Compilation failed" em arquivo que usa autoload: a verificação isolada não os carrega. O jogo e os testes carregam.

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
