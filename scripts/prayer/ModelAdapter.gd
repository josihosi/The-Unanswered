extends Node
## A turn belongs to PrayerSession. An adapter owns only one HTTP exchange.
signal completed(ticket: Dictionary, result: Dictionary)

var generation := 1
var enabled := false
var requests := 0
var request_limit := 0 # An explicit verification run may lower the ceiling across turns.

func remaining(maximum: int) -> int:
	if request_limit<=0: return maximum
	return clampi(request_limit-requests,0,maximum)

# New prayers start on the cited action page. Advanced edits of an
# existing offer retain their detailed reading and original graph.
func starts_direct() -> bool:
	return true

func needs_reading() -> bool:
	return true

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
