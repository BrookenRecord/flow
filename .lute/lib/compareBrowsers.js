// The page of `lute run compareBrowsers`: lays out the trees that the command asks for until it has no more, then waits
// for the next run. `build` and `layOut` come from `layoutPage.html`.
"use strict";

const status = document.getElementById("status");

// WebKit's and Gecko's names for sizes that fill the available room.
const STRETCH_NAMES = ["-webkit-fill-available", "-moz-available"];

// Puts the root where Flow puts it: in flow, at the corner of the window where its lines start. `layOut` positions the
// root, which would make it the containing block of absolute boxes that have no other. As a float it takes the same size
// without that. The window contains those boxes, and with a transform also fixed ones.
function placeRoot(root, window, style) {
	const isRtl = style.direction === "rtl";
	root.style.left = root.style.top = "";
	root.style.position = style.position || "";
	root.style.float = isRtl ? "right" : "left";
	window.style.direction = isRtl ? "rtl" : "ltr";
	window.style.transform = "translate(0)";
}

// The x, y, width and height of a node and those below it. Positions are from the parent. Hidden nodes have no box, so
// all their numbers are 0.
function addBoxes(element, parentBox, isParentHidden, boxes) {
	const isHidden = isParentHidden || element.style.display === "none";
	const box = element.getBoundingClientRect();
	if (isHidden) {
		boxes.push(0, 0, 0, 0);
	} else {
		boxes.push(box.x - parentBox.x, box.y - parentBox.y, box.width, box.height);
	}
	for (const child of element.children) {
		addBoxes(child, box, isHidden, boxes);
	}
}

// Returns the boxes of a tree, and the declarations in it that this browser does not support.
function measure(tree) {
	const unsupported = [];
	const refuse = (element, name, text) => {
		const names = text === "stretch" && /^(width|height|flex-basis)$/.test(name) ? STRETCH_NAMES : [];
		for (const other of names) {
			element.style.setProperty(name, other);
			if (element.style.getPropertyValue(name) !== "") {
				return;
			}
		}
		unsupported.push(`${name}: ${text}`);
	};
	const boxes = layOut(tree, refuse, (root, window) => {
		placeRoot(root, window, tree.input.style);
		const result = [];
		addBoxes(root, window.getBoundingClientRect(), false, result);
		return result;
	});
	return { boxes, unsupported };
}

const pause = () => new Promise((resolve) => setTimeout(resolve, 1000));

class ConnectionError extends Error {}

async function send(path, body) {
	try {
		return await fetch(`/${path}`, { method: "POST", body });
	} catch {
		throw new ConnectionError();
	}
}

async function work() {
	await document.fonts.load("10px ahem");
	let run = "";
	let count = 0;
	for (;;) {
		let job;
		try {
			// The command holds this request until it has work. A timer here would be throttled in a hidden page.
			job = await (await fetch(`/job?run=${run}`)).json();
		} catch {
			status.textContent = "Waiting for the command to run again. Keep this page open, or reload it then.";
			await pause();
			continue;
		}
		if (run !== "" && job.run !== run) {
			// Another run may have another version of this page.
			location.reload();
			return;
		}
		run = job.run;
		if (!job.trees) {
			continue;
		}
		try {
			const layouts = job.trees.map(measure);
			const answer = await send("answer", JSON.stringify({ run, job: job.id, layouts }));
			if (answer.status === 400) {
				throw new Error(await answer.text());
			}
			count += layouts.length;
			status.textContent = `Laid out ${count} trees`;
		} catch (error) {
			if (error instanceof ConnectionError) {
				// The command hands out the job again.
				continue;
			}
			// Ends the command. This page goes on, to serve the next run.
			status.textContent = String(error);
			await send(`failed?run=${run}`, String(error)).catch(() => {});
			await pause();
		}
	}
}

work();
