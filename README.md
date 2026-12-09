# TorosamyElevator

[![Release](https://img.shields.io/github/v/release/ToroSamy/TorosamyElevator?display_name=tag&sort=semver)](https://github.com/ToroSamy/TorosamyElevator/releases)
[![License](https://img.shields.io/github/license/ToroSamy/TorosamyElevator)](LICENSE)

方块电梯插件：用同一种方块堆出竖直通道，站在方块上跳跃即可上升、潜行即可下降，不需要指令、告示牌或菜单。

电梯方块材质、可用距离、禁用的世界与玩家全部可在 `config.yml` 中配置；玩家也可以用 `/elevator toggle` 自行开关电梯功能。可选接入 Residence，让每个领地独立决定是否允许使用电梯。

## 功能特性

- **跳跃上升**：站在电梯方块上跳跃，自动传送到上方最近的电梯方块。
- **潜行下降**：站在电梯方块上潜行，自动传送到下方最近的电梯方块。
- **材质可换**：`enable-item` 指定电梯方块材质，默认为 `IRON_BLOCK`。
- **距离限制**：`min-distance` / `max-distance` 控制搜索范围，避免误触发或跨层干扰。
- **世界与玩家过滤**：`disable-worlds` 按世界名禁用，`disable-players` 按玩家名禁用。
- **玩家自助开关**：`/elevator toggle` 切换自己的电梯状态，状态保存在 `config.yml` 的 `disable-players` 中。
- **Residence 兼容**（可选）：检测到 Residence 时注册 `torosamyelevator` flag，领地未显式设置时默认允许。
- **音效反馈**：传送成功播放铁傀儡攻击音效。
- **提示文本全可自定义**：所有玩家可见文本位于 `lang.yml`，支持 `&` 颜色代码。

## 环境要求

| 项目 | 要求 |
| --- | --- |
| 服务端 | Paper（`api-version: 1.13`） |
| 前置插件 | [TorosamyCore](https://github.com/ToroSamy/TorosamyCore)（**必需**，缺少时插件无法启动） |
| 传递前置 | [PlaceholderAPI](https://www.spigotmc.org/resources/placeholderapi.6245/)（TorosamyCore 的硬前置，必须一并安装） |
| 可选插件 | [Residence](https://www.spigotmc.org/resources/residence-1-7-10-up-to-1-21.11480/)（用于领地级电梯开关，未安装则跳过相关校验） |
| Java | 构建需要 JDK 25 |

## 下载

前往 [Releases](https://github.com/ToroSamy/TorosamyElevator/releases) 下载最新版本的 `TorosamyElevator-x.y.z.jar`。
**不要**使用仓库页面上的 “Source code” 压缩包，那是源码，不是可用的插件。

## 安装

1. 将 `PlaceholderAPI`、`TorosamyCore`、`TorosamyElevator` 的 jar 放入服务端的 `plugins/` 目录（需要领地控制时再加 `Residence`）。
2. 启动服务器。首次启动后会在 `plugins/TorosamyElevator/` 生成 `config.yml` 与 `lang.yml`。
3. 修改电梯方块材质、距离或黑名单后执行 `/elevator reload` 生效，无需重启服务器。

## 指令

主指令为 `/elevator`。

| 指令 | 说明 | 所需权限 |
| --- | --- | --- |
| `/elevator toggle` | 开启/关闭自己的电梯功能 | `torosamyElevator.toggle` |
| `/elevator reload` | 重载 `config.yml` 与 `lang.yml` | `torosamyElevator.reload` |

说明：

- 实际使用电梯（跳跃/潜行触发）需要额外拥有 `torosamyElevator.use`。
- 指令基于 Cloud 注解注册，因此没有在 `plugin.yml` 中单独声明 `commands` 节点，也没有额外的帮助子指令。

## 权限

| 权限节点 | 说明 | 默认 |
| --- | --- | --- |
| `torosamyElevator.use` | 使用方块电梯 | 仅 OP |
| `torosamyElevator.toggle` | 使用 `/elevator toggle` 开关自己的电梯 | 仅 OP |
| `torosamyElevator.reload` | 使用 `/elevator reload` 重载配置 | 仅 OP |

> 权限节点中的 `Elevator` 为**大写 E**（与插件名一致），权限插件中配置时请保持一致，写成 `torosamyelevator.use` 不会生效。

以上权限均未在 `plugin.yml` 中声明，默认仅 OP 拥有。请使用 LuckPerms 等权限插件分配，例如：

```
/lp group default permission set torosamyElevator.use true
/lp group default permission set torosamyElevator.toggle true
/lp group admin permission set torosamyElevator.reload true
```

## 工作机制

| 触发方式 | 条件 | 结果 |
| --- | --- | --- |
| 站在电梯方块上跳跃 | 有向上位移、未飞行 | 向上搜索最近的电梯方块并传送 |
| 站在电梯方块上潜行 | 潜行状态发生变化、未飞行 | 向下搜索最近的电梯方块并传送 |

每次触发都会依次校验：

1. 玩家没有在飞行（`player.isFlying` 为 false）。
2. 玩家脚下的方块（即电梯方块本身）是 `enable-item` 指定的方块。
3. 所在世界不在 `disable-worlds` 中。
4. 玩家拥有 `torosamyElevator.use` 权限。
5. 玩家不在 `disable-players` 中。
6. 若安装了 Residence，玩家在领地内时还需要该领地的 `torosamyelevator` flag 为允许（未设置时默认允许）。

距离规则：从脚下电梯方块开始，向上/向下搜索 `min-distance` 到 `max-distance` 之间的电梯方块（搜索区间为 `min-distance`（含）到 `max-distance`（不含）），找到最近的方块即传送；范围内再没有电梯方块时不会发生传送。

## 配置文件

### `config.yml`

```yaml
# 上升/下降的最小距离：与目标电梯方块至少相隔这么多格才会触发
min-distance: 5
# 搜索的最大距离
max-distance: 255
# 不启用的世界
disable-worlds: []
# 不启用的玩家（/elevator toggle 会修改这里）
disable-players: []
# 启用的物品材质，需为 Bukkit Material 名称
enable-item: IRON_BLOCK
```

说明：

- `enable-item` 必须是合法的 `Material` 名称（如 `IRON_BLOCK`、`GOLD_BLOCK`、`QUARTZ_BLOCK`），材质名写错时电梯不会触发。
- `disable-players` 由 `/elevator toggle` 维护：玩家关闭时写入玩家名，开启时移除。
- 插件关闭时会保存 `config.yml`，因此 `/elevator toggle` 的结果在正常重启后依然保留。
- `/elevator reload` 会从磁盘重新读取 `config.yml`，若有尚未保存的 toggle 结果，会被磁盘上的内容覆盖。

### `lang.yml`

```yaml
reload-message: "&b[服务器娘]&a插件 &eTorosamyElevator &a重载成功喵~"
toggle-open: "&b[服务器娘]&a成功 &e开启 &a方块电梯喵~"
toggle-close: "&b[服务器娘]&a成功 &e关闭 &a方块电梯喵~"
```

## Residence 集成

检测到 Residence 已启用时，插件会注册名为 `torosamyelevator` 的 flag（每次重载都会重新注册）：

- 领地内未设置该 flag 时**默认允许**使用电梯。
- 需要关闭某个领地的电梯时，用 Residence 的 flag 设置指令把该领地的 `torosamyelevator` 设为 `false`（不同 Residence 版本的指令写法略有差异，管理员可用 `/resadmin setflag` 或 `/res pset` 一类指令完成）。
- 玩家不在任何领地内时，不进行 Residence 校验。

## 常见问题

**Q：站在方块上跳跃没有反应？**
依次检查：脚下是否真的是 `enable-item` 指定的方块；是否在飞行状态；世界是否在 `disable-worlds` 中；是否拥有 `torosamyElevator.use`；是否被 `/elevator toggle` 关闭；附近范围内是否存在距离合适的电梯方块。

**Q：为什么上方明明有电梯方块却传不过去？**
目标方块与当前位置的距离必须落在搜索区间内。太近（小于 `min-distance`）或太远（达到 `max-distance`）都不会触发。

**Q：潜行没有下降，跳跃却正常？**
下降由潜行状态切换触发，请确认触发时正站在电梯方块上（脚下方块为 `enable-item` 指定材质）；另外飞行状态下两种方式都不会触发。

**Q：`/elevator toggle` 之后重启服又变回原来的状态？**
正常关闭服务器时插件会保存 `config.yml`；若服是强制结束进程（崩溃、直接关闭控制台窗口）则不会保存，手动修改配置文件后请用 `/elevator reload` 生效。

**Q：安装了 Residence 后领地内不能坐电梯？**
说明该领地的 `torosamyelevator` flag 被设为 `false`，把它改回 `true` 或移除该 flag 即可恢复默认允许。

**Q：权限给了却没生效？**
确认权限节点大小写：插件使用的是 `torosamyElevator.*`（大写 E），与 `torosamybind.*`、`torosamypoints.*` 等小写风格不同。

## 构建

需要 JDK 25 与 Maven 3.9+。本插件继承父 POM `net.torosamy:torosamy-maven-parent`，通过 `<relativePath>../torosamy-maven-parent/pom.xml</relativePath>` 解析，因此本地要求 [torosamy-maven-parent](https://github.com/ToroSamy/torosamy-maven-parent) 与本仓库目录并列。

推荐用父 POM 仓库提供的脚本构建，行为与 CI 一致（自动使用 TorosamyCore 的最新发布版本）：

```powershell
.\..\torosamy-maven-parent\tools\build-local.ps1
```

也可以直接调用 Maven（此时使用父 POM 里声明的 Core、Residence 版本，需本地仓库可用）：

```bash
mvn -B -ntp package
```

产物为 `target/TorosamyElevator-<version>.jar`。版本号由 `${revision}` 决定：本地不传参数时使用父 POM 中的 `TorosamyElevator.version`，CI 发布时会传入真实版本号，因此本地无需手动改版本：

```bash
mvn -B -ntp -Drevision=1.2.3 package   # 产物为 TorosamyElevator-1.2.3.jar
```

`Residence` 以 `provided` 范围参与编译，不会被打进插件 jar，运行时由服务端提供。

## 发布流程

推送到 `main` 即由 GitHub Actions 自动发布，不需要手动改版本号、打 tag，也不需要 GitHub Packages 或任何 secret：

1. 检出本仓库、[TorosamyCore](https://github.com/ToroSamy/TorosamyCore) 与 [torosamy-maven-parent](https://github.com/ToroSamy/torosamy-maven-parent)，取 Core「已发布最高 tag」与父 POM 声明版本中较新的那个。
2. 用该版本号从源码构建并安装 `TorosamyCore`。
3. `.github/scripts/next-version.sh` 计算本次要发布的版本号。
4. `mvn -Drevision=<version> package` 构建本插件。
5. 创建 `v<version>` tag 与 GitHub Release，并附带 `TorosamyElevator-<version>.jar`。

上游发版即自动跟随：Core 发布新 tag 后，本插件下次构建会自动使用该版本，本仓库不需要改任何文件。

各插件依赖的版本、`plugin.yml` 公共文本、Maven 仓库配置都集中在 [torosamy-maven-parent 的 `pom.xml`](https://github.com/ToroSamy/torosamy-maven-parent/blob/main/pom.xml)，改那一处即可对整个生态生效。

版本号规则（与提交标题是否规范无关，不规范时按 patch 处理）：

| 情况 | 版本变化 |
| --- | --- |
| 仓库还没有 `v*` tag | `1.0.0` |
| 提交中出现 `BREAKING CHANGE` 或 `type!:` | major，如 `1.2.3` → `2.0.0` |
| 提交中出现 `feat:` | minor，如 `1.2.3` → `1.3.0` |
| 其余提交（`fix:`、`chore:`、无法识别的标题等） | patch，如 `1.2.3` → `1.2.4` |
| 提交标题为 `release: 2.5.0` | 强制使用 `2.5.0` |

一次 push 只发布**最终提交**的版本：即使本地连续提交了 2.1～2.5 再一起推送，也只会发布 `2.5.0`，不会补发中间版本。若算出的版本号已被占用，会自动递增 patch 后发布。

- 单个工作流配置：`.github/workflows/release.yml`
- 版本变更记录：[Releases](https://github.com/ToroSamy/TorosamyElevator/releases)（发行说明由 GitHub 按提交自动生成）

## 开源协议

本项目使用 [GPL-3.0](LICENSE) 协议开源。
