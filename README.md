# Update Version

プロジェクトのバージョンを更新し、Git タグを作成・プッシュする GitHub Action

## 対応言語

| 言語 | 検出条件 | バージョン更新方法 |
|------|----------|-------------------|
| JavaScript/Node.js | `package.json` が存在 | `npm version` |
| Rust | `Cargo.toml` が存在 | `cargo set-version` |

## 動作

### `workflow_dispatch` で実行した場合

1. 指定されたバージョンのタグが既に存在しないことを確認
2. プロジェクトのバージョンが指定バージョンと一致する場合 → タグのみ作成
3. 一致しない場合 → プロジェクトファイルを更新し、コミット・タグ作成・プッシュ

### タグプッシュ (`push` + `tags`) で実行した場合

1. タグ名からバージョンを抽出 (`v1.2.3` → `1.2.3`)
2. プロジェクトのバージョンとタグのバージョンが一致することを検証

## Inputs

| Name | Required | Description |
|------|----------|-------------|
| `version` | Yes | 設定するバージョン (`x.y.z` or `x.y.z-N` 形式)。`workflow_dispatch` 時に使用。 |
| `description` | Yes | タグ・コミットメッセージに使用する説明文 |

## Outputs

| Name | Description |
|------|-------------|
| `ver` | 設定されたバージョン (例: `1.2.3`) |
| `tag` | 作成されたタグ名 (例: `v1.2.3`) |

## 使用例

```yaml
name: Release

on:
  push:
    tags:
      - 'v*'
  workflow_dispatch:
    inputs:
      version:
        description: リリースバージョン (x.y.z)
        required: true
        type: string
      description:
        description: タグ/コミットメッセージに使用する説明文
        required: true
        type: string

jobs:
  release:
    runs-on: ubuntu-latest
    permissions:
      contents: write
    steps:
      - uses: actions/checkout@v6

      - uses: u0reo/update-version@v1
        with:
          version: ${{ github.event.inputs.version }}
          description: ${{ github.event.inputs.description }}
```

## 必要な権限

- `contents: write` — コミットのプッシュとタグの作成に必要

## 前提条件

- `jq` がインストールされていること
- JavaScript プロジェクトの場合: `npm` が利用可能であること
- Rust プロジェクトの場合: `cargo` が利用可能であること
