# 移除 zellij 模块 实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 从本仓库彻底移除 zellij 模块，使其不再被安装、测试、或出现在文档中。

**Architecture:** 纯删除性质的改动，不引入新代码。`lib/modules.sh` 是模块清单的唯一真源，删除该处的条目后 `install.sh`、`uninstall.sh` 与 `--list` 三处自动跟随，无需改动。其余改动是从测试断言、两份 guide、两份 README 与两处附属文件中清除引用。

**Tech Stack:** Bash 5、shellcheck、shfmt、GitHub Actions 集成测试（macOS runner + Ubuntu/Fedora 容器）。

## Global Constraints

- 所有 shell 代码须通过 `shellcheck` 与 `shfmt -w`（项目 PostToolUse hook 自动格式化）。
- 严格遵守 `.claude/rules/shell-style.md`：`printf` 而非 `echo`、`[[ ]]` 而非 `[ ]`、`command -v` 而非 `which`、`>/dev/null 2>&1` 而非 `&>/dev/null`。
- **`tests/test_install.sh` 不得在本机运行**——它会真实修改当前环境（CLAUDE.md 明确禁止）。验证只能依赖静态检查与本计划的 grep 断言。
- 模块接口契约要求每个 `modules/*.sh` 都声明 `MODULE_NAME` / `MODULE_DESC` / `MODULE_PLATFORM` / `install()` / `uninstall()`。本次是删除模块，不新增模块，故该契约仅用于确认删除后仓库中不存在残缺模块。
- 代码、注释、文档一律英文；`docs/guide.zh-CN.md` 与 `README.zh-CN.md` 是既有中文文件，其内部改动保持中文。
- 本计划所有行号基于 commit `3fe9686`。若你的工作区 HEAD 不同，先比对 `git show HEAD:<file> | grep -n zellij` 的行号再执行。
- 每个 Task 结束时提交一次。提交信息末尾附：

```
Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
```

---

### Task 1: 删除模块本体与两端附属文件

**Files:**
- Delete: `modules/zellij.sh`
- Delete: `docs/modules/zellij.md`
- Delete: `.claude/rules/module-zellij.md`

**Interfaces:**
- Consumes: 无。
- Produces: 仓库中不再存在 `MODULE_NAME="zellij"` 的模块文件；`.claude/rules/` 下不再有指向 `modules/zellij.sh` 的路径域规则。

- [ ] **Step 1: 用 git rm 删除三个文件**

```bash
git rm modules/zellij.sh docs/modules/zellij.md .claude/rules/module-zellij.md
```

预期输出：三行 `rm 'path'`。

- [ ] **Step 2: 确认文件已不存在且无残留引用**

```bash
for f in modules/zellij.sh docs/modules/zellij.md .claude/rules/module-zellij.md; do
  [[ -e "$f" ]] && echo "STILL EXISTS: $f" || echo "gone: $f"
done
```

预期输出：

```
gone: modules/zellij.sh
gone: docs/modules/zellij.md
gone: .claude/rules/module-zellij.md
```

- [ ] **Step 3: 确认没有其他模块声明依赖 zellij**

```bash
grep -rn 'MODULE_DEPS' modules/*.sh | grep -i zellij || echo '(no module depends on zellij)'
```

预期输出：`(no module depends on zellij)`

- [ ] **Step 4: 提交**

```bash
git add -A modules docs/modules .claude/rules
git commit -m "$(cat <<'EOF'
refactor(modules): remove zellij module

Rex (libghostty-based) ships a built-in multiplexer, so zellij is no
longer installed or used.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
EOF
)"
```

---

### Task 2: 从模块注册表移除 zellij

**Files:**
- Modify: `lib/modules.sh:26`

**Interfaces:**
- Consumes: 无。
- Produces: `DOTFILES_MODULES` 数组不再包含 `zellij`。`install.sh`、`uninstall.sh`、`--list`、`--only`、`--skip` 全部读取该数组，因此自动跟随。

- [ ] **Step 1: 确认当前行内容**

