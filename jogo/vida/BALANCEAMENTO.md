# Balanceamento da vida

Os números ficam em `vida/dados/*.json`. A simulação é `teste_simular_14_dias` em `testes/teste_vida.gd` (`jogo.py testar vida` imprime a tabela dia a dia).

## O que a simulação faz
14 dias de escala 12x36: turno das 7h às 19h em dias alternados. É uma conta isolada: chama as regras de `vida.gd`, sem patrulha, mapa nem outros sistemas. Cada turno soma um estresse **suposto** de 20 pontos (seis acontecimentos, dois tensos). Quando ocorrências, abordagem e combate estiverem prontos, o valor real pode ser outro.

| Rotina | O que é |
|---|---|
| Com treino | dorme 22h, três refeições, banho, um pouco de TV; na folga, supino, agachamento, esteira e uma aula de judô a 70% de rendimento |
| Sem treino | igual, sem academia |
| Descuidado | dorme à 0h30 e levanta às 5h30, lanche e marmita, sem banho nem lazer |

## Resultado (30/12/2026)
| Medida | Com treino | Sem treino | Descuidado |
|---|---|---|---|
| Energia ao deitar, dia de turno | 28 (19 no 1º dia) | 28 (19 no 1º dia) | 0 |
| Energia ao deitar, folga | 20 | 48 | 0 |
| Alimentação mais baixa do dia | 56 | 58 | 0 a partir do 2º dia |
| Maior estresse | 41 no 1º turno, 29 nos outros | igual | 100 a partir do 7º dia |
| Força (começa em 30) | 35,5 | 22,0 | 22,0 |
| Resistência (começa em 35) | 39,4 | 25,1 | 25,1 |
| Defesa pessoal (começa em 20) | 24,9 | 18,4 | 18,4 |
| Dinheiro no 14º dia (começa com R$ 350) | R$ 1.632 | R$ 1.822 | R$ 1.738 |

Leitura: o dia cheio cansa (o efeito começa abaixo de 40 de energia, no fim do turno), mas três refeições e uma noite bastam. Quem se cuida zera o estresse suposto até a folga; se o jogo real ficar fácil demais nesse ponto, mexa em `estresse_sono`. Quem dorme pouco e come mal chega ao limite em uma semana. Antes do salário (dia 8) o dinheiro aperta: quem assina a academia com luta chega ao dia 6 com R$ 16.

## Ritmos
- Acordado: energia −4,0/h (−4,8 em serviço), alimentação −5,6/h, estresse +0,9/h em serviço e −0,6/h de folga.
- Dormindo: energia +11,5/h, estresse −1,6/h. Dormir com fome ou muito estressado rende 20% menos em cada caso.
- Treino: ganho cai conforme o atributo sobe e conforme já subiu no dia. Acima de 60 de cansaço muscular rende 40%.
- Abandono: força cai 0,8/dia depois de 4 dias; resistência 0,9/dia depois de 3; defesa pessoal 0,4/dia depois de 10. Há um piso, ninguém vai a zero.
- Jiu-jitsu, a 70% de rendimento: branca na 1ª aula, azul na 6ª, roxa na 15ª, marrom na 26ª, preta na 40ª. Bônus na luta: +1, +2, +3, +4, +5.
- Judô, a 70% de rendimento: branca na 1ª aula, amarela na 3ª, laranja na 6ª, verde na 11ª, roxa na 15ª, marrom na 26ª, preta na 40ª. Bônus: +1, +1,5, +2, +2,5, +3, +4, +5.
- Save antigo (judô de 5 faixas): azul vira laranja; branca, roxa, marrom e preta ficam com o mesmo nome. Bônus e pontos não mudam.
- Minijogos, com jogador simulado atento: de 19 a 31 s, 80% a 99% de rendimento. Quem não aperta nada tira 0%.

## Dinheiro do mês
Salário líquido R$ 3.250 no 5º dia útil; aluguel R$ 1.350 (vence dia 10); luz a partir de R$ 92 mais o consumo (vence dia 20); academia R$ 110, ou R$ 190 com luta. Os valores são fictícios, escolhidos para o equilíbrio do jogo, não uma tabela da PMESP.

## Farmácia
Aberta das 7h às 22h. Cada item é usado no balcão, gasta 5 min e tem intervalo; sem efeito possível, a venda fica bloqueada e diz por quê.
Curativo R$ 14,90 (saúde +8, só para quem levou dano, 12 h); analgésico R$ 9,90 (cansaço muscular −12, perto de 5 h de descanso, 8 h); soro R$ 6,90 (cansaço −5, alimentação +4, 6 h); vitamina C R$ 17,90 (saúde +3, 24 h); camomila R$ 5,50 (estresse −4, 8 h). O pronto-socorro continua sendo o lugar de quem está mal: saúde +35.
