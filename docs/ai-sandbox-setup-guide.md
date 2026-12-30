# ai-sandbox 構築・運用手順書

WSL 2 上の Ubuntu に Codex CLI の作業環境を作ります。第6章まで進むと、ホストから渡した資料を使って Codex に依頼し、成果物を受け取れます。

構築済みの方は、[作業の再開](#routine)、[更新](#maintenance)、[障害の解決](#troubleshoot)から始めてください。

- [1. 利用前の確認](#overview)
- [2. Podman の導入](#podman)
- [3. 環境の構築](#files)
- [4. GitHub 認証の準備](#github)
- [5. 初回起動と保存先](#scripts)
- [6. Codex の利用開始](#codex)
- [7. 日常の使い方](#daily)
- [8. 更新とメンテナンス](#maintenance)
- [9. 困ったとき](#troubleshoot)
- [付録 環境仕様と検証](#appendix)

<a id="overview"></a>

## 1. 利用前の確認

<a id="policy"></a>

### 始める前に用意するもの

- Windows と WSL 2 上の Ubuntu（この手順では 24.04 を使用）。パッケージの導入には sudo が必要です。
- 作業対象の GitHub リポジトリと、対象を限定した個人用アクセストークン。**公開リポジトリだけを扱う場合も、初回起動にはトークンの登録が必要です。** 発行方法は[第4章](#pat)で説明します。
- Codex を使える ChatGPT アカウントとブラウザー。ここではデバイスコードでログインします。

<a id="architecture"></a>

### 共有範囲と外部通信

この手順書では WSL の Ubuntu を「ホスト」と呼びます。ホストの一般ユーザーが Podman でコンテナを動かす方式を Rootless と呼びます。

ホストのホームや SSH 鍵は直接共有しません。コードはコンテナ内の `/workspace` に置き、資料と成果物だけをホストの `exchange/` で受け渡します。ホストのプロキシ環境変数は自動では引き継ぎません。

> **外部通信と認証情報**
>
> コンテナ内のプログラムは外部と通信でき、GitHub トークンや Codex の認証情報を読めます。信頼できるコードだけを実行してください。共有フォルダーに秘密情報を置かず、成果物はホストで使う前に内容を確認してください。

> **旧版を使用中の方へ**
>
> 旧版のコード、設定、認証情報は自動で移行されません。共有フォルダーが重ならないように別の場所に取得し、[起動前に既存の環境を確認](#first-start)してください。

<a id="podman"></a>

## 2. Podman の導入

<a id="wsl-version"></a>

### WSL 2 を確認する

Windows で PowerShell を開きます。

**Windows · PowerShell**

```powershell
wsl -l -v
```

対象の Ubuntu の `VERSION` が `2` なら、その Ubuntu の端末を開きます。Ubuntu がない場合や `1` の場合は、先に [WSL 2 のセットアップ](https://learn.microsoft.com/ja-jp/windows/wsl/install)を済ませます。

<a id="install"></a>

### 一般ユーザーで Podman を使う

ホストで次のパッケージを導入します。導入済みの場合は、下の動作確認から始めてください。

**ホスト · WSL**

```bash
sudo apt update &&
sudo apt install -y podman catatonit uidmap slirp4netns fuse-overlayfs git
```

以降の Podman コマンドはすべて同じ一般ユーザーで実行します。`sudo` を付けると、登録した認証情報やコンテナを共有できません。

**ホスト · WSL**

```bash
podman --version
podman info --format '{{.Host.Security.Rootless}}'
grep "^$(id -un):" /etc/subuid /etc/subgid
```

`true` と、両ファイルに自分のユーザー名で始まる割り当てが表示されることを確認します。割り当てがない場合は、管理者にそのユーザー用の範囲の設定を依頼し、再確認してください。

次のコマンドで Ubuntu イメージを取得し、テスト用のコンテナを起動します。

**ホスト · WSL**

```bash
podman run --rm docker.io/library/ubuntu:24.04 id
```

`uid=` と `gid=` が表示されたら次に進みます。ここでの ID はテスト用コンテナ内の値です。

<a id="files"></a>

## 3. 環境の構築

<a id="project-dir"></a>

### ai-sandbox を取得する

**取得済みの場合**は、ホストで ai-sandbox のディレクトリに移動し、[ビルド](#build)に進みます。再度クローンする必要はありません。

まだ取得していない場合だけ、次を実行します。取得先に別の環境がある場合は、空いている場所を選んでください。

**ホスト · WSL**

```bash
mkdir -p ~/work && cd ~/work &&
git clone https://github.com/kame-lab/ai-sandbox.git &&
cd ai-sandbox
```

<a id="build"></a>

### イメージをビルドする

以降、**ホストの操作は取得した ai-sandbox のディレクトリ**で行います。別の端末からも戻れるように `pwd` の結果を控えてください。

**ホスト · WSL**

```bash
pwd
./scripts/build.sh && podman image exists localhost/ai-sandbox:0.1 && echo "Build OK"
```

`Build OK` が表示されたら次に進みます。表示されなければ、ビルドのエラーを解消してから再実行してください。認証前に各ツールを確認したい場合は[付録の検証手順](#image-test)を使えます。

<a id="github"></a>

## 4. GitHub 認証の準備

起動時にトークンをコンテナに渡すため、ホストの Podman に機密データ（Secret）として登録します。GitHub の HTTPS 認証が必要なときは[第6章の Git 設定](#git-helper)を使います。

<a id="secret-check"></a>

### 同名の Secret があるか調べる

**ホスト · WSL**

```bash
podman secret ls
```

- `ai-sandbox-github-token` がなければ、次に進みます。
- この環境用に登録済みなら、[第5章](#scripts)へ進みます。値を変更する場合は[更新手順](#rotate)を使います。
- 別の用途で使っている場合や用途がわからない場合は、流用や上書きをせず、ここで作業を止めてください。

<a id="pat"></a>

### トークンの対象と期限を決める

Podman の標準のファイル保存では暗号化を前提にできません。ホストのアカウントとバックアップを保護してください。トークンをコマンド、URL、設定ファイルに直接書かないでください。

GitHub の [Fine-grained personal access token の作成画面](https://github.com/settings/personal-access-tokens/new)で、有効期限とリポジトリの所有者を指定します。対象と権限は用途に合わせて絞ります。

- 公開リポジトリの取得だけなら、書き込み権限は不要です。
- 非公開リポジトリを取得するには、対象を選んで `Contents` を `Read-only` にします。
- プッシュする場合だけ `Contents` を `Read and write` にします。

組織の承認が必要な場合は承認状況も確認してください。発行した値は新規登録時に入力します。既存のトークンを変更する場合は[更新手順](#rotate)に戻ってください。

<a id="secret-create"></a>

### Podman に新規登録する

次のブロックを実行し、`GitHub token:` と表示されたら値を貼り付けて Enter を押します。入力中の値は表示されません。

**ホスト · WSL**

```bash
bash -c '
  set -euo pipefail
  name=ai-sandbox-github-token
  read -rs -p "GitHub token: " token
  printf "\n"
  test -n "$token" || { echo "Empty token" >&2; exit 1; }
  printf "%s" "$token" | podman secret create "$name" -
  podman secret inspect "$name" --format "{{.Spec.Name}}"
'
```

最後に `ai-sandbox-github-token` が表示されたら登録完了です。エラーが出たら先に進まず、[登録状況](#secret-check)を確認します。ここでは GitHub のアクセス権はまだ確認できません。

<a id="scripts"></a>

## 5. 初回起動と保存先

<a id="first-start"></a>

### 起動前に既存の環境を確認する

**ホスト · WSL**

```bash
podman ps -a --filter name=ai-sandbox
podman volume ls
```

コンテナ `ai-sandbox` と、下表の2つのボリューム（Podman が管理する保存領域）を探します。同名のコンテナは設定ごと、ボリュームは中身ごと再利用されます。用途が不明な場合は、起動する前に所有者や保存内容を確認してください。

既存のコンテナを別のディレクトリから起動しても共有先は元のままです。共有先を調べるには[受け渡しの確認手順](#exchange-error)を使います。

<a id="volumes"></a>

### コンテナを作り直しても残るデータ

初回起動時に次の保存先が作られます。ボリュームを削除すると中のデータも失われます。認証情報を含むホームのバックアップは Git や共有フォルダーに置かないでください。

| 保存先 | コンテナ内 | 用途と権限 |
| --- | --- | --- |
| `ai-sandbox-workspace` | `/workspace` | コードと作業結果（読み書き可） |
| `ai-sandbox-home` | `/var/lib/ai-sandbox` | 認証情報、設定、履歴（読み書き可） |
| `exchange/` | `/exchange` | 資料や成果物の受け渡し（読み書き可） |

起動時に `exchange/inbox/`（資料）と `exchange/outbox/`（成果物）を作成します。コンテナからは、追加したディレクトリも含めて `exchange/` 全体を変更・削除できます。原本は共有先の外に保管してください。

以前の設定で作成したコンテナは、作業を保存してから同じ取得先で[再作成](#rebuild)してください。既存の資料や成果物を移動する必要はありません。

<a id="start"></a>

### コンテナに入る

**ホスト · WSL**

```bash
./scripts/start.sh && ./scripts/shell.sh
```

シェルが開いたら、次の操作はコンテナ内で行います。開かない場合は[起動時のエラー](#startup-error)を確認してください。

<a id="isolation-test"></a>

### ユーザーと読み書きの権限を確認する

**コンテナ · zsh**

```zsh
id -un
pwd
test -r /run/secrets/ai-sandbox-github-token && echo "Secret OK"
test -w /exchange && test -w /exchange/inbox && test -w /exchange/outbox && echo "Exchange OK"
```

`ai-sandbox`、`/workspace`、`Secret OK`、`Exchange OK` の順に表示されたら準備完了です。どちらかの OK が出なければ、[Secret](#faq) または [共有先](#exchange-error)を確認してください。

<a id="codex"></a>

## 6. Codex の利用開始

<a id="git-helper"></a>

### GitHub の HTTPS 認証を設定する（必要な場合）

公開リポジトリを読むだけなら[取得手順](#clone)へ進みます。非公開リポジトリの取得やプッシュには、次の設定で Git が Secret を読み取れるようにします。

この設定はコンテナ内の GitHub 全体に適用され、再作成後も残ります。`YOUR_LOGIN` を GitHub のログイン名に置き換えます。`git credential fill` の出力にはトークンが含まれるため共有しないでください。

**コンテナ · zsh**

```zsh
git config --global credential.https://github.com.username YOUR_LOGIN
git config --global credential.https://github.com.helper \
  '!f() { if [ "$1" = get ]; then printf "%s=%s\n\n" password "$(cat /run/secrets/ai-sandbox-github-token)"; fi; }; f'
```

<a id="clone"></a>

### 作業するリポジトリを取得する

`OWNER` と `REPO` を作業対象の所有者名とリポジトリ名に置き換えます。取得済みなら `cd /workspace/REPO` で移動して `git status` を実行します。

**コンテナ · zsh**

```zsh
cd /workspace &&
git clone https://github.com/OWNER/REPO.git &&
cd REPO && git status
```

ブランチ名を確認します。非公開リポジトリを取得できれば読み取り権限があります。失敗した場合は[GitHub の認証](#git-error)を確認してください。コミットする場合は `user.name` と `user.email` に公開してよい値を設定します。

<a id="device-login"></a>

### Codex にログインする

作業対象のディレクトリで次を実行します。デバイスコードは他人に渡さないでください。

**コンテナ · zsh**

```zsh
codex login --device-auth
```

表示された認証ページをブラウザーで開き、コードを入力します。認証が終わったら次を実行します。ログイン済みと表示され、Codex が起動することを確認します。

**コンテナ · zsh**

```zsh
codex login status && codex
```

ログインできなければ[デバイス認証の確認](#login-error)へ進みます。

<a id="first-task"></a>

### 資料を渡して成果物を受け取る

別の Ubuntu 端末で、[第3章で控えたディレクトリ](#build)に移動します。次の例では入力と出力の両方に未使用のファイル名を使います。既にファイルがある場合は、入力と出力の名前を決め直し、依頼文と確認時にも同じ名前を使います。

**ホスト · WSL**

```bash
(
  set -C
  test ! -L exchange/inbox/request.md &&
  test ! -e exchange/outbox/plan.md &&
  test ! -L exchange/outbox/plan.md &&
  printf '%s\n' '初めて参加する人向けに、最初に読むファイルを1つ選んでください。' > exchange/inbox/request.md
) && echo "Input OK"
```

`Input OK` が出なければ、ファイル名の重複と共有先を確認してからやり直します。表示されたら Codex の画面に戻り、次のように依頼します。読み書きの承認を求められたら、対象のパスを確認してください。

**Codex への依頼例**

```text
/exchange/inbox/request.md を読み、このリポジトリのファイル名と選んだ理由を /exchange/outbox/plan.md に保存してください。認証情報や環境変数の値は含めず、リポジトリは変更しないでください。
```

応答が返ったら、ホストで `exchange/outbox/plan.md` をテキストとして開きます。対象リポジトリのファイル名と理由を確認できれば、初回セットアップは完了です。ファイルが見つからない場合は[共有先と権限](#exchange-error)を確認します。

> **次回から**
>
> 作業を終えたら[停止手順](#stop)へ、次に使うときは[作業の再開](#routine)へ進みます。

<a id="daily"></a>

## 7. 日常の使い方

<a id="routine"></a>

### 作業を再開する

ホストで [ai-sandbox を取得したディレクトリ](#build)に移動します。コンテナが起動中なら `./scripts/shell.sh` だけで入れます。

**ホスト · WSL**

```bash
./scripts/start.sh && ./scripts/shell.sh
```

`REPO` を作業するディレクトリ名に置き換えます。

**コンテナ · zsh**

```zsh
cd /workspace/REPO && codex
```

tmux を使う場合は、Codex を起動する前に `tmux new -As work` でセッションを開始または再開します。Ctrl+G の後に d を押すとセッションを残して離れられます。

<a id="exchange"></a>

### 資料や成果物を渡す

1. ホストの `exchange/inbox/` に資料を入れます。
2. Codex に `/exchange/inbox/` のファイル名と、`/exchange/outbox/` の出力先を伝えます。[依頼例](#first-task)も参照してください。
3. ホストの `exchange/outbox/` で内容を確認し、必要な成果物を保管します。コンテナ内からも変更や削除ができます。

<a id="stop"></a>

### 作業を終了して停止する

停止すると tmux を含むすべてのコンテナ内プロセスが終了します。作業を保存して Codex を終了し、シェルで `exit` を実行します。ホストに戻ってから停止します。

**ホスト · WSL**

```bash
./scripts/stop.sh
```

`ai-sandbox` と表示され、エラーがなければ停止完了です。`SIGKILL` の警告が出た場合は[停止時の対処](#shutdown)を確認します。

<a id="defaults"></a>

### 個人設定を変更する

初回起動時に `~/.zshrc`、`~/.tmux.conf`、`~/.codex/config.toml` が用意されます。既存のファイルやシンボリックリンクは上書きされません。

- zsh のプロンプトには Git の状態が表示されます。個人設定は `~/.zshrc.local` に書き、新しいシェルを開いて確認します。
- tmux のプレフィックスキーは Ctrl+G です。変更する場合は `~/.tmux.conf` を編集します。
- Codex は作業完了時と承認要求時に端末のベルで通知します。通知の設定は `~/.codex/config.toml` にあります。

<a id="yolo"></a>

### Full Access を使う前に

> **通常は codex で起動します**
>
> `codex --yolo` は Codex の承認とサンドボックスを無効にします。トークンの外部送信、リポジトリの書き換え、共有ファイルの削除も起こり得ます。同梱の設定では有効にしていません。

<a id="maintenance"></a>

## 8. 更新とメンテナンス

> **再作成や削除の前に**
>
> 実行中の処理は終了し、[保存先の表](#volumes)にあるボリュームや共有フォルダーの外に書き込んだ変更は失われます。必要なファイルを退避し、作業を保存してください。ホストで対象の ai-sandbox のディレクトリにいることを確認します。

<a id="rebuild"></a>

### イメージを更新してコンテナを作り直す

`Containerfile` や `config/` の変更を取り込むときに使います。通常の起動では既存のコンテナが再利用されます。作業を保存し、永続領域の外にある必要なファイルを退避してから実行してください。

**ホスト · WSL**

```bash
./scripts/build.sh && ./scripts/start.sh --recreate
```

[再作成後の確認](#after-update)に進みます。既存の個人設定は残るので、設定の変更も取り込む場合は[設定の比較](#config-update)が必要です。

<a id="rotate"></a>

### GitHub トークンを更新する

> **漏えいが疑われる場合**
>
> 先に GitHub で[該当トークンを失効](https://github.com/settings/personal-access-tokens)させてください。漏えいの原因を取り除いてから新しいトークンを登録します。

通常の更新では、[新しいトークンを発行](#pat)し、古いトークンは更新の確認後に失効させます。どちらの方法でもコンテナを作り直します。[作業の保存と退避](#maintenance)を済ませ、Secret がこの環境専用であることを確認してください。

**ホスト · WSL**

```bash
podman secret create --help
```

**`--replace` がある場合**は、[登録コマンド](#secret-create)の `podman secret create "$name" -` を `podman secret create --replace "$name" -` に変更して実行します。登録成功を確認してから、次を実行します。既存のコンテナには自動で反映されません。

**ホスト · WSL**

```bash
./scripts/start.sh --recreate
```

再作成に成功したら、下の削除手順を飛ばして[再作成後の確認](#after-update)に進みます。

**`--replace` がない場合だけ**、コンテナを停止して削除します。他のコンテナがこの Secret を使っていないことを確認できなければ、削除せずに作業を止めます。

**ホスト · WSL**

```bash
./scripts/stop.sh && podman rm ai-sandbox &&
podman secret rm ai-sandbox-github-token
```

削除に成功したら[新規登録](#secret-create)を済ませ、ホストで `./scripts/start.sh` を実行します。失敗したときは、[Secret](#secret-check) と[コンテナ](#first-start)の状態を確認してから再開します。

<a id="after-update"></a>

### 再作成後の確認

ホストで `./scripts/shell.sh` を実行し、[ユーザーと権限](#isolation-test)を再確認します。コンテナ内で対象リポジトリに移動し、`git status` で作業内容が残っていることを確認します。

トークンを更新した場合は、アクセスを許可した非公開リポジトリで次を実行します。リモートが GitHub の HTTPS で、[Secret を読む設定](#git-helper)を使っていることが前提です。

**コンテナ · zsh**

```zsh
GIT_TERMINAL_PROMPT=0 git ls-remote origin HEAD
```

コミットのあるリポジトリでハッシュと `HEAD` が表示されれば読み取り成功です。失敗したら[認証設定](#git-error)を確認します。公開リポジトリの取得だけではトークンの有効性を判定できません。公開リポジトリしか使わない場合は、Secret の登録と読み取りを確認してください。通常の更新では、確認後に GitHub で古いトークンを失効させます。

最後に `codex` を起動し、会話できることを確認します。起動に失敗したら[Codex の復旧手順](#daemon)を参照してください。

<a id="config-update"></a>

### 設定の変更を取り込む

コンテナ内で `/usr/local/share/ai-sandbox/` にある新しい設定と、[ホームの設定](#defaults)を比較します。例えば zsh の差分は次のように確認できます。設定の内容は公開しないでください。

**コンテナ · zsh**

```zsh
diff -u /usr/local/share/ai-sandbox/.zshrc ~/.zshrc
```

差分があれば必要な変更だけをホーム側に反映し、シェルや対象ツールを開き直して確認します。

<a id="troubleshoot"></a>

## 9. 困ったとき

<a id="faq"></a>

### Secret が見つからない、Secret OK が出ない

ホストで `podman secret ls` を実行します。名前がなければ、起動と登録に同じ一般ユーザーを使っているか確認します。`sudo` で登録した Secret は別の保管場所にあります。

未登録なら[新規登録](#secret-create)します。登録済みで既存コンテナに反映されていなければ、[保存して再作成](#rebuild)します。起動後に[Secret OK](#isolation-test) を確認してください。

<a id="startup-error"></a>

### 起動直後に終了する

ホストで状態と直近のエラーを確認します。ログには機密情報が含まれることがあるため、そのまま公開しないでください。

**ホスト · WSL**

```bash
podman ps -a --filter name=ai-sandbox
podman logs --tail 30 ai-sandbox
```

一覧にコンテナがなければ、`start.sh` 実行時のエラーを確認します。イメージがなければ[ビルド](#build)、Secret がなければ[登録状況の確認](#faq)に戻ります。終了したコンテナがある場合は、ログに出たエラーを解消し、[起動してシェルに入れるか](#start)確認します。

<a id="exchange-error"></a>

### 成果物が見つからない、Exchange OK が出ない

ホストでコンテナが参照しているディレクトリと書き込み権限を確認します。

**ホスト · WSL**

```bash
pwd
podman inspect ai-sandbox --format '{{range .Mounts}}{{println .Source .Destination .RW}}{{end}}'
```

共有先は `/exchange` の1行で、末尾が `true` なら読み書きできます。対応するホスト側のパスが現在のディレクトリと違えば、元の場所を確認します。共有先を変更する場合は、元の成果物を保存してから、新しい場所で[再作成](#rebuild)してください。

パスと権限が合っていれば、Codex の応答で出力先や書き込みの承認状況を確認します。[権限の確認](#isolation-test)と[受け渡し](#first-task)をやり直してください。

<a id="git-error"></a>

### 非公開リポジトリを取得できない

所有者名、リポジトリ名、HTTPS の URL と [Git の設定](#git-helper)を確認します。GitHub でトークンの有効期限、対象、`Contents` の権限、組織の承認状況を確認し、期限切れなら[更新](#rotate)します。再度取得し、`git status` でブランチを確認します。

<a id="login-error"></a>

### デバイス認証でログインできない

ChatGPT のセキュリティ設定や組織のポリシーでデバイスコード認証が許可されているか確認します。管理されている場合は管理者に問い合わせてください。コードの期限が切れた場合は[ログイン操作](#device-login)をやり直し、`codex login status` で確認します。

<a id="old-tools"></a>

### ツールや設定が更新されない

[イメージ単体のバージョン](#image-test)と、作業中のコンテナでの結果を比較します。両方古ければビルド内容を確認します。イメージだけ新しければ[再作成](#rebuild)、設定だけ古ければ[設定の比較](#config-update)に進みます。

<a id="shutdown"></a>

### 停止時に SIGKILL の警告が出る

停止要求に応答せず、待ち時間の後に強制終了されました。次の起動時に作業内容を確認します。旧コンテナの場合は保存して[再作成](#rebuild)します。旧コンテナの停止時には再度警告が出ることがあります。

起動中にホストで次を実行します。この環境で確認した PID 1 の名前は `podman-init` です。現在の起動スクリプトでは `--init` で catatonit を使い、停止シグナルを `sleep infinity` に転送します。

**ホスト · WSL**

```bash
podman exec ai-sandbox cat /proc/1/comm
```

作業を保存し、[停止](#stop)して警告が再発しないか確認します。

<a id="daemon"></a>

### 再作成やホーム移行後に Codex が起動しない

**`File exists (os error 17)` と `app-server-control.sock` が出る場合**は、コンテナ内で `codex --no-daemon` を使うと一時的に作業を続けられます。通常起動に戻すには、作業を保存し、更新したイメージで[再作成](#rebuild)して入り直します。

再作成で消えた一時ファイルへのリンクがホームに残ることがあります。起動時に `app-server-control.sock` と `daemon-updater.sock` のうち、`/tmp/codex-daemon-10001/` 以下を指すリンク切れだけを同じ場所に `.stale` 付きの名前で退避します。以前の退避分には番号が付きます。

**ホーム移行後に `daemon executable not found` が出る場合だけ**、作業を保存し、次を実行します。表示されたコピー先が新しいホーム内であることを確認して承認してください。デーモンは CLI と同じバージョンに固定されます。通常の更新に戻すには `codex app-server daemon update` を使います。

**コンテナ · zsh**

```zsh
codex app-server daemon update --from-cli
```

続いてデーモンを起動し、バージョン情報で稼働状態を確認します。

**コンテナ · zsh**

```zsh
codex app-server daemon start && codex app-server daemon version
```

どちらの場合も、最後に `codex` で会話できることを確認します。

<a id="clipboard"></a>

### Windows にコピーできない

ホストでも tmux を使っている場合、ホスト側で次を確認します。コンテナの tmux には `set-clipboard on` が設定されています。

**ホスト · WSL**

```bash
tmux show -s set-clipboard
tmux info | grep 'Ms:'
```

端末が OSC 52 に対応し、ホスト側で無効になっている場合は `tmux set -s set-clipboard on` を試せます。アプリがクリップボードを書き換えられるようになるため、貼り付け前に内容を確認してください。機密情報を含まない短い文字列でコピーを試します。

<a id="appendix"></a>

## 付録 環境仕様と検証

<a id="containerfile"></a>

### イメージの構成

Ubuntu 24.04 に Go 1.27.4、Node.js 24、npm、Python 3、Git、Neovim、zsh、tmux、less、Betterleaks v1.10.1、Codex CLI などを導入します。Go は `GOTOOLCHAIN=local` で動作します。Node.js のパッチ版と Codex CLI のバージョンはビルド時に変わることがあります。

コンテナ内のユーザーは `ai-sandbox`（UID・GID ともに 10001）です。起動時に Linux の追加権限を外し、権限昇格を防ぐ設定を指定します。マウントした Secret のモードは `0400`、初期設定ファイルの作成時は `0600` です。

<a id="image-test"></a>

### 認証前にイメージ単体でツールを確認する

作業用のボリュームや GitHub トークンを渡さず、一時コンテナで確認します。

**ホスト · WSL**

```bash
podman run --rm --network=none localhost/ai-sandbox:0.1 sh -ec '
  id
  go version
  go env GOTOOLCHAIN
  node -v
  npm -v
  python3 --version
  codex --version
  betterleaks version
  tmux -V
  command -v less
'
```

上記の構成と出力を照合します。途中で止まった場合は、失敗したツールの導入処理を `Containerfile` で確認します。

<a id="entrypoint-test"></a>

### 初期設定とリンクの退避を検証する

起動スクリプトの保守時には、ホストの一時ディレクトリで初期設定の作成、既存設定の保持、リンク切れの退避をテストできます。

**ホスト · WSL**

```bash
bash tests/entrypoint.sh && echo "Test OK"
```

`Test OK` が表示されれば検証完了です。

<a id="references"></a>

### 公式資料と問い合わせ先

- [Podman の起動オプション](https://docs.podman.io/en/latest/markdown/podman-run.1.html)
- [Podman Secret の作成](https://docs.podman.io/en/latest/markdown/podman-secret-create.1.html)
- [GitHub の個人用アクセストークン](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens)
- [Codex の認証](https://developers.openai.com/codex/auth/)
- [tmux のクリップボード設定](https://github.com/tmux/tmux/wiki/Clipboard)
- [ai-sandbox の Issues（機密情報は投稿しないでください）](https://github.com/kame-lab/ai-sandbox/issues)
