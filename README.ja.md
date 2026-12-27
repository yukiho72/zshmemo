# zshmemo

よく使うコマンドをテキストの「メモ」として保存しておき、必要なときに zsh の履歴へ読み込む小さなプラグインです。↑ キーや `Ctrl+R` で呼び出し、必要なら書き換えて、Enter で実行します。長いコマンドを打ち直したり、昔のターミナル出力を遡って探したりする必要がなくなります。

[bashmemo](https://github.com/yukiho72/bashmemo) の zsh 版です。コマンドもメモの形式も同じなので、1 つのメモを両方から使えます。

[English version](README.md)

## 基本の流れ

1. **保存** — 忘れがちなコマンドをメモに書いておきます(1 行 1 コマンドのテキストファイル):

   ```zsh
   @@ docker    # "docker" というメモをエディタで開く
   ```

2. **読み込み** — 必要になったらメモを呼び出します:

   ```console
   % @ docker
   docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
   docker system df
   docker images --format "{{.Repository}}:{{.Tag}}\t{{.Size}}" | sort
   ```

3. **実行** — 表示された各行は履歴に入っています。↑ を押すと 1 行目がプロンプトに現れ、もう一度押すと 2 行目に移ります。必要なら編集して、Enter で実行します。

zshmemo がメモのコマンドを勝手に実行することはありません。行うのは「表示」と「履歴への追加」だけです。

## 特徴

- **ただのテキスト** — メモは普通のテキストファイルです。編集も grep もバックアップも同期も自由にできます。
- **履歴に溶け込む** — 読み込んだコマンドは、自分で打ったコマンドと同じように ↑ / ↓ / `Ctrl+R` で呼び出せます。
- **Tab 補完** — `@ do` のあとに Tab を押すと `@ docker` になります。
- **前方一致検索** — `@ d` で `disk` と `docker` を一覧表示します。候補は履歴にも入るので、↑ と Enter だけで選べます。
- **表示だけモード** — `@v メモ名` なら履歴に何も追加せず、内容だけ確認できます。
- **依存なし** — 必要なのは zsh だけです。Ubuntu の zsh 5.9 で動作を確認しています。macOS ではまだ確認していません。

## インストール

### 手動で入れる

```zsh
git clone https://github.com/yukiho72/zshmemo.git ~/scripts/zshmemo
```

`~/.zshrc` に次の行を追加します。zsh-syntax-highlighting を使っている場合は、その行より前に書いてください(zsh-syntax-highlighting は最後に読み込む必要があるためです)。

```zsh
source ~/scripts/zshmemo/zshmemo.plugin.zsh
```

新しいターミナルを開くか、`exec zsh` を実行します。

### プラグイン管理ツールで入れる

| ツール | 方法 |
| --- | --- |
| zinit | `~/.zshrc` に `zinit light yukiho72/zshmemo` |
| antidote | `~/.zsh_plugins.txt` に `yukiho72/zshmemo` |
| Oh My Zsh | `git clone https://github.com/yukiho72/zshmemo.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zshmemo` のあと、`plugins=(...)` に `zshmemo` を追加 |

Tab 補完には zsh の補完機能が必要です。Oh My Zsh では自動で有効になります。それ以外の場合は、`~/.zshrc` に `autoload -Uz compinit && compinit` があることを確認してください。

### 最初のメモを入れる

インストール直後はメモが 1 つもないので、`@` を実行しても何も一覧に出ません。`@@ メモ名` で自分のメモを作るか、`memofiles/` に入っているサンプル(`git`, `docker`, `disk`, `net`, `memo`)をメモの保存先にコピーしてください。`~/scripts/zshmemo` 以外に入れた場合は、パスを変えてください。

```zsh
mkdir -p "$MEMOFILES_DIR" && cp ~/scripts/zshmemo/memofiles/* "$MEMOFILES_DIR"/
```

`disk` と `net` のサンプルには、`free`、`lsblk`、`ss`、`ip` など、macOS に標準では入っていない Linux 向けのコマンドが含まれています。macOS で使う場合は、該当する行を書き換えてください。

## コマンド

| コマンド | 動作 |
| --- | --- |
| `@` | 全メモを一覧表示し、`@ メモ名` を履歴に追加します。 |
| `@ メモ名` | メモを表示し、各行を履歴に追加します。 |
| `@ 先頭の文字 ...` | 前方一致検索。1 件ならそのまま読み込み、複数なら一覧表示します。完全一致が最優先です。 |
| `@v ...` または `@ -v ...` | 上記と同じ動作を、履歴に何も追加せずに行います。 |
| `@@ メモ名` | メモを `$EDITOR` で作成・編集します。 |
| `@+ メモ名` | 直前の履歴をメモへ追記します。 |
| `@+ メモ名 番号` | 指定した番号の履歴をメモへ追記します。番号は `history` で確認できます。 |

- メモ名に `/` やワイルドカードは使えません。`-` から始めることもできません。
- `@+` は直近 20 件の履歴から、`@+` 自身の実行を除いて探します。メモは 1 行 1 コマンドなので、複数行にまたがるコマンドは追記できません。
- 別の名前で使いたい場合は、`alias m=@` のように alias を付けてください。

## メモの書き方

1 行に 1 コマンドを、そのまま書きます。空行は無視され、Windows の改行コード(CRLF)は自動で処理されます。

Bash と違い、zsh のプロンプトでは標準で `#` がコメントとして扱われません。メモに `# 見出し` や `df -h  # ディスク使用量` のような行がある場合は、`~/.zshrc` に次の行を追加してください。

```zsh
setopt INTERACTIVE_COMMENTS
```

## 設定

| 変数 | デフォルト | 説明 |
| --- | --- | --- |
| `MEMOFILES_DIR` | `~/.local/share/zshmemo/memofiles`(`$XDG_DATA_HOME` に従います) | メモの保存先。最初のメモを保存するときに自動で作られます。 |
| `EDITOR` | `vi` | `@@` が起動するエディタ。`code --wait` のようにオプションも書けます。パスに空白がある場合は、`EDITOR='"/path/to/my editor" --wait'` のように引用符で囲みます。 |

### bashmemo とメモを共有する

`~/.zshrc` で、`MEMOFILES_DIR` に bashmemo のメモの場所を指定します。

```zsh
MEMOFILES_DIR=~/scripts/bashmemo/memofiles
```

## 履歴の設定との関係

読み込んだコマンドにも、zsh の履歴の設定がそのまま適用されます。

- `HIST_IGNORE_ALL_DUPS` を設定していると、同じメモを何度読み込んでも履歴は重複しません。
- `SHARE_HISTORY` を設定していると、読み込んだコマンドは開いているほかのターミナルにも共有されます。また、`@+` の「直前の履歴」がほかのターミナルのコマンドになることがあります。`@+` は保存した行を表示するので、そこで確認してください。

## トラブルシューティング

- **`command not found: @` と言われる** — プラグインが読み込まれていません。`~/.zshrc` の `source` の行を確認し、`exec zsh` を実行してください。
- **`command not found: #` と言われる** — [メモの書き方](#メモの書き方)を参照してください。
- **`@@` で見慣れないエディタが開いた** — それは `vi` です(`Esc` のあと `:q!` で終了できます)。`~/.zshrc` で `EDITOR=nano` など好みのエディタを設定してください。
- **メモが見当たらない** — zshmemo は現在の `MEMOFILES_DIR` だけを見ます。`echo $MEMOFILES_DIR` で確認してください。

## テスト

```zsh
zsh -f tests/run.zsh
```

一時フォルダを使うので、実際のメモや履歴には触れません。

## ライセンス

MIT ライセンスです。詳細は [LICENSE](LICENSE) を参照してください。