```bash
sed -n '24,28p' lib/modules.sh
```

预期输出（`zellij` 单独一行，位于 `nvim` 与 `zsh-config` 之间）：

```
  ghostty # after font/sheldon/zoxide/starship: config assumes these are installed
  nvim    # after rust (cargo), golang, git (lazygit), cli-tools (rg, fd)
  zellij
  zsh-config # last: aliases depend on cli-tools (eza, bat), EDITOR depends on nvim
```

- [ ] **Step 2: 删除 `zellij` 那一行**

修改后该区域应为：

```bash
  ghostty # after font/sheldon/zoxide/starship: config assumes these are installed
  nvim    # after rust (cargo), golang, git (lazygit), cli-tools (rg, fd)
  zsh-config # last: aliases depend on cli-tools (eza, bat), EDITOR depends on nvim
```

- [ ] **Step 3: 确认 zellij 已从清单消失**

```bash
grep -n zellij lib/modules.sh || echo '(zellij removed from module list)'
```

预期输出：`(zellij removed from module list)`

- [ ] **Step 4: 用 --list 确认运行时行为（只读命令，不修改环境）**

```bash
./install.sh --list
```

预期输出：模块表中不再出现 `zellij` 行；命令以退出码 0 结束。可用如下断言自动化：

```bash
./install.sh --list | grep -q zellij && echo 'FAIL: zellij still listed' || echo 'PASS: zellij not listed'
```

预期输出：`PASS: zellij not listed`

- [ ] **Step 5: 确认 --only 对已删除模块名报错并中止**

```bash
./install.sh --only git,zellij 2>&1 | head -3; echo "exit=${PIPESTATUS[0]}"
```

预期输出（错误在参数解析阶段抛出，**不会**开始安装任何模块）：

```
error: unknown module: zellij
Run with --list to see available modules.
exit=1
```

- [ ] **Step 6: 提交**

```bash
git add lib/modules.sh
git commit -m "$(cat <<'EOF'
refactor(modules): drop zellij from the module registry

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
EOF
)"
```

---

### Task 3: 移除集成测试中的 zellij 断言

**Files:**
- Modify: `tests/test_install.sh:120`
- Modify: `tests/test_install.sh:217-219`
- Modify: `tests/test_install.sh:280-281`

**Interfaces:**
- Consumes: 无。
- Produces: `tests/test_install.sh` 中不再引用 zellij。CI 三个环境的 install/verify/uninstall 三阶段均不再期待该二进制或配置目录。

- [ ] **Step 1: 确认三处断言的当前内容**

```bash
git show HEAD:tests/test_install.sh | grep -n zellij
```

预期输出：

```
120:assert_command zellij
217:# zellij
218:assert_file_exists "${HOME}/.config/zellij/config.kdl"
219:assert_file_contains "${HOME}/.config/zellij/config.kdl" "catppuccin-mocha"
280:# zellij cleanup
281:assert_dir_missing "${HOME}/.config/zellij"
```

- [ ] **Step 2: 删除第 120 行的二进制断言**

将：

```bash
assert_command zsh
assert_command nvim
assert_command zellij
assert_command fzf
```

改为：

```bash
assert_command zsh
assert_command nvim
assert_command fzf
```

- [ ] **Step 3: 删除第 217-219 行的配置断言**

将：

```bash
# zellij
assert_file_exists "${HOME}/.config/zellij/config.kdl"
assert_file_contains "${HOME}/.config/zellij/config.kdl" "catppuccin-mocha"

# Module status file
```

改为：

```bash
# Module status file
```

- [ ] **Step 4: 删除第 280-281 行的清理断言**

将：

```bash
# zellij cleanup
assert_dir_missing "${HOME}/.config/zellij"

# Managed blocks removed from ~/.zshrc
```

改为：

```bash
# Managed blocks removed from ~/.zshrc
```

- [ ] **Step 5: 静态验证（不运行测试脚本）**

```bash
grep -n zellij tests/test_install.sh || echo '(no zellij references left)'
```

预期输出：`(no zellij references left)`

