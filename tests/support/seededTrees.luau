--- Random trees for `lute run compareBrowsers`. A profile, a seed and an index give the same tree on every machine, and
--- any tree can be created without those before it.
---
--- The trees use only what every browser supports. That leaves out balanced lines and `flexLineCount`, and scrollbars,
--- whose size pages cannot set in Gecko.

const harness = require("../conformance/harness")

type Style = { [string]: unknown }

--- How likely each profile makes what the others leave out or use less. Missing values take the defaults of `create`.
type Profile = {
	--- Leaves out margins, padding and borders, and gives the root and the lengths ordinary sizes.
	read isPlain: boolean?,
	read wrap: number?,
	read column: number?,
	read baseline: number?,
	read keyword: number?,
	read ratio: number?,
	read absolute: number?,
}

--- Each profile but the last stresses one feature, so that its trees show where a mistake is. `mixed` is for mistakes that
--- need several of them together.
const PROFILES: { [string]: Profile } = {
	simple = { isPlain = true },
	base = {},
	wrap = { wrap = 0.8 },
	column = { column = 0.85 },
	baseline = { baseline = 0.6 },
	keywords = { keyword = 0.4 },
	ratio = { ratio = 0.35 },
	abs = { absolute = 0.25 },
	mixed = { keyword = 0.25, ratio = 0.2, absolute = 0.2 },
}
table.freeze(PROFILES)

--- The names of the profiles, in the order to show them in.
const NAMES = table.freeze({ "simple", "base", "wrap", "column", "baseline", "keywords", "ratio", "abs", "mixed" })

--- The rooms that trees are laid out in. The first is the only one of plain trees.
const VIEWPORTS = {
	{ width = 400, height = 400 },
	{ width = 400, height = 100 },
	{ width = 120, height = 400 },
	{ width = 150, height = 80 },
}

const POSITIONS = { "start", "end", "flex-start", "flex-end", "center" }
const CONTENT_ALIGNMENTS = { "normal", "stretch", "space-between", "space-around", "space-evenly" }
for _, position in POSITIONS do
	table.insert(CONTENT_ALIGNMENTS, position)
	table.insert(CONTENT_ALIGNMENTS, `safe {position}`)
	table.insert(CONTENT_ALIGNMENTS, `unsafe {position}`)
end
const ITEM_ALIGNMENTS = { "normal", "stretch", "baseline" }
for _, position in { "self-start", "self-end", table.unpack(POSITIONS) } do
	table.insert(ITEM_ALIGNMENTS, position)
	table.insert(ITEM_ALIGNMENTS, `safe {position}`)
	table.insert(ITEM_ALIGNMENTS, `unsafe {position}`)
end
const KEYWORDS = { "min-content", "max-content", "fit-content", "stretch" }
const BASIS_KEYWORDS = { "content", table.unpack(KEYWORDS) }

const PIXELS = { 0, 5, 10, 20, 30, 40, 50, 60, 80, 100, 120 }
const PERCENTAGES = { "10%", "25%", "50%", "100%" }
const FRACTIONS = { 7.3, 12.5, 33.3, 66.7 }
const ROOT_SIZES = { 50, 100, 150, 200, 300 }
const FACTORS = { 0, 0.25, 0.5, 1, 2, 3 }
const MARGINS: { unknown } = { 5, 10, -5, -10, 3, "10%" }
const PADDINGS: { unknown } = { 1, 5, 10, "10%" }
const INSETS: { unknown } = { 0, 5, 20, -5, 7.3, "10%", "-10%" }
const GAPS: { unknown } = { 5, 10, "10%" }

--- Returns a generator of numbers from 0 up to 1. `math.random` may differ between runtimes, so this is sfc32, which
--- needs only the operations of `bit32`. https://pracrand.sourceforge.net/RNG_engines.txt
const function createRandom(name: string, seed: number, index: number): () -> number
	local a, b, c, counter = seed, index, 0, 1
	for position = 1, #name do
		c = bit32.bxor(bit32.lrotate(c, 5), string.byte(name, position))
	end
	const function random(): number
		const result = (a + b + counter) % 0x100000000
		counter = (counter + 1) % 0x100000000
		a = bit32.bxor(b, bit32.rshift(b, 9))
		b = (c + bit32.lshift(c, 3)) % 0x100000000
		c = (bit32.lrotate(c, 21) + result) % 0x100000000
		return result / 0x100000000
	end
	-- Seeds that are close to each other give similar numbers at first.
	for _ = 1, 12 do
		random()
	end
	return random
end

