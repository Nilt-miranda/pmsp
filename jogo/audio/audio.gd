extends Node
## CONTRATO do agente `carreira` (também dono do áudio). Sons sintetizados, sem baixar bancos.

## Som 2D ou 3D (se pos != null). Ids em audio/LISTA.md; id desconhecido é ignorado com aviso.
func tocar(id: String, pos: Variant = null, volume_db: float = 0.0) -> void:
	pass


## Som contínuo ligado a um nó (motor, sirene). Devolve o AudioStreamPlayer3D (ou null) para ajustar pitch.
func anexar(id: String, no: Node3D) -> AudioStreamPlayer3D:
	return null


func parar(id: String) -> void:
	pass


func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	pass
