--- Keeps `src/` loadable in any Luau runtime: a module there may require only its own files.
--- `.config.luau` applies this rule to `src/`. `lute check` cannot do it, because it resolves `@std` and `@lute`.

const path = require("@std/path")
const query = require("@std/syntax/query")
const syntax = require("@std/syntax")

const NAME = "portable_requires"

export type Violation = {
	lintname: string,
	location: syntax.Span,
	message: string,
	severity: "error",
	sourcepath: path.Path?,
}

const function isPortable(target: string): boolean
	return string.find(target, "^%.%.?/") ~= nil or string.find(target, "^@self/") ~= nil
end

--- Returns what is wrong with a call to `require`, or nil when it is allowed.
const function findProblem(call: syntax.CstExprCall): string?
	const argument = call.arguments[1]
	if argument == nil or argument.kind ~= "expr" or argument.tag ~= "string" then
		return "Pass `require` one string literal, so that every runtime and tool can resolve it."
	end
	if isPortable(argument.value.text) then
		return nil
	end
	return `"{argument.value.text}" is not part of the library. Code in src/ may require only "./", "../" and "@self/" paths.`
end

const function lint(cst: syntax.CstStatBlock, sourcepath: path.Path?): { Violation }
	const calls = query.findAllFromRoot(cst, function(node): syntax.CstExprCall?
		return if node.kind == "expr" and node.tag == "call" then node else nil
	end).nodes

	const violations: { Violation } = {}
	for _, call in calls do
		const func = call.func
		if func.tag ~= "global" or func.name.text ~= "require" then
			continue
		end
		if const message = findProblem(call) then
			table.insert(violations, {
				lintname = NAME,
				location = call.location,
				message = message,
				severity = "error" :: "error",
				sourcepath = sourcepath,
			})
		end
	end
	return violations
end

return table.freeze({ name = NAME, lint = lint })
