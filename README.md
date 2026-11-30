# leemacs —— 我的 Emacs 配置

一份**自包含、可移植**的 `.emacs.d`，目标 **Emacs 31.1**（30.x 亦可）。
第三方包都已随仓库携带（`site-lisp/extensions/`、`elpa/`），连同编译产物
（`eln-cache/`、`tree-sitter/*.so`）一起提交，clone 到同架构机器即可直接用。

---

## 一、安装

```bash
# 1. clone
git clone git@github.com:lepancpp/leemacs.git

# 2. 安装 Emacs 31.1（本机用 snap，apt 自带版本太老）
sudo snap install emacs --classic

# 3. 软链接（${DIR} 换成本仓库路径）
ln -sf ${DIR}/leemacs/emacs   ~/.emacs
ln -sf ${DIR}/leemacs/emacs.d ~/.emacs.d
```

## 二、系统依赖（C/C++ 必装）

```bash
sudo apt install -y g++ clangd clang-format cmake bear cscope fonts-wqy-microhei
```

- `clangd` —— LSP 服务器（补全/跳转/诊断），本机为 18 版。
- `clang-format` —— 格式化（Google 风格）。
- tree-sitter 语法（`c` / `cpp`）**已随仓库提交**；换到别的平台/架构时重建：
  `M-x treesit-install-language-grammar RET cpp RET`（需要 `g++`、`git`、`make`）。

## 三、这套配置做了哪些现代化（升级记录）

- **已移除**：`go-mode`、`neotree`（含其包与缓存）。
- **从 Emacs 29.3 → 30.2 → 31.1**：替换了 `eln-cache`（删除旧的 29.3 / 30.2 缓存、提交 31.1 原生编译缓存）。
- **yasnippet 升级到 0.14.3** + `yasnippet-snippets`（并修正了旧片段头部的指令拼写警告）。
  > 旧的 yasnippet 0.6.1 依赖 Emacs 30 已删除的 `assoc` 库，会导致启动崩溃。
  > 个人代码片段默认目录：`~/.emacs.d/snippets`。
- **C++ 编辑器全面更新**：`tree-sitter` + `eglot` + `clangd` + `company` + `clang-format`。
- **适配 Emacs 31**（启动零警告）：
  - 所有从源码加载的 `.el` 都补了 `lexical-binding` 标记。绝大多数转为 `t`；
    `xcscope.el` 和 `color-theme.el` 显式写 `nil`（它们依赖动态绑定，文件头有注释说明原因）。
  - 替换 Emacs 31 已删除的函数/变量：`insert-string`、`toggle-read-only`、
    `default-major-mode`、`find-file-not-found-hooks`、`process-kill-without-query`
    （**这个曾导致每次 cscope 搜索直接报错**）、`user-variable-p`、`make-variable-frame-local`。
  - `cl` → `cl-lib`（启动不再打印 `Package cl is deprecated`）。
- **修好几处一直没生效的配置**：`.proto` 文件现在真的进 `protobuf-mode`；
  autopair / whitespace / Python 缩进等定制补齐了 `c++-ts-mode`、`c-ts-base-mode`、`python-ts-mode` 等 tree-sitter 模式钩子。
- **新增 `C-c q`**：在旁边的窗口里跑 Claude Code CLI（见第七节）。

## 四、C++ 使用提醒 ⭐

1. **每个项目根目录需要 `compile_commands.json`**，clangd 才能正确解析头文件/编译参数：
   ```bash
   cmake -DCMAKE_EXPORT_COMPILE_COMMANDS=1 -S . -B build
   ln -sf build/compile_commands.json .
   ```
   （或用 `bear -- make` 生成，需另装 `bear`。）
2. 打开 `.c/.cc/.cpp/.cxx/.h/.hpp/.hh` 会自动进入 `c++-ts-mode` 并启动 clangd。
   `.h` 一律按 **C++** 处理。
3. clangd 启动参数（见 `site-lisp/cc/pemacs-cc-edit.el`）：
   `--background-index --clang-tidy --header-insertion=never`
   `--completion-style=detailed --query-driver=…`
   （`--query-driver` 让 clangd 找得到 gcc 的 libstdc++ 系统头文件。）
4. 若 grammar 缺失，会自动回退到经典 `cc-mode` + `google-c-style`。

## 五、快捷键速查

### C/C++（在 c/c++ 缓冲区内）
| 按键 | 功能 |
|------|------|
| `C-c i` | clang-format 格式化**选区** |
| `C-c u` | clang-format 格式化**整个缓冲区** |
| `C-c o` | 头文件 ↔ 源文件切换（`ff-find-other-file`） |
| `C-c r` | 重命名符号（`eglot-rename`） |
| `C-c a` | 代码动作 / 快速修复（`eglot-code-actions`） |
| `M-.` / `M-,` | 跳到定义 / 跳回（eglot + xref） |
| `M-?` | 查找引用 |

