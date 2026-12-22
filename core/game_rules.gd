class_name GameRules
extends RefCounted
## Basis für ein Glücksspiel-Modul: die Quoten, nach denen Gäste spielen.

var title: String  ## so heißt ein Stellplatz mit diesem Spiel
var guest_table: PayTable
