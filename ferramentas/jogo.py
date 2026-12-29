"""Ferramenta única dos agentes. Fila: no máximo 2 Godot e 1 Blender ao mesmo tempo (PC com 16 GB).
  python D:/pmsp/ferramentas/jogo.py importar                    reimporta assets (sozinho na fila)
  ... checar arq.gd [...]          verifica sintaxe e tipos dos scripts
  ... testar area [area...]        roda testes/teste_<area>.gd sem janela
  ... foto saida.png chave=valor   captura de tela real (ver jogo/testes/foto.gd)
  ... blender script.py [args]     Blender sem janela
  ... salvar "mensagem" caminhos   commit só dos caminhos dados (relativos a D:/pmsp)
"""
import contextlib, msvcrt, os, pathlib, re, subprocess, sys, time

RAIZ = pathlib.Path("D:/pmsp")
F = pathlib.Path("D:/pmsp_ferramentas")
GODOT = str(F / "godot/Godot_v4.8-stable_win64_console.exe")
BLENDER = str(F / "blender/blender-5.3.1-windows-x64/blender.exe")
TRAVAS = F / "trava"
TRAVAS.mkdir(exist_ok=True)
DADOS = F / "dados_usuario"
DADOS.mkdir(exist_ok=True)
AUTOLOADS = "Eventos|Relogio|Dados|Jogo|Salvamento|Interface|Audio|Mundo|Vida|Carreira|Quartel|Veiculos|Populacao|Copom|Combate|Abordagem|Ocorrencias|Operacoes"


@contextlib.contextmanager
def vaga(*opcoes):
    """Pega a primeira trava livre entre as opções. O Windows solta a trava se o processo morrer."""
    limite = time.time() + 540
    while True:
        for nome in opcoes:
            f = open(TRAVAS / nome, "a+")
            f.seek(0)
            try:
                msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
            except OSError:
                f.close()
                continue
            try:
                yield
            finally:
                f.seek(0)
                msvcrt.locking(f.fileno(), msvcrt.LK_UNLCK, 1)
                f.close()
            return
        if time.time() > limite:
            sys.exit("FILA: esperou 9 minutos; tente de novo.")
        time.sleep(0.4)


def rodar(cmd, tempo, ignorar=r"^\s*$", manter=None, linhas=120):
    # APPDATA no D: o Godot grava ali saves, logs e cache de shader (user://).
    amb = dict(os.environ, TMP=str(F / "tmp"), TEMP=str(F / "tmp"), APPDATA=str(DADOS), LOCALAPPDATA=str(DADOS))
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=amb, cwd=RAIZ)
    try:
        saida, _ = p.communicate(timeout=tempo)
        cod = p.returncode
    except subprocess.TimeoutExpired:
        subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
        saida, _ = p.communicate()
        cod = 124
    texto = [l for l in saida.decode("utf8", "replace").splitlines() if not re.search(ignorar, l)]
    if manter:
        texto = [l for l in texto if re.search(manter, l, re.I)]
    print("\n".join(texto[-linhas:]))
    if cod == 124:
        print(f"TEMPO ESGOTADO ({tempo}s)")
    return cod


BANNER = r"^\s*$|^(Godot Engine|Vulkan|D3D12|OpenGL)"
PROJ = ["--path", str(RAIZ / "jogo")]


def main():
    sys.stdout.reconfigure(encoding="utf8", errors="replace")
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    cmd, a = sys.argv[1], sys.argv[2:]
    if cmd == "importar":
        with vaga("godot1"), vaga("godot2"):
            rodar([GODOT, "--headless", *PROJ, "--import"], 170, BANNER, r"error|warn|falh", 40)
        print("importado")
    elif cmd == "checar":
        cod = 0
        with vaga("godot1", "godot2"):
            for arq in a:
                arq = re.sub(r"^(.*?/jogo/|jogo/|res://)", "", arq.replace("\\", "/"))
                cod |= rodar([GODOT, "--headless", *PROJ, "--check-only", "-s", "res://" + arq], 60,
                             BANNER + rf"|Identifier not found: ({AUTOLOADS})\b", None, 25)
                print("checado", arq)
        sys.exit(0)
    elif cmd == "testar":
        with vaga("godot1", "godot2"):
            sys.exit(rodar([GODOT, "--headless", "--fixed-fps", "60", *PROJ, "res://testes/executor.tscn", "--", "--sem-menu", *a], 170, BANNER))
    elif cmd == "foto":
        saida = str(pathlib.Path(a[0]).resolve()).replace("\\", "/")
        with vaga("godot1", "godot2"):
            sys.exit(rodar([GODOT, *PROJ, "--audio-driver", "Dummy", "--windowed", "--resolution", "1280x720", "--position",
                            "6000,6000", "res://testes/foto.tscn", "--", "--sem-menu", "saida=" + saida, *a[1:]], 100, BANNER, None, 40))
    elif cmd == "blender":
        with vaga("blender1"):
            sys.exit(rodar([BLENDER, "-b", "--factory-startup", "-P", str(pathlib.Path(a[0]).resolve()), "--", *a[1:]], 280,
                           r"^\s*$|^(Blender |Fra:|Info:)|INFO", None, 60))
    elif cmd == "salvar":
        with vaga("git"):
            subprocess.run(["git", "add", "-A", "--", *a[1:]], cwd=RAIZ, check=True)
            subprocess.run(["git", "commit", "-q", "-m", a[0], "--", *a[1:]], cwd=RAIZ)
            subprocess.run(["git", "log", "--oneline", "-1"], cwd=RAIZ)
    else:
        sys.exit(__doc__)


main()
