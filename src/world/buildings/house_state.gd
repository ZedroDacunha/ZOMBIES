## HouseState — estado em runtime de um edifício gerado.
##
## Agrupa o descriptor, o interior gerado, o sistema de persistência
## e o conteúdo da cena 3D (quando carregado). A renderização é
## responsabilidade da View; este resource armazena apenas estado.
class_name HouseState
extends Resource

## Descriptor do edifício (dados de entrada).
var descriptor: HouseDescriptor

## Interior gerado determinísticamente (InteriorLayout).
var interior_layout: InteriorLayout

## Sistema de persistência de alterações do edifício.
var building_persistence: BuildingPersistence

## Cena 3D carregada (PackedScene do GLB). Null se não carregado/inexistente.
var scene: PackedScene = null

## True se o interior foi gerado (layout não vazio).
func is_generated() -> bool:
	return interior_layout != null and not interior_layout.is_empty()

## True se a cena 3D foi carregada.
func is_scene_loaded() -> bool:
	return scene != null

## Retorna o número de elementos destrutíveis registrados.
func destructible_count() -> int:
	if building_persistence == null:
		return 0
	return building_persistence.element_count()
