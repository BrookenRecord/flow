const convert = require("../../.lute/lib/taffyCase")
const luau = require("@std/luau")
const test = require("@std/test")

const XML = [[
<test name="example" use-rounding="false">
  <viewport width="100px" height="max-content"/>
  <input>
    <div direction="rtl" margin-left="-1.5px" width="50%" aspect-ratio="2" align-self="safe end">
      <text overflow-x="scroll">
        HH]] .. "\u{200B}" .. [[HHH
      </text>
      <div/>
      <div grid-template-rows="40px 12.5px" grid-column-start="1" grid-column-end="span 4"/>
    </div>
  </input>
  <expectations>
    <node x="0" y="-1.5" width="10" height="20">
      <node x="1" y="2" width="3" height="4" scroll_width="5" scroll_height="6"/>
      <node x="0" y="0" width="0" height="0"/>
      <node x="9" y="9" width="9" height="9" resolved-rows="40px 12.5px" resolved-columns="30px"/>
    </node>
  </expectations>
</test>]]

test.suite("Taffy case conversion", function(suite)
	suite:case("keeps everything in the XML", function(assert)
		const load = luau.load(luau.compile(`return {convert("example", XML)}`))
		assert.eq(load(), {
			name = "example",
			rounding = false,
			viewport = { width = 100, height = "max-content" },
			input = {
				style = {
					direction = "rtl",
					marginLeft = -1.5,
					width = "50%",
					aspectRatio = 2,
					alignSelf = "safe end",
				},
				children = {
					{ style = { overflowX = "scroll" }, text = "HH HHH" },
					{ style = {} },
					{ style = { gridTemplateRows = "40px 12.5px", gridColumnStart = 1, gridColumnEnd = "span 4" } },
				},
			},
			expected = {
				x = 0,
				y = -1.5,
				width = 10,
				height = 20,
				children = {
					{ x = 1, y = 2, width = 3, height = 4, scrollWidth = 5, scrollHeight = 6 },
					{ x = 0, y = 0, width = 0, height = 0 },
					{ x = 9, y = 9, width = 9, height = 9, resolvedRows = "40px 12.5px", resolvedColumns = "30px" },
				},
			},
		})
	end)

	suite:case("rejects what it does not understand", function(assert)
		const changes = {
			-- Not XML, or XML that the parser leaves out.
			{ "</test>", "", "line 19: expected </test>" },
			{ "</test>", "</test><test/>", "line 19: expected nothing after the first element" },
			{ "<div/>", "<!-- comment --><div/>", "line 8: expected </div>" },
			{ "HHH", "&amp;", "line 6: expected </text>" },
			{ 'width="50%"', "width='50%'", "line 4: cannot read the value of width" },
			{ 'width="50%"', 'width="50%" width="1px"', "line 4: attribute width appears twice" },
			{ "<div/>", "<div", "line 8: cannot read the attributes of <div>" },
			-- Elements.
			{ "test", "suite", "expected <test>, got <suite>" },
			{ "expectations", "other", 'to contain "<viewport><input><expectations>", got "<viewport><input><other>"' },
			{ "<div/>", "<span/>", "unknown element <span> in <input>" },
			{ '<node x="1"', '<box x="1"', "unknown element <box> in <expectations>" },
			{ "<input>", "<input><div/>", "expected one root in <input> and one in <expectations>" },
			{ "<expectations>", "<expectations><node/>", "expected one root in <input> and one in <expectations>" },
			{
				'height="max-content"/>',
				'height="1"><div/></viewport>',
				'expected <viewport> to contain "", got "<div>"',
			},
			{ "HHH", "<div/>", 'expected <text> to contain "", got "<div>"' },
			-- Attributes.
			{ 'direction="rtl"', 'colour="red"', "unknown attribute colour in <div>" },
			{ 'y="2"', 'y="2" z="3"', "unknown attribute z in <node>" },
			{ 'height="max-content"', "", "<viewport> has no height" },
			{ ' scroll_height="6"', "", "<node> has no scroll_height" },
			{ ' resolved-rows="40px 12.5px"', "", "<node> has no resolved-rows" },
			{ ' resolved-columns="30px"', "", "<node> has no resolved-columns" },
			{ "<input>", '<input id="1">', "unknown attribute id in <input>" },
			{ ' scroll_width="5"', "", "<node> has no scroll_width" },
			{ "<expectations>", '<expectations id="1">', "unknown attribute id in <expectations>" },
			-- Values.
			{ 'name="example"', 'name="other"', 'expected the case to have the name of its file, got "other"' },
			{ '"false"', '"no"', 'expected use-rounding to be true or false, got "no"' },
			{ '"100px"', '"50%"', 'cannot convert width="50%" in <viewport>' },
			{ '"50%"', '"2em"', 'cannot convert width="2em" in <div>' },
			{ 'y="2"', 'y="2px"', 'expected y in <node> to be a number, got "2px"' },
			{ 'width="50%"', 'width="40px 12.5px"', 'cannot convert width="40px 12.5px" in <div>' },
			{ 'width="50%"', 'width="span 4"', 'cannot convert width="span 4" in <div>' },
			{
				'grid-template-rows="40px 12.5px"',
				'grid-template-rows="[a] 40px"',
				'cannot convert grid-template-rows="[a] 40px" in <div>',
			},
			{
				'grid-template-rows="40px 12.5px"',
				'grid-template-rows="-40px 40px"',
				'cannot convert grid-template-rows="-40px 40px" in <div>',
			},
			{
				'"span 4"',
				'"span 4 a"',
				'expected grid-column-end in <div> to be a number or a span, got "span 4 a"',
			},
			{ '"span 4"', '"span 0"', 'expected grid-column-end in <div> to be a number or a span, got "span 0"' },
			{ '"span 4"', '"span a"', 'expected grid-column-end in <div> to be a number or a span, got "span a"' },
			{
				'resolved-columns="30px"',
				'resolved-columns="30px 1fr"',
				'expected resolved-columns in <node> to be a list of sizes in pixels, got "30px 1fr"',
			},
			{
				'resolved-columns="30px"',
				'resolved-columns="none"',
				'expected resolved-columns in <node> to be a list of sizes in pixels, got "none"',
			},
			-- Text.
			{ "HHH", "H HH", "expected the text to be letters and digits, with zero-width spaces between words" },
			{ "<div/>", "words", "unexpected text in <div>" },
			{ "<input>", "<input>words", "unexpected text in <input>" },
			{ "<expectations>", "<expectations>words", "unexpected text in <expectations>" },
		}
		for _, change in changes do
			-- Both ends of an element are renamed, so every match is replaced.
			const pieces = string.split(XML, change[1])
			assert.that(#pieces > 1, `"{change[1]}" is not in the example`)
			assert.throwsWith(change[3], convert, "example", table.concat(pieces, change[2]))
		end
	end)
end)
