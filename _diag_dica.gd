extends SceneTree

func _init() -> void:
	var packed: PackedScene = load("res://minigames/minigame-7erros/cenas/SeteErros.tscn") as PackedScene
	var inst: Control = packed.instantiate() as Control
	root.add_child(inst)
	await process_frame
	await process_frame
	print("FASE: ", inst.get("indice_fase_atual"), " encerrada: ", inst.get("fase_encerrada"))
	print("PONTOS GABARITO: ", (inst.get("_pontos_gabarito") as Array).size())
	print("CIRCULOS BANDEJA: ", (inst.get("_circulos_bandeja") as Array).size())
	inst.call("_ao_clicar_dica")
	await process_frame
	print("DEPOIS DA DICA - colocados: ", (inst.get("_circulos_colocados") as Array).size())
	quit()
