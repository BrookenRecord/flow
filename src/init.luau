--- Flow's entry point. Only what this module returns is public.

const Length = require("@self/style/length")
const Node = require("@self/tree/node")
const Root = require("@self/compute/root")
const Style = require("@self/style/style")

export type AvailableSpace = Node.AvailableSpace
export type Layout = Node.Layout
export type LayoutOptions = Root.LayoutOptions
export type LengthInput = Length.LengthInput
export type MeasureFunction = Node.MeasureFunction
export type Node = Node.Node
export type StyleInput = Style.StyleInput

return table.freeze({
	Node = Node,
	computeLayout = Root.computeLayout,
})
