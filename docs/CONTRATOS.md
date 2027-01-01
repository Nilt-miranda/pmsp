# Contratos entre sistemas

Cada sistema é um autoload com assinaturas já escritas em `jogo/<pasta>/<nome>.gd`. **Essas assinaturas e o que os comentários prometem são o contrato**: o dono troca o miolo, não o formato. Precisa mudar? Combine com quem usa (SendMessage) e avise o `pm`. Acrescentar função é livre.

- Falar com outro sistema: função do contrato para pedir, sinal de `Eventos` para avisar. Nunca alcance nós internos dos outros (`get_node` em cena alheia).
- `Jogo.jogador` é null no menu; `Jogo.principal` tem os contêineres `exterior`, `interior`, `pessoas`, `veiculos`.
- Quem precisa preparar a partida escuta `Eventos.jogo_iniciado(novo)`. Quem tem estado implementa `novo_jogo()` (zerar), `exportar()` e `importar()`. JSON devolve números como float e chaves como texto: converta ao importar.
- Tempo de jogo: `Relogio` (sinais `minuto_passou`, `hora_passou`, `dia_passou`). Não crie outro relógio. Prazos guardam `Relogio.minutos`.
- Trava do jogador: `Jogo.travar("id")` / `destravar("id")`.
- Interagir (tecla E): nó no grupo `interativo`, camada 5, com `pode_interagir`, `texto_interacao`, `interagir`; ou use `comum/componentes/interativo.gd`.
- Interiores: `res://interiores/<id>.tscn` com `Entrada` (Marker3D). Cada interior expõe pontos nomeados (Marker3D dentro de um nó `Pontos`) e o dono do sistema liga o comportamento ao ouvir `Eventos.interior_entrou(id)`.

## Pontos nomeados dos interiores
| Interior | Pontos | Quem usa |
|---|---|---|
| casa | cama, geladeira, fogao, guarda_roupa, tv, chuveiro, mesa | rotina |
| academia | supino, esteira, agachamento, saco, tatame, recepcao | rotina |
| batalhao | vestiario, armaria, prelecao, escala, comando, rancho, saida_patio, cadeia | quartel (cadeia: carreira) |
| delegacia | balcao, entrega_preso, cela | ocorrencias |
| padaria | balcao, mesa_1, mesa_2, caixa | carreira |
| farmacia | balcao, caixa, gondolas, gerente | rotina |
| bar | balcao, sinuca, mesa_1, mesa_2 | carreira |
| mercado | caixa, prateleiras | rotina |
| hospital | recepcao, leito | combate |

Pontos extras, para NPC e animação: batalhao = armeiro, instrutor_prelecao, comandante, sentinela, prelecao_1..4, rancho_1, cela; delegacia = plantonista, escrivao, carcereiro, dentro_cela; padaria = atendente_balcao, atendente_caixa; farmacia = atendente_balcao, atendente_caixa, gerente_mesa, cliente_1, cliente_2; bar = atendente, sinuca_2; mercado = atendente_caixa; academia = recepcionista, instrutor; hospital = recepcionista, medico, paciente_1. Corpo deitado ou sentado: `<ponto>_uso` (a caminho).
Marcador no chão, onde se fica em pé, −Z olhando para o objeto (0,5–0,9 m à frente). O nome não muda; a posição pode variar alguns centímetros.

## Fluxos entre sistemas
1. **Pegar serviço**: Quartel (vestiário → `jogador.vestir(true)`; armaria → `Combate.receber_arma`; preleção → `equipe`) → sai pelo pátio → `Veiculos.criar("viatura_...")` → `Eventos.servico_iniciado`.
2. **Ocorrência**: Ocorrencias.criar → Copom.despachar → aceita → objetivo na Interface → chegada → roteiro do tipo usa Populacao, Abordagem, Combate → detido vai ao DP → BO → Ocorrencias.encerrar → Carreira pontua.
3. **Abordar (F)**: jogador acha o alvo pela mira → `Abordagem.abordar(alvo, ctx)`.
4. **Placa**: Veiculos gera roubados em `dia_passou` → jogador lê a placa → Copom.consultar_placa → Abordagem.
5. **Força**: Combate aplica dano e avalia → Eventos → Carreira pune ou Jogo.terminar.
6. **Dirigir**: interagir com o veículo → `veiculo.entrar(jogador, assento)`; `jogador.veiculo` preenchido. Sem poder dirigir, o colega dirige.

