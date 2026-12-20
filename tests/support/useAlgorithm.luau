--- Registers an algorithm for nodes with children while the cases of a suite run, then puts back what was there before,
--- also when a case fails. Takes the `beforeAll` and `afterAll` hooks of the suite, which has only one of each.

const Contract = require("../../src/compute/contract")
const Dispatch = require("../../src/compute/dispatch")
const types = require("@std/test/types")

const function useAlgorithm(suite: types.TestSuite, algorithm: Contract.Algorithm)
	local previous: Contract.Algorithm? = nil
	suite:beforeAll(function()
		previous = Dispatch.algorithms.flex
		Dispatch.algorithms.flex = algorithm
	end)
	suite:afterAll(function()
		Dispatch.algorithms.flex = previous
	end)
end

return useAlgorithm
