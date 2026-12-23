const browsers = require("../../.lute/lib/browsers")
const test = require("@std/test")

const MAC = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"

test.suite("Browsers", function(suite)
	suite:case("are known by their user agent", function(assert)
		const function check(userAgent: string, engine: string?, version: string)
			const actualEngine, actualVersion = browsers.identify(userAgent)
			assert.eq(actualEngine, engine)
			assert.eq(actualVersion, version)
		end
		const likeGecko = "(KHTML, like Gecko)"
		check(`{MAC} AppleWebKit/537.36 {likeGecko} Chrome/156.0.0.0 Safari/537.36`, "chrome", "156.0.0.0")
		check(`{MAC} AppleWebKit/605.1.15 {likeGecko} Version/26.1 Safari/605.1.15`, "webkit", "605.1.15")
		check(`{MAC} AppleWebKit/605.1.15 {likeGecko}`, "webkit", "605.1.15")
		check("Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:162.0) Gecko/20100101 Firefox/162.0", "gecko", "162.0")
		check("curl/8.7.1", nil, "")
	end)
end)