## Decisões do PM
- **Fotografia da partida** (28/12): `Salvamento.capturar()` devolve a partida em memória e `await Jogo.restaurar(foto)` volta a ela de qualquer estado, até de fim de jogo. Quem guardar uma foto dentro do próprio `exportar()` tira dela a foto anterior, para o save não crescer sem fim.
- **Erro no console reprova o teste** (28/12): o executor soma `SCRIPT ERROR` e `push_error` às falhas. Erro provocado de propósito: `espera_erro("trecho")`. Aviso não reprova, mas continua sendo defeito.
- **Tempo nos testes** (28/12): `testar` roda com passo fixo, o mais rápido que o PC conseguir: 2 s de jogo levam milésimos. Espere por condição (`await ate(func(): return ..., segundos)`), quadros ou `create_timer`; nunca por `Time.get_ticks_msec()`. Cada teste tem 90 s reais (`limite_segundos`).
- **Onde o jogo grava** (28/12, diretor): tudo em `Salvamento.pasta()` (termina em `/`), nunca em `user://` direto. No projeto é `D:/pmsp/saves`; no jogo exportado, `saves` junto do .exe; se não der para gravar ali, `user://saves/`. O `jogo.py` isola os testes em `D:/pmsp_ferramentas/dados_usuario/saves_<vaga>`.
- **Tecla C = `equipe`** (28/12): conversa com os colegas e rumo da viatura, do `quartel`. Hora extra e serviço extra são pagos pelo `quartel`; salário mensal é do `rotina`.
- **Som** (28/12, `carreira`): ids em `jogo/audio/LISTA.md`. `Audio.tocar(id, pos)` avulso; laço sem nó: `tocar`/`parar(id)`; preso a um nó: `Audio.anexar(id, no)`; motor: `Audio.rotacao(player, rpm, carga)` a cada quadro. Ambiente de rua e de interiores toca sozinho.
- **NPC, acréscimos** (28/12, `npcs`): `levantar()`, `ponto_mao()`, sinais `escapou()` e `estado_mudou(novo)`; `fugir_de` aceita posição ou nó; ficha com `reacao_forcada`, `sinais`, `oficio`, `aparencia`; `itens` é lista de textos com os ids ilícitos da `abordagem`.
- **Não derrubar os outros** (28/12): o seu `.gd` principal é carregado por todo mundo. Grave primeiro os arquivos que ele usa e só depois o que faz `preload`; faça commit da versão que carrega assim que ela existir. Para testar sem depender do que os outros estão gravando: `jogo.py testar <area> --so=<sua_pasta>` (commit + suas pastas) ou `--gravado` (só commit). Vale também para `foto` e `desempenho`.
- **Ambiente e camadas visuais** (28/12, `interiores`): o interior troca o Environment do World3D ao entrar e devolve o da rua ao sair; `mundo` não o reatribui enquanto `Mundo.em_interior()`. Camadas visuais 11 a 19 são só dos interiores; a câmera do jogador enxerga as 20.
- **Mundo, acréscimos** (28/12, `mundo`): `malha_pedestres()`, `rota_a_pe(de, para)`, `altura_piso(pos)`, `sinal(cruz, norte_sul)`, `sinal_aberto(cruz, norte_sul)`. O pátio fica em y=0 e a comunidade é um morro: ponha gente e coisas lá com `altura_piso`.
- **Veículos** (30/12): documentação completa no topo de `jogo/veiculos/veiculos.gd`. `mandar_encostar()` passou a devolver "obedeceu", "fugiu" ou "ignorou"; assentos: motorista, passageiro (= encarregado), tras_esq (= P2), tras_dir (= P3), preso.
- **Interface** (30/12): exemplos de uso para todos em `jogo/interface/GUIA.md`. `Interface.responder_teste` responde menus pelo texto nos testes.
- **Rádio** (30/12, `copom`): `await Copom.despachar(oc)` e `await Copom.consultar_placa(placa)` agora são corrotinas; sem `await` o resultado não chega. Nos testes, `Interface.respostas_teste = [0, 0]` acerta as perguntas ou `Copom.automatico = true` responde tudo (volte a false no fim).
- **Carreira** (30/12): conversas que começam sozinhas (sargento, Corregedoria, ameaça, suborno, bar) ficam desligadas em teste e foto; `Carreira.automatico = true` liga. `punir()` já tira pontos (−10/−25/−60/−120): não desconte de novo. A sanção sai em `Eventos.punicao_aplicada` {gravidade, motivo, sancao, dias, ate}. `Carreira.situacao` = "", "detido" ou "afastado"; `pode_dirigir()` trata de bebida.
- **Operações** (31/12): `Eventos.operacao_iniciada("blitz")` só sai quando a equipe chega ao ponto; antes disso `Operacoes.atual` já vale "blitz". Na ROCAM o sinal sai no início.
- **Ocorrências nos testes** (31/12): `Ocorrencias.interativos_da_cena()` devolve com quem ou com o que falar agora; `Ocorrencias.assinar_bo()` sem nada assina conforme os fatos. A fase está em `Ocorrencias.ativa.dados.fase`.
- **Fim do turno** (31/12, `quartel`): a armaria não encerra o turno com ocorrência aberta; conclua a ocorrência e o BO primeiro.
- **Faixas** (31/12, `rotina` e `combate`): judô tem 7 graduações e jiu-jitsu 5, em `Vida.faixas`. O número da faixa não é mais o bônus: na luta use só `Vida.bonus_luta()`, que devolve `float` entre 0 (sem faixa) e 5.
- **Canto inferior esquerdo** (31/12): é do minimapa e das barras da `interface`. O que for registrado em `"inf_esq"` empilha acima deles; o rádio e as falas não passam por cima. `Interface.altura_das_falas()` diz até onde as falas sobem agora (0 = nenhuma). `Interface.marca` é `{nome, pos, chegada}` ou `{}`; `chegada` é a calçada mais próxima.
- **Sirene** (31/12): é do jogador (tecla G, em qualquer banco). Bots ligam só o giroflex.
- **Turno nos testes** (31/12): `Ocorrencias._proxima = 1 << 40` desliga o chamado sorteado (`Ocorrencias.criar` continua valendo); `novo_jogo` religa. Saltar dias com `Relogio.avancar` conta falta e pode terminar em expulsão: quem simula muitos dias sem trabalhar chama também `Carreira.novo_jogo()` a cada turno.
- **O que o diretor joga** (31/12): `Jogar.bat` abre a última versão fechada (etiqueta `v*` do git), numa cópia própria, com os saves de `D:/pmsp/saves`. Fechar versão: subir `config/version`, criar a etiqueta e rodar `jogo.py preparar`. A pasta de trabalho abre com `jogo.py jogar --atual`.
- **Rua viva** (31/12, `ocorrencias`): assinaturas e regras em `TAREFAS_03.md`. `Ocorrencias.rua` cuida do ritmo; o fluxo depois é o de qualquer ocorrência, com `oc.dados.origem` dizendo de onde veio. Quem descobre um roubado parado passa na frente do que estiver acontecendo.
- **Rua viva, acréscimos** (31/12):
  - `await Ocorrencias.comunicar(direto := false)` conta ao COPOM o que está aberto ou à vista e, no flagrante, assume a ocorrência. Chama `await Copom.comunicar(oc, direto := false)`: sem `direto`, aparece só o convite da tecla Q; com `direto`, o jogador já escolheu comunicar.
  - `oc.dados.repassar = true` antes de `Copom.comunicar`: o jogador não vai atender e o COPOM manda outra viatura.
  - `Populacao.alertar(pos, segundos := 60.0)`: quem está perto se afasta, quem está longe olha. `Populacao.acalmar(pos)` termina; sem `pos`, termina todas.
  - `Veiculos.parados.tem(placa)`: a placa é de um roubado parado do dia? Não conte ao jogador: a descoberta é dele.
- **Rua viva nos testes** (31/12): `Ocorrencias.rua._proximo = 1 << 40` desliga o sorteio e `forcar` continua valendo. `Copom.automatico = true` comunica sozinho, e o flagrante vira ocorrência na hora. Bases prontas: `testes/rua_ponta_base.gd` (viatura, equipe, rádio e DP de verdade) e `testes/turno_vivo_base.gd` (patrulha no relógio normal, com diário).

## Testar
`python D:/pmsp/ferramentas/jogo.py` sem argumentos lista os comandos. Teste da área em `jogo/testes/teste_<area>.gd` (estende `caso.gd`; `Interface.respostas_teste` responde aos menus). Foto da área com `foto`; veja a imagem de verdade antes de dizer que está bom. Capturas vão em `D:/pmsp/capturas/`.
Teclas: ver `[input]` em project.godot (WASD, Shift, Espaço, Ctrl, E interagir, V câmera, Q rádio, F abordar, C equipe/rumo da viatura, T celular, M mapa, Tab ficha, Esc pausa, 1/2/3 armas, R recarregar, G sirene, H farol, B buzina).
