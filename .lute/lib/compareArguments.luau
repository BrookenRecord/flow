--- Reads the arguments of `lute run compareBrowsers`.

const agreement = require("./agreement")
const harness = require("../../tests/conformance/harness")
const pageServer = require("./pageServer")
const seededTrees = require("../../tests/support/seededTrees")

type Engine = agreement.Engine

export type Arguments = {
	--- The seed of the trees, unless there is a single tree.
	read seed: number,
	read tree: harness.Tree?,
	read port: number,
	read engines: { Engine },
}

const DEFAULT_SEED = 1
const DEFAULT_PORT = 8798

const function readEngines(names: string): ({ Engine }, string?)
	const engines: { Engine } = {}
	for _, name in string.split(names, ",") do
		local engine: Engine? = nil
		for _, known in agreement.ENGINES do
			if known == name then
				engine = known
			end
		end
		if not engine then
			return {}, `Not an engine: "{name}". Expected some of {table.concat(agreement.ENGINES, ",")}`
		elseif table.find(engines, engine) then
			return {}, `The engines name {name} twice`
		end
		table.insert(engines, engine)
	end
	return engines, nil
end

--- Returns the arguments, or nil and what is wrong with them.
return function(args: { read string }): (Arguments?, string?)
	if #args > 3 then
		return nil, "Usage: lute run compareBrowsers [seed | tree] [port] [engines]"
	end
	const first = args[1] or tostring(DEFAULT_SEED)
	const tree = seededTrees.fromName(first)
	const seed = seededTrees.readSeed(first)
	if not tree and not seed then
		return nil, `Neither a seed, which is a whole number from 0 up to 2^32, nor the name of a tree: {first}`
	end
	const port = if args[2] then pageServer.readPort(args[2]) else DEFAULT_PORT
	if not port then
		return nil, `Not a port, which is a whole number from 1 to 65535: {args[2]}`
	end
	local engines = agreement.ENGINES
	if args[3] then
		local problem: string?
		engines, problem = readEngines(args[3])
		if problem then
			return nil, problem
		end
	end
	if not tree and #engines < 2 then
		-- A browser alone may be the one that is wrong.
		return nil, "A seed needs at least two engines, because only browsers that agree show that Flow is wrong"
	end
	return { seed = seed or DEFAULT_SEED, tree = tree, port = port, engines = engines }, nil
end
