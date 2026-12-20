--- Flow's entry point. Only what this module returns is public.

const Length = require("@self/style/length")
const Style = require("@self/style/style")

export type Length = Length.Length
export type LengthInput = Length.LengthInput
export type StyleInput = Style.StyleInput

return table.freeze({
	Length = table.freeze({
		AUTO = Length.AUTO,
		parse = Length.parse,
		isAuto = Length.isAuto,
		resolve = Length.resolve,
	}),
})
