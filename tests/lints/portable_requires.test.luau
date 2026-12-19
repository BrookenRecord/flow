const parser = require("@std/syntax/parser")
const portableRequires = require("../../.lute/lints/portable_requires")
const test = require("@std/test")

const function lint(source: string): { portableRequires.Violation }
	return portableRequires.lint(parser.parseBlock(source), nil)
end

test.suite("portable_requires", function(suite)
	suite:case("allows paths inside the library", function(assert)
		for _, target in { "./length", "../style/length", "../../src", "@self/style/length" } do
			assert.eq(#lint(`const m = require("{target}")`), 0)
		end
	end)

	suite:case("rejects aliases and bare names", function(assert)
		for _, target in { "@std/fs", "@lute/process", "@selfish/module", "module", "/absolute", ".hidden" } do
			assert.eq(#lint(`const m = require("{target}")`), 1)
		end
	end)

	suite:case("rejects anything but one string literal", function(assert)
		for _, argument in { "script.Parent", "name", '"./" .. name', "" } do
			assert.eq(#lint(`const m = require({argument})`), 1)
		end
	end)

	suite:case("finds requires inside functions and reports where they are", function(assert)
		const violations = lint('const function load()\n\treturn require("@std/fs")\nend')
		assert.eq(#violations, 1)
		assert.eq(violations[1].location.beginLine, 2)
		assert.strContains(violations[1].message, "@std/fs")
	end)

	suite:case("ignores other calls, strings and comments", function(assert)
		assert.eq(#lint('print("@std/fs")\n-- require("@std/fs")\nother.require("@std/fs")'), 0)
	end)
end)
