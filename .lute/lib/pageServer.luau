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

--- Ends the command with the error that a page sent.
const fail: Handler = function(request, server)
	io.ewrite(`The page failed: {request.body}\n`)
	stop(server)
	return process.exit(1)
end

--- Reads a port from an argument of a command. Returns nil if it is none.
const function readPort(text: string): number?
	const port = if string.match(text, "^%d+$") then tonumber(text) else nil
	return if port and port >= 1 and port <= 65535 then port else nil
end

--- Serves the page with a script of this directory. `routes` has a handler for each further request, by method and path,
--- such as `GET /trees`. Unless they have one for `POST /failed`, a page that sends that ends the command.
const function serve(script: string, port: number, routes: { read [string]: Handler }): Server
	const directory = path.join(command.findRoot(), ".lute", "lib")
	const page = fs.readFileToString(path.join(directory, "layoutPage.html"))
	const code = fs.readFileToString(path.join(directory, script))
	const configuration: net.Configuration = {
		-- Only this machine can reach the page.
		hostname = "127.0.0.1",
		port = port,
		handler = function(request: net.ReceivedRequest, server: Server): Response
			const route = `{request.method} {request.path}`
			if const handler = routes[route] then
				return handler(request, server)
			elseif route == "GET /" then
				return { status = 200, body = page, headers = { ["content-type"] = "text/html; charset=utf-8" } }
			elseif route == "GET /script.js" then
				return { status = 200, body = code, headers = { ["content-type"] = "text/javascript; charset=utf-8" } }
			elseif route == "POST /failed" then
				return fail(request, server)
			end
			return { status = 404, body = "Not found" }
		end,
	}
	const succeeded, result = pcall(net.server.serve, configuration)
	if not succeeded then
		io.ewrite(`Cannot serve on port {port}. Is another command using it?\n`)
		return process.exit(1)
	end
	return result
end

const function address(server: Server): string
	return `http://127.0.0.1:{server.port}/`
end

return table.freeze({ address = address, fail = fail, readPort = readPort, serve = serve, stop = stop })
