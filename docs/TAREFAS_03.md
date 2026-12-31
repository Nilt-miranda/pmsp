# Rua viva (primeira parte da 0.3)
Pedido do diretor, com ok dado em 31/12. Origem em `PROPOSTA_LUGARES.md`, etapa 1. **Só a etapa 1: nenhum lugar novo é construído agora.**

## O que o jogador vai sentir
Patrulhando, sem o rádio chamar, a cidade acontece. Quatro acontecimentos:
1. **Denúncia na rua.** Uma pessoa na calçada acena para a viatura ou para o policial a pé. Quem para conversa e escolhe: atender, passar ao COPOM ou orientar. Quem não para segue a vida, sem punição.
2. **Roubado parado.** 1 ou 2 dos roubados do dia ficam estacionados perto da porta de um lugar conhecido. Ninguém avisa: só descobre quem lê a placa e consulta.
3. **Flagrante.** Um crime começa à vista do jogador, a 35–80 m. Ele reage; o COPOM só sabe se ele comunicar.
4. **Câmera.** O COPOM avisa placa, modelo, cor, rua e sentido de um roubado que está mesmo rodando ali perto. O jogador procura ou recusa.

## Regras do conjunto
- **Só em serviço, na rua, e um por vez.** Nunca com ocorrência ativa, rádio em uso, abordagem, blitz, ROCAM, perseguição, jogador caído, interior, nem nos últimos 40 min do turno.
- **Ritmo:** de 60 a 120 min de jogo entre um acontecimento e o próximo; 30 min depois de encerrar uma ocorrência. Não pode virar uma fila de crimes. Pelo menos 1 em cada 3 denúncias não é crime (informação, pessoa perdida, barulho, carro na garagem).
- **O chamado do rádio e a rua dividem o tempo:** acontecimento aceito empurra a próxima oferta do rádio, e o contrário também.
- **Nada aparece do nada:** pessoa ou carro nasce fora da vista da câmera ou a mais de 80 m. Quem não foi atendido vai embora andando e some fora da vista.
- **Ignorar nunca pune.** Exceção: flagrante a menos de 40 m, visto pelo jogador e abandonado, rende só uma fala do colega.
- Sirene é só do jogador. Aparência independente de culpa (regra do GDD). Texto na tela em português com acento.
- Nada fica preso: todo acontecimento tem prazo e limpa o que criou, também em fim de turno, troca de cena, `novo_jogo` e carregar save. Acontecimento em curso não vai para o save.
- Desempenho: no máximo 3 pessoas e 1 carro a mais na cena; nenhuma busca por quadro.

## Contrato (assinaturas fixas; o dono faz o miolo)
| Dono | Função | Promessa |
|---|---|---|
| `ocorrencias` | `Ocorrencias.rua` (`ocorrencias/rua.gd`) | Gerador e dono do ritmo. `forcar(tipo: String, dados := {}) -> bool` com tipo em `denuncia, roubado_parado, flagrante, camera`; `atual() -> Dictionary` (`{}` = nada); `encerrar(motivo)`; sinais `comecou(evento)` e `terminou(evento, como)`; `ligada: bool` |
| `ocorrencias` | `Ocorrencias.presenciar(tipo, pos, variacao := "", origem := "flagrante") -> Dictionary` | Abre a ocorrência já aceita, sem oferta do rádio. `oc.dados.origem`: `radio, flagrante, denuncia, camera, patrulha` |
| `npcs` | `npc.chamar(alvo: Node3D, fala: String, segundos: float)` e `npc.parar_de_chamar()` | Vira para o alvo e acena até ser atendido ou acabar o tempo; sinal `desistiu()`. Não entra na rua |
| `npcs` | `Populacao.quem_esta_perto(pos, raio) -> Array` | Pedestres comuns livres que podem virar denunciante ou testemunha, sem criar gente nova |
| `veiculos` | `Veiculos.estacionar_perto(ficha, pos) -> Node3D` | Carro parado em vaga válida perto de `pos`, alinhado à rua, sem tampar garagem, faixa ou esquina; `null` se não houver lugar |
| `veiculos` | `Veiculos.roubado_parado_do_dia() -> Array` de `{placa, lugar}` | 1 ou 2, sorteados em `dia_passou`; guardado no save; o carro só existe com o jogador perto e some quando recuperado |
| `veiculos` | `Veiculos.soltar_perto(ficha, pos, min, max) -> Node3D` | Põe em circulação nessa distância, fora da vista |
| `copom` | `await Copom.comunicar(oc) -> bool` | O jogador informa o que encontrou; no modo simples é um toque |
| `copom` | `await Copom.avisar_camera(ficha, endereco, sentido) -> bool` | Aviso curto; `true` se o jogador vai procurar. A placa fica no visor enquanto durar |
| `quartel` | `Quartel.patrulha.encostar_para(alvo: Node3D) -> bool` | Com colega ao volante, pergunta ao jogador se quer parar, e para perto. Dirigindo o jogador, só o colega comenta |

## Tarefas
| Agente | Tarefa |
|---|---|
| `ocorrencias` | `rua.gd`, `presenciar`, as conversas da denúncia (ao menos 8 motivos, com 1/3 sem crime), o flagrante com roubo, furto e briga, e BO e nota que façam sentido sem despacho (sem cobrar tempo de resposta do COPOM). Consultar a placa de um roubado parado abre a ocorrência a partir dali. |
| `npcs` | `chamar`, `parar_de_chamar`, `quem_esta_perto`. Reação de quem está em volta de um flagrante: afasta, olha, aponta. |
| `veiculos` | `estacionar_perto`, `roubado_parado_do_dia`, `soltar_perto`. |
| `copom` | `comunicar` e `avisar_camera`, nos dois modos do rádio. Se o jogador avisar que achou o carro da câmera, a consulta de placa responde de acordo. |
| `quartel` | `encostar_para` e as falas dos colegas em cada acontecimento, sem repetir. |
| `pm` | Depois dos cinco: teste de um turno inteiro patrulhando com a rua viva ligada (ritmo, limpeza, nada preso) e os quatro acontecimentos de ponta a ponta. Atualizar CONTRATOS, GDD e ANDAMENTO. |

## Como trabalhar
- **Grave primeiro as funções do contrato funcionando no caso simples**, em commit, e avise quem depende por SendMessage. Depois aprofunde. Endereços em `capturas/enderecos.txt`.
- O diretor está usando o PC com outro jogo aberto: uma chamada do `jogo.py` por vez por agente, nunca `tudo` nem `desempenho`, nunca encerre processo que você não abriu.
- Não edite arquivo de outro dono. Aparência se confere olhando foto. Commit só dos seus arquivos, com `jogo.py salvar`, sem linha de coautoria.
- Teste próprio para cada função e para a limpeza. Rode também os testes que já existiam na sua área.
- Resposta final em até 12 linhas: o que ficou pronto, testes com resultado, o que NÃO foi conferido, defeitos abertos.