> 函数签名/文档会通过 eldoc 自动显示在回显区；诊断由 flymake 给出
> （`M-x flymake-goto-next-error` 跳到下一个错误）。

### 通用
| 按键 | 功能 |
|------|------|
| `C-x C-b` | ibuffer（缓冲区列表） |
| `C-c y` / `C-c c` | 复制当前行 |
| `C-c l` | 选中整行 |
| `C-c w` / `C-c t` | whitespace 显示 / 切换选项 |
| `M-↑` / `M-↓` | 上/下移动当前行 |
| `RET` | 换行并自动缩进 |
| `M-x magit-status` | Git 操作（magit） |
| `C-c q` | 在旁边窗口打开/跳到 **Claude Code CLI**（`C-u C-c q` 可带参数重启，如 `--continue`） |
| `C-c Q` | 隐藏 / 重新显示 Claude 窗口 |

## 六、目录结构

```
emacs                       顶层 init（软链到 ~/.emacs）
emacs.d/
├── site-lisp/              主配置 pemacs-*.el
│   ├── pemacs-init.el      入口：先 bootstrap package.el，再按模块加载
│   ├── pemacs-completing.el  yasnippet / company / autopair / 模板
│   ├── pemacs-claude.el    C-c q：在 Emacs 窗口里跑 Claude Code CLI
│   ├── cc/pemacs-cc-edit.el  ★ C/C++ 编辑器（tree-sitter+eglot+clangd）
│   └── extensions/         vendored 第三方包
├── elpa/                   ELPA 包（magit、company、yasnippet 0.14.3 等）
├── eln-cache/              31.1 原生编译缓存（已提交）
├── tree-sitter/            C/C++ 语法 .so（已提交，linux x86-64）
└── snippets/               个人代码片段
```

## 七、在 Emacs 里跑 Claude Code CLI ⭐

`site-lisp/pemacs-claude.el`：一个窗口编辑文件，旁边的窗口跑 `claude`。

| 按键 | 功能 |
|------|------|
| `C-c q` | 在当前窗口**右侧**分出一个窗口启动 `claude`（工作目录 = 当前项目根目录，找不到项目则用当前文件所在目录）；已在运行则直接跳过去 |
| `C-u C-c q` | 询问附加参数（如 `--continue`、`--resume`）并重开一个会话 |
| `C-c Q` | 隐藏 / 重新显示 Claude 窗口 |

在 Claude 窗口里（默认用 Emacs 自带的 `term`，等价于 `ansi-term`）：

- 打字、`RET`、`C-c`（打断）、`Esc`、方向键、Meta 组合键都直接发给 claude；
- `C-x` 是转义前缀：`C-x o` 回到文件窗口，`C-x b`/`C-x 1` 等照常，`C-x C-x` 发送一个真正的 `C-x`，
  `C-x M-x` 执行 Emacs 命令，`C-x C-j` 切到 line mode（可用 Emacs 方式复制输出），`C-x C-k` 切回；
- 终端里自动关掉 autopair / yasnippet / 行号，避免它们抢按键。

可选升级：`M-x package-install RET eat RET`（GNU ELPA，纯 Elisp）装好后 `C-c q` 会自动改用 `eat`，
对 TUI 的渲染和按键支持更好（eat 里发 `C-c` 用 `C-c C-c`）；装了 `vterm` 也会自动使用。
可通过 `M-x customize-group RET pemacs-claude` 调整程序路径、默认参数、窗口位置/大小、后端。

## 八、故障排查

| 现象 | 处理 |
|------|------|
| C++ 报 `'xxx' file not found` / `std` 未定义 | 检查项目是否有 `compile_commands.json`；clangd 参数里的 `--query-driver` 是否匹配你的编译器路径 |
| 补全/跳转无效 | `which clangd` 确认已安装；`M-x eglot` 手动连接看报错 |
| `clang-format` 不生效 | 确认 `clang-format` 在 PATH；风格变量是 `clang-format-style`（buffer-local，已用 `setq-default` 设为 google） |
| 换机器后语法高亮异常 | `M-x treesit-install-language-grammar` 重建 c/cpp 语法 |
| 启动报错 | `emacs --batch -l ~/.emacs` 看具体报错信息 |
| `C-c q` 提示找不到 `claude` | CLI 装在 `~/.local/bin/claude` 时会自动找到；其它位置请 `(setq pemacs-claude-program "/path/to/claude")` |
