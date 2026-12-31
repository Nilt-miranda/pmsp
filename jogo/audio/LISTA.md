# Sons do jogo

Todos sintetizados por `fontes_3d/audio/sons.py` (nada baixado). Volume, alcance e barramento ficam em `audio/dados/sons.json`.
Conferidos por medida (pico, volume, emenda do laço, espectro). **Ninguém ouviu ainda: falta a passada de um ouvido humano.**

## Como usar
- `Audio.tocar("porta", global_position)`: som no mundo. Sem posição, toca "na cabeça" (interface, rádio).
- Laço: `Audio.tocar("chuveiro", pos)` começa e `Audio.parar("chuveiro")` termina. Chamar de novo não empilha.
- Preso a um nó: `var p := Audio.anexar("sirene_wail", self)`; desligar com `p.stop()`, religar com `p.play()`. Some junto com o nó.
- Sirene: só soa com o jogador dentro daquele veículo, e mais baixa (`SIRENE_DENTRO` em `audio.gd`). O veículo só cuida do estado, com `stream_paused`.
- Laço de `tocar()` é cortado ao entrar ou sair de interior, no fim do turno, no fim de jogo e no menu.
- Motor: `var p := Audio.anexar("motor_carro", self)` e, a cada quadro, `Audio.rotacao(p, rpm, carga)` (rpm real, 800 a 6000; carga 0 a 1 = pé no acelerador). Trânsito: `motor_transito`, mais leve, mexendo só em `p.pitch_scale`.
- `Audio.passo("asfalto"|"piso"|"grama", pos)` é atalho dos passos.
- Volume: `Audio.definir_volume("Geral"|"Efeitos"|"Ambiente"|"Radio"|"Interface", 0..1)` e `Audio.volume(nome)`. "Interface" passa por dentro de "Efeitos".

## Lista
| id | barramento | o que é | variações |
|---|---|---|---|
| `passo_asfalto` | Efeitos | bota no asfalto ou na calçada | 5 |
| `passo_piso` | Efeitos | bota em piso interno | 5 |
| `passo_grama` | Efeitos | bota na grama ou terra | 5 |
| `porta` | Efeitos | porta de casa abre e fecha (1,4 s) | 2 |
| `porta_carro` | Efeitos | porta de veículo batendo | 2 |
| `portao` | Efeitos | portão de ferro correndo e batendo | 1 |
| `chaves` | Efeitos | molho de chaves | 2 |
| `algema` | Efeitos | algema fechando (catraca) | 2 |
| `papel` | Efeitos | folha virando | 3 |
| `carimbo` | Efeitos | carimbo na mesa | 1 |
| `talher` | Efeitos | talher no prato | 3 |
| `xicara` | Efeitos | xícara no pires | 2 |
| `comer` | Efeitos | mastigar | 2 |
| `beber` | Efeitos | goles | 1 |
| `maquina_cartao` | Efeitos | teclas, aprovado e comprovante (2,6 s) | 1 |
| `cafe_maquina` | Efeitos | vapor e café caindo (2,6 s) | 1 |
| `chapa` | Efeitos | chapa chiando, laço | 1 |
| `chuveiro` | Efeitos | chuveiro ligado, laço | 1 |
| `ferro_academia` | Efeitos | anilha batendo | 3 |
| `esteira` | Efeitos | esteira correndo, laço | 1 |
| `bola_sinuca` | Efeitos | bola na bola | 3 |
| `bola_cacapa` | Efeitos | bola caindo na caçapa | 1 |
| `vidro_quebrando` | Efeitos | vidro quebrando | 1 |
| `motor_partida` | Efeitos | motor pegando | 1 |
| `buzina` | Efeitos | buzina de carro | 1 |
| `buzina_moto` | Efeitos | buzina de moto | 1 |
| `batida` | Efeitos | colisão de veículo | 2 |
| `apito` | Efeitos | apito de trânsito (0,6 s) | 1 |
| `etilometro` | Efeitos | sopro de 1,5 s e bipe duplo no fim | 1 |
| `freada` | Efeitos | pneu cantando, laço | 1 |
| `sirene_wail` | Efeitos | sirene longa, laço | 1 |
| `sirene_yelp` | Efeitos | sirene rápida, laço | 1 |
| `radio_abre` | Radio | aperta o PTT, chiado curto | 2 |
| `radio_fecha` | Radio | solta o PTT, bipe e cauda | 2 |
| `radio_chamada` | Radio | dois bipes, COPOM chamando | 1 |
| `radio_erro` | Radio | tom grave curto | 1 |
| `radio_tecla` | Radio | tecla do rádio | 1 |
| `radio_chiado` | Radio | chiado avulso | 2 |
| `radio_bipe` | Radio | bipe de dois tons | 1 |
| `radio_fundo` | Radio | estática baixa, laço | 1 |
| `tiro_pistola` | Efeitos | disparo de pistola | 3 |
| `tiro_revolver` | Efeitos | disparo de revólver | 2 |
| `tiro_fuzil` | Efeitos | disparo de fuzil | 3 |
| `tiro_longe` | Efeitos | disparo ouvido de longe | 2 |
| `clique_vazio` | Efeitos | gatilho sem munição | 1 |
| `recarga_pistola` | Efeitos | recarga da pistola (1,8 s) | 1 |
| `recarga_fuzil` | Efeitos | recarga do fuzil (2,5 s) | 1 |
| `sacar_arma` | Efeitos | saque do coldre | 1 |
| `arma_guardar` | Efeitos | arma no coldre | 1 |
| `capsula` | Efeitos | estojo caindo no chão | 3 |
| `impacto_bala` | Efeitos | projétil em parede | 3 |
| `soco` | Efeitos | golpe que acerta | 3 |
| `bloqueio` | Efeitos | golpe bloqueado | 2 |
| `queda` | Efeitos | corpo caindo | 2 |
| `celular_toque` | Interface | toque de celular (2 s) | 1 |
| `celular_vibra` | Interface | celular vibrando | 1 |
| `notificacao` | Interface | aviso discreto | 1 |
| `notificacao_ruim` | Interface | aviso ruim | 1 |
| `promocao` | Interface | promoção | 1 |
| `ui_foco` | Interface | foco em botão | 1 |
| `ui_ok` | Interface | confirmar | 1 |
| `ui_erro` | Interface | não pode | 1 |
| `ambiente_dia` | Ambiente | rua de dia, laço (automático) | 1 |
| `ambiente_noite` | Ambiente | rua de noite, laço (automático) | 1 |
| `grilo` | Ambiente | grilos, laço (automático) | 1 |
| `cachorro_longe` | Ambiente | cachorro ao longe (automático) | 3 |
| `ambiente_bar` | Ambiente | bar cheio, laço (automático) | 1 |
| `ambiente_padaria` | Ambiente | padaria, laço (automático) | 1 |
| `ambiente_academia` | Ambiente | academia, laço (automático) | 1 |
| `ambiente_interno` | Ambiente | zumbido de prédio, laço (automático) | 1 |
| `motor_carro`, `motor_diesel`, `motor_moto` | Efeitos | motor em três camadas, só com `anexar` | 1 |
| `motor_transito` | Efeitos | motor simples para o trânsito, só com `anexar` | 1 |

Apelidos: `ui_papel` = `papel`, `ui_carimbo` = `carimbo`, `arma_sacar` = `sacar_arma`, `arma_vazia` = `clique_vazio`, `arma_recarregar` = `recarga_pistola`, `queda_corpo` = `queda`, `telefone` = `celular_toque`.
