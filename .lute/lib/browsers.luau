--- Lays out trees in every browser that has the page of `lute run compareBrowsers` open.

const JobQueue = require("./jobQueue")
const agreement = require("./agreement")
const harness = require("../../tests/conformance/harness")
const io = require("@std/io")
const json = require("@std/json")
const pageServer = require("./pageServer")
const process = require("@std/process")
const task = require("@lute/task")
const time = require("@lute/time")

type Engine = agreement.Engine
type Handler = pageServer.Handler
type Job = JobQueue.Job

type BrowsersData = {
	read server: pageServer.Server,
	--- The browsers to wait for. Others get no work.
	read engines: { Engine },
	read queue: JobQueue.JobQueue,
}

const Browsers = {}
Browsers.__index = Browsers
export type Browsers = setmetatable<BrowsersData, typeof(Browsers)>

--- How long a request for work is held, in seconds.
const HOLD = 20
--- How often to look for new work or answers. Every round of simplifying waits for this.
const TICK = 0.01

--- Tells which engine a browser has, and its version, by its user agent. Chrome's also names WebKit, and WebKit's says it
--- is like Gecko.
const function identify(userAgent: string): (Engine?, string)
	if const version = string.match(userAgent, "Chrome/([%d.]+)") then
		return "chrome", version
	elseif const version = string.match(userAgent, "AppleWebKit/([%d.]+)") then
		return "webkit", version
	elseif const version = string.match(userAgent, "rv:([%d.]+)%) Gecko/") then
		return "gecko", version
	end
	return nil, ""
end

--- Serves the page. Pages stay open between runs, and reload when `run` in the answer to them changes.
function Browsers.new(port: number, engines: { Engine }): Browsers
	const queue = JobQueue.new(`{process.pid()}-{os.time()}`)
	const start = time.now()
	const versions: { [Engine]: string } = {}

	const function engineOf(userAgent: string?): Engine?
		const engine, version = identify(userAgent or "")
		if not engine or not table.find(engines, engine) then
			return nil
		end
		if versions[engine] ~= version then
			versions[engine] = version
			io.write(`{agreement.NAMES[engine]} {version} has opened the page\n`)
		end
		return engine
	end

	const sendJob: Handler = function(request)
		const engine = engineOf(request.headers["user-agent"])
		-- A page from another run is about to reload, and would lose a job.
		const pageRun = request.query.run or ""
		const isOld = pageRun ~= "" and pageRun ~= queue.run
		const asked = time.now()
		while not isOld and time.since(asked) < HOLD do
			if const job = engine and queue:take(engine, time.since(start)) then
				return `\{"run":"{queue.run}","id":{job.id},"trees":{job.trees}}`
			end
			task.wait(TICK)
		end
		return json.serialize({ run = queue.run })
	end

	const takeAnswer: Handler = function(request)
		const engine = engineOf(request.headers["user-agent"])
		const outcome = if engine then queue:answer(engine, request.body) else "ignored"
		if outcome == "malformed" then
			const problem = `Got an answer that is not the layouts of a job: {string.sub(request.body, 1, 200)}`
			io.ewrite(`{problem}\n`)
			return { status = 400, body = problem }
		end
		return if outcome == "stored" then "Thanks" else { status = 409, body = "Nobody waits for this answer" }
	end

	const fail: Handler = function(request, server)
		if request.query.run ~= queue.run then
			return { status = 409, body = "This is another run" }
		end
		return pageServer.fail(request, server)
	end

	const server = pageServer.serve("compareBrowsers.js", port, {
		["GET /job"] = sendJob,
		["POST /answer"] = takeAnswer,
		["POST /failed"] = fail,
	})
	return setmetatable({ server = server, engines = engines, queue = queue }, Browsers)
end

--- Hands trees to the browsers, and returns the job to wait for.
function Browsers.submit(self: Browsers, trees: { harness.Tree }): Job
	return self.queue:add(trees)
end

--- Waits until every browser has laid out the trees of a job, and returns the layouts of each.
function Browsers.wait(self: Browsers, job: Job): { read [Engine]: { read JobQueue.Layout } }
	const start = time.now()
	local isReported = false
	while true do
		const missing: { string } = {}
		for _, engine in self.engines do
			if not job.layouts[engine] then
				table.insert(missing, agreement.NAMES[engine])
			end
		end
		if #missing == 0 then
			return job.layouts
		elseif not isReported and time.since(start) > 10 then
			isReported = true
			const address = pageServer.address(self.server)
			io.write(`Waiting for {table.concat(missing, ", ")}. Is {address} open there, in a visible window?\n`)
		end
		task.wait(TICK)
	end
	return job.layouts
end

return table.freeze({ identify = identify, new = Browsers.new })
