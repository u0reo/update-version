#!/bin/sh -eu

git config user.name "${GITHUB_ACTOR}"
git config user.email "${GITHUB_ACTOR}@users.noreply.github.com"
git fetch --tags --force

echo "--- Current Git tags ($(git tag | wc -l)) ---"
git tag
echo "-------------------------"
echo


if [ "$GITHUB_EVENT_NAME" = "workflow_dispatch" ]; then
  ver="$INPUT_VERSION"
else
  ver="$(echo "$GITHUB_REF" | sed -E 's|^refs/tags/v||')"
fi

echo "Checking version format: $ver"
if ! echo "$ver" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9]+)?$'; then
  # バージョン形式が不正な場合はエラー終了
  echo "Invalid version: $ver (expected x.y.z)" >&2
  exit 1
fi
echo '-> OK'


tag="v${ver}"
if [ "$GITHUB_EVENT_NAME" = "workflow_dispatch" ]; then
  echo "Checking if tag exists: $tag"
  # タグが既に存在する場合はエラー終了
  if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "Tag already exists: $tag" >&2
    echo "If you want to use this version, please use \"$tag\" to run this workflow." >&2
    exit 1
  fi
fi
echo '-> OK'


echo "Detecting project langage"
lang=''
if [ -f package.json ]; then
  lang='javascript'
  if ! command -v npm >/dev/null 2>&1; then
    echo 'Error: npm command not found' >&2
    exit 1
  fi
elif [ -f Cargo.toml ]; then
  lang='rust'
  if ! command -v cargo >/dev/null 2>&1; then
    echo 'Error: cargo command not found' >&2
    exit 1
  fi
else
  echo 'The project language could not be detected.' >&2
  exit 1
fi


get_proj_ver() {
  case "$lang" in
    'javascript')
      jq -r .version package.json
      ;;
    'rust')
      cargo metadata --no-deps --format-version=1 | jq -r '.packages[0].version'
      ;;
  esac
}

proj_ver="$(get_proj_ver)"
if [ "$GITHUB_EVENT_NAME" = "workflow_dispatch" ]; then
  if [ "$proj_ver" = "$ver" ]; then
    # プロジェクトのバージョンと同じ場合は git tag コマンドでタグ作成
    echo "Creating tag \"$tag\" without updating project version."
    git tag -a "$tag" -m "$INPUT_DESC"
    echo '-> OK'
  else
    # プロジェクトのバージョンと異なる場合は適切なコマンドでバージョンを更新してタグ作成
    case "$lang" in
      'javascript')
        echo "Updateing package.json version from $proj_ver to $ver and creating tag with \`npm version\`."
        gen_tag=$(npm version "$ver" -m "$INPUT_DESC")
        echo "-> Generated tag from npm version: $gen_tag"
        ;;
      'rust')
        echo "Updating Cargo.toml version from $proj_ver to $ver and creating tag ."
        cargo install cargo-set-version
        cargo set-version "$ver"

        # Cargo.lock へ反映
        if [ -f Cargo.lock ]; then
          cargo update -w
        fi
        echo '-> Updated project version'

        # 手動でコミット&タグ作成
        git commit -q -a -m "$INPUT_DESC"
        git tag -a "$tag" -m "$INPUT_DESC"
        echo '-> Comitted changes and created tag.'
    esac

    new_proj_ver="$(get_proj_ver)"

    if [ "$new_proj_ver" != "$ver" ]; then
      # 変更されたバージョンと期待するバージョンが異なる場合はエラー終了
      echo "Version mismatch: expected $ver but got $new_proj_ver" >&2
      exit 1
    fi

    # 変更されたファイルをリモートにプッシュ
    git push origin HEAD
    echo '-> Pushed updated files to remote.'
  fi

  # 追加したタグをリモートにプッシュ
  git push origin "refs/tags/$tag"
  echo "-> Created and pushed tag: $tag"
else
  echo 'Checking version against tag version.'
  if [ "$proj_ver" != "$ver" ]; then
    # バージョンが一致しない場合はエラー終了
    echo "Version mismatch: project version is \"$proj_ver\" but expected \"$ver\"" >&2
    exit 1
  fi
  echo '-> OK'
fi

echo "ver=$ver" >> "$GITHUB_OUTPUT"
echo "tag=$tag" >> "$GITHUB_OUTPUT"
