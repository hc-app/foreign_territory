extends Node

# makes every label and button in the game display in uppercase


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Label:
		node.uppercase = true
	elif node is Button:
		node.text = node.text.to_upper()
