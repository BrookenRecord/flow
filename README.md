# Flow

A layout library for Luau, supporting several CSS layout algorithms in any Luau runtime.

> [!IMPORTANT]
> Flow is being rebuilt from scratch and cannot lay anything out yet. The earlier Flexbox-only version, a port of
> Yoga, is still available at the [`v1.0.0`](https://github.com/BrookenRecord/Flow/tree/v1.0.0) tag.

## Goals

- Flexbox first, then block and grid, nested in any combination.
- Results that match Chrome, checked against the browser results recorded by [Taffy](https://github.com/DioxusLabs/taffy).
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

## License

Flow is [MIT licensed](LICENSE). Its design draws on Taffy, also MIT licensed ([LICENSE-Taffy](LICENSE-Taffy)).
