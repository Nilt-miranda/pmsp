extends Node
## Foto dos modelos: jogo.py foto x.png partida=1 codigo=res://testes/foto_veiculos.gd pos=... olhar=... [tipos=a,b] [sirene=1]


func preparar(_raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	Mundo.sair_interior()
	Veiculos.transito.ligado = a.has("transito")
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(-20, 0.2, 60)))
	var cores := ["azul", "vermelho", "prata", "preto", "branco", "verde", "cinza"]
	var x := -6.0
	var i := 0
	for t: String in String(a.get("tipos", "hatch,sedan,suv,pickup,van,moto")).split(","):
		var v: Node3D = Veiculos.criar(t, Transform3D(Basis.looking_at(Vector3(0, 0, 1)), Vector3(x, 0, 60)), {"cor": cores[i % 7]})
		if a.has("boneco"):
			v.tem_condutor = true
		if a.has("sirene"):
			v.ligar_giroflex(true)
			v.ligar_farol(true)
		x += float(a.get("passo", "2.9"))
		i += 1
	Interface.visible = false
	for k in 40:
		await get_tree().physics_frame
