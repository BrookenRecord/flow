// The page of `lute run recordChrome`: lays out every tree in Chrome and sends back where each node went. `layOut` and
// `placeRootInFlow` come from `layoutPage.html`.
"use strict";

// Positions are from the parent, except that those of out-of-flow nodes are from their containing block: the nearest
// ancestor that is positioned, or the window, which fixed nodes always have.
function containingBlock(element, window) {
	const position = getComputedStyle(element).position;
	if (position === "fixed") {
		return window;
	} else if (position === "absolute") {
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
	if (element.getClientRects().length === 0) {
		// Hidden, with all that is in it: there are no boxes.
		const hidden = { x: 0, y: 0, width: 0, height: 0 };
		if (element.children.length > 0) {
			hidden.children = Array.from(element.children, (child) => describe(child, window));
		}
		return hidden;
	}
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
	const layout = layOut(tree, refuse, (root, window) => {
		if (tree.isRootInFlow) {
			placeRootInFlow(root, window, tree.input.style);
		}
		return describe(root, window);
	});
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
