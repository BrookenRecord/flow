const JobQueue = require("../../.lute/lib/jobQueue")
const harness = require("../conformance/harness")
const json = require("@std/json")
const test = require("@std/test")

const VIEWPORT = { width = 400, height = 400 }
const TREES: { harness.Tree } = {
	{ name = "a", viewport = VIEWPORT, input = { style = {} } },
	{ name = "b", viewport = VIEWPORT, input = { style = {}, children = { { style = {} } } } },
}
const LAYOUTS = {
	{ boxes = { 0, 0, 1, 2 }, unsupported = {} },
	{ boxes = { 0, 0, 1, 2, 3, 4, 5, 6 }, unsupported = { "width: stretch" } },
}

const function write(run: unknown, job: unknown, layouts: unknown): string
	return json.serialize({ run = run, job = job, layouts = layouts } :: json.Value)
end

test.suite("Jobs for browsers", function(suite)
	suite:case("go to each browser once, in order", function(assert)
		const queue = JobQueue.new("run")
		assert.eq(queue:take("chrome", 0), nil)
		const first, second = queue:add(TREES), queue:add(TREES)
		assert.eq(queue:take("chrome", 0), first)
		assert.eq(queue:take("chrome", 0), second)
		assert.eq(queue:take("chrome", 0), nil)
		assert.eq(queue:take("gecko", 0), first)
		assert.eq(queue:answer("chrome", write("run", first.id, LAYOUTS)), "stored")
		assert.eq(first.layouts, { chrome = LAYOUTS })
	end)

	suite:case("are handed out again when no answer comes", function(assert)
		const queue = JobQueue.new("run")
		const job = queue:add(TREES)
		queue:take("chrome", 100)
		assert.eq(queue:take("chrome", 110), nil)
		assert.eq(queue:take("chrome", 120), job)
		assert.eq(queue:take("chrome", 130), nil)
		assert.eq(queue:answer("chrome", write("run", job.id, LAYOUTS)), "stored")
		assert.eq(queue:take("chrome", 200), nil)
	end)

	suite:case("ignore answers that nobody waits for", function(assert)
		const queue = JobQueue.new("run")
		const job = queue:add(TREES)
		-- Before the browser got the job.
		assert.eq(queue:answer("chrome", write("run", job.id, LAYOUTS)), "ignored")
		queue:take("chrome", 0)
		assert.eq(queue:answer("gecko", write("run", job.id, LAYOUTS)), "ignored")
		assert.eq(queue:answer("chrome", write("older run", job.id, LAYOUTS)), "ignored")
		assert.eq(queue:answer("chrome", write("run", 2, LAYOUTS)), "ignored")
		assert.eq(job.layouts, {})
		assert.eq(queue:answer("chrome", write("run", job.id, LAYOUTS)), "stored")
		const others = { LAYOUTS[1], { boxes = { 9, 9, 9, 9, 9, 9, 9, 9 }, unsupported = {} } }
		assert.eq(queue:answer("chrome", write("run", job.id, others)), "ignored")
		assert.eq(job.layouts, { chrome = LAYOUTS })
	end)

	suite:case("reject answers that are not their layouts", function(assert)
		const queue = JobQueue.new("run")
		const job = queue:add(TREES)
		queue:take("chrome", 0)
		const function check(body: string)
			assert.eq(queue:answer("chrome", body), "malformed")
		end
		check("")
		check("not JSON")
		check("1")
		check("{}")
		check(write(1, job.id, LAYOUTS))
		check(write("run", "1", LAYOUTS))
		check(write("run", job.id, nil))
		check(write("run", job.id, "layouts"))
		check(write("run", job.id, { LAYOUTS[1] }))
		check(write("run", job.id, { 1, 2 }))
		check(write("run", job.id, { LAYOUTS[2], LAYOUTS[1] }))
		check(write("run", job.id, { LAYOUTS[1], { boxes = LAYOUTS[2].boxes } }))
		check(write("run", job.id, { LAYOUTS[1], { boxes = { 1, 2, 3, 4, 5, 6, 7, "8" }, unsupported = {} } }))
		check('{"run":"run","job":1,"layouts":[{"boxes":[0,0,1,null],"unsupported":[]},{}]}')
		assert.eq(job.layouts, {})
		assert.eq(queue:answer("chrome", write("run", job.id, LAYOUTS)), "stored")
	end)
end)
