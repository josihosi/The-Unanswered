extends Node
## A turn belongs to PrayerSession. An adapter owns only one HTTP exchange.
signal completed(ticket: Dictionary, result: Dictionary)

var generation := 1
var enabled := false
var requests := 0

func capabilities() -> Dictionary:
	return {"configured": false, "enabled": enabled, "verified": false}

func set_enabled(value: bool) -> void:
	if value == enabled: return
	enabled = value
	generation += 1
	cancel({})

func submit(_ticket: Dictionary, _snapshot: Dictionary, _legal_tools: Array) -> void:
	push_error("A concrete prayer adapter is required")

func cancel(_ticket: Dictionary) -> void:
	pass

# Fired only after the host issues an immutable, measured offer.
func accepted_offer(_history: Array, _terminal: Dictionary) -> void:
	pass
