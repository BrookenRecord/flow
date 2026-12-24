# Flow

Flow computes layout for trees of boxes, following CSS. It is a library for any Luau runtime: Roblox, Lute, Lune or an
embedded VM.

**Goals**

- Several layout algorithms (flexbox, block, grid) that nest in any combination.
- Results that match the CSS specifications and browsers. See Conformance for where they disagree.
- Fast relayout with little garbage.
- No runtime dependencies.

**Non-goals**

- Rendering, text shaping or CSS parsing. The host measures text and draws boxes.
- Compatibility with Flow v1 or Yoga. The old port is at the `v1.0.0` tag; do not copy from it.

**Taffy** (<https://github.com/DioxusLabs/taffy>) is the main reference. Follow its architecture and its reading of
the CSS specs, but not its Rust data structures. Flow is not a line-by-line port.

## Commands

Run `rokit install` once to get the pinned tools. Nothing else needs installing.

| Command | Does |
| --- | --- |
| `lute run check` | Checks formatting (StyLua), lint and types. Runs all three even if one fails |
| `lute run test` | Runs every unit test, then every snapshot |
| `lute run format` | Formats the repository in place |
| `lute run bench [text]` | Prints layout times and memory, or only the times of cases whose name contains the text |
| `lute run importTaffy <checkout>` | Converts Taffy's recorded test cases. `.lute/importTaffy.luau` names the commit |
| `lute run recordChrome [port]` | Serves a page on this machine that lays out Flow's own trees; open it in Chrome to record its results |
| `lute run compareBrowsers [seed \| tree] [port] [engines]` | Lays out random trees in Flow, Chrome, WebKit and Gecko, and prints those on which all browsers agree and Flow differs |

Run `check` and `test` before calling work finished. CI runs the same two commands. For a quicker loop, call Lute directly:

```sh
lute test tests/style                 # one directory
lute test -c "reads percentages" tests  # one case, by name
lute check src/style/length.luau      # types for one file
lute test snapshots tests -u          # accept new or changed snapshots
```

`lute setup` is optional. It installs type definitions for `@std` and `@lute` so that editors can resolve them.

## Repository map

| Path | Contents |
| --- | --- |
| `src/` | The library. `src/init.luau` is the public API; anything it does not return is private |
| `tests/` | Unit tests (`*.test.luau`), laid out like the code they test |
| `tests/support/` | Helpers shared by tests |
| `tests/conformance/` | Chrome's results, generated: Taffy's in `cases/`, and in `recorded/` those of Flow's own trees in `trees/`. The harness that checks them, and `skips.luau` |
| `tests/snapshots/` | Snapshot scripts (`*.snap.luau`) and their recorded output (`*.snap`) |
| `benches/` | What `lute run bench` runs: the trees, the timed cases and the memory report |
| `.lute/*.luau` | The commands above. `.lute/lib/command.luau` lists the paths they cover |
| `.lute/lints/` | Custom lint rules, applied to `src/` only |
| `rokit.toml` | Pinned Lute and StyLua versions |
| `.config.luau` | Luau language mode and lint rules |
| `stylua.toml` | Formatting |

## Code rules

- `src/` uses only standard Luau. No Roblox globals (the type checker rejects them) and no `@std`, `@lute` or other
  aliases (the `portable_requires` lint rejects them). Require with `./`, `../` or `@self/` and a string literal.
- Everything is `--!strict` by default. Annotate function parameters and returns.
- Never use `any`. Use `unknown` and narrow it.
- Fix the cause of a type or lint error. Do not cast or suppress to silence it unless the tool is wrong, and then say
  why in a comment.
- Files and functions are `camelCase`, types are `PascalCase`, constants are `UPPER_CASE`. Lint rule files use the
  rule's `snake_case` name.
- Classes follow [Luau's guide](https://luau.org/types/object-oriented-programs/): one table that is its own `__index`, a
  separate data type, `export type Node = setmetatable<NodeData, typeof(Node)>`, and methods written as
  `function Node.method(self: Node)`. Keep helpers as local functions, because every key of the class table is public.
- Comments explain what the code cannot: a spec reference, an invariant, a trade-off.
- Keep status out of docs and comments: what is built, planned or blocked, and which version does what. It goes out of
  date unnoticed. Write lasting rules and reasons; leave status to issues, pull requests and commit messages.
- In code that runs for every node on every layout: do not create tables or closures, do not parse strings, and return
  several values rather than a table. Elsewhere, prefer clarity. Support claims about speed with a benchmark.

## Modern Luau

**Your training data predates much of this syntax. Use the newest form the pinned tools support, and do not "correct"
it to older Luau.** When unsure whether something is supported, try it: `lute run check` decides.

### Use

| Feature | Form | Notes |
| --- | --- | --- |
| Constants | `const x = 1`, `const function f() end` | For every binding that is never reassigned; `prefer_const` enforces it. This fixes the binding, not the table it holds: use `table.freeze` for that |
| Conditional bindings | `if const x = find() then`, `elseif const`, `while const`, and in `if` expressions | One name, no compound conditions. `false` fails the test as well as `nil` |
| Read-only types | `{ read T }`, `{ read [K]: V }`, `{ read x: T }` | For parameters a function does not modify. Callers can then pass narrower types |
| Explicit type arguments | `newList<<number>>()` | When `T` cannot be inferred. Better than a cast |
| Derived types | `keyof<T>`, `index<T, "key">`, `setmetatable<T, M>` | Instead of repeating a type |
| Type functions | `type function f(t) ... end` | Only when the built-in ones cannot express it |
| `unknown`, `never` | `const unreachable: never = kind` | Untyped input, and proving that every case is handled |
| Library | `math.isfinite`, `math.isnan`, `table.freeze`, `table.clone`, `table.create` | |
| Older, often missed | `for k, v in t`, `` `{x}` ``, `if a then b else c`, `//`, `+=`, `continue` | Instead of `pairs`, `..` chains, `a and b or c` |

```luau
type Display = "flex" | "grid"

const function widest(widths: { read number }): number?
	local result: number? = nil
	for _, width in widths do
		result = math.max(result or width, width)
	end
	return result
end

const function describe(display: Display, widths: { read number }): string
	if const width = widest(widths) then
		return `{display}, {width} wide`
	end
	return display
end
```

### Exported values

`export const` and `export function` are the preferred module style, provided `lute run check` accepts them. If it does
not, end the module with `return table.freeze({ ... })`. Callers of `require` see no difference.

### Do not use

- Anything behind an experimental Luau flag, even if its RFC is accepted.
- Library functions that only some runtimes provide.
- Cyclic requires.

### Finding new syntax

When bumping Lute or StyLua, read the [Luau releases](https://github.com/luau-lang/luau/releases) and
[syntax docs](https://luau.org/syntax), and add what Flow should use to the table above. An accepted RFC does not prove
that a feature has shipped.

When Lute's version number changes, also update the `~/.lute/typedefs/` paths in `.lute/.config.luau`,
`tests/.config.luau` and `.vscode/settings.json`, and run `lute setup`. `check` does not notice old paths.

## Vectors

A `vector` is three 32-bit floats stored inside Luau's normal 16-byte value. It needs no heap allocation, so it takes
the same space as one number. Arithmetic on all three parts is one VM instruction, and native code uses SIMD for it.

**Use one when** two or three numbers travel together and get the same operation: sizes, positions, start and end
edges, packed keys. **Use plain numbers when** the work is on one axis, or when most steps would pack and unpack: each
`.x` read and each `vector.create` is an extra step.

```luau
const function clampSize(size: vector, minimum: vector, maximum: vector): vector
	return vector.max(minimum, vector.min(size, maximum))
end

const function outerSize(size: vector, marginStart: vector, marginEnd: vector): vector
	return size + marginStart + marginEnd
end
```

| Rule | Why |
| --- | --- |
| Never store a missing value in a vector | Parts cannot be `nil`, and NaN never equals itself. Use `math.huge` for "no maximum"; otherwise keep `number?` |
| Clamp with `vector.max(lo, vector.min(v, hi))`, not `vector.clamp` | `vector.clamp` raises an error when min exceeds max. In CSS, min wins |
| Do not multiply an infinite size by a factor that may be 0 | The result is NaN |
| Do not compare a part with the number it came from | Parts are 32-bit, so `0.1` does not read back as `0.1`. Whole numbers are exact up to 16,777,216 |
| Round layout edges only in `src/compute/round.luau` | There is no `vector.round`, and `vector.floor(v + HALF)` can leave gaps: 32-bit errors put touching edges on either side of a half |
| After swapping vectors for plain numbers, or back, compare all results exactly | Sums round differently in 32 and 64 bits, which can move a published edge by a pixel |
| Use lowercase `.x`, `.y`, `.z`, and never `.w` | Uppercase parts fail the type checker, and `.w` exists only in special builds |
| Do not use the type `number \| vector` | Arithmetic on it fails the type checker |

## Tests

Test behaviour through the public API where possible. A bug fix starts with a test that fails without it.

**Unit tests** use Lute's `@std/test`. See `tests/style/length.test.luau`. Note the argument order of
`assert.throwsWith(expectedEnding, func, ...)`.

Test files can share modules: one worker of `lute test` runs several files, and which ones differs between machines. A
test therefore undoes what it changes in shared state, also when it fails. Register algorithms for a suite with
`tests/support/useAlgorithm.luau`.

**Snapshots** suit output that is easier to read than to assert, such as a whole layout tree. A `*.snap.luau` script
prints; Lute compares its output with the `.snap` file beside it.

- Output must be the same on every run and machine: no timings, addresses, or tables iterated in hash order.
- A missing `.snap` file fails the run. Record it with `-u` and commit it.
- Update a snapshot only when the behaviour was meant to change. Read the diff line by line first, and explain it in the
  commit. Never use `-u` just to make a failure go away.
- `snap.config.luau` makes a crash fail the snapshot. Every directory with snapshots needs one.

**Conformance:** Chrome's results are the reference for whether a layout is correct. Snapshots are not. Most come from
Taffy, which lays out text as an anonymous flex item. Flow's own suites cover what Taffy's leave out. Their trees lay out text as a
block, as a leaf does in Flow.

- `lute run test` checks every case and prints how many passed and were skipped. It needs no Taffy checkout and no
  Chrome.
- The cases show only what someone thought of. To look for other mistakes, for example after changing how an algorithm
  sizes or places nodes, run `compareBrowsers` with a few new seeds. Where all browsers agree and Flow differs, Flow is
  almost always wrong. Its header says how to run it with fewer browsers, or on one tree again.
- Never edit `tests/conformance/cases/` or `tests/conformance/recorded/`. Import Taffy's again, from the commit that
  `importTaffy` names. Record Flow's again with `recordChrome`, after changing a module in `tests/conformance/trees/`.
- Add a tree to Flow's suites when Flow and Chrome disagree on it and no case shows that. Cut it down to the smallest
  tree that still disagrees, and fix Flow before adding it. Also add small trees for values that no other case covers.
- Where Chrome, WebKit and Gecko all agree, follow them, even against a specification. The one exception is that scroll
  sizes are rounded by their edges, so that the area ends where the rounded boxes do.
- Where they disagree and Chrome departs from a specification, Chrome does not win by default. Weigh it case by case:
  follow Chrome where pages depend on its behaviour, and the specification, or Taffy's reading of it, where Chrome's
  result is inconsistent, unfinished or less useful to a host. The owner decides when unsure.
- The comment at a place that departs from a specification or from Chrome says which is followed and why, and which
  browsers agree.
- Cases for unsupported features go in `tests/conformance/skips.luau` with a reason that says what they need. So do
  cases where Flow follows a specification or other browsers over Chrome, with a reason that names the section of the
  specification, the version of Chrome and the browsers that agree with Flow. Skipped cases still run, and one that
  passes fails the run. A case whose scroll sizes alone differ goes in its `scrollSizes` table instead: the rest of the
  case is compared as usual, and scroll sizes that match fail the run.
- A case skipped for an unsupported feature has to raise the error for it. Any other skipped case has to lay out, and
  `tests/snapshots/skippedCases.snap` records how it differs from Chrome.
- Taffy records each tree four times, with both box sizings and both directions. To skip all four, name their group: the
  name without the ending, such as `__border_box_ltr`.
- The harness has to compare everything a case expects. It fails cases with grid track sizes, which it cannot compare.
- Scroll sizes are compared as `scrollWidth - clientWidth`, which is what Taffy records, for its scroll containers.
  Flow's suites record them for every node. Chrome gives them in whole pixels, so the harness compares those with a
  layout that rounds.
- Flow's suites also record the used margins, padding and borders of every node, leaving out those that are 0. Taffy's
  cases do not have them, so the harness compares them only in Flow's.
- When a case fails, find out why. Never change the result, the tolerance or the skip list to hide it.

## Benchmarks

`lute run bench` times layouts of whole trees in new processes, both interpreted and as native code. For native code it
runs a temporary copy with `--!native` in every file. Do not add `--!native` or `--!optimize` to `src/`: that choice
belongs to the host. Lute compiles at optimization level 2 by default, and hosts may use another level. Times vary, so
`lute run test` and CI do not run it.

To find out whether a change makes layout faster:

1. Keep a copy of the repository without the change, and one more, identical copy. The difference between those two is
   noise. Ignore anything that is not clearly larger.
2. Run `benches/layout.luau` in all copies in turns, many times, with nothing else running. Compare medians. For native
   code, add `--!native` to the files of each copy.
3. Look at every case, interpreted and native. A change that helps one often slows down another.
4. Compare the results of both versions exactly, on many random trees.

A loop around one function is not enough: calls, inlining and memory behave differently in a whole layout. Each case
checks that it did its work, so a new case needs such a check too. `lute run --profile <script>` shows where time goes.

Put results in the pull request, not in docs or comments.

## Architecture

- **One contract for every algorithm.** A parent asks a child for a size, for a size with the first baseline, or for a
  full layout, under given constraints. An algorithm never knows which kind of child it has. That is what lets them nest.
- **A known size is the size the node gets.** A known width is always definite. A known height may come from the node's
  content, and then the parent says that it is not definite: the node takes it, but its children's percentages do not
  resolve against it (CSS Sizing, definite sizes). The cache keys that flag only where it can matter.
- **Sizing keywords are resolved by the parent.** `Length.resolve` returns nil for `min-content`, `max-content`,
  `fit-content`, `stretch` and `content`, so they act as `auto` wherever nothing resolves them. The parent turns them
  into a known size, or into the available space that it measures the child in: flexbox for its items, the out-of-flow
  pass for its boxes, the root pass for the root.
- **A full layout writes, measuring never does.** In a full layout a node writes its own size, padding, border, scrollbar,
  overflow and first baseline. Its parent writes its position and margin, unless the node is hidden. A parent that needs
  baselines while it is only measured asks for `"measureBaseline"`, never for a full layout: that would overwrite children
  whose stored layout still counts, and a later cache hit would publish it.
- **A baseline measurement and a full layout agree to the last bit.** Both return the baseline in `z`, and the full
  layout stores the same 32-bit number, so a parent gets the same answer however it asked.
- **Hosts see only finished layouts.** Algorithms write to private fields. Once the whole tree has succeeded, one walk
  copies them to `node.layout` and marks the nodes clean. It skips the descendants of a node when they are clean and their
  `node.layout` is already what the walk would write.
- **A registry maps `display` to a function.** Algorithms do not require each other.
- **An algorithm is one module,** and its helpers are local functions in it. Luau inlines only functions of the same module.
- **Per-child values live in pooled arrays.** A container takes a set of arrays from its module's pool and returns it
  when done, after clearing the references to nodes. Each running layout needs its own set, because children are laid out
  in between and measure functions may yield. A layout that raises keeps its set, which is then collected. Entries past
  the current count are stale, so code never reads them. The pool drops a set that no container took in the last few layouts,
  and a large set that no container filled by half in that time. Trees that are laid out again then allocate nothing, and
  a tree that is gone does not keep its memory. Working arrays that one step uses without calling out, such as those
  for balancing lines, have a pool of their own: the step takes a set and gives it back before it returns.
- **Comments outline an algorithm by its specification.** Each stage starts with the section, the step and a link. Code in
  `src/` refers to specifications, and where Chrome departs from them says so, and which of the two Flow follows. It never refers to Taffy or Yoga.
- **Shared passes** surround the algorithms: root, leaf, hidden, cached, out-of-flow and rounding.
- **Out-of-flow boxes are placed by their containing block,** in `src/compute/outOfFlow.luau`, after its full layout.
  Algorithms skip them. Each full layout keeps the boxes it did not place in `_outOfFlow`, for its parent to collect, and
  the root places those left for the initial containing block. Their static position comes from a registry by the
  parent's `display`, so an algorithm that lays out children also registers how it would place one in flow. A box's
  position stays relative to its parent, so the containing block also writes below the nodes in between.
- **Node objects are the public API,** and the node table is itself the handle. There are no IDs.
- **Styles are parsed and validated once, when set.** Layout compares keywords but never parses a string.
- **Style properties that most nodes leave alone are in groups:** tables inside the style, such as `container` and `item`.
  Styles that set none of a group's properties share one table with the defaults, so they spend no memory on them.
- **Each node caches** one final layout and a few measurements. Algorithms do not know about it, but rely on its rule: a
  result may depend only on the contract's parameters, the style, the children and the measure function. A new parameter
  goes into the key in `src/tree/cache.luau`, and a new output has to be stored with the result. A full layout is stored
  only for nodes still in the running layout's tree, because measure functions, which are host code, may edit the tree
  during a layout.
- **Changing a node only marks it dirty.** A layout clears the old results of a dirty node when it first reaches it, so
  a pass that marks nodes clean without asking for their size has to clear their caches itself.
- **Writing below a child needs care.** Only a node's own algorithm may write its children's position and margin. Code that
  writes to a deeper descendant must make sure the publish walk reaches it, and must not let a node's stored layout stand
  for fields that node did not write. The out-of-flow pass places its boxes again after every full layout of their
  containing block, and resets `_publishedWith` on the nodes in between.
- **Rounding changes only what hosts see.** It happens as the walk copies to `node.layout` and leaves the private fields
  alone, so repeated layouts do not drift. Algorithms and measure functions work with unrounded sizes.

| Data | Representation |
| --- | --- |
| Length | One vector: percentage, pixels, kind |
| Size or position | One vector: x and y, or main and cross |
| Margin, border, padding | Two vectors: start (left, top) and end (right, bottom) |
| Size that may be unknown | Two `number?` values |
| Available space | A number: `math.huge` for max-content, `-math.huge` for min-content |
| Single-axis running totals | Plain 64-bit numbers |
| Public results | Plain numbers |

Luau makes room for a table's named fields in powers of two. A field more on a node or a style is free until the number
passes the next power, and then doubles that part of the table. Leave one place free in a node all the same: Luau drops
fields that are nil when it collects garbage, and builds a full table again when one of them gets a value. An array also
grows in steps as values are added, unless `table.create` makes room for all of them at once.

Back a choice between vectors and plain numbers in hot code with a benchmark, both interpreted and native.
