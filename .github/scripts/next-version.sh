#!/usr/bin/env bash
# 计算本次 push 应该发布的版本号。
#
# 规则：
#   0. 环境变量 FORCE_VERSION 有值时直接使用（用于重发指定版本，要求该 tag 已被删除）。
#   1. HEAD 提交标题为 `release: X.Y.Z` 时直接使用该版本（人工兜底）。
#   2. 仓库还没有 v* tag 时，使用 pom.xml 的 <revision> 默认值（默认 1.0.0）。
#   3. pom.xml 的 <revision> 默认值高于最新 v* tag 时以它为准
#      （用于仓库代码领先于历史 tag 的情况，例如首次接入自动发版）。
#   4. 否则比较最近一个 v* tag 到 HEAD 的提交：
#        - 出现 BREAKING CHANGE 或 `type!:` -> major
#        - 出现 `feat:` -> minor
#        - 其余（含无法识别的标题）-> patch
#   5. 算出的 tag 已存在但指向别的提交时，继续递增 patch 直到可用；
#      若 tag 已存在且正好指向 HEAD，说明本次 push 没有新内容，跳过发布。
#
# 输出（写入 $GITHUB_OUTPUT，本地运行时打印到标准输出）：
#   version      本次发布版本（不带 v 前缀）
#   previous_tag 最近一个已发布 tag，用于生成 Release 说明
#   skip         true 表示无需发布
set -euo pipefail

emit() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "$1=$2" >>"$GITHUB_OUTPUT"
  else
    echo "$1=$2"
  fi
}

version_gt() {
  [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]
}

latest_tag() {
  git tag --list 'v*' | sed 's/^v//' | sort -V | tail -n1
}

bump() {
  local major minor patch
  IFS=. read -r major minor patch <<<"$1"
  case "$2" in
    major) echo "$((major + 1)).0.0" ;;
    minor) echo "$major.$((minor + 1)).0" ;;
    patch) echo "$major.$minor.$((patch + 1))" ;;
  esac
}

pinned_version() {
  git log -1 --format=%s |
    grep -oiE '^release: *v?[0-9]+\.[0-9]+\.[0-9]+' |
    grep -oE '[0-9]+\.[0-9]+\.[0-9]+' || true
}

# pom.xml 里 <revision> 的默认值（去掉 -SNAPSHOT），用于仓库版本领先于历史 tag 的情况。
# <revision> 也可以写成 ${ArtifactId.version} 这类间接引用，此时到父 POM 里取该属性的值。
pom_base_version() {
  local name=${PLUGIN:-$(basename "$PWD")}
  local escaped=${name//./\\.}
  local raw major minor patch parent_pom=""

  raw=$(sed -n 's:.*<revision>\(.*\)</revision>.*:\1:p' pom.xml 2>/dev/null | head -n1)
  case "$raw" in
    *'${'*) raw="" ;;
  esac

  if [ -z "$raw" ]; then
    for candidate in "${PARENT_DIR:-torosamy-maven-parent}/pom.xml" \
                     "../${PARENT_DIR:-torosamy-maven-parent}/pom.xml"; do
      if [ -f "$candidate" ]; then
        parent_pom=$candidate
        break
      fi
    done
    [ -z "$parent_pom" ] && return 0
    raw=$(sed -n "s:.*<${escaped}\.version>\(.*\)</${escaped}\.version>.*:\1:p" "$parent_pom" 2>/dev/null | head -n1)
  fi

  raw=${raw%-SNAPSHOT}
  case "$raw" in
    '' | *[!0-9.]*) return 0 ;;
  esac

  IFS=. read -r major minor patch <<<"$raw"
  echo "$major.${minor:-0}.${patch:-0}"
}

bump_kind() {
  local range=$1 body
  body=$(git log --format=%B "$range")
  if grep -qE 'BREAKING[ -]CHANGE|^[a-zA-Z]+(\([^)]+\))?!:' <<<"$body"; then
    echo major
  elif git log --format=%s "$range" | grep -qE '^feat(\([^)]+\))?!?: '; then
    echo minor
  else
    echo patch
  fi
}

head_sha=$(git rev-parse HEAD)
previous=$(latest_tag || true)
pom_base=$(pom_base_version)
forced=${FORCE_VERSION:-}
skip=false

if [ -n "$forced" ]; then
  if git rev-parse -q --verify "refs/tags/v$forced" >/dev/null; then
    echo "::error::tag v$forced 已存在；若要重发同一版本，请先在 GitHub 上删除该 Release 与 tag" >&2
    exit 1
  fi
  version=$forced
  reason="工作流手动指定"
elif version=$(pinned_version) && [ -n "$version" ]; then
  reason="HEAD 提交声明 release: $version"
elif [ -z "$previous" ]; then
  version=${pom_base:-1.0.0}
  reason="仓库首次发布"
elif [ -n "$pom_base" ] && version_gt "$pom_base" "$previous"; then
  version=$pom_base
  reason="pom 默认版本 $pom_base 领先于最新 tag $previous"
else
  kind=$(bump_kind "v$previous..HEAD")
  version=$(bump "$previous" "$kind")
  reason="$previous -> $kind"
fi

for _ in $(seq 1 50); do
  if ! git rev-parse -q --verify "refs/tags/v$version" >/dev/null; then
    break
  fi
  if [ "$(git rev-list -n1 "v$version")" = "$head_sha" ]; then
    skip=true
    break
  fi
  version=$(bump "$version" patch)
done

if [ "$skip" = false ] && [ -z "$forced" ] && [ -n "$previous" ] && ! version_gt "$version" "$previous"; then
  echo "计算出的版本 $version 不高于已发布版本 $previous" >&2
  exit 1
fi

# 手动重发旧版本时，用更新的 tag 作为 Release 说明起点没有意义
if [ -n "$forced" ] && [ -n "$previous" ] && ! version_gt "$version" "$previous"; then
  previous=""
fi

echo "version $version（$reason），跳过发布：$skip" >&2

emit version "$version"
emit previous_tag "${previous:-}"
emit skip "$skip"
