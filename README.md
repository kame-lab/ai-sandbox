# ai-sandbox

WSL 2 上の Ubuntu で、Rootless Podman を使って Codex CLI 用の開発環境を作ります。コンテナ内では一般ユーザーの `ai-sandbox` として作業します。

## 初回セットアップ

旧版を使用中の場合は、別のディレクトリにクローンしてください。新版は専用のコンテナ、ボリューム、Secret を使います。以前の作業ファイルや認証情報は自動で移行されません。

```sh
git clone https://github.com/kame-lab/ai-sandbox.git
cd ai-sandbox
```

[構築・運用手順書](docs/ai-sandbox-setup-guide.html) を手元のブラウザーで開いてください。WSL ではリポジトリのディレクトリで `explorer.exe docs` を実行し、HTML ファイルをダブルクリックすると開けます。

1. Ubuntu に Podman と catatonit を導入し、一般ユーザーで `./scripts/build.sh` を実行します。
2. 手順書の第 4 章に従い、権限と期限を限定した GitHub トークンを Podman Secret の `ai-sandbox-github-token` に登録します。初回起動に必要です。
3. `./scripts/start.sh` で起動し、`./scripts/shell.sh` で入ります。
4. コンテナ内の `/workspace` に作業対象をクローンします。対象ディレクトリで `codex login --device-auth` を実行し、認証後に `codex` を起動します。

## 保存先と注意点

- コンテナ名は `ai-sandbox` です。既存の同名コンテナとボリュームを再利用するため、起動前に用途を確認してください。
- ソースコードは `ai-sandbox-workspace`、認証情報や設定は `ai-sandbox-home` に残ります。ホストからの資料は `exchange/inbox/`、成果物は `exchange/outbox/` に置きます。
- コンテナ内からネットワークに接続でき、プログラムはトークンも読めます。信頼できるコードだけを扱い、認証情報やログを公開しないでください。
- 作業を保存してシェルを抜けたら、ホストで `./scripts/stop.sh` を実行します。イメージを更新したときは `./scripts/build.sh && ./scripts/start.sh --recreate` でコンテナを作り直します。

## コンテナを作り直した後の確認

起動時に、リンク先が消えた Codex のソケットを `.stale` 付きの名前に移します。コンテナ内で `codex` を起動し、会話できることを確認してください。起動に失敗したら、[Codex の復旧手順](docs/ai-sandbox-setup-guide.html#daemon)を参照してください。

初期設定とソケットの処理は、ホストで `bash tests/entrypoint.sh` を実行すると一時ディレクトリで検証できます。
