"""Ferramenta única dos agentes. Fila: no máximo 3 Godot (1 vaga só para testes sem janela) e 1 Blender ao mesmo tempo (PC com 16 GB).
  python D:/pmsp/ferramentas/jogo.py importar                    reimporta assets (sozinho na fila)
  ... jogar                        abre a última versão fechada (etiqueta v* do git), com os saves em D:/pmsp/saves (Jogar.bat faz isso)
  ... jogar --atual                o mesmo, mas da pasta de trabalho como está agora
  ... preparar                     deixa pronta a cópia da última versão fechada; rode depois de criar a etiqueta
  ... checar arq.gd [...]          verifica sintaxe e tipos dos scripts
  ... testar area [area...]        roda testes/teste_<area>.gd sem janela
  ... tudo                         todos os teste_*.gd em commit, uma área por vez; mostra só as falhas
  ... foto saida.png chave=valor   captura de tela real (ver jogo/testes/foto.gd)
  ... desempenho [chave=valor]     FPS em 1920x1080 de dia e de noite, sozinho na fila (ver jogo/testes/desempenho.gd)
  ... vistoria [so=casa,centro]     fotos de cada interior e bairro, dia e noite, em capturas/vistoria
  ... blender script.py [args]     Blender sem janela
  testar, foto, desempenho e vistoria aceitam, para não tropeçar em arquivo que outro agente ainda está gravando:
      --gravado          usa só o que já está em commit
      --so=pasta[,...]   o que está em commit + as SUAS pastas de jogo/ como estão agora (ex.: --so=vida)
                         (com --so, jogo/testes também vai como está agora; recurso novo é importado sozinho na cópia)
  ... salvar "mensagem" caminhos   commit só dos caminhos dados (relativos a D:/pmsp)
"""
import collections, contextlib, msvcrt, os, pathlib, re, shutil, subprocess, sys, time

RAIZ = pathlib.Path("D:/pmsp")
F = pathlib.Path("D:/pmsp_ferramentas")
GODOT = str(F / "godot/Godot_v4.8-stable_win64_console.exe")
BLENDER = str(F / "blender/blender-5.3.1-windows-x64/blender.exe")
TRAVAS = F / "trava"
TRAVAS.mkdir(exist_ok=True)
SENHAS = TRAVAS / "senhas"
SENHAS.mkdir(exist_ok=True)
DADOS = F / "dados_usuario"
DADOS.mkdir(exist_ok=True)
AUTOLOADS = "Eventos|Relogio|Dados|Jogo|Salvamento|Interface|Audio|Mundo|Vida|Carreira|Quartel|Veiculos|Populacao|Copom|Combate|Abordagem|Ocorrencias|Operacoes"


def travar(f, modo=msvcrt.LK_NBLCK):
    f.seek(0)
    try:
        msvcrt.locking(f.fileno(), modo, 1)
        return True
    except OSError:
        return False


def na_frente(senha, nome):
    """Alguém que chegou antes ainda espera esta vaga? Senha de processo que morreu está destravada: joga fora."""
    for b in sorted(SENHAS.iterdir()):
        if b.name >= senha:
            return False
        if nome not in b.name.split("_", 2)[2].split("+"):
            continue
        try:
            with open(b, "a+") as f:
                if not travar(f):
                    return True
                travar(f, msvcrt.LK_UNLCK)
            b.unlink()
        except OSError:
            pass
    return False


@contextlib.contextmanager
def vaga(*opcoes, desde=None):
    """Pega a primeira trava livre entre as opções, por ordem de chegada. O Windows solta a trava se o processo morrer.
    Quem precisa de várias vagas passa o mesmo `desde` em todas, para não voltar ao fim da fila a cada uma."""
    limite = time.time() + 540
    senha = f"{desde or time.time_ns():020d}_{os.getpid()}_{'+'.join(opcoes)}"
    with open(SENHAS / senha, "a+") as bilhete:
        travar(bilhete)
        nome = f = None
        while f is None and time.time() < limite:
            for nome in opcoes:
                if na_frente(senha, nome):
                    continue
                f = open(TRAVAS / nome, "a+")
                if travar(f):
                    break
                f.close()
                f = None
            else:
                time.sleep(0.4)
        travar(bilhete, msvcrt.LK_UNLCK)
    with contextlib.suppress(OSError):
        (SENHAS / senha).unlink()
    if f is None:
        sys.exit("FILA: esperou 9 minutos; tente de novo.")
    if nome.startswith("godot"):  # saves de teste isolados por vaga: dois testes juntos não se atropelam
        os.environ["OPERACAO_SAVES"] = str(DADOS / f"saves_{nome}").replace("\\", "/")
    try:
        yield nome
    finally:
        travar(f, msvcrt.LK_UNLCK)
        f.close()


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
    # Erro repetido a cada quadro esconderia o resto: cada linha igual sai no máximo 2 vezes.
    vezes = collections.Counter()
    unicas = []
    for l in texto:
        vezes[l] += 1
        if vezes[l] <= 2:
            unicas.append(l)
    print("\n".join(unicas[-linhas:]))
    if cod == 124:
        print(f"TEMPO ESGOTADO ({tempo}s)")
    return cod


