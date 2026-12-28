class_name BriefingBook
extends Resource
## Colección por misión. También se puede montar en una carga sin arrancar un vuelo.
@export var title: String
@export var label: String
@export var menu_title := "Láminas"
@export var cards: Array[BriefingCard]
@export_range(5.,60.) var seconds_per_card := 14.
