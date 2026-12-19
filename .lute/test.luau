--- `lute run test`: every unit test, then every snapshot.

const command = require("./lib/command")

command.runAll({
	{ label = "unit tests", args = { command.LUTE, "test", "tests" } },
	{ label = "snapshots", args = { command.LUTE, "test", "snapshots", "tests" } },
})