- [ ] **Step 6: shellcheck 验证语法**

```bash
shellcheck tests/test_install.sh
```

预期输出：无输出（退出码 0）。

- [ ] **Step 7: 提交**

```bash
git add tests/test_install.sh
git commit -m "$(cat <<'EOF'
test: drop zellij assertions from the integration test

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
EOF
)"
```

---

### Task 4: 删除 docs/guide.md 的 Zellij 章节与相关引用

**Files:**
- Modify: `docs/guide.md:880-990`（整章）
- Modify: `docs/guide.md:1183`
- Modify: `docs/guide.md:1214`
- Modify: `docs/guide.md:1236`
- Modify: `docs/guide.md:1302-1303`

**Interfaces:**
- Consumes: 无。
- Produces: `docs/guide.md` 中 `### Zellij` 章节被一个说明段替代；文件不再引用 zellij。

- [ ] **Step 1: 确认章节边界**

```bash
grep -n '^### Zellij$\|^### Neovim$' docs/guide.md
```

预期输出：

```
880:### Zellij
990:### Neovim
```

- [ ] **Step 2: 删除整章并插入替代说明**

```bash
python3 -I - <<'PY'
path = 'docs/guide.md'
lines = open(path, encoding='utf-8').read().split('\n')
start = next(i for i, l in enumerate(lines) if l == '### Zellij')
end = next(i for i, l in enumerate(lines) if i > start and l == '### Neovim')
replacement = [
    '### Terminal multiplexing',
    '',
    "**Terminal multiplexing** is provided by Rex's built-in multiplexer. Rex is not",
    'managed by this repo — see its official documentation for sessions, windows and',
    'panes.',
    '',
    '---',
    '',
]
lines[start:end] = replacement
open(path, 'w', encoding='utf-8').write('\n'.join(lines))
print('replaced', end - start, 'lines with', len(replacement))
PY
```

预期输出：`replaced 110 lines with 8`（行数可能因 HEAD 略有差异，关键是替换成功）。

- [ ] **Step 3: 删除配置文件总表中的 zellij 行（原 1183 行）**

将：

```markdown
| `~/.config/zellij/config.kdl` | zellij | Zellij configuration |
```

整行删除。

- [ ] **Step 4: 删除 uninstall 清理表中的 zellij 行（原 1214 行）**

将：

```markdown
| `~/.config/zellij/` | zellij | Zellij config directory |
```

整行删除。

- [ ] **Step 5: 修正 --only 示例（原 1236 行）**

将：

```bash
./install.sh --only git,nvim,zellij
```

改为：

```bash
./install.sh --only git,nvim
```

- [ ] **Step 6: 删除编号列表中的 zellij 并重排编号（原 1302-1303 行）**

将：

```markdown
16. nvim
17. zellij
18. zsh-config
```

改为：

```markdown
16. nvim
17. zsh-config
```

- [ ] **Step 7: 验证全文已无 zellij 引用**

```bash
grep -n zellij docs/guide.md || echo '(guide.md clean)'
```

预期输出：`(guide.md clean)`

- [ ] **Step 8: 验证章节结构未损坏**

```bash
grep -n '^### ' docs/guide.md
```

预期输出：标题列表中 `### Zellij` 已被 `### Terminal multiplexing` 取代，且 `### Neovim` 紧随其后，中间无重复的分隔线或空标题。

- [ ] **Step 9: 提交**

```bash
git add docs/guide.md
git commit -m "$(cat <<'EOF'
docs(guide): remove the Zellij chapter, point to Rex's multiplexer

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
EOF
)"
```

---

### Task 5: 删除 docs/guide.zh-CN.md 的 Zellij 章节与相关引用

**Files:**
- Modify: `docs/guide.zh-CN.md:835-1011`（整章）
- Modify: `docs/guide.zh-CN.md:1169`
- Modify: `docs/guide.zh-CN.md:1244`
- Modify: `docs/guide.zh-CN.md:1259`

**Interfaces:**
- Consumes: 无。
- Produces: `docs/guide.zh-CN.md` 与英文版结构一致，不再引用 zellij。

