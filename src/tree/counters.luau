--- Counts over all trees. A measure function runs host code in the middle of a layout, and comparing these before and
--- after shows what that code did.
return {
	--- Changes made to nodes.
	edits = 0,
	--- Layouts started.
	layouts = 0,
	--- The number of the layout whose code is running: `layouts` when it started. A measure function may start or resume
	--- others, so the leaf pass puts this back when one returns.
	running = 0,
	--- `edits` when the running layout started. Put back along with it.
	editsAtStart = 0,
	--- The newest layout whose stored full layouts cannot be used again. When a layout continues after others ran and nodes
	--- changed, it may overwrite what they stored on nodes that moved, and the ones still paused may store more on top of
	--- that. All layouts started by then are therefore ruled out, whatever they store later.
	lastDisturbed = 0,
}
