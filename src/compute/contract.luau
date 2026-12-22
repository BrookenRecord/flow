--- The contract between a parent and a child during layout. These types have their own module because both the
--- dispatcher and the passes it calls need them.

const Node = require("../tree/node")

--- What a parent asks for. `"layout"` computes the final layout of the node and its descendants, and stores it on them.
--- The others only compute a size and store nothing. `"measureWidth"` and `"measureHeight"` say that the caller will
--- read one side of the result, so the other need not be correct. `"measureBaseline"` measures both sides, and also gives
--- the node's first baseline in `z` of the result, as `"layout"` does. In the results of the other requests, `z` means
--- nothing.
---
--- A baseline is measured from the top of the border box, and may lie outside it. A node without a baseline reports the
--- bottom of its border box, which is where a flex item's baseline is synthesized:
--- https://www.w3.org/TR/css-flexbox-1/#valdef-align-items-baseline
export type Request = "layout" | "measureWidth" | "measureHeight" | "measureBoth" | "measureBaseline"

--- Sizes a node, and for `"layout"` places its children. Returns the size of the node's border box, with the baseline
--- in `z` as `Request` says. All sizes are in pixels, and those that concern the node itself are of its border box.
---
--- In a full layout a node stores its own size, padding, border, scrollbars, overflow and first baseline. The baseline is
--- the one that `"measureBaseline"` gives with the same parameters, to the last bit. Its parent then stores its position
--- and margin, except for a node with `display = "none"`, which has neither, and for an out-of-flow node: one with
--- `position = "absolute"` or `"fixed"`. The out-of-flow pass in `outOfFlow.luau` lays that out and stores its position
--- and margin after the full layout of its containing block. Algorithms leave such children out, and neither lay them
--- out nor place them.
---
--- Only a node's own algorithm may write the position and margin of its children. Code that writes to a deeper
--- descendant must make sure that the walk that publishes the layout reaches it, and must not let a node's stored layout
--- stand for fields that the node did not write.
---
--- - `ignoreSizeStyles`: whether to act as if the node had no size, minimum, maximum or aspect ratio.
--- - `knownWidth`, `knownHeight`: sizes the parent has decided, which take priority over the node's style.
--- - `isKnownHeightDefinite`: false when `knownHeight` comes from the node's own content. The node still gets that height,
---   but percentages in its children must not resolve against it. A node with an aspect ratio and no height of its own
---   resolves them against the height that the ratio gives from its width instead, which is definite, also where it
---   ignores its size styles. A known width is always definite, and without a known height or without children this is
---   always true. https://www.w3.org/TR/css-sizing-3/#definite https://www.w3.org/TR/css-sizing-4/#aspect-ratio-automatic
--- - `parentWidth`, `parentHeight`: what percentages resolve against, or nil when unknown.
--- - `availableWidth`, `availableHeight`: the room the parent offers, without the node's margins. `math.huge` means
---   max-content and `-math.huge` means min-content. On an axis whose size is known, the algorithm gets that size here.
---
--- Results are stored and reused, so they may depend only on the parameters, on what the node and its descendants were
--- given by the host, and on sizes that `Dispatch.compute` returned for its children. An algorithm must ask each child for
--- a full layout during its own, except one that is out of flow and not hidden: a child with `display = "none"` gets one
--- whatever its `position`. Parameters arrive as 32-bit numbers, the precision that results are stored with.
export type Algorithm = (
	node: Node.Node,
	request: Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	isKnownHeightDefinite: boolean,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
) -> vector

return table.freeze({})