- [ ] **Step 1: 确认章节边界**

```bash
grep -n '^### Zellij\|^### Neovim' docs/guide.zh-CN.md
```

预期输出：

```
835:### Zellij （终端复用器）
1011:### Neovim （编辑器）
```

- [ ] **Step 2: 删除整章并插入中文替代说明**

```bash
python3 -I - <<'PY'
path = 'docs/guide.zh-CN.md'
lines = open(path, encoding='utf-8').read().split('\n')
start = next(i for i, l in enumerate(lines) if l.startswith('### Zellij'))
end = next(i for i, l in enumerate(lines) if i > start and l.startswith('### Neovim'))
replacement = [
    '### 终端复用',
    '',
    '**终端复用**由 Rex 内置的 multiplexer 承担。Rex 不由本 repo 管理，session、window 与 pane 的用法见其官方文档。',
    '',
    '---',
    '',
]
lines[start:end] = replacement
open(path, 'w', encoding='utf-8').write('\n'.join(lines))
print('replaced', end - start, 'lines with', len(replacement))
PY
```

预期输出：`replaced 176 lines with 8`。

- [ ] **Step 3: 删除配置文件总表中的 zellij 行（原 1169 行）**

将：

```markdown
| `~/.config/zellij/config.kdl` | zellij | Zellij 配置 |
```

整行删除。

- [ ] **Step 4: 修正 --only 示例（原 1244 行）**

将：

```bash
./uninstall.sh --only nvim,zellij
```

改为：

```bash
./uninstall.sh --only nvim
```

- [ ] **Step 5: 修正模块顺序串（原 1259 行）**

将：

```
starship → ghostty → nvim → zellij → zsh-config
```

改为：

```
starship → ghostty → nvim → zsh-config
```

- [ ] **Step 6: 验证全文已无 zellij 引用**

```bash
grep -n zellij docs/guide.zh-CN.md || echo '(guide.zh-CN.md clean)'
```

预期输出：`(guide.zh-CN.md clean)`

- [ ] **Step 7: 验证中英文两版的章节数一致**

```bash
printf 'EN: '; grep -c '^### ' docs/guide.md
printf 'ZH: '; grep -c '^### ' docs/guide.zh-CN.md
```

预期输出：两个数字相等。

- [ ] **Step 8: 提交**

```bash
git add docs/guide.zh-CN.md
git commit -m "$(cat <<'EOF'
docs(guide): 移除 Zellij 章节，改为指向 Rex 的 multiplexer

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
EOF
)"
```

---

### Task 6: 清理两份 README 中的 zellij 引用

**Files:**
- Modify: `README.md:76`
- Modify: `README.md:90`
- Modify: `README.md:95`
- Modify: `README.md:144`
- Modify: `README.md:209`
- Modify: `README.zh-CN.md:73`
- Modify: `README.zh-CN.md:83`
- Modify: `README.zh-CN.md:86`
- Modify: `README.zh-CN.md:130`
- Modify: `README.zh-CN.md:188`

**Interfaces:**
- Consumes: 无。
- Produces: 两份 README 的模块表、分层说明、示例命令与配置文件清单均与实际模块集合一致。

- [ ] **Step 1: 删除 README.md 模块表中的 zellij 行（第 76 行）**

将：

```markdown
| `zellij` | all | rust | Zellij terminal multiplexer (catppuccin) |
```

整行删除。

- [ ] **Step 2: 修正 README.md 第 90 行的分层叙述**

将：

```markdown
   installed tooling: `cli-tools`, `sheldon`, `atuin`, `starship`, `zellij`, the
```

改为：

```markdown
   installed tooling: `cli-tools`, `sheldon`, `atuin`, `starship`, the
```

- [ ] **Step 3: 修正 README.md 第 95 行的分层叙述**

将：

```markdown
   golang, git, cli-tools, python, and nodejs), `zellij`.
```

改为：

```markdown
   golang, git, cli-tools, python, and nodejs).
```

- [ ] **Step 4: 修正 README.md 第 144 行的示例**

