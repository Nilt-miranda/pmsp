# Guia visual

**Alvo:** semirrealista, proporção real, superfícies limpas com desgaste discreto. Referência é o próprio `jogador/modelos/policial.glb`: volumes bem modelados, materiais PBR simples, quase sem textura. Tudo precisa parecer do mesmo mundo que ele. São Paulo de verdade: fio de poste, muro com portão de ferro, calçada portuguesa e concreto remendado, toldo de padaria, pichação discreta, caixa d'água azul, antena.

## Escala e eixos
1 unidade = 1 m. Policial tem 1,80 m. Porta 2,10 × 0,90. Pé-direito 2,7. Carro ~4,3 m.
Godot: frente = −Z. O `policial.glb` olha para +Z: gire 180° dentro da cena. Esqueleto com nomes humanoides (Hips, Spine, Chest, Neck, Head, LeftUpperArm...), animações `Parado`, `Andar`, `Correr`.

## Modelagem
Blender por script em `D:/pmsp/fontes_3d/<area>/`, exportando .glb para a pasta do dono. Chanfro (bevel) em toda aresta visível; caixa crua não passa na revisão. Origem no chão, no centro. Poucos materiais por objeto (≤ 4), compartilhados.
Orçamento de triângulos: NPC 8–12 mil (o policial do jogador, 55 mil, é exceção); carro 10–15 mil; prédio 1–4 mil; objeto de cenário 50–800. Repetido = MultiMesh. Alcance de visibilidade (`visibility_range`) em tudo que for pequeno.

## Paleta
| Uso | Cor |
|---|---|
| Cinza-bandeirante (camisa) | #7C8286 |
| Calça/boné | #42474B |
| Colete/couro | #17191B |
| Viatura branca / faixa preta / vermelho | #E9E8E4 / #15171A / #B3202A |
| Asfalto / calçada / concreto | #3A3B3C / #8E8A82 / #A09C93 |
| Reboco: ocre, verde-água, salmão, creme | #B98F4E, #7FA39A, #C08672, #D3C7AC |
| Tijolo baiano / telha | #A65A3A / #8C4B33 |
| Portão e grade | #2F4A3C, #5B2B26, #2B2E31 |
Céu de São Paulo: azul lavado, bruma leve, tarde alaranjada, noite com sódio (#FFB45E) e LED frio misturados.

## Luz
Uma direcional com sombra (2 divisões, até 90 m). À noite, postes perto do jogador acendem luz real (máx. 12, sem sombra); o resto é material emissivo. Sem névoa volumétrica, SDFGI ou SSR.

## Interface
A interface é a **papelada e o equipamento do policial**, não um painel de videogame genérico: talão de ocorrência, visor de rádio, placa de rua, etiqueta de almoxarifado.
- Fontes: Overpass (irmã da letra das placas de rua brasileiras) e Overpass Mono para rádio, hora e placa. Títulos em peso 800, texto em 500. Nada em caixa-alta corrida além de siglas e placas.
- Cores: papel #E8E2D3, tinta #1B1E21, asfalto #14171A, amarelo de sinalização #E3B23C, vermelho viatura #B3202A, verde de visor #9BC27E. Amarelo marca só o que se pode fazer agora.
- Cantos retos ou chanfro pequeno de etiqueta. Linhas finas de formulário. Sem gradiente roxo/azul, vidro fosco, brilho neon, cartões flutuantes arredondados, emoji nem ícone genérico.
- HUD enxuto: hora, objetivo, marca do mapa, minimapa e as quatro barras do corpo (alimentação, energia, estresse, saúde), discretas quando está tudo bem; o resto só quando muda ou importa. Tamanho mínimo de texto 20 px em 1080p, contraste alto.
- Texto curto, voz de gente: "Porta trancada.", "QSL. A caminho." Nada de "Bem-vindo à sua jornada".
