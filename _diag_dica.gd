extends Node

# Diagnóstico standalone do minigame 7 erros.
# Rode como cena (monta os autoloads do projeto, incl. Jogo):
#   godot --headless --path <projeto> res://_diag_dica.tscn

const CENA_SETE_ERROS := "res://minigames/minigame-7erros/cenas/SeteErros.tscn"

func _ready() -> void:
	var packed: PackedScene = load(CENA_SETE_ERROS) as PackedScene
	if packed == null:
		push_error("_diag_dica: nao foi possivel carregar " + CENA_SETE_ERROS)
		get_tree().quit(1)
		return

	var inst: Control = packed.instantiate() as Control
	if inst == null:
		push_error("_diag_dica: instancia da cena falhou")
		get_tree().quit(1)
		return

	add_child(inst)

	await get_tree().process_frame
	await get_tree().process_frame

	print("FASE: ", inst.get("indice_fase_atual"), " encerrada: ", inst.get("fase_encerrada"))
	print("PONTOS GABARITO: ", (inst.get("_pontos_gabarito") as Array).size())
	print("CIRCULOS BANDEJA: ", (inst.get("_circulos_bandeja") as Array).size())

	# Fecha o tutorial (que pausa a fase) para _ao_clicar_dica funcionar.
	if inst.get("_tutorial_ativo"):
		inst.call("_fechar_tutorial")

	inst.call("_ao_clicar_dica")

	await get_tree().process_frame

	print("DEPOIS DA DICA - colocados: ", (inst.get("_circulos_colocados") as Array).size())

	get_tree().quit()
