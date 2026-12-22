# Flow

A layout library that brings CSS layout algorithms to any Luau runtime.

## Goals

- Flexbox, block and grid layout, nested in any combination.
- Results that follow the CSS specifications and match Chrome, checked against the browser results recorded by [Taffy](https://github.com/DioxusLabs/taffy). Where Chrome departs from a specification, Flow chooses case by case.
- No runtime dependencies, in Roblox or anywhere else Luau runs.

## Development

Install [Rokit](https://github.com/rojo-rbx/rokit), then:

```sh
rokit install
lute run check   # formatting, lint and types
lute run test    # unit tests and snapshots
lute run format  # format in place
```

[AGENTS.md](AGENTS.md) explains the project, its tooling and its conventions, for people as well as agents.

## Flow v1

Version 1 was a Flexbox-only port of Yoga with a different API. It lives at the
[`v1.0.0`](https://github.com/BrookenRecord/Flow/tree/v1.0.0) tag.

## License

Flow is [MIT licensed](LICENSE). Its design and its recorded test cases come from Taffy, also MIT
licensed ([LICENSE-Taffy](LICENSE-Taffy)).
