--- Serves a page that lays out trees in a browser: `layoutPage.html` with the script of one command.

const command = require("./command")
const fs = require("@std/fs")
const io = require("@std/io")
const net = require("@lute/net")
const path = require("@std/path")
const process = require("@std/process")
const task = require("@lute/task")

export type Server = net.Server
export type Response = net.ServerResponse
export type Handler = (request: net.ReceivedRequest, server: Server) -> Response

const function stop(server: Server)
	-- After the answer has gone out.
	task.delay(0.1, function()
		server.close()
	end)
end

--- Serves the page with a script of this directory. `routes` has a handler for each further request, by method and path,
--- such as `GET /trees`. A page that posts to `/failed` ends the command with the error that it sent.
const function serve(script: string, port: number, routes: { read [string]: Handler }): Server
	const directory = path.join(command.findRoot(), ".lute", "lib")
	const page = fs.readFileToString(path.join(directory, "layoutPage.html"))
	const code = fs.readFileToString(path.join(directory, script))
	return net.server.serve({
		-- Only this machine can reach the page.
		hostname = "127.0.0.1",
		port = port,
		handler = function(request: net.ReceivedRequest, server: Server): net.ServerResponse
			const route = `{request.method} {request.path}`
			if route == "GET /" then
				return { status = 200, body = page, headers = { ["content-type"] = "text/html; charset=utf-8" } }
			elseif route == "GET /script.js" then
				return { status = 200, body = code, headers = { ["content-type"] = "text/javascript; charset=utf-8" } }
			elseif route == "POST /failed" then
				io.ewrite(`The page failed: {request.body}\n`)
				stop(server)
				process.exit(1)
			end
			if const handler = routes[route] then
				return handler(request, server)
			end
			return { status = 404, body = "Not found" }
		end,
	})
end

const function address(server: Server): string
	return `http://127.0.0.1:{server.port}/`
end

return table.freeze({ address = address, serve = serve, stop = stop })