BANNER = r"^\s*$|^(Godot Engine|Vulkan|D3D12|OpenGL)"
PROJ = ["--path", str(RAIZ / "jogo")]


def espelhar(de, para):
    r = subprocess.run(["robocopy", str(de), str(para), "/MIR", "/R:2", "/W:1", "/NFL", "/NDL", "/NJH", "/NJS", "/NP"], capture_output=True)
    if r.returncode >= 8:
        sys.exit(f"não copiou {de}: " + r.stdout.decode("cp850", "replace"))


def projeto(nome_vaga, a, versao="HEAD"):
    """Devolve (--path ..., resto dos argumentos). Com --gravado/--so monta uma cópia própria da vaga, com índice
    do git separado: não encosta na pasta de trabalho nem no índice compartilhado."""
    so = [p for x in a if x.startswith("--so=") for p in x[5:].split(",") if p]
    resto = [x for x in a if x != "--gravado" and not x.startswith("--so=")]
    if len(resto) == len(a):
        return PROJ, a
    copia = F / "isolado" / nome_vaga
    copia.mkdir(parents=True, exist_ok=True)
    amb = dict(os.environ, GIT_DIR=str(RAIZ / ".git"), GIT_WORK_TREE=str(copia), GIT_INDEX_FILE=str(F / "isolado" / (nome_vaga + ".indice")))
    for g in (["read-tree", "--reset", "-u", versao], ["clean", "-fdxq", "-e", ".godot"]):
        subprocess.run(["git", *g], cwd=copia, env=amb, check=True)
    if not (copia / "jogo/.godot").exists():
        espelhar(RAIZ / "jogo/.godot", copia / "jogo/.godot")
    for pasta in (["testes", *so] if so else []):
        origem = RAIZ / "jogo" / pasta
        if not origem.is_dir():
            sys.exit(f"--so: não existe a pasta jogo/{pasta}")
        espelhar(origem, copia / "jogo" / pasta)
    if so:
        shutil.copy2(RAIZ / "jogo/project.godot", copia / "jogo/project.godot")
    # A importação é da cópia: a da pasta de trabalho pode ser de um modelo que ainda não está em commit.
    proj = ["--path", str(copia / "jogo")]
    recursos = "\n".join(sorted(f"{f} {f.stat().st_mtime_ns} {f.stat().st_size}" for f in (copia / "jogo").rglob("*")
                                if f.suffix in (".glb", ".png", ".jpg", ".svg", ".wav", ".ogg", ".ttf") and ".godot" not in f.parts))
    marca = F / "isolado" / (nome_vaga + ".recursos")
    if not marca.exists() or marca.read_text(encoding="utf8") != recursos:
        print("importando recursos na cópia isolada...")
        if rodar([GODOT, "--headless", *proj, "--import"], 240, BANNER, r"error|falh", 15) == 0:
            marca.write_text(recursos, encoding="utf8")
    return proj, resto


def versao_fechada():
    """(--path ...) da última etiqueta v*, em cópia própria: o diretor nunca abre arquivo que um agente está gravando."""
    etiquetas = subprocess.run(["git", "tag", "-l", "v*", "--sort=-v:refname"], cwd=RAIZ, capture_output=True, text=True).stdout.split()
    if not etiquetas:
        return PROJ
    marca = F / "isolado/jogar.versao"
    if not marca.exists() or marca.read_text() != etiquetas[0]:
        proj, _ = projeto("jogar", ["--gravado"], etiquetas[0])
        marca.write_text(etiquetas[0])
        return proj
    return ["--path", str(F / "isolado/jogar/jogo")]