--- Returns the tree with an index, a whole number, among those of a profile and a seed. Its name says how to create it.
const function create(profileName: string, seed: number, index: number): harness.Tree
	const profile = PROFILES[profileName]
	const random = createRandom(profileName, seed, index)

	const function chance(probability: number): boolean
		return random() < probability
	end

	const function pick<T>(options: { read T }): T
		return options[math.floor(random() * #options) + 1]
	end

	const function maybe<T>(probability: number, options: { read T }): T?
		return if chance(probability) then pick(options) else nil
	end

	const function length(): unknown
		if chance(0.25) then
			return pick(PERCENTAGES)
		end
		return pick(if not profile.isPlain and chance(0.1) then FRACTIONS else PIXELS)
	end

	const function rootLength(probability: number): unknown
		if not chance(probability) then
			return nil
		elseif not profile.isPlain and chance(0.25) then
			return if chance(0.5) then pick(KEYWORDS) else pick(PERCENTAGES)
		end
		return pick(ROOT_SIZES)
	end

	const function maybeLength(probability: number, keywords: { string }?): unknown
		if not chance(probability) then
			return nil
		elseif keywords and profile.keyword and chance(profile.keyword) then
			return pick(keywords)
		end
		return length()
	end

	const function itemAlignment(): string
		return if profile.baseline and chance(profile.baseline) then "baseline" else pick(ITEM_ALIGNMENTS)
	end

	const function addEdges(style: Style, isRoot: boolean)
		for _, side in { "Top", "Right", "Bottom", "Left" } do
			if chance(if isRoot then 0.05 else 0.1) then
				style[`margin{side}`] = if not isRoot and chance(0.35) then "auto" else pick(MARGINS)
			end
			style[`padding{side}`] = maybe(0.07, PADDINGS)
			style[`border{side}`] = maybe(0.04, { 1, 2, 5 })
		end
	end

	--- What matters to the parent, which the root does not have.
	const function addItemStyle(style: Style)
		style.flexGrow = maybe(0.35, FACTORS)
		style.flexShrink = maybe(0.35, { 0, 0.25, 0.5, 2, 3 })
		style.flexBasis = maybeLength(0.3, BASIS_KEYWORDS)
		style.order = maybe(0.1, { -1, 1, 2 })
		if chance(profile.baseline or 0.25) then
			style.alignSelf = itemAlignment()
		end
		if profile.absolute and chance(profile.absolute) then
			style.position = if chance(0.15) then "fixed" else "absolute"
			for _, side in { "left", "right", "top", "bottom" } do
				style[side] = maybe(0.25, INSETS)
			end
		elseif chance(if profile.absolute then 0.2 else 0.05) then
			style.position = "relative"
			for _, side in { "left", "right", "top", "bottom" } do
				style[side] = maybe(0.3, INSETS)
			end
		end
		style.display = maybe(0.03, { "none" })
	end

	const function addContainerStyle(style: Style)
		if profile.column then
			style.flexDirection = maybe(profile.column, { "column", "column", "column-reverse" })
		else
			style.flexDirection = maybe(0.7, { "row", "row-reverse", "column", "column", "column-reverse" })
		end
		style.flexWrap = maybe(profile.wrap or 0.35, { "wrap", "wrap", "wrap-reverse" })
		style.justifyContent = maybe(0.35, CONTENT_ALIGNMENTS)
		style.alignContent = maybe(0.4, CONTENT_ALIGNMENTS)
		if chance(profile.baseline or 0.4) then
			style.alignItems = itemAlignment()
		end
		style.rowGap = maybe(0.2, GAPS)
		style.columnGap = maybe(0.2, GAPS)
	end

	const function createStyle(isRoot: boolean, isLeaf: boolean): Style
		const style: Style = {}
		if isRoot then
			style.width = rootLength(0.85)
			style.height = rootLength(0.5)
			if profile.absolute and chance(0.5) then
				-- In the others, boxes without a positioned ancestor are placed in the window.
				style.position = "relative"
			end
		else
			style.width = maybeLength(0.4, KEYWORDS)
			style.height = maybeLength(0.35, KEYWORDS)
			addItemStyle(style)
		end
		for _, property in { "minWidth", "maxWidth", "minHeight", "maxHeight" } do
			style[property] = maybeLength(0.12)
		end
		style.boxSizing = maybe(0.12, { "content-box" })
		style.direction = maybe(0.15, { "rtl" })
		style.overflow = maybe(0.06, { "hidden", "clip" })
		style.aspectRatio = if profile.ratio then maybe(profile.ratio, { 0.5, 1, 2, 3 }) else nil
		if not profile.isPlain then
			addEdges(style, isRoot)
		end
		if not isLeaf then
			addContainerStyle(style)
		end
		return style
	end

	const function createText(): string
		const words: { string } = {}
		for _ = 1, pick({ 1, 2, 3, 4 }) do
			table.insert(words, string.rep("H", pick({ 1, 2, 3, 4 })))
		end
		return table.concat(words, " ")
	end

	const function createNode(depth: number, isRoot: boolean): harness.Input
		const isLeaf = not isRoot and (depth == 0 or chance(0.55))
		const style = createStyle(isRoot, isLeaf)
		if isLeaf then
			return { style = style, text = if chance(0.45) then createText() else nil }
		end
		const children: { harness.Input } = {}
		for _ = 1, pick({ 1, 2, 3, 4 }) do
			table.insert(children, createNode(depth - 1, false))
		end
		return { style = style, children = children }
	end

	return {
		name = `{profileName}/{seed}/{index}`,
		viewport = if profile.isPlain or chance(0.6) then VIEWPORTS[1] else pick(VIEWPORTS),
		input = createNode(if chance(0.4) then 1 else 2, true),
	}
end

--- Reads a seed or an index: a whole number that `bit32` keeps. Returns nil if it is none.
const function readSeed(text: string): number?
	const seed = if string.match(text, "^%d+$") then tonumber(text) else nil
	return if seed and seed < 0x100000000 then seed else nil
end

--- Creates a tree again from its name. Returns nil if no tree has that name.
const function fromName(name: string): harness.Tree?
	const profile, seedText, indexText = string.match(name, "^(%a+)/(%d+)/(%d+)$")
	if not profile or not seedText or not indexText or not PROFILES[profile] then
		return nil
	end
	const seed, index = readSeed(seedText), readSeed(indexText)
	return if seed and index then create(profile, seed, index) else nil
end

return table.freeze({ NAMES = NAMES, create = create, fromName = fromName, readSeed = readSeed })
