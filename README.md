# bunnylol

A tiny URL redirect service in Go. Point your browser's default search
engine at it, and short queries become smart redirects — `yt cat videos`
goes straight to a YouTube search, a bare `gh` opens GitHub, and anything
unrecognized falls through to a default search.

Inspired by Facebook's internal [bunny1](https://github.com/ccheever/bunny1)-style
"smart keyword" bookmarks.

## How it works

The server exposes a single endpoint that reads the `?q=` query parameter
and issues a `307` redirect. A query resolves in this order:

1. **Empty query** → the default site's root.
2. **First token matches a keyword** (case-insensitive):
   - with more text → the keyword's URL, `%s` replaced by the rest of the query.
   - keyword alone → that site's root (e.g. `yt` → `https://youtube.com`).
3. **Full query matches a regex** (patterns tried in order) → that route's URL, its capture groups filled in.
4. **No match** → the `Default` URL, with the whole query substituted in.

The `%s` placeholder is URL-encoded before substitution.

## Configuration

Config is JSON. Point to it with the `-config` flag or the `BUNNYLOL_CONFIG`
env var (falls back to `./config.json`). It is **hot-reloaded** — edits are
picked up within ~2s, no restart needed.

```json
{
  "Default": "https://www.google.com/search?q=%s",
  "Keywords": {
    "yt": "https://www.youtube.com/results?search_query=%s",
    "gh": "https://github.com/search?q=%s"
  },
  "Regexes": [
    { "pattern": "^\\d{5}$", "url": "https://www.google.com/search?q=zip+%s" }
  ]
}
```

- **`Default`** — fallback URL template with a `%s` placeholder (required).
- **`Keywords`** — map of prefix keyword → URL template.
- **`Regexes`** — ordered list of `{ "pattern", "url" }` routes, tried on the whole query. Patterns are Go (RE2) syntax and match anywhere in it unless anchored: wrap one in `^…$` to match the whole query, and start it with `(?i)` to ignore case. The first match wins and gets the whole query. Its URL can also place the pattern's capture groups: `$1` or `${name}` becomes the text that group matched, escaped as one path segment, so `{ "pattern": "^(?P<repo>[\\w.-]+)#(?P<n>\\d+)$", "url": "https://github.com/octo/${repo}/pull/${n}" }` sends `api#42` to that pull request.

## Running

```bash
just run              # port 8080, config from $BUNNYLOL_CONFIG or ~/.config/bunnylol/config.json
just run -port 9000   # custom port
just test             # run tests
just check            # go vet
just build            # build ./bunnylol binary
```

Or directly:

```bash
go run main.go -port 8080 -config ./config.json
```

The server listens on every interface unless `-host` names one, such as `-host 127.0.0.1` for loopback only.

### On a Mac, from login

```bash
just install          # build, then serve http://localhost:8484 from login
just install 9000     # on another port
just uninstall        # stop it and remove the agent
```

`just install` loads a launch agent (`launchd.plist`, installed as `~/Library/LaunchAgents/io.github.junzh0u.bunnylol.plist`) that runs this checkout's build on `127.0.0.1`, restarts it whenever it exits, and logs to `~/Library/Logs/bunnylol.log`. It serves the file `$BUNNYLOL_CONFIG` names at install time, else `~/.config/bunnylol/config.json`, and edits to it still hot-reload. Rerun it after pulling or moving the checkout.

### As your browser search engine

Add a custom search engine pointing at the server, here the launch agent's default port:

```
http://localhost:8484/?q=%s
```

## Deployment

Every push to `main` builds and publishes `ghcr.io/junzh0u/bunnylol:latest`
via GitHub Actions. `compose.yaml` runs that image:

```bash
docker compose up -d          # PORT defaults to 4000
```

The container reads its config from a **directory** bind-mount at
`/app/config` (a directory, not a single file, so atomic-save hot reloads
still work).

## License

[MIT](LICENSE)
