--- Describes a value from a host in an error message: strings in quotes, numbers as they are, anything else by its type.
const function describe(value: unknown): string
	if type(value) == "string" then
		return `"{value}"`
	end
	return if type(value) == "number" then tostring(value) else type(value)
end

return describe
