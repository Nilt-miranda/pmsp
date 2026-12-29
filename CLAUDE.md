# Operação: Rotina
Simulador de vida e carreira de um soldado da PMESP num distrito fictício de São Paulo. Godot 4.8, GDScript, PC Windows. O dono do projeto é o diretor criativo e não programa: fale com ele em português simples.

Leia antes de mexer: `docs/GDD.md` (o que é o jogo), `docs/VISUAL_GUIDELINES.md` (aparência), `docs/CONTRATOS.md` (como os sistemas se falam), `docs/EQUIPE.md` (quem é dono de cada pasta).

## Regras
- Tudo no disco D. Nada em C: nem em Temp. Ferramentas (Godot, Blender, venv com numpy/pillow) em `D:\pmsp_ferramentas`.
- Rode Godot e Blender SÓ por `python D:/pmsp/ferramentas/jogo.py` (faz fila; o PC tem 16 GB de RAM e pouca livre). Nunca chame os executáveis direto. Nunca encerre processos que você não abriu.
- Nomes de código, arquivos e comentários em português sem acento nos identificadores; textos na tela com acento correto.
- GDScript tipado. Sem `class_name` (use `preload`), para não depender do cache global. Sem addons.
- Nada de botão sem função, sistema falso ou `pass` deixado para trás. O que não ficou pronto não aparece na tela.
- Erro ou aviso no console é defeito. Corrija a causa.
- `project.godot`, `nucleo/`, `cenas/`, `dados/mapa.json` e `testes/{executor,caso,foto}.gd` só o PM altera.
- Commits pequenos com `jogo.py salvar "mensagem" caminhos`, só dos seus arquivos. Mensagem em português, sem linha de coautoria. Nunca `git add .`, `stash`, `reset`, `checkout` de arquivos: a pasta é compartilhada.
- Desempenho alvo: GTX 1650 4 GB, i5-10400, 1080p, 60 FPS (mínimo 45). Instalação final abaixo de 2 GB nesta fase.
- Brasões e logomarca da PMESP ficam só em `jogo/comum/institucional/` (uso pessoal; trocáveis se um dia houver venda).
- Nenhum recurso baixado da internet sem licença livre registrada em `docs/LICENCAS.md`. Prefira modelar no Blender por script.
