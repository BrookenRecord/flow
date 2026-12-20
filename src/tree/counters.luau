--- Counts over all trees. A measure function runs host code in the middle of a layout, and comparing these before and
--- after shows what that code did.
return {
	--- Changes made to nodes.
	edits = 0,
	--- Layouts started.
	layouts = 0,
	--- `edits` when the latest layout started.
	editsAtStart = 0,
}
