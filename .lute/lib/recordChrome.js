// The page of `lute run recordChrome`: lays out every tree in Chrome and sends back where each node went. `build` and
// `layOut` come from `layoutPage.html`.
"use strict";

// Positions are from the parent, except that those of absolutely positioned nodes are from their containing block: the
// nearest ancestor that is positioned, or the window.
function containingBlock(element, window) {
	if (getComputedStyle(element).position === "absolute") {
		for (let ancestor = element.parentElement; ancestor !== window; ancestor = ancestor.parentElement) {
			if (getComputedStyle(ancestor).position !== "static") {
				return ancestor;
			}
		}
		return window;
	}
	return element.parentElement;
}

// Named as in Flow's layouts.
const EDGES = ["margin", "padding", "border"].flatMap((box) =>
	["Left", "Top", "Right", "Bottom"].map((side) => ({ name: box + side, box, side })));

// Adds the used margins, padding and borders, leaving out those that are 0.
function describeEdges(element, layout) {
	if (element.getClientRects().length === 0) {
		// Hidden: there is no box, and the computed style has what was specified instead of used values.
		return;
	}
	const computed = getComputedStyle(element);
	for (const { name, box, side } of EDGES) {
		const text = computed[box + side + (box === "border" ? "Width" : "")];
		if (!/^-?[\d.]+(e-?\d+)?px$/.test(text)) {
			throw new Error(`Chrome gives no used value for ${name}: ${text}`);
		}
		const value = parseFloat(text);
		if (value !== 0) {
			layout[name] = value;
		}
	}
}

function describe(element, window) {
	const box = element.getBoundingClientRect();
	const origin = containingBlock(element, window).getBoundingClientRect();
	const layout = { x: box.x - origin.x, y: box.y - origin.y, width: box.width, height: box.height };
	// How far the node can be scrolled, as Taffy records it, in whole pixels. Left out where it is 0 on both axes.
	const scrollWidth = element.scrollWidth - element.clientWidth;
	const scrollHeight = element.scrollHeight - element.clientHeight;
	if (scrollWidth !== 0 || scrollHeight !== 0) {
		layout.scrollWidth = scrollWidth;
		layout.scrollHeight = scrollHeight;
	}
	describeEdges(element, layout);
	if (element.children.length > 0) {
		layout.children = Array.from(element.children, (child) => describe(child, window));
	}
	return layout;
}

function refuse(element, name, text) {
	throw new Error(`Chrome does not accept ${name}: ${text}`);
}

function record(tree) {
	const layout = layOut(tree, refuse, describe);
	layout.x = 0;
	layout.y = 0;
	return { name: tree.name, layout };
}

(async () => {
	const status = document.getElementById("status");
	try {
		await document.fonts.load("10px ahem");
		const suites = await (await fetch("/trees")).json();
		const results = {};
		let count = 0;
		for (const [suite, trees] of Object.entries(suites)) {
			results[suite] = trees.map(record);
			count += trees.length;
		}
		const body = JSON.stringify({ devicePixelRatio: window.devicePixelRatio, suites: results });
		const answer = await fetch("/results", { method: "POST", body });
		status.textContent = `Recorded ${count} trees. ${await answer.text()}`;
	} catch (error) {
		status.textContent = String(error);
		await fetch("/failed", { method: "POST", body: String(error) });
	}
})();
