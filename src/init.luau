--- Flow's entry point. Only what this module returns is public.

const Length = require("@self/style/length")

export type Length = Length.Length
export type LengthInput = Length.LengthInput

return table.freeze({
	Length = Length,
})
