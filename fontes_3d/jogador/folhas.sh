#!/bin/bash
# folhas.sh Nome... : junta as fotos (lado + frente) de cada clipe em capturas/jogador/folha_<n>.png
cd /d/pmsp/capturas/jogador/anim; a=(); for n in "${@:2}"; do for v in lado frente; do for i in 0 1 2 3; do a+=(${n}_${v}_$i.png); done; done; done
/d/pmsp_ferramentas/venv/Scripts/python.exe /d/pmsp/fontes_3d/jogador/folha.py ../folha_$1.png 8 "${a[@]}"
