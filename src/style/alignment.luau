--- The alignment keywords of CSS Box Alignment, and the tables that take them apart.
--- https://www.w3.org/TR/css-align-3/

type ContentPosition = "start" | "end" | "flex-start" | "flex-end" | "center"
type SafeContentPosition =
	"safe start"
	| "safe end"
	| "safe flex-start"
	| "safe flex-end"
	| "safe center"
	| "unsafe start"
	| "unsafe end"
	| "unsafe flex-start"
	| "unsafe flex-end"
	| "unsafe center"
type SelfPosition = ContentPosition | "self-start" | "self-end"
type SafeSelfPosition =
	SafeContentPosition
	| "safe self-start"
	| "safe self-end"
	| "unsafe self-start"
	| "unsafe self-end"
type Distribution = "stretch" | "space-between" | "space-around" | "space-evenly"

--- Values of `alignContent` and `justifyContent`.
export type ContentAlignment = "normal" | Distribution | ContentPosition | SafeContentPosition
--- Values of `alignItems`. `alignSelf` also accepts `"auto"`.
export type ItemAlignment = "normal" | "stretch" | "baseline" | SelfPosition | SafeSelfPosition

--- An alignment without `safe` or `unsafe`.
export type Keyword = "normal" | "baseline" | Distribution | SelfPosition

const CONTENT_POSITIONS: { Keyword } = { "start", "end", "flex-start", "flex-end", "center" }
const SELF_POSITIONS: { Keyword } = { "start", "end", "flex-start", "flex-end", "self-start", "self-end", "center" }

--- For each value of a property above, except `"auto"`: the keyword in it.
const KEYWORDS: { [string]: Keyword } = {}
--- For each of the same values: whether what would overflow the start of its container is aligned to that start instead.
--- False covers both `unsafe` and neither word. Where the two differ, as for absolutely positioned boxes,
--- `KEYWORDS[value] ~= value` tells `unsafe` apart: https://www.w3.org/TR/css-align-3/#auto-safety-position
const IS_SAFE: { [string]: boolean } = {}

--- Adds the values of a property to the tables, and returns them all. Only positions can be safe or unsafe:
--- https://www.w3.org/TR/css-align-3/#overflow-values
const function addValues(others: { Keyword }, positions: { Keyword }): { string }
	const values: { string } = {}
	const function add(value: string, keyword: Keyword, isSafe: boolean)
		table.insert(values, value)
		KEYWORDS[value] = keyword
		IS_SAFE[value] = isSafe
	end
	for _, keyword in others do
		add(keyword, keyword, false)
	end
	for _, position in positions do
		add(position, position, false)
	end
	for _, position in positions do
		add(`safe {position}`, position, true)
	end
	for _, position in positions do
		add(`unsafe {position}`, position, false)
	end
	return values
end

const CONTENT_ALIGNMENTS =
	addValues({ "normal", "stretch", "space-between", "space-around", "space-evenly" }, CONTENT_POSITIONS)
const ITEM_ALIGNMENTS = addValues({ "normal", "stretch", "baseline" }, SELF_POSITIONS)

return table.freeze({
	CONTENT_ALIGNMENTS = table.freeze(CONTENT_ALIGNMENTS),
	ITEM_ALIGNMENTS = table.freeze(ITEM_ALIGNMENTS),
	KEYWORDS = table.freeze(KEYWORDS),
	IS_SAFE = table.freeze(IS_SAFE),
})
