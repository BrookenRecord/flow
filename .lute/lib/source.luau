--- Writes values as Luau source.

-- Words that cannot be the key of a table without brackets.
const RESERVED: { [string]: boolean } = {
	["and"] = true,
	["break"] = true,
	["do"] = true,
	["else"] = true,
	["elseif"] = true,
	["end"] = true,
	["false"] = true,
	["for"] = true,
	["function"] = true,
	["if"] = true,
	["in"] = true,
	["local"] = true,
	["nil"] = true,
	["not"] = true,
	["or"] = true,
	["repeat"] = true,
	["return"] = true,
	["then"] = true,
	["true"] = true,
	["until"] = true,
	["while"] = true,
}
table.freeze(RESERVED)

--- Whether a string can be a name in Luau, such as a key without brackets.
const function isIdentifier(key: string): boolean
	return string.match(key, "^[%a_][%w_]*$") ~= nil and not RESERVED[key]
end

--- Keys are sorted, so that writing the same value again gives the same source.
const function serialize(value: unknown, out: { string })
	if type(value) == "number" then
		table.insert(
			out,
			if value == math.floor(value) then string.format("%d", value) else string.format("%.17g", value)
		)
	elseif type(value) == "string" then
		table.insert(out, string.format("%q", value))
	elseif type(value) == "boolean" then
		table.insert(out, tostring(value))
	elseif type(value) == "table" then
		const items = value :: { [unknown]: unknown }
		const list = value :: { unknown }
		table.insert(out, "{ ")
		if #list > 0 then
			for _, item in ipairs(list) do
				serialize(item, out)
				table.insert(out, ", ")
			end
		else
			const keys: { string } = {}
			for key in items do
				-- `json.deserialize` marks objects with a key that is not a string.
				if type(key) == "string" then
					table.insert(keys, key)
				end
			end
			table.sort(keys)
			for _, key in keys do
				table.insert(out, if isIdentifier(key) then key else `["{key}"]`)
				table.insert(out, " = ")
				serialize(items[key], out)
				table.insert(out, ", ")
			end
		end
		table.insert(out, "}")
	else
		error(`Cannot write a {type(value)}`)
	end
end

--- Returns a number, string, boolean or table as Luau source on one line, with sorted keys.
const function toSource(value: unknown): string
	const out: { string } = {}
	serialize(value, out)
	return table.concat(out)
end

return table.freeze({ isIdentifier = isIdentifier, toSource = toSource })
