# Interface: como usar

Tudo que entra por `abrir_painel`, `registrar_app`, `registrar_aba_ficha`, `registrar_hud` já herda o tema. Quem tem CanvasLayer própria põe `raiz.theme = Estilo.tema()` no Control raiz.

```gdscript
const Estilo := preload("res://interface/estilo.gd")
```

## Perguntas e avisos
```gdscript
var i := await Interface.escolher("Dona Neide", "“Ele quebrou tudo e saiu.”", [
	{"texto": "Perguntar para onde ele foi"},
	{"texto": "Pedir apoio", "dica": "Demora uns 6 minutos daqui."},
	{"texto": "Entrar na casa", "bloqueada": "Falta autorização da moradora."}], 0.0, true)
```
- Folha na lateral direita, sem escurecer a cena. Teclas 1–9 (0 = décima), setas/W S, Enter/E, mouse. Reabrir em seguida não pisca.
- Devolve -1 se cancelou, se o tempo acabou, se alguém chamou `cancelar_escolha()` ou se a partida acabou. **Sempre trate o -1.**
- `Interface.escolhendo()` diz se há uma pergunta na tela. `Interface.abrir_celular("id")` abre o celular já no aplicativo registrado.
- Quem prende o jogador com `Jogo.travar` impede salvar pela pausa até destravar.
- `notificar(texto, tipo)`: "info", "bom", "ruim", "radio". Uma frase curta. Repetido não duplica. Aparece por cima de painel aberto, um por vez; os outros esperam.
- `legenda(quem, texto, segundos)`: fala de gente. Rádio sai sozinho por `Eventos.radio_transmitido`.
- `definir_objetivo(texto, destino)`: destino é Vector3 ou Node3D; aparece no HUD (seta), no minimapa (com o caminho) e no guia de ruas.
- `altura_das_falas()`: pixels da borda de baixo até o topo das falas de agora, para quem desenha embaixo no centro. 0 = nada ali.
- `mostrar_dica("Entrar: Padaria")` / `mostrar_dica("")`: tecla E, quem usa é o `jogador`.
- `await transicao(func(): ..., "8 horas depois")`: em teste não demora.

## Folha pronta para painel
```gdscript
var f := Interface.folha("Cautela de armamento", "57º BPM/M, Reserva de armas") # largura, altura opcionais
var linha := Estilo.fileira(24)
linha.add_child(Estilo.campo("Nome de guerra", "Sd Souza"))
linha.add_child(Estilo.campo("Turno", "07:00 às 19:00", true)) # true = Overpass Mono (hora, placa)
f.corpo.add_child(linha)
f.corpo.add_child(Estilo.botao("Pistola .40", _pegar, "BotaoLinha"))
f.rodape.add_child(Estilo.botao("Assinar", _assinar))
Interface.abrir_painel(f)          # trava o jogador, solta o mouse, foca o primeiro botão
```
Esc fecha (sinal `Interface.painel_fechado`). Para impedir, o painel implementa `func pode_fechar() -> bool`. Não mexa em `Input.mouse_mode` nem em `Jogo.travar` por causa de painel.
Tamanho máximo que cabe com o texto grande: 1400 × 780. Texto longo: `Estilo.texto(t, "", true)` quebra linha.

## Estilos (`theme_type_variation`)
| Onde | Variações |
|---|---|
| Label | (padrão tinta 24), Titulo, Subtitulo, Forte, Nota, Alerta, Mono; sobre fundo escuro: Claro, ClaroForte, NotaClara, TituloClaro, MonoClaro; rádio: Visor |
| PanelContainer | Papel (padrão), Talao (picote), Etiqueta (almoxarifado), Visor (rádio), Placa (rua), Asfalto (tira escura), Campo (linha de formulário) |
| Button | padrão (papel), BotaoLinha (lista), BotaoEscuro, BotaoVisor, Aba |

Atalhos: `Estilo.texto, botao, campo, etiqueta, carimbo, moldura, linha, coluna, fileira, limpar`. Cores: `Estilo.PAPEL, TINTA, ASFALTO, AMARELO, VERMELHO, VERDE, MANILA`.

## Regras da casa
- Amarelo só no que se pode fazer agora (foco, tecla). Um carimbo por folha, no máximo.
- Nada de cartão arredondado, sombra difusa, ícone genérico, emoji, porcentagem solta.
- Barra só para informação que o jogador usa: as quatro do corpo, sempre à vista a pedido do diretor (31/12), fôlego da luta, risco da perseguição. Barra de enfeite continua proibida.
- Rótulo de gente: "Assinar", "Voltar", "Pagar R$ 12". Evite "Confirmar", "OK", "Bem-vindo".
- Mínimo 20 px. Sem caixa-alta corrida.

## Quem fica onde no HUD (tela base 1920 × 1080; com texto grande, 1477 × 831)
- Em cima, à esquerda: hora, objetivo e, em azul de caneta, a marca do jogador. Os dois aparecem juntos.
- Embaixo, à esquerda: minimapa (320 × 200) e, colado nele, as barras. Nada entra por cima. Zona `inf_esq` empilha acima dele (painel de operações).
- Embaixo, à direita: rádio (faixa de 440 px) e munição; a munição some com o rádio aberto. Embaixo, no centro: falas, dica de tecla e luta. Em cima, à direita: avisos.

## Minimapa, marca e barras
- Minimapa (`minimapa.gd`): gira com a câmera. Seta = você; carro claro com faixa vermelha = viatura; argola vermelha = objetivo; X azul = marca; ponto amarelo que pulsa = alguém na calçada chamando a polícia (`Ocorrencias.rua`, só denúncia, some ao ser atendida ou desistir). Fora da área, o sinal fica na beirada. O caminho vai até a marca; sem marca, até o objetivo (`Veiculos.rota` dirigindo, `Mundo.rota_a_pe` a pé), refeito no máximo a cada 0,4 s e só se alguém andou.
- `marcar(nome, pos)` / `marcar("", null)`; `Interface.marca` = {nome, pos, chegada} ou {}. No guia (M), clicar em qualquer ponto marca; clicar na marca apaga. Ao chegar, some sozinha com aviso.
- Lugares: prédio é bege no minimapa e escuro no guia; chão aberto tem cor própria (`Minimapa.ABERTOS`: praça verde, quadra tijolo, estacionamento e posto cinza). Lugar novo no `mapa.json` já entra na lista (duas colunas, cabe inteira com o texto grande); se o nome encostar no vizinho, ajuste `LADO_DO_NOME` e `NOME_CURTO` em `telas/mapa.gd`.
- Medidor (`medidor.gd`): tira em cima do minimapa, só dentro de veículo: velocidade e, em viatura e moto ROCAM, o tanque; vermelho e "Reserva" quando `na_reserva()`.
- Barras (`barras.gd`): alimentação, energia, estresse e saúde da `Vida`. Apagadas quando está tudo bem; com `Vida.alertas()`, o nome vira o texto do aviso e a barra acende, vermelha se for grave.

## Registros
- `registrar_app(id, nome, criar)`: área 440 × 700, rola na vertical. `registrar_aba_ficha(id, nome, criar)`: 1020 × 640. `criar` roda a cada abertura e devolve um Control novo.
- `registrar_hud(id, controle, zona)`: a visibilidade do controle é de quem registrou. `remover_hud(id)`.
- Salvar: `registrar_bloqueio_salvar(id, func() -> String)` devolve o motivo ("" = pode).

## Opções
`Interface.opcao("sensibilidade")`, `opcao("inverter_y")`, `opcao("qualidade")` (0 baixo, 1 médio, 2 alto); sinal `Interface.opcoes_mudaram`.
