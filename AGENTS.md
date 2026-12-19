# Flow

Flow computes layout for trees of boxes, following CSS. It is a library for any Luau runtime: Roblox, Lute, Lune or an
embedded VM.

**Goals**

- Several layout algorithms (flexbox, block, grid) that nest in any combination.
- Results that match Chrome.
- Fast relayout with little garbage.
- No runtime dependencies.

**Non-goals**

- Rendering, text shaping or CSS parsing. The host measures text and draws boxes.
- Compatibility with Flow v1 or Yoga. The old port is at the `v1.0.0` tag; do not copy from it.

**Taffy** (<https://github.com/DioxusLabs/taffy>, read at `c74da34`) is the main reference. Follow its architecture and
its reading of the CSS specs, but not its Rust data structures. Flow is not a line-by-line port.

**Status:** only `src/style/length.luau` exists. The layout engine is next; see [Architecture](#architecture).

## Commands

Run `rokit install` once to get the pinned tools. Nothing else needs installing.

| Command | Does |
| --- | --- |
| `lute run check` | Checks formatting (StyLua), lint and types. Runs all three even if one fails |
| `lute run test` | Runs every unit test, then every snapshot |
| `lute run format` | Formats the repository in place |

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
| `tests/snapshots/` | Snapshot scripts (`*.snap.luau`) and their recorded output (`*.snap`) |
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
- Comments explain what the code cannot: a spec reference, an invariant, a trade-off.
- In code that runs for every node on every layout: do not create tables or closures, do not parse strings, and return
  several values rather than a table. Elsewhere, prefer clarity. Support claims about speed with a benchmark.

## Modern Luau

**Your training data predates much of this syntax. Use the newest form the pinned tools support, and do not "correct"
it to older Luau.** The pinned Lute contains Luau 0.750, and its type checker uses the new solver.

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

### Wait

| Feature | Blocked by | Until then |
| --- | --- | --- |
| `export const`, `export function` | StyLua 2.7.0 cannot parse them ([PR](https://github.com/JohnnyMorganz/StyLua/pull/1213)), and Lute's `unused_variable` lint reports exported functions. Roblox has them in [Studio beta](https://devforum.roblox.com/t/4988432) only | `return table.freeze({ ... })`. `export type` is fine |
| `buffer.readvectorf32x2` and relatives | New in Luau 0.750; other runtimes may not have them | Vectors in tables |

`export` is the intended module style. Switch to it once those blockers clear; callers of `require` do not change.

### Do not use

- Classes and exact table types: experimental.
- Negation types such as `~T`: there is no syntax for them.
- The 64-bit integer type: being removed.
- Cyclic requires: they work only between `export` modules, and we want none.

### Keeping this current

When bumping Lute or StyLua, read the [Luau releases](https://github.com/luau-lang/luau/releases) and
[syntax docs](https://luau.org/syntax), try the features listed under Wait, and update these tables in the same change.
An accepted RFC does not prove that a feature has shipped.

## Vectors

A `vector` is three 32-bit floats stored inside Luau's normal 16-byte value. It needs no heap allocation, so it takes
the same space as one number. Arithmetic on all three parts is one VM instruction, and native code uses SIMD for it.

**Use one when** two or three numbers travel together and get the same operation: sizes, positions, start and end
edges, packed keys. **Use plain numbers when** the work is on one axis, or when most steps would pack and unpack: each
`.x` read and each `vector.create` is an extra step.

```luau
const HALF = vector.create(0.5, 0.5, 0.5)

const function clampSize(size: vector, minimum: vector, maximum: vector): vector
	return vector.max(minimum, vector.min(size, maximum))
end

const function roundPosition(position: vector): vector
	return vector.floor(position + HALF)
end
```

| Rule | Why |
| --- | --- |
| Never store a missing value in a vector | Parts cannot be `nil`, and NaN never equals itself. Use `math.huge` for "no maximum"; otherwise keep `number?` |
| Clamp with `vector.max(lo, vector.min(v, hi))`, not `vector.clamp` | `vector.clamp` raises an error when min exceeds max. In CSS, min wins |
| Do not multiply an infinite size by a factor that may be 0 | The result is NaN |
| Do not compare a part with the number it came from | Parts are 32-bit, so `0.1` does not read back as `0.1`. Whole numbers are exact up to 16,777,216 |
| Round with `vector.floor(v + HALF)` | There is no `vector.round`. This is also Taffy's rule |
| Use lowercase `.x`, `.y`, `.z`, and never `.w` | Uppercase is a [type error](https://github.com/luau-lang/luau/issues/3087), and `.w` exists only in special builds |
| Do not use the type `number \| vector` | The type checker [rejects valid arithmetic](https://github.com/luau-lang/luau/issues/2957) on it |

## Tests

Test behaviour through the public API where possible. A bug fix starts with a test that fails without it.

**Unit tests** use Lute's `@std/test`. See `tests/style/length.test.luau`. Note the argument order of
`assert.throwsWith(expectedEnding, func, ...)`.

**Snapshots** suit output that is easier to read than to assert, such as a whole layout tree. A `*.snap.luau` script
prints; Lute compares its output with the `.snap` file beside it.

- Output must be the same on every run and machine: no timings, addresses, or tables iterated in hash order.
- A missing `.snap` file fails the run. Record it with `-u` and commit it.
- Update a snapshot only when the behaviour was meant to change. Read the diff line by line first, and explain it in the
  commit. Never use `-u` just to make a failure go away.
- `snap.config.luau` makes a crash fail the snapshot. Every directory with snapshots needs one.

**Conformance tests** (not built yet) will run Chrome's results as recorded by Taffy. They, not snapshots, decide
whether a layout is correct. Cases for unsupported features go in an explicit skip list with a reason.

## Architecture

This is the agreed design for the engine. Update it when the code settles a question.

- **One contract for every algorithm.** A parent asks a child for a size, or for a full layout, under given constraints.
  An algorithm never knows which kind of child it has. That is what lets them nest.
- **A registry maps `display` to a function.** Algorithms do not require each other.
- **Shared passes** surround the algorithms: root, leaf, hidden, cached, out-of-flow and rounding.
- **Node objects are the public API,** and the node table is itself the handle. There are no IDs.
- **Styles are parsed and validated once, when set.** Layout never reads a string.
- **Each node caches** one final layout and a few measurements.
- **Rounding is a separate pass** that keeps the unrounded values, so that repeated layouts do not drift.

| Data | Representation |
| --- | --- |
| Length | One vector: percentage, pixels, kind |
| Size or position | One vector: x and y, or main and cross |
| Margin, border, padding | Two vectors: start (left, top) and end (right, bottom) |
| Size that may be unknown | Two `number?` values |
| Available space | A number: `math.huge` for max-content, `-math.huge` for min-content |
| Single-axis running totals | Plain 64-bit numbers |
| Public results | Plain numbers |

Vector use beyond lengths is unproven. Benchmark it against plain numbers, interpreted and native, before building
flexbox on it.

**Build order:** core and leaf nodes, flexbox, block, grid. Floats, grid lanes and public custom algorithms come later,
if there is demand.
