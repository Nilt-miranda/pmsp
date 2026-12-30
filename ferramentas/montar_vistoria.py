"""Junta as fotos da vistoria em duas folhas. Rodado pelo jogo.py com o Python do venv."""
import pathlib, sys
from PIL import Image, ImageDraw

pasta = pathlib.Path(sys.argv[1])
L, A = 640, 360
for prefixo, saida in (("interior_", "interiores.png"), ("bairro_", "bairros.png")):
    grupos = {}
    for f in sorted(pasta.glob(prefixo + "*.png")):
        nome, quando, n = f.stem[len(prefixo):].rsplit("_", 2)
        grupos.setdefault(nome, []).append((quando, n, f))
    if not grupos:
        continue
    folha = Image.new("RGB", (L * max(map(len, grupos.values())), A * len(grupos)))
    d = ImageDraw.Draw(folha)
    for y, (nome, fotos) in enumerate(grupos.items()):
        for x, (quando, n, f) in enumerate(fotos):
            folha.paste(Image.open(f).convert("RGB").resize((L, A)), (x * L, y * A))
            d.rectangle((x * L, y * A, x * L + 260, y * A + 16), fill="black")
            d.text((x * L + 4, y * A + 2), f"{nome} {quando} {n}", fill="white")
    folha.save(pasta / saida)
    print(pasta / saida)
