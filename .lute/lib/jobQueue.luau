--- The trees that browsers lay out, in jobs that every browser takes and answers once. Knows nothing of the server, so
--- that tests can lose, repeat and garble answers.

const agreement = require("./agreement")
const harness = require("../../tests/conformance/harness")
const json = require("@std/json")

type Engine = agreement.Engine

--- What a browser made of a tree. `unsupported` lists the declarations that it does not support, such as `width: stretch`.
export type Layout = { read boxes: agreement.Boxes, read unsupported: { read string } }

--- Trees that each browser lays out in one go.
export type Job = {
	read id: number,
	--- The trees as JSON.
	read trees: string,
	--- How many nodes each tree has.
	read nodes: { number },
	--- When each browser last got the job.
	read sent: { [Engine]: number },
	read layouts: { [Engine]: { Layout } },
}

type JobQueueData = {
	--- Names the run of the command. Pages stay open between runs, and an answer may belong to an earlier one.
	read run: string,
	read jobs: { Job },
}

const JobQueue = {}
JobQueue.__index = JobQueue
export type JobQueue = setmetatable<JobQueueData, typeof(JobQueue)>

--- A browser that has not answered for this many seconds gets the job again: the job or its answer may be lost.
const RETRY = 15

const function countNodes(input: harness.Input): number
	local count = 1
	for _, child in input.children or {} do
		count += countNodes(child)
	end
	return count
end

const function isList(value: unknown, itemType: string, count: number?): boolean
	if type(value) ~= "table" then
		return false
	end
	const items = value :: { unknown }
	for _, item in items do
		if type(item) ~= itemType then
			return false
		end
	end
	return count == nil or #items == count
end

--- Checks the layouts that a browser sent for a job. Returns nil for any that later code could not read.
const function readLayouts(job: Job, value: unknown): { Layout }?
	if not isList(value, "table", #job.nodes) then
		return nil
	end
	const layouts: { Layout } = {}
	for index, item in value :: { { [string]: unknown } } do
		if not isList(item.boxes, "number", 4 * job.nodes[index]) or not isList(item.unsupported, "string") then
			return nil
		end
		layouts[index] = { boxes = item.boxes :: { number }, unsupported = item.unsupported :: { string } }
	end
	return layouts
end

function JobQueue.new(run: string): JobQueue
	const jobs: { Job } = {}
	return setmetatable({ run = run, jobs = jobs }, JobQueue)
end

function JobQueue.add(self: JobQueue, trees: { harness.Tree }): Job
	const nodes: { number } = {}
	for index, tree in trees do
		nodes[index] = countNodes(tree.input)
	end
	const job: Job = {
		id = #self.jobs + 1,
		trees = json.serialize(trees :: json.Value),
		nodes = nodes,
		sent = {},
		layouts = {},
	}
	table.insert(self.jobs, job)
	return job
end

--- Returns the first job that a browser has to do, or nil. `now` is a time in seconds.
function JobQueue.take(self: JobQueue, engine: Engine, now: number): Job?
	for _, job in self.jobs do
		const sent = job.sent[engine]
		if not job.layouts[engine] and (sent == nil or now - sent > RETRY) then
			job.sent[engine] = now
			return job
		end
	end
	return nil
end

--- Stores the answer of a browser, which is JSON. "ignored" is for answers that no one waits for: those of another run,
--- repeated ones, and those to a job that the browser never got. "malformed" is for what the page never sends.
function JobQueue.answer(self: JobQueue, engine: Engine, body: string): "stored" | "ignored" | "malformed"
	const succeeded, answer = pcall(json.deserialize, body)
	if not succeeded or type(answer) ~= "table" then
		return "malformed"
	end
	const fields = answer :: { [string]: unknown }
	const run, id = fields.run, fields.job
	if type(run) ~= "string" or type(id) ~= "number" then
		return "malformed"
	elseif run ~= self.run then
		return "ignored"
	end
	const job = self.jobs[id]
	if not job or not job.sent[engine] or job.layouts[engine] then
		return "ignored"
	end
	if const layouts = readLayouts(job, fields.layouts) then
		job.layouts[engine] = layouts
		return "stored"
	end
	return "malformed"
end

return table.freeze({ new = JobQueue.new })
