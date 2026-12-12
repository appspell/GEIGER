class_name GDesign
extends RefCounted
## A robot blueprint: one chassis, any weapons, optional modules.

var chassis := "walker"
var weapons: Array[String] = []
var core := false
var circuit := false


static func make(ch: String, w: Array, c := false, ci := false) -> GDesign:
	var d := GDesign.new()
	d.chassis = ch
	for x in w:
		d.weapons.append(x)
	d.core = c
	d.circuit = ci
	return d


func copy() -> GDesign:
	return GDesign.make(chassis, weapons, core, circuit)


func key() -> String:
	return "%s|%s|%s|%s" % [chassis, ",".join(weapons), core, circuit]