将：

```bash
./uninstall.sh --only zellij,nvim
```

改为：

```bash
./uninstall.sh --only nvim,git
```

（换成两个仍然存在的模块，保持示例可用。）

- [ ] **Step 5: 修正 README.md 第 209 行的配置文件列举**

将：

```markdown
- Config files (starship, bat, fzf, lazygit, ghostty, zellij, git, SSH defaults, …)
```

改为：

```markdown
- Config files (starship, bat, fzf, lazygit, ghostty, git, SSH defaults, …)
```

- [ ] **Step 6: 删除 README.zh-CN.md 模块表中的 zellij 行（第 73 行）**

将：

```markdown
| `zellij` | all | rust | Zellij 终端复用器（catppuccin） |
```

整行删除。

- [ ] **Step 7: 修正 README.zh-CN.md 第 83 行的分层叙述**

将：

```markdown
`rust` 是大多数工具的基石:`cli-tools`、`sheldon`、`atuin`、`starship`、`zellij`、`nodejs` 里用的 `fnm`
```

改为：

```markdown
`rust` 是大多数工具的基石:`cli-tools`、`sheldon`、`atuin`、`starship`、`nodejs` 里用的 `fnm`
```

- [ ] **Step 8: 修正 README.zh-CN.md 第 86 行的分层叙述**

将：

```markdown
5. **编辑器 / 终端** —— `ghostty`、`nvim`（最重——依赖 rust、golang、git、cli-tools、python、nodejs）、`zellij`。
```

改为：

```markdown
5. **编辑器 / 终端** —— `ghostty`、`nvim`（最重——依赖 rust、golang、git、cli-tools、python、nodejs）。
```

- [ ] **Step 9: 修正 README.zh-CN.md 第 130 行的示例**

将：

```bash
./uninstall.sh --only zellij,nvim
```

改为：

```bash
./uninstall.sh --only nvim,git
```

- [ ] **Step 10: 修正 README.zh-CN.md 第 188 行的配置文件列举**

将：

```markdown
- 配置文件（starship、bat、fzf、lazygit、ghostty、zellij、git、SSH 默认项……）会被覆盖
```

改为：

```markdown
- 配置文件（starship、bat、fzf、lazygit、ghostty、git、SSH 默认项……）会被覆盖
```

- [ ] **Step 11: 验证两份 README 已清理干净**

```bash
grep -n zellij README.md README.zh-CN.md || echo '(READMEs clean)'
```

预期输出：`(READMEs clean)`

- [ ] **Step 12: 提交**

```bash
git add README.md README.zh-CN.md
git commit -m "$(cat <<'EOF'
docs: drop zellij from the READMEs

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
EOF
)"
```

---

### Task 7: 修正 bootstrap 注释与风格指南示例

**Files:**
- Modify: `bootstrap-linux.sh:102`
- Modify: `.claude/rules/shell-style.md:51`

**Interfaces:**
- Consumes: 无。
- Produces: 仓库中不再有以 zellij 为例的说明文字；风格指南的示意数组与实际模块清单一致。

- [ ] **Step 1: 确认 bootstrap-linux.sh 的注释内容**

```bash
sed -n '101,106p' bootstrap-linux.sh
```

预期输出中第 102 行为：

```bash
  # Crates like zellij vendor OpenSSL (openssl-sys with features = ["vendored"])
```

- [ ] **Step 2: 改写该注释，不指名具体模块**

将：

```bash
  # Crates like zellij vendor OpenSSL (openssl-sys with features = ["vendored"])
```

改为：

```bash
  # Some cargo-built crates vendor OpenSSL (openssl-sys with features = ["vendored"])
```

**不要**改动 `perl-core` 等包列表——cargo 生态中 vendor OpenSSL 的 crate 不止一个，删包可能破坏 Fedora 上的其他构建。

- [ ] **Step 3: 确认风格指南的示意数组**

```bash
sed -n '49,53p' .claude/rules/shell-style.md
```

预期输出中第 51 行为：

