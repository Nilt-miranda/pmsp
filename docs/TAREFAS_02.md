# Versão 0.2 — o que o diretor pediu depois de jogar 40 minutos
Cada agente faz só a sua linha, na sua pasta. Donos das pastas: `docs/EQUIPE.md`. Regras: `CLAUDE.md`.

## Regras desta rodada
- **Limite curto.** Vá direto ao seu item. Leia só o que precisa. Não refaça o que já está pronto e não invente recurso extra.
- **PC compartilhado e o jogo do diretor pode estar aberto.** Nunca encerre processos. Uma chamada do `jogo.py` por vez por agente, e só a sua área: `python ferramentas/jogo.py testar <area>`. Nunca `tudo` nem `desempenho` (só o `pm`). Se faltar memória ou a fila demorar, espere.
- **Não edite arquivo de outro dono.** Precisa de algo lá? SendMessage para o dono (o nome do agente é o da tabela), curto: função, o que mudar, por quê. O endereço de cada um está em `capturas/enderecos.txt`.
- Erro de compilação em arquivo alheio: provavelmente o dono está no meio da edição. Espere um minuto e repita antes de avisar.
- Aparência se confere por foto (`jogo.py foto`, saída em `capturas/`) e olhando a foto com Read. Não declare pronto sem ter olhado.
- Commit só dos seus arquivos com `jogo.py salvar`. Sem linha de coautoria.
- Resposta final em até 12 linhas: o que mudou, o que foi testado (com resultado), o que NÃO foi conferido, defeitos abertos. Diga a verdade.

## Já feito e gravado (revise se for sua área, não refaça)
- Viatura para quando o jogador desce; equipe espera dentro; um colega dá cobertura em abordagem; menu C tem "Chamar a viatura até aqui"; colegas acompanham de lado e contornam carros (`quartel/patrulha.gd`, `populacao/npc.gd`).
- Sirene: tecla G em qualquer banco; bots só ligam giroflex.
- Trânsito contorna carro/pessoa parada; suspeito preso no trânsito se entrega em vez de "em fuga".
- Rádio simples por padrão (opção `radio_completo` traz o antigo); BO com "Sua caderneta" ao lado e primeira devolução sem custo.
- Ouvida do Sgt Moraes só a pé.

## Tarefas
| Agente | Tarefa da 0.2 |
|---|---|
| `pm` | 1) `ocorrencias_gerador.teste_30_turnos`: a partir do turno ~14 a partida termina (Jogo.estado = FIM), provável expulsão durante a simulação; achar a causa com `ocorrencias`/`carreira`. 2) `rotina.teste_ciclo_completo`: ao encerrar o turno o controle não volta (travas "painel"). 3) Atualizar `ROADMAP.md` (boneco mais realista fica para depois), `CONTRATOS.md` e `ANDAMENTO.md`. Desempenho só quando o coordenador mandar. |
| `jogador` | Pulo de verdade: impulso, corpo no ar com pernas separadas, queda e aterrissagem; pulo correndo diferente do parado. Camiseta civil do jogador: o braço atravessa a manga e há um ponto claro na nuca. Conferir por foto de frente, lado e costas, parado, andando e correndo. |
| `mundo` | Placas de nome de rua (e as demais) entram no poste e uma na outra: corrigir a montagem em todos os cruzamentos e conferir por foto em pelo menos 4 esquinas, de dia e de noite. |
| `interiores` | Quadro da academia: jiu-jitsu separado do judô nas aulas, com cabeçalho próprio; ao lado do quadro de graduação do jiu-jitsu (branca, azul, roxa, marrom, preta), um quadro de graduação do judô adulto (branca, amarela, laranja, verde, roxa, marrom, preta). Barras do supino e do agachamento: `interiores.teste_pontos_e_caminhos` falha por falta de `barra_supino` e `barra_agachamento`. |
| `veiculos` | Viaturas reais: pesquisar na internet os modelos e a pintura atuais da PMESP (só como referência visual; nenhum arquivo baixado entra no jogo) e refazer a carroceria e a plotagem das viaturas do jogo e da moto ROCAM. Prefixos sem sobrepor "POLÍCIA MILITAR". Brasões só de `comum/institucional`. Cabine legível em 1ª pessoa. Mesmo orçamento de triângulos. Fotos de frente, lado, trás. |
| `npcs` | Camisetas dos civis (mesmo defeito de manga e nuca; combinar a solução com `jogador`). Civis e colegas nunca ficam parados atrás ou na frente da viatura: saem do caminho de carro que quer andar. |
| `rotina` | Judô com 7 faixas próprias (branca, amarela, laranja, verde, roxa, marrom, preta) e jiu-jitsu com 5; progressão, cerimônia, tela de aulas, save antigo convertido. O bônus de luta do judô tem de continuar entre +1 e +5 (combinar com `combate`). |
| `quartel` | Revisar `patrulha.gd` como dono: turno inteiro sem o jogador ficar a pé, colega preso ou longe volta à equipe, reembarque. Procurar o que ainda dá errado com P2, P3 e P4 e corrigir. |
| `copom` | O diretor não gostou de como o rádio está. HT menor e fora do caminho de quem dirige, texto legível, conversa curta, nada sobreposto ao HUD e ao minimapa (canto inferior esquerdo). Revisar o modo simples e cobrir com teste. |
| `abordagem` | Abordagem de veículo furtado de ponta a ponta: parado no trânsito, encostado, fugindo de verdade; mensagem sempre igual ao que se vê. Conversa mais fácil para iniciante: opções com dica clara do efeito. `abordagem_volume.teste_centenas_sem_travar` passa de 90 s: dividir o teste sem perder cobertura. |
| `ocorrencias` | Diálogos das ocorrências fáceis de entender: cada opção com dica do efeito quando houver risco, objetivo na tela dizendo o próximo passo. Conferir a folha nova do BO por foto e se a caderneta responde a todos os campos nos 9 tipos. |
| `combate` | Bônus de faixa do judô com 7 níveis (combinar com `rotina`). Aviso de atropelamento claro na hora, dizendo o que aconteceu e o que vem depois. Fala não pode cobrir as barras de fôlego na luta. |
| `carreira` | Comunicação disciplinar: o jogador entende na hora por que foi punido e onde será ouvido. Som: sirene mais baixa dentro da viatura e nenhum som em laço que fique preso ao descer, trocar de cena ou encerrar o turno. |
| `interface` | 1) Barras de fome, energia, estresse e saúde sempre visíveis e discretas. 2) Minimapa no canto inferior esquerdo, estilo GTA: ruas, jogador com direção, viatura, objetivo, marca e o caminho até ela (`Veiculos.rota` dirigindo, `Mundo.rota_a_pe` a pé); destino fora da área fica na borda. 3) No mapa (M), clicar em qualquer ponto marca; a marca aparece no HUD e no minimapa mesmo com objetivo ativo. Atualizar o GUIA e as teclas. |
| `operacoes` | `blitz_noite.teste_blitz_noite_inteira` falha ("F fala com o condutor"). Perseguição e ROCAM com o trânsito novo: fuga termina de forma coerente, sem carro travado e sem sirene presa. |
