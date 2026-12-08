#!/usr/bin/env bash
# 自动探测本插件依赖的其它 net.torosamy 插件，按"最新发布 tag"构建并安装到本地仓库。
#
# 依赖约定（保持这两条，加新依赖时无需改工作流）：
#   1. GitHub 仓库名 == 依赖的 artifactId（例如依赖 TorosamyItem 就去 ToroSamy/TorosamyItem 取 tag）
#   2. 上游版本属性名 == <artifactId>.version（定义在父 POM 中，便于用 -D 覆盖）
#
# 输出（写入 $GITHUB_ENV，供后续构建步骤使用）：
#   UPSTREAM_ARGS    例如 "-DTorosamyCore.version=3.2.0"，直接拼到 mvn 命令后面
#   UPSTREAM_SUMMARY 例如 "TorosamyCore 3.2.0"，用于 Release 说明
set -euo pipefail

PLUGIN=${PLUGIN:-$(basename "$PWD")}
OWNER=${OWNER:-ToroSamy}
PARENT_DIR=${PARENT_DIR:-torosamy-maven-parent}
REPO_BASE=${REPO_BASE:-https://github.com}

PARENT_POM="$PARENT_DIR/pom.xml"

log() { echo "[upstream] $*"; }
die() {
  echo "::error::$*"
  exit 1
}

# 从 pom.xml 中取出所有 groupId 为 net.torosamy 的依赖 artifactId
discover_deps() {
  local pom=$1
  awk '
    /<dependency>/            { in_dep = 1; group = ""; artifact = "" }
    in_dep && /<groupId>/     { if (match($0, /<groupId>[^<]+/))    group    = substr($0, RSTART + 9,  RLENGTH - 9) }
    in_dep && /<artifactId>/  { if (match($0, /<artifactId>[^<]+/)) artifact = substr($0, RSTART + 12, RLENGTH - 12) }
    in_dep && /<\/dependency>/ {
      if (group == "net.torosamy" && artifact != "") print artifact
      in_dep = 0
    }
  ' "$pom"
}

# 读取父 POM 中的属性值
read_parent_prop() {
  local name=$1
  local escaped=${name//./\\.}
  sed -n "s:.*<${escaped}>\(.*\)</${escaped}>.*:\1:p" "$PARENT_POM" | head -n1
}

# a >= b
version_ge() {
  [ "$1" = "$2" ] && return 0
  [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]
}

declare -A RESOLVED=()
declare -A INSTALLED=()

resolve() {
  local artifact=$1
  [ -n "${INSTALLED[$artifact]:-}" ] && return 0

  local dir=$artifact
  if [ ! -d "$dir/.git" ]; then
    local url="${REPO_BASE}/${OWNER}/${artifact}.git"
    log "检出 $artifact ← $url"
    git clone -q "$url" "$dir" || die "无法 clone $artifact（$url），请确认仓库存在且名称与 artifactId 一致"
  fi
  git -C "$dir" fetch -q --tags --force >/dev/null 2>&1 || true

  local dep
  for dep in $(discover_deps "$dir/pom.xml"); do
    resolve "$dep"
  done

  local tag declared version
  tag=$(git -C "$dir" tag --list 'v*' | sed 's/^v//' | sort -V | tail -n1 || true)
  declared=$(read_parent_prop "${artifact}.version")
  [ -z "$declared" ] && declared=$tag
  [ -z "$declared" ] && die "$artifact 既没有 v* tag，父 POM 里也没有 ${artifact}.version，无法确定版本"

  if [ -n "$tag" ] && version_ge "$tag" "${declared%-SNAPSHOT}"; then
    version=$tag
    git -C "$dir" checkout -q "v${tag}"
    log "$artifact 使用已发布版本 v${tag}"
  else
    version=$declared
    log "$artifact 使用父 POM 声明版本 ${declared}（仓库 main）"
  fi
  RESOLVED[$artifact]=$version

  # 把 <revision> 写成本次构建的版本，保证安装到本地仓库的 pom 与实际产物版本一致，
  # 下游按 tag 版本解析时才不会看到 SNAPSHOT。
  if grep -q '<revision>' "$dir/pom.xml"; then
    sed -i "s:<revision>[^<]*</revision>:<revision>${version}</revision>:" "$dir/pom.xml"
  fi

  local overrides=()
  for dep in $(discover_deps "$dir/pom.xml"); do
    overrides+=("-D${dep}.version=${RESOLVED[$dep]}")
  done

  log "构建 $artifact ${version}"
  mvn -B -ntp -q -f "$dir/pom.xml" install -Drevision="$version" "${overrides[@]}" -Dmaven.test.skip=true
  INSTALLED[$artifact]=1
}

[ -f "$PARENT_POM" ] || die "缺少父 POM：$PARENT_POM"
[ -f "$PLUGIN/pom.xml" ] || die "缺少插件 pom：$PLUGIN/pom.xml"

log "安装父 POM"
mvn -B -ntp -q -N install -f "$PARENT_POM"

upstreams=$(discover_deps "$PLUGIN/pom.xml" | grep -v "^${PLUGIN}$" || true)
if [ -z "$upstreams" ]; then
  log "没有 net.torosamy 依赖"
fi

for artifact in $upstreams; do
  resolve "$artifact"
done

args=""
summary=""
for artifact in $upstreams; do
  args+=" -D${artifact}.version=${RESOLVED[$artifact]}"
  summary+="${artifact} ${RESOLVED[$artifact]}, "
done

if [ -n "${GITHUB_ENV:-}" ]; then
  {
    echo "UPSTREAM_ARGS=${args# }"
    echo "UPSTREAM_SUMMARY=${summary%, }"
  } >>"$GITHUB_ENV"
fi

log "上游解析完成：${summary%, }"
log "UPSTREAM_ARGS=${args# }"
