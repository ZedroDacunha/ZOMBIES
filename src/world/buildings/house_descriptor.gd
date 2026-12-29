## HouseDescriptor — dados de um edifício para o HouseSystem gerar/carregar.
##
## Resource puro de dados: identifica o edifício, sua tipologia, seed
## (para geração determinística do interior) e o caminho do modelo 3D
## (GLB) da fachada. O UUID estável é derivado do building_id para que
## save/load usem o mesmo identificador.
class_name HouseDescriptor
extends Resource

## ID do edifício (ex: "casa_fronteiriça_01").
@export var building_id: String = ""

## ID do chunk para persistência (pode ser igual ao building_id).
@export var chunk_id: String = ""

## Seed para geração determinística do interior.
@export var seed: int = 0

## Tipologia do edifício (InteriorGenerator.Typology).
@export var typology: int = 0

## Largura do terreno em metros.
@export var lot_width: float = 10.0

## Profundidade do terreno em metros.
@export var lot_depth: float = 12.0

## Caminho do modelo 3D da fachada (GLB importado como PackedScene).
@export var glb_path: String = "res://assets/buildings/frontier_house.glb"

## UUID estável do edifício, derivado do building_id.
## Definido pelo HouseSystem ao criar/carregar a casa.
@export var building_uuid: String = ""

## Retorna true se o descriptor está válido para geração.
func is_valid() -> bool:
	return not building_id.is_empty() and building_uuid != ""

## Deriva um UUID estável a partir do building_id (hash determinístico).
## Mesmo building_id sempre produz o mesmo UUID — essencial para
## persistência: save e load usam o mesmo identificador.
static func derive_uuid(building_id: String) -> String:
	if building_id.is_empty():
		return ""
	# Hash determinístico -> base36, formatado como UUID v4 visual
	var h: int = building_id.hash()
	var uuid := "house-%08x" % (h & 0xFFFFFFFF)
	return uuid
