--- Sizes of a node's content: what is left of its box inside padding, border and scrollbars.
---
--- Sizes pass through 32-bit vectors and have padding added and removed, so they come back very slightly different. Text
--- that got back less than it asked for would wrap again. Measured sizes are therefore rounded up to a multiple of 1/64,
--- and the sizes given to hosts to the nearest one. In boxes up to 262,144 pixels, text then never gets less than it asked
--- for. Chrome's unit is also 1/64 of a pixel.

const UNITS_PER_PIXEL = 64

--- Rounds a measured size up.
const function roundUp(size: number): number
	return math.ceil(size * UNITS_PER_PIXEL) / UNITS_PER_PIXEL
end

--- Converts one side of the border box to that of the content box, rounded to the nearest 1/64 and never negative. `inset`
--- is what surrounds the content. The result is never -0, which `math.round` could give.
---
--- Pass parts of vectors, so that everyone who asks about a box starts from the same 32-bit numbers and gets the same
--- result. The sum itself is in 64 bits, which adds no error and cannot overflow.
const function sizeInside(size: number, inset: number): number
	return math.floor(math.max(size - inset, 0) * UNITS_PER_PIXEL + 0.5) / UNITS_PER_PIXEL
end

return table.freeze({
	roundUp = roundUp,
	sizeInside = sizeInside,
})
