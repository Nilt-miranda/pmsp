#!/bin/sh
# ver.sh <id>: refaz o modelo, a cena e a importação de um interior
J="python D:/pmsp/ferramentas/jogo.py"
$J blender D:/pmsp/fontes_3d/interiores/construir.py "$@" && D:/pmsp_ferramentas/venv/Scripts/python D:/pmsp/fontes_3d/interiores/cenas.py && $J importar 2>&1 | grep -i "interiores\|importado"
