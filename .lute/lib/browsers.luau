--- Lays out trees in every browser that has the page of `lute run compareBrowsers` open.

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

--- What a browser made of a tree. `unsupported` lists the declarations that it does not support, such as `width: stretch`.
export type Layout = { read boxes: agreement.Boxes, read unsupported: { read string } }

--- Trees that each browser lays out in one go.
type Job = {
	read body: string,
	read count: number,
	--- When each browser last got the job.
	read sent: { [Engine]: time.Instant },
	read layouts: { [Engine]: { Layout } },
}

type BrowsersData = {
	read server: pageServer.Server,
	--- The browsers to wait for. Others get no work.
	read engines: { Engine },
	read jobs: { Job },
	--- The versions of the browsers that have opened the page.
	read versions: { [Engine]: string },
}

const Browsers = {}
Browsers.__index = Browsers
export type Browsers = setmetatable<BrowsersData, typeof(Browsers)>

--- How long a request for work is held, in seconds.
const HOLD = 20
--- A browser that has not answered for this long gets the job again, because its answer or the job may be lost.
const RETRY = 15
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

--- The first job that a browser has to do.
const function takeJob(jobs: { Job }, engine: Engine): number?
	for id, job in jobs do
		const sent = job.sent[engine]
		if not job.layouts[engine] and (sent == nil or time.since(sent) > RETRY) then
			job.sent[engine] = time.now()
			return id
		end
	end
	return nil
end

const function toJson(value: json.Value): pageServer.Response
	return { status = 200, body = json.serialize(value), headers = { ["content-type"] = "application/json" } }
end

--- Serves the page. Pages stay open between runs, and reload when `run` in the answer to them changes.
function Browsers.new(port: number, engines: { Engine }): Browsers
	const jobs: { Job } = {}
	const versions: { [Engine]: string } = {}
	const run = tostring(process.pid())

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
		const isOld = pageRun ~= "" and pageRun ~= run
		const start = time.now()
		while not isOld and time.since(start) < HOLD do
			if const id = engine and takeJob(jobs, engine) then
				return `\{"run":"{run}","id":{id},"trees":{jobs[id].body}}`
			end
			task.wait(TICK)
		end
		return toJson({ run = run })
	end

	const takeAnswer: Handler = function(request)
		const engine = engineOf(request.headers["user-agent"])
		const answer = json.deserialize(request.body) :: { [string]: unknown }
		const job = jobs[answer.job :: number]
		const layouts = answer.layouts :: { Layout }
		-- A job from an earlier run may be answered late.
		if engine and job and #layouts == job.count then
			job.layouts[engine] = layouts
		end
		return "Thanks"
	end

	const server = pageServer.serve("compareBrowsers.js", port, {
		["GET /job"] = sendJob,
		["POST /answer"] = takeAnswer,
	})
	return setmetatable({ server = server, engines = engines, jobs = jobs, versions = versions }, Browsers)
end

--- Hands trees to the browsers, and returns the job to wait for.
function Browsers.submit(self: Browsers, trees: { harness.Tree }): Job
	const job: Job = { body = json.serialize(trees :: json.Value), count = #trees, sent = {}, layouts = {} }
	table.insert(self.jobs, job)
	return job
end

--- Waits until every browser has laid out the trees of a job, and returns the layouts of each.
function Browsers.wait(self: Browsers, job: Job): { read [Engine]: { read Layout } }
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