def main():
    sys.stdout.reconfigure(encoding="utf8", errors="replace")
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    cmd, a = sys.argv[1], sys.argv[2:]
    if cmd == "importar":
        agora = time.time_ns()
        with vaga("godot1", desde=agora), vaga("godot2", desde=agora), vaga("godot3", desde=agora):
            rodar([GODOT, "--headless", *PROJ, "--import"], 170, BANNER, r"error|warn|falh", 40)
        print("importado")
    elif cmd == "jogar":
        amb = dict(os.environ, TMP=str(F / "tmp"), TEMP=str(F / "tmp"), APPDATA=str(DADOS), LOCALAPPDATA=str(DADOS))
        amb["OPERACAO_SAVES"] = str(RAIZ / "saves").replace("\\", "/")
        proj = PROJ if "--atual" in a else versao_fechada()
        sys.exit(subprocess.run([GODOT, *proj, *[x for x in a if x != "--atual"]], env=amb, cwd=RAIZ).returncode)
    elif cmd == "preparar":
        with vaga("godot1", "godot2"):
            print("pronta:", versao_fechada()[1])
    elif cmd == "checar":
        cod = 0
        with vaga("godot3", "godot2", "godot1"):
            for arq in a:
                arq = re.sub(r"^(.*?/jogo/|jogo/|res://)", "", arq.replace("\\", "/"))
                cod |= rodar([GODOT, "--headless", *PROJ, "--check-only", "-s", "res://" + arq], 60,
                             BANNER + rf"|Identifier not found: ({AUTOLOADS})\b", None, 25)
                print("checado", arq)
        sys.exit(0)
    elif cmd == "testar":
        with vaga("godot3", "godot2", "godot1") as v:
            proj, a = projeto(v, a)
            sys.exit(rodar([GODOT, "--headless", "--fixed-fps", "60", *proj, "res://testes/executor.tscn", "--", "--sem-menu", *a], 170, BANNER))
    elif cmd == "tudo":
        # Cada área tem processo e prazo próprios, e a vaga é solta entre elas para não segurar a fila dos outros.
        areas = sorted(re.findall(r"teste_(\w+)\.gd$", subprocess.run(["git", "ls-files", "jogo/testes"], cwd=RAIZ, capture_output=True, text=True).stdout, re.M))
        ruins = []
        for area in areas:
            r = subprocess.run([sys.executable, __file__, "testar", "--gravado", area], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf8", errors="replace")
            linhas = [l[:300] for l in r.stdout.splitlines() if re.match(r"FALHOU|       - |       · |RESULTADO|TEMPO|FILA", l)]
            print(f"== {area}\n" + "\n".join(linhas or r.stdout.splitlines()[-15:]), flush=True)
            if r.returncode:
                ruins.append(area)
        print("ÁREAS COM FALHA: " + (", ".join(ruins) or "nenhuma"))
        sys.exit(bool(ruins))
    elif cmd == "foto":
        saida = str(pathlib.Path(a[0]).resolve()).replace("\\", "/")
        with vaga("godot1", "godot2") as v:
            proj, a = projeto(v, a)
            sys.exit(rodar([GODOT, *proj, "--audio-driver", "Dummy", "--windowed", "--resolution", "1280x720", "--position",
                            "6000,6000", "res://testes/foto.tscn", "--", "--sem-menu", "saida=" + saida, *a[1:]], 100, BANNER, None, 40))
    elif cmd == "desempenho":
        saida = str(RAIZ / "capturas/desempenho").replace("\\", "/")
        agora = time.time_ns()
        with vaga("blender1", desde=agora), vaga("godot1", desde=agora) as v, vaga("godot2", desde=agora), vaga("godot3", desde=agora):  # Blender primeiro: é a espera mais longa
            proj, a = projeto(v, a)
            sys.exit(rodar([GODOT, *proj, "--audio-driver", "Dummy", "--windowed", "--resolution", "1920x1080", "--position",
                            "6000,6000", "res://testes/desempenho.tscn", "--", "--sem-menu", "saida=" + saida, *a], 100, BANNER, None, 60))
    elif cmd == "vistoria":
        pasta = RAIZ / "capturas/vistoria"
        pasta.mkdir(parents=True, exist_ok=True)
        for velha in pasta.glob("*.png"):
            velha.unlink()
        with vaga("godot1", "godot2") as v:
            proj, a = projeto(v, a)
            cod = rodar([GODOT, *proj, "--audio-driver", "Dummy", "--windowed", "--resolution", "1280x720", "--position", "6000,6000",
                         "res://testes/vistoria.tscn", "--", "--sem-menu", "saida=" + pasta.as_posix(), *a], 240, BANNER, None, 40)
        subprocess.run([str(F / "venv/Scripts/python.exe"), str(RAIZ / "ferramentas/montar_vistoria.py"), str(pasta)])
        sys.exit(cod)
    elif cmd == "blender":
        with vaga("blender1"):
            sys.exit(rodar([BLENDER, "-b", "--factory-startup", "-P", str(pathlib.Path(a[0]).resolve()), "--", *a[1:]], 280,
                           r"^\s*$|^(Blender |Fra:|Info:)|INFO", None, 60))
    elif cmd == "salvar":
        with vaga("git"):
            subprocess.run(["git", "add", "-A", "--", *a[1:]], cwd=RAIZ, check=True)
            if subprocess.run(["git", "commit", "-q", "-m", a[0], "--", *a[1:]], cwd=RAIZ).returncode:
                sys.exit("NÃO GRAVOU: nenhum commit foi feito (sem mudança nesses caminhos ou erro acima).")
            subprocess.run(["git", "log", "--oneline", "-1"], cwd=RAIZ)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
