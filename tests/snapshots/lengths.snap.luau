--- How each kind of length resolves against each kind of basis.

const Flow = require("../../src")

const Length = Flow.Length

const INPUTS: { Flow.LengthInput } = { 0, 12, -4.5, "0%", "50%", "-25%", "33.3%", "auto" }
const BASES = { 0, 200, math.huge }

const function row(cells: { read string }): string
	const padded: { string } = {}
	for _, cell in cells do
		table.insert(padded, string.format("%-8s", cell))
	end
	return (string.gsub(table.concat(padded), "%s+$", ""))
end

const header = { "length", "nil" }
for _, basis in BASES do
	table.insert(header, tostring(basis))
end
print(row(header))

for _, input in INPUTS do
	const length = Length.parse(input)
	const cells = { tostring(input), tostring(Length.resolve(length)) }
	for _, basis in BASES do
		const pixels = Length.resolve(length, basis)
		table.insert(cells, if pixels then string.format("%.4g", pixels) else "nil")
	end
	print(row(cells))
end
