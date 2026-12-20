--- `lute run bench [text]`: times layouts of whole trees, both interpreted and compiled to native code, and prints the
--- memory that nodes take. With an argument, only the cases whose name contains it run.
---
--- Native code is measured on a temporary copy of the files in which every module starts with `--!native`.

const command = require("./lib/command")
const fs = require("@std/fs")
const io = require("@std/io")
const path = require("@std/path")
const process = require("@std/process")
const system = require("@std/system")

--- How many processes time each mode. They differ more from each other than the layouts in one process do.
const ROUNDS = 7

--- Everything that the benchmarks load.
const COPIED = { "src", "benches", "tests/support" }

--- Copies the Luau files of a directory, and makes the copies ask for native code.
const function copyAsNative(from: string, to: string)
	fs.createDirectory(to, { makeParents = true })
	for _, entry in fs.listDirectory(from) do
		const source, target = `{from}/{entry.name}`, `{to}/{entry.name}`
		if entry.type == "dir" then
			copyAsNative(source, target)
		elseif string.find(entry.name, "%.luau$") then
			fs.writeStringToFile(target, `--!native\n{fs.readFileToString(source)}`)
		end
	end
end

type Result = { name: string, value: number }

--- Runs a script in a new process and reads the lines it prints: a name, a tab and a number.
const function run(script: string, ...: string): { Result }
	const result = process.run({ command.LUTE, script, ... })
	if not result.ok then
		error(`{script} failed:\n{result.stdout}{result.stderr}`, 0)
	end
	const results: { Result } = {}
	for name, value in string.gmatch(result.stdout, "([^\t\n]+)\t([^\n]+)") do
		table.insert(results, { name = name, value = tonumber(value) or error(`{script} printed {value}`, 0) })
	end
	return results
end

--- The median of some times, and the lowest and the highest.
const function summarize(times: { number }): string
	table.sort(times)
	const median = times[(#times + 1) // 2]
	return string.format("%6.0f (%.0f-%.0f)", median, times[1], times[#times])
end

const function bench(root: string, copy: string, filter: string?)
	const arguments = if filter then { filter } else {}
	const modes = {
		{ directory = root, times = {} :: { [string]: { number } } },
		{ directory = copy, times = {} :: { [string]: { number } } },
	}
	const names: { string } = {}
	for round = 1, ROUNDS do
		io.ewrite(`Round {round} of {ROUNDS}\n`)
		-- In turns, so that whatever else the computer does affects both.
		for _, mode in modes do
			for _, result in run(`{mode.directory}/benches/layout.luau`, table.unpack(arguments)) do
				const times = mode.times[result.name] or {}
				mode.times[result.name] = times
				table.insert(times, result.value)
				if not table.find(names, result.name) then
					table.insert(names, result.name)
				end
			end
		end
		if #names == 0 then
			error(`No benchmark has "{filter}" in its name`, 0)
		end
	end

	print(`\nMicroseconds for a tree of about 1,000 nodes: median (lowest-highest) of {ROUNDS} processes\n`)
	print(string.format("%-32s %-22s %s", "", "   interpreted", "   native"))
	for _, name in names do
		const interpreted, native = summarize(modes[1].times[name]), summarize(modes[2].times[name])
		print(string.format("%-32s %-22s %s", name, interpreted, native))
	end

	if filter == nil then
		print("\nBytes for each node\n")
		for _, result in run(`{root}/benches/memory.luau`) do
			print(string.format("%-48s %6.0f", result.name, result.value))
		end
	end
end

-- The first argument is the path of this script.
const args = { ... }
-- Names have spaces, so this also works without quotes.
const filter = if #args > 1 then table.concat(args, " ", 2) else nil
const root = command.findRoot()
-- Interrupting the command leaves this directory behind. The system clears its temporary files in time.
const copy = path.format(path.join(system.tmpdir(), `flow-bench-{process.pid()}`))
const succeeded, problem = pcall(function()
	for _, directory in COPIED do
		copyAsNative(`{root}/{directory}`, `{copy}/{directory}`)
	end
	bench(root, copy, filter)
end)
fs.removeDirectory(copy, { recursive = true })
if not succeeded then
	io.ewrite(`{tostring(problem)}\n`)
	process.exit(1)
end