```bash
readonly _MODULES=(ghostty git rust nvim zellij zsh)
```

- [ ] **Step 4: 从示意数组中移除 zellij**

将：

```bash
readonly _MODULES=(ghostty git rust nvim zellij zsh)
```

改为：

```bash
readonly _MODULES=(ghostty git rust nvim zsh)
```

- [ ] **Step 5: 验证两处均已修正**

```bash
grep -n zellij bootstrap-linux.sh .claude/rules/shell-style.md || echo '(both clean)'
```

预期输出：`(both clean)`

- [ ] **Step 6: shellcheck 验证 bootstrap-linux.sh**

```bash
shellcheck bootstrap-linux.sh
```

预期输出：无输出（退出码 0）。改的是注释，理论上不受影响，但需确认没有破坏行内引用。

- [ ] **Step 7: 提交**

```bash
git add bootstrap-linux.sh .claude/rules/shell-style.md
git commit -m "$(cat <<'EOF'
chore: remove zellij from bootstrap comment and style-guide example

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
EOF
)"
```

---

### Task 8: 全仓库终检与文档整理

**Files:**
- Verify: 全仓库

**Interfaces:**
- Consumes: Task 1–7 的全部产出。
- Produces: 一份可通过的静态检查结果。

- [ ] **Step 1: 确认全仓库已无 zellij 引用**

```bash
grep -rn -i zellij --exclude-dir=.git --exclude-dir=changes . || echo '(repository clean)'
```

预期输出：`(repository clean)`

若仍有输出，逐条判断：任何出现在 `modules/`、`lib/`、`tests/`、`docs/guide*`、`README*`、`bootstrap*`、`.claude/rules/shell-style.md` 中的引用都是遗漏，必须清除。

- [ ] **Step 2: 确认模块清单与实际模块文件一致**

```bash
( source lib/modules.sh; printf 'declared: %s\n' "${#DOTFILES_MODULES[@]}" )
printf 'files: %s\n' "$(ls modules/*.sh | wc -l | tr -d ' ')"
```

预期输出：两个数字相等（当前均为 `18`，删除后均为 `17`）。

**注意**：不要用 `grep -c '^  [a-z]' lib/modules.sh` 计数——该文件里还有别的两空格缩进数组，那样会得到 41 之类的错误数字。

- [ ] **Step 3: 确认 --list 与清单一致**

```bash
./install.sh --list | grep -q zellij && echo 'FAIL: zellij still listed' || echo 'PASS: zellij not listed'
```

预期输出：`PASS: zellij not listed`

- [ ] **Step 4: 对全部 shell 脚本跑 shellcheck**

```bash
shellcheck lib/*.sh modules/*.sh install.sh uninstall.sh bootstrap-linux.sh tests/test_install.sh
```

预期输出：无输出（退出码 0）。

- [ ] **Step 5: 确认 shfmt 无待格式化改动**

```bash
shfmt -d lib modules tests install.sh uninstall.sh bootstrap-linux.sh
```

预期输出：无输出。若有输出，运行 `shfmt -w` 后重新提交。

- [ ] **Step 6: 提交 change 目录下的设计文档与计划**

```bash
git add docs/changes/2026-12-16-remove-zellij/design.md \
  docs/changes/2026-12-16-remove-zellij/tasks.md
git commit -m "$(cat <<'EOF'
docs: add design and plan for the zellij removal

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
EOF
)"
```

---

## 完成标准

全部 Task 的 checkbox 勾选后，应满足：

1. `grep -rn -i zellij` 在仓库中（排除 `docs/changes/`）无任何输出。
2. `./install.sh --list` 列出 17 个模块（原 18 个减 1），且不含 zellij。
3. `./install.sh --only git,zellij` 在参数解析阶段即报未知模块错误，不执行任何安装。
4. `shellcheck` 与 `shfmt -d` 对全部 shell 脚本无输出。
5. CI 三个环境的集成测试通过。
6. `docs/changes/2026-12-16-remove-zellij/` 下有 `design.md` 与 `tasks.md` 两份文件。
