extends Node3D

var health := 100.0

func take_damage(amount: float) -> void:
	health -= amount
