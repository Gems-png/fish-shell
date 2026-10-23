1. 启动带新功能的 fish

新命令在源码的 share/functions/ 里，需要运行刚构建的 fish（系统里的 /usr/bin/fish 3.7 没有这些文件）：

cd /home/hgj/fish-shell
cargo build
target/debug/fish

想长期使用可以 make install（或把 target/debug 加到 PATH 后直接运行 fish）。

2. 配置 API key（只需一次）

等拿到智谱 key 后：

fish
set -Ux GLM_API_KEY '你的key'

可选配置：

fish
set -Ux GLM_MODEL glm-4-flash          # 默认就是 glm-4-flash
set -Ux GLM_TIMEOUT 60                 # 超时秒数
set -Ux fish_explain_lang 简体中文      # 回答语言，默认简体中文
# 一般不用改，除非用代理/自建兼容端点：
# set -Ux GLM_API_BASE 'https://open.bigmodel.cn/api/paas/v4/chat/completions'

3. explain：解释命令

fish
explain 'tar -xzf archive.tgz'
explain ls -la
explain 'docker run --rm -it -v $PWD:/app image'

注意：选项必须放在被解释命令的前面（这样 ls -la、grep -s foo 里的 -s/-la 才不会被当成 explain 的选项）：

fish
explain --save ~/notes/ls.md ls -la   # 指定报告路径
explain --no-save ls -la              # 不写报告
explain --command 'find . -name "*.log" | xargs rm'

不带参数时，会解释上一条已执行的历史命令：

fish
make
explain

4. check：诊断上一条命令

失败后立刻运行，因为中间任何命令都会覆盖 $status：

fish
make
check

git push origin main
check

非交互/脚本里显式指定：

fish
check --command 'git push origin main' --status 128
check --save /tmp/check.md --command make --status 2

check 会读取命令文本、$status、$pipestatus、信号和运行时长，给出可能原因、排查步骤和修复命令。它无法拿到该命令当时的终端输出，所以模型需要输出时会让你运行诊断命令。

5. 在输入过程中解释（快捷键）

fish
bind \cy 'explain --buffer'

然后输入例如 rsync -av src/ dst/（不要按回车），按 Ctrl-Y，就会解释当前正在输入的内容。

6. Markdown 报告

每次成功回答都会自动保存一份报告：

~/.cache/fish/explain/20261022-201917-explain-_ls_-la_.md

终端会在 stderr 打印 Saved to <路径>。报告包含命令、完整系统/用户提示词和模型回答，可以直接贴给更强的模型继续分析。它不包含 API key。

- --save PATH：写到指定文件
- --no-save：不写
- 私密模式（fish --private）下不会自动保存

7. 常见错误

┌──────────────────────────────────────┬───────────────────────────────────────────────────┐
│                 提示                 │                       处理                        │
├──────────────────────────────────────┼───────────────────────────────────────────────────┤
│ GLM_API_KEY is not set...            │ 执行 set -Ux GLM_API_KEY ...                      │
├──────────────────────────────────────┼───────────────────────────────────────────────────┤
│ GLM-4-Flash needs Python 3...        │ 安装 Python 3，或设置 GLM_CLIENT 指向自定义客户端 │
├──────────────────────────────────────┼───────────────────────────────────────────────────┤
│ HTTP 401/403                         │ key 错误或未开通模型                              │
├──────────────────────────────────────┼───────────────────────────────────────────────────┤
│ HTTP 429                             │ 请求过频/额度用尽                                 │
├──────────────────────────────────────┼───────────────────────────────────────────────────┤
│ network error                        │ 检查网络或代理                                    │
├──────────────────────────────────────┼───────────────────────────────────────────────────┤
│ check: no previous command available │ 改用 check --command CMD                          │
└──────────────────────────────────────┴───────────────────────────────────────────────────┘

退出码：0 成功；1 用法/无命令；2 配置错误；3 网络/HTTP 错误；4 响应格式错误；130 被 Ctrl-C 中断。

8. 没有 key 时先试用

用测试桩离线体验完整流程：

fish
source tests/test_functions/fish_test_glm_client.fish
set -x GLM_CLIENT fish_test_glm_client
explain 'ls -la'
check --command make --status 2

会返回 MOCK ANSWER，并在 $TMPDIR 生成报告，不会访问网络。


已改好。原因是：你的环境里没有设置 fish_color_autosuggestion，而 fish 对未设置的颜色角色会回退到 Normal，所以补全建议和已输入的文本完全同色。文档里其实写的是 "muted gray"，但代码并没有提供这个默认值。

===================================
10.23
===================================

改动

src/highlight/highlight.rs:171 — 当 fish_color_autosuggestion 未设置时，自动补全建议改用 brblack（ANSI 亮黑，即 VS Code 那种暗灰幽灵文本）：

if role == HighlightRole::Autosuggestion {
    // Show un-accepted suggestions like an editor's ghost text: dim gray,
    // rather than inheriting the normal face and looking like typed text.
    // fish_color_autosuggestion still takes precedence.
    let mut face = TextFace::terminal_default();
    face.fg = Color::Named { idx: 8 }; // brblack
    return face;
}

同时加了单元测试 test_resolve_autosuggestion_defalack；设置了 fish_color_autosuggestion时用户的值优先。

已验证：
- cargo test --lib highlight:: — 9 个测试全部通过
- cargo fmt -- --check、cargo clippy --lib — 无问
- 已重新 cargo build，target/debug/fish 已包含改动

生效方式

- 重新启动 fish（或重新运行 target/debug/fish）即
- 当前已打开的 shell 里想立刻看到效果，可以先执行 set -g fish_color_autosuggestion brblack。
- 觉得颜色太深/太浅可以自己调，写进 ~/.config/fish/config.fish 持久化：

fish
set -g fish_color_autosuggestion brblack    # 默认暗灰（当前效果）
set -g fish_color_autosuggestion 777777     # 更
set -g fish_color_autosuggestion 666666     # 更深
set -g fish_color_autosuggestion --dim      # 用终端 dim 属性变淡

另外注意：测试驱动用 TERM=dumb，不会渲染幽灵文本，所以这个颜色改动无法通过 littlecheck/pexpect 做端到端断言，回归保障靠上面的单元测试。

改动还没提交，如果你需要我提交可以说一声。
