return {
	luau = {
		languagemode = "strict",
	},
	lute = {
		lint = {
			-- Any reported violation fails `lute run check`, whatever its severity.
			-- These two rules are off by default in Lute.
			ruleconfigs = {
				no_any = { off = false },
				prefer_const = { off = false },
			},
			overrides = {
				-- The library must load in any Luau runtime; tests and commands may use Lute.
				{ paths = { "src/**" }, rulepaths = { ".lute/lints" } },
			},
		},
	},
}
