## HouseState — estado em runtime de um edifício gerado.
##
## Agrupa o descriptor, o plano lógico da casa procedural, o interior
## genérico (fallback), o sistema de persistência e a cena 3D. A
## renderização é responsabilidade da View; este resource armazena
## apenas estado.
class_name HouseState
extends Resource

## Descriptor do edifício (dados de entrada).
var descriptor: HouseDescriptor

## Plano lógico da casa procedural (HousePlan, item 5).
## Null quando usa o caminho fallback de interior genérico.
var house_plan: HousePlan

## Interior genérico (InteriorLayout, item 6) — caminho fallback.
var interior_layout: InteriorLayout

## Sistema de persistência de alterações do edifício.
var building_persistence: BuildingPersistence

## Cena 3D da casa. Pode ser Node3D (casa procedural) ou PackedScene
## (GLB fallback). Null se não carregado/inexistente.
var scene: Variant = null

## True se o plano lógico da casa procedural foi gerado.
func is_plan_generated() -> bool:
	return house_plan != null and not house_plan.is_empty()

## True se o interior genérico foi gerado (caminho fallback).
func is_interior_generated() -> bool:
	return interior_layout != null and not interior_layout.is_empty()

## True se a cena 3D foi carregada/construída.
func is_scene_loaded() -> bool:
	return scene != null

## Retorna o número de elementos destrutíveis registrados.
func destructible_count() -> int:
	if building_persistence == null:
		return 0
	return building_persistence.element_count()
