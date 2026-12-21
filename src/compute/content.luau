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

--- Rounds a measured baseline to the nearest unit.
const function roundNearest(length: number): number
	return math.floor(length * UNITS_PER_PIXEL + 0.5) / UNITS_PER_PIXEL
end

--- Converts the size of the border box to the width and height of the content box, each rounded to the nearest 1/64 and
--- never negative. `inset` is what surrounds the content: the start and end of each axis added up. The results are never
--- -0, which `math.round` could give.
---
--- Takes vectors, so that everyone who asks about a box starts from the same 32-bit numbers and gets the same result. The
--- sums themselves are in 64 bits, which adds no error and cannot overflow.
const function sizeInside(size: vector, inset: vector): (number, number)
	const width = math.floor(math.max(size.x - inset.x, 0) * UNITS_PER_PIXEL + 0.5) / UNITS_PER_PIXEL
	const height = math.floor(math.max(size.y - inset.y, 0) * UNITS_PER_PIXEL + 0.5) / UNITS_PER_PIXEL
	return width, height
end

return table.freeze({
	roundNearest = roundNearest,
	roundUp = roundUp,
	sizeInside = sizeInside,
})
