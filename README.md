# zshmemo

A small zsh plugin that keeps your frequently used commands in plain-text memos and loads them into your zsh history on demand. Recall them with the ↑ key or `Ctrl+R`, tweak them, and run — no more retyping long commands or digging through old scrollback.

zshmemo is the zsh edition of [bashmemo](https://github.com/yukiho72/bashmemo). The commands and the memo format are the same, so both can share one set of memos.

[日本語版はこちら](README.ja.md)

## How it works

1. **Save** commands you keep forgetting into a memo — a plain text file, one command per line:

   ```zsh
   @@ docker    # opens the "docker" memo in your editor
   ```

2. **Load** the memo when you need it:

   ```console
   % @ docker
   docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
   docker system df
   docker images --format "{{.Repository}}:{{.Tag}}\t{{.Size}}" | sort
   ```

3. **Run** — every line shown is now in your history. Press ↑ and the first command appears at your prompt; press ↑ again for the second. Edit the command if you like, then press Enter.

zshmemo never runs the commands in your memos. It only displays them and adds them to history — you decide what to run.

## Features

- **Plain text** — memos are ordinary text files: easy to edit, grep, back up, and sync.
- **Blends into your history** — loaded commands work with ↑ / ↓ / `Ctrl+R` like commands you typed yourself.
- **Tab completion** — `@ do` + Tab completes to `@ docker`.
- **Prefix search** — `@ d` lists `disk` and `docker` and also pushes them to history, so you can pick one with ↑ and Enter.
- **View-only mode** — `@v <name>` shows a memo without touching your history.
- **No dependencies** — only zsh itself. Tested with zsh 5.9 on Ubuntu. Not yet tested on macOS.

## Installation

### Manually

```zsh
git clone https://github.com/yukiho72/zshmemo.git ~/scripts/zshmemo
```

Add this line to `~/.zshrc`. If you use zsh-syntax-highlighting, put it before that plugin, which has to come last.

```zsh
source ~/scripts/zshmemo/zshmemo.plugin.zsh
```

Open a new terminal, or run `exec zsh`.

### With a plugin manager

| Manager | How |
| --- | --- |
| zinit | `zinit light yukiho72/zshmemo` in `~/.zshrc` |
| antidote | `yukiho72/zshmemo` in `~/.zsh_plugins.txt` |
| Oh My Zsh | `git clone https://github.com/yukiho72/zshmemo.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zshmemo`, then add `zshmemo` to `plugins=(...)` |

Tab completion needs zsh's completion system. Oh My Zsh enables it for you; otherwise make sure `~/.zshrc` contains `autoload -Uz compinit && compinit`.

### Add your first memos

Your memo folder starts out empty, so `@` has nothing to list yet. Create a memo with `@@ <name>`, or copy the samples in `memofiles/` (`git`, `docker`, `disk`, `net`, and `memo`) into your memo folder. If you did not install to `~/scripts/zshmemo`, adjust the path.

```zsh
mkdir -p "$MEMOFILES_DIR" && cp ~/scripts/zshmemo/memofiles/* "$MEMOFILES_DIR"/
```

The `disk` and `net` samples include Linux commands that macOS does not have by default, such as `free`, `lsblk`, `ss`, and `ip`. On macOS, edit those lines before using them.

## Commands

| Command | What it does |
| --- | --- |
| `@` | List all memos and push `@ <name>` entries to history. |
| `@ <name>` | Show a memo and add each of its lines to history. |
| `@ <prefix> ...` | Prefix search: a single match loads immediately; multiple matches are listed. An exact name always wins. |
| `@v ...` or `@ -v ...` | Any of the above, without adding anything to history. |
| `@@ <name>` | Create or edit a memo with `$EDITOR`. |
| `@+ <name>` | Append the previous history entry to a memo. |
| `@+ <name> <number>` | Append a numbered history entry to a memo. Run `history` to see the numbers. |

- Memo names cannot contain `/` or wildcards and cannot start with `-`.
- `@+` looks at the last 20 history entries and skips its own runs. Multi-line commands cannot be appended, because a memo holds one command per line.
- To use other names, define aliases: `alias m=@`.

## Memo format

Write one command per line, as plain text. Empty lines are ignored, and Windows line endings (CRLF) are handled.

Unlike Bash, zsh does not treat `#` as a comment at the prompt by default. If your memos contain lines such as `# label` or `df -h  # disk usage`, add this to `~/.zshrc`:

```zsh
setopt INTERACTIVE_COMMENTS
```

## Settings

| Variable | Default | Description |
| --- | --- | --- |
| `MEMOFILES_DIR` | `~/.local/share/zshmemo/memofiles` (follows `$XDG_DATA_HOME`) | Where memo files live. Created automatically when you save the first memo. |
| `EDITOR` | `vi` | Editor launched by `@@`. Options are allowed, as in `code --wait`. Quote a path that contains spaces: `EDITOR='"/path/to/my editor" --wait'`. |

### Sharing memos with bashmemo

Set `MEMOFILES_DIR` in `~/.zshrc` to the folder bashmemo uses:

```zsh
MEMOFILES_DIR=~/scripts/bashmemo/memofiles
```

## History options

Your zsh history options apply to loaded commands too.

- With `HIST_IGNORE_ALL_DUPS`, loading the same memo again does not pile up duplicates.
- With `SHARE_HISTORY`, loaded commands also reach your other open terminals, and "the previous entry" for `@+` can be a command from another terminal. `@+` prints the line it saved, so check it there.

## Troubleshooting

- **`command not found: @`** — the plugin is not loaded. Check the `source` line in `~/.zshrc`, then run `exec zsh`.
- **`command not found: #`** — see [Memo format](#memo-format).
- **`@@` opened an unfamiliar editor** — that's `vi` (quit with `Esc`, then `:q!`). Set `EDITOR=nano` or your favorite editor in `~/.zshrc`.
- **My memos are missing** — zshmemo only looks in the current `MEMOFILES_DIR`. Check it with `echo $MEMOFILES_DIR`.

## Tests

```zsh
zsh -f tests/run.zsh
```

The tests use a temporary folder and never touch your memos or history.

## License

MIT — see [LICENSE](LICENSE).
