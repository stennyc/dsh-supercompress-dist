# Changelog

## 0.2.47 — 2026-12-04 (复盘 round-8：40% 预摘要 marker 越过失败 ingest；纯 JS)

Owner 2026-12-04 （「继续」）。40% 预摘要的 pending 队列游标（marker）只按「LLM 判已摘要」前进，**不检查台账行是否真的写入**：LLM 判已摘要但 ingest 失败（瞬时守护进程错误）或无 handle 的条目会被永久跳过——该段离开队列时**连 P1 底都没有**（静默丢失，内容哈希去重也救不了：没有行可去重）。现 marker 只在 ingest 成功（ingestOk）且非 floor 的连续前缀上前进（floor 照旧留队列重试）。回归：predigest.test.js 的 0.2.47 用例（0.2.46 树上失败，此处通过）。纯 shell（二进制组 = 0.2.46）。Inherits 0.2.46: the host backfill revival + 0.2.45: the R3 P0 pending escape target fix + 0.2.44: the conservative degraded-covers floors + 0.2.43: the t90 BUNDLE GAP + the empty-cycle stage skip + 0.2.42: the text-leg ambiguity parity + the route-d gate + the drill digest_ref field + 0.2.41: the recall key alignment + the stage reuse gate + the live digest_ref + 0.2.40: the closed build.

## 0.2.46 — 2026-12-04 (复盘 round-7：宿主回补在手机上永久死掉 ×2；纯 JS)

Owner 2026-12-04 （「继续」）。2 个发现，都是「特性静默失效」级：
1. **波浪号 dshRoot（手机活体）**：row-config 的 dshRoot 默认值是字面字符串 ~/.dsh（zod 默认，无 shell 展开），而 Node 的 path.join 不展开 ~ → 默认配置下所有解析器（bundle scheme A-2 回补 + engine handoff 宿主源）都构造了不存在的字面路径 → 每次 compact 宿主日志回补 0 段（2026-11-23 注释里说的「chronic P2 fallback」一直活着，因为 ~ 从未被展开）。现：解析器入口统一 normDshRoot（~/~... 展开到 home，绝对路径不动，fail-open 形状不变）。手机活体验证：resolveHostDir({dshRoot:"~/.dsh", cwd:"/root/workspace"}) 修复前返回 ""（死），修复后 → /root/.dsh/sessions/--root-workspace--（真目录）。
2. **死 handoff 源 3b（engine-core）**：_bandHandoff 调 client.hostUserSegments(<数据面store目录>/host-sessions/<id>.jsonl)——全代码库无人写这个路径（宿主日志在 <dshRoot>/sessions/<cwdHash>/<sid>/session.v4.jsonl.zstd）→ R2 宿主源永远是 []。现改用 cwd 无关定位器（resolveHostSessionBySessionId，与 bundle 回补同源）。
回归：host-session.test.js 的 0.2.46 波浪号展开用例。纯 shell（二进制组 = 0.2.45）。Inherits 0.2.45: the R3 escape target fix + 0.2.44: the conservative degraded-covers floors + 0.2.43: the t90 BUNDLE GAP + the empty-cycle stage skip + 0.2.42: the text-leg ambiguity parity + the route-d gate + the drill digest_ref field + 0.2.41: the recall key alignment + the stage reuse gate + the live digest_ref + 0.2.40: the closed build.

## 0.2.45 — 2026-12-04 (复盘 round-6：R3 P0 逃生门目标线修回数据面标尺；Go 修复)

Owner 2026-12-04 （「继续」）。0.2.34 卡片标尺改动把 R3 逃生门（端点持续劣化 + 宿主 t90 + P0 pending 存在时清 P0 pending 兜底）的**目标线也搬到了宿主标尺**（t90×宿主窗口）——但它的前提（guard）已要求数据面用量 > 0.9×cap，而数据面用量永远到不了 0.9×宿主窗口（宿主窗口比数据面 cap 大一个量级）→ 宿主信号路径下逃生门**永远 no-op**：P0 pending 积压无限增长（崩溃丢失界随它涨）。现恢复 0.2.32 双标尺设计：触发走宿主 t90（宿主真热的信号），目标走数据面 0.9×cap（逐出真正发生）。tier90 带的 no-op 目标保持不变（P0 保护姿态，有文档）。回归：TestDistillR3EscapeHostSignalTarget（0.2.44 树上失败，此处通过）。Go 修复，4 个 scd 新二进制（b26c02f）。Inherits 0.2.44: the conservative degraded-covers floors + 0.2.43: the t90 BUNDLE GAP + the empty-cycle stage skip + 0.2.42: the text-leg ambiguity parity + the route-d gate + the drill digest_ref field + 0.2.41: the recall key alignment + the stage reuse gate + the live digest_ref + 0.2.40: the closed build + 0.2.39: the ledger-awareness mandate + 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson + 0.2.36: the sc_drill QUERY leg.

## 0.2.44 — 2026-12-04 (复盘 round-5：降级 covers 兜底方向修复 ×2；纯 JS)

Owner 2026-12-04 （「继续」）。两个 covers 消费点都把「降级/外来守护进程回答里缺 missing 键」兜底到了**乐观方向**：
1. **summarize-ledger.js（P2 装订器）**：[null] 兜底集 → 任何真实 probe 都匹配不上 → 所有影子消息被读成「已覆盖」→ 装订器跳过宿主 LLM 回退、纯台账装订 → 未覆盖文本丢失。现兜底保守：全 probe 判缺 → 全未覆盖宿主 LLM 回退（原文是源，不丢数据）。
2. **tiering.js（F2 验证重试）**：空 miss 集 → 判「没丢」→ 重灌重试被跳过（丢失未验证）。现兜底全样本判缺：重灌幂等（内容哈希去重吸收所有误报），保守假设零成本。
守护进程 down 的情况（covers op 抛错）两边本来就对。回归：summarize-ledger.test.js 的无 missing 键用例。纯 shell（二进制组 = 0.2.43）。Inherits 0.2.43: the t90 BUNDLE GAP + the empty-cycle stage skip + 0.2.42: the text-leg ambiguity parity + the route-d gate + the drill digest_ref field + 0.2.41: the recall key alignment + the stage reuse gate + the live digest_ref + 0.2.40: the closed build + 0.2.39: the ledger-awareness mandate + 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson + 0.2.36: the sc_drill QUERY leg.

## 0.2.43 — 2026-12-04 (复盘 round-4：t90 宿主水位 bundle 路径接线 + 空循环 stage 跳过；纯 JS)

Owner 2026-12-04 （「继续」）。2 个发现：
1. **t90 BUNDLE 缺口（最重要的功能缺口）**：0.2.32/0.2.33/0.2.34 的宿主水位特性（P0 触发/目标走 t90×宿主窗口线，P1/P2 带走 t50×宿主窗口线）只接到了 **engine 子路径**（P5 代）——bundle 路径（手机上实际跑的 compact gate + 宿主压力热逐出）**从未传 hostPressure 参数**，Go 侧 host_window 恒 0 → 手机每代都跑 legacy cap 相对水位，owner 的「P0 绑 t90」裁决在手机上一直是静默失效的。现在 bundle 两个 distill 调用点注入 host 参数（O(1) tokenMeter contextPressure 读 + 卡片 t90/t50 字段，env DASHSC_T90/DASHSC_T50 归一；Go 无信号守卫 fail-open 回 legacy）。
2. **空循环 stage append**：evicted=0 的 compact 周期，P0 目录 + 账本提示行会往 compact 台账加一页纯样板 trimmable 页（每个不逐出的周期都长一点噪音）。stage 现在空循环直接返回。
纯 shell 接线（Go 逻辑 0.2.42 已就位，只是 bundle 路径没接上；二进制组与 0.2.42 同源重建）。另确认：2 个环境性 Go 测试失败 = 硬编码 fixture 会话已轮转（宿主日志读取器在活体布局上验证正常，4216 段），非功能缺口。Inherits 0.2.42: the text-leg ambiguity parity + the route-d gate + the drill digest_ref field + 0.2.41: the recall key alignment + the stage reuse gate + the live digest_ref + 0.2.40: the closed build + 0.2.39: the ledger-awareness mandate + 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson + 0.2.36: the sc_drill QUERY leg + 0.2.35: the t-name labels + 0.2.34: the Go waterlines + 0.2.33: the t90 flow + 0.2.32: the P0 t90 trigger + 0.2.31: the digest face fix + 0.2.30: the drill round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.

## 0.2.42 — 2026-12-04 (复盘 round-2：全量协议审计 + text 腿歧义对齐 + route-d 门 + drill digest_ref 字段；新二进制)

Owner 2026-12-04 （「继续找，扩大范围」）。**全量 JS↔Go 协议对照**（每个 op 的请求 payload key × Go 标签、响应 key × JS 读取、ladder 嵌套标签、panel/ledger 两个包的协议拷贝）：0.2.41 recall 修复后全对齐。3 个残留发现，已修：
1. **text 腿歧义对齐**：sc_drill text 腿原来服务首个匹配（窗口最旧行）——共享路标（所有 checkpoint 存根同头）会静默服务**最旧**存根。兄弟腿（hash 前缀、seq tie）都是服务最高 seq + 报歧义，text 腿现在对齐（最高 seq 命中 + 「ambiguous landmark」注 + c#N/sha16 建议）。
2. **route-d 门**：route-d 指令原来对无 LLM 宿主下每个被逐 P1/P2 行都发（包括已 pre40 语义消化的行——白让模型重写一份已付费的摘要）。drill 响应新带行 LIVE digest_ref，指令只对占位 ref（none/ready:landmark/缺）发射——与 0.2.41 stage 复用门同规则。
3. **测试腿**：共享路标对偶用例（drill_test.go）+ drill digest_ref 断言（TestDaemonDistillDigestText：pre40 行带 pre40；未消化行带 LIVE none——ready:landmark 标记在 render/manifest 层，门控排除集两个都覆盖）。
scd 二进制重建（drill digest_ref + text 腿对齐在 Go，7c7e46e）。Inherits 0.2.41: the recall key alignment + the stage reuse gate + the live digest_ref + 0.2.40: the closed build + 0.2.39: the ledger-awareness mandate + 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson + 0.2.36: the sc_drill QUERY leg + 0.2.35: the t-name labels + 0.2.34: the Go waterlines + 0.2.33: the t90 flow + 0.2.32: the P0 t90 trigger + 0.2.31: the digest face fix + 0.2.30: the drill round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.

## 0.2.41 — 2026-12-04 (the retrospective bug round: the recall key mismatch + the stage reuse gate + the live digest_ref; NEW scd binaries)

Owner 2026-12-04 （「复盘找 bug」— 0.2.36–0.2.40 系列审计，抓到 2 个真 bug）。
1. **recall key 错位（严重，query 腿静默失效）**：JS 的 facePlan/faceParse 调用发 `{query, candidates}`，Go Payload 的 JSON 标签是 `recall_query` / `recall_candidates`——错位后 LLM resolve 永远拿空参考语 + 空候选集 → 每次都 floor 到 text 腿。手机上的 query 腿从 0.2.36 起就是哑的（0.2.37 之后「还是 4 次」的根因）。其余 5 个 face（digest/batch/tier/page + drill_index payload）逐一核过 key，全对齐。修复：两个调用点改发 Go 标签 key + 回归断言（短 key 不得出现）。
2. **stage 复用门（0.2.37 过宽）**：核心 distill pass 给每个被逐出行都填 砍中间 stub 进 DigestText（fillDigestStub，ref = "ready:landmark"）——只判 digest_text 非空会把 stub 当真 digest 复用，full 宿主下未消化行会被跳过 LLM 升级。复用现在按 digest_ref 门控（非 stub ref 才复用；ready:landmark/none/空 走 LLM/地板）。
3. **live digest_ref**：distill op 的 evicted 条目改带行的 LIVE digest_ref（manifest 的 evict 时快照在 digest op 升级后是旧值）——stage 的 [tier/digest_ref] 行标 + route-d 判断不再把 pre40 行误标 ready:landmark。
测试：key 错位回归对（drill.test.js）+ stub 不复用测试（stage-reuse.test.js）+ 新 Go 测试 TestDaemonDistillDigestText（重启路径 durable-marker：已消化行带 digest + live ref；未消化行带 砍中间 stub + ready:landmark ref）。scd 二进制重建（digest_ref 修复在 Go，6ef56cd）。Inherits 0.2.40: the closed build (the obfuscated shell + the EULA) + 0.2.39: the ledger-awareness mandate + 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson + 0.2.36: the sc_drill QUERY leg + 0.2.35: the t-name labels + 0.2.34: the Go waterlines + 0.2.33: the t90 flow + 0.2.32: the P0 t90 trigger + 0.2.31: the digest face fix + 0.2.30: the drill round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.

## 0.2.40 — 2026-12-04 (the closed build: 壳 JS 混淆 + 闭源边界核实 + EULA 进包; pure packaging)

Owner 2026-12-04 （「闭源防止核心代码被别人看到」三件套 a+b+c）。
- **(a) 壳 JS 混淆**：新 `scripts/obfuscate.mjs`（esbuild）把两个代码入口（bundle.js + engine.js）打成单文件 minified + 局部符号混淆；内联的源模块从发行包里删除（client/client.js 网页设置工厂 + pick-daemon.js 安装脚本原样保留——UI 表面 + 工具，不是编排核心）。`@deepseek-ai/*` 宿主包 + zod + react 保持 EXTERNAL（宿主从自己的 node_modules 解析，与宿主 DI 共享单实例；发行包不带 node_modules）。无 source map。
- **(b) 编排现状核实**：LLM 配方 0.2.7 起闭源在 scd 二进制（recipe move）；带/水位策略 0.2.34 起在 Go（Go 水位全接设置）。剩余壳 JS 全是宿主耦合——守护进程按设计没有宿主 API（驱动不了宿主 session 表面），没有更多策略可下沉。闭源边界现状：**二进制 = 配方 + 策略；混淆壳 = 编排管线**。
- **(c) EULA**：`docs/EULA.md` v1.0 进每个 tarball——个人非商业可撤销许可；禁止逆向工程（scd 二进制：禁止反编译、符号还原、字符串提取复现、脱壳打补丁）；禁止复制再分发/转售；as-is 免责 + 零责任；违约自动终止；公开表面清单（JSON 协议字符串、EULA、README、locale 文案、pick-daemon.js）。
scd 二进制复用 0.2.37 组（无 Go 改动）；面板包保持 0.3.4。dshgo 变体的工具卡补丁改在 dev 源码上做（base tarball 已是混淆体）。Inherits 0.2.39: the ledger-awareness mandate + 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson + 0.2.36: the sc_drill QUERY leg + 0.2.35: the t-name labels + 0.2.34: the Go waterlines + 0.2.33: the t90 flow + 0.2.32: the P0 t90 trigger + 0.2.31: the digest face fix + 0.2.30: the drill round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.

## 0.2.39 — 2026-12-03 (the ledger-awareness mandate: 必须让模型知道有账本可查，任务中遇过去的事先 drill; pure JS)

Owner 2026-12-03 （「必须的，就是要让模型知道有账本可查，在处理任务过程中，遇到需要知道过去处理过什么、做过那些更改、有过什么决策等先 drill 一下」). Two carriers of the mandate:
1. **the tool description** (always in context, every session): the MANDATORY FIRST MOVE line — the ledger is this session's OWN HISTORY (every past turn/change/decision that left the live context is a drillable row); whenever a task touches the PAST, DRILL THE LEDGER BEFORE re-deriving, re-asking the user, or re-guessing — the query leg finds the settled value from a fuzzy reference alone.
2. **the checkpoint block** (at compact time, next to the evicted stubs): the P0 DECISION TABLE-OF-CONTENTS (the ledger's structural P0 rows via `drillIndex` limit 40, the 8 with the longest landmarks, P1/P2 filtered out) + the awareness line （任务中凡是涉及「之前处理过什么、做过哪些更改、定过什么」——先 sc_drill 查账本（不知道行号就用 query 指代），再动手；别靠重新推导或重新问用户）. The P0 TOC is an ENHANCEMENT (a drillIndex miss drops the list, fail-open); the awareness line ALWAYS lands.
Pure shell JS: the scd binaries are the 0.2.37 set (no Go change; the panel pkg stays 0.3.4). Inherits 0.2.38: the drill miss renders NO card + 0.2.37: the 8-probe lesson (the semantic-layered index + the digest-reuse stubs + the loop-breaker) + 0.2.36: the sc_drill QUERY leg + 0.2.35: the t-name labels + 0.2.34: the Go waterlines + 0.2.33: the t90 flow + 0.2.32: the P0 t90 trigger + 0.2.31: the digest face fix + 0.2.30: the drill round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.

## 0.2.38 — 2026-12-03 (the drill miss renders NO card: the search process stays quiet; pure JS)

Owner 2026-12-03 （「找的过程不要显示卡片」— the 4-probe session's 未找到 cards flooded the conversation log). A miss is the search PROCESS, not a result: `buildDrillCard` now yields `null` on a miss (the safe wrapper → `{}` = the App's generic tool row; the tool result text — with the loop-breaker hint — is untouched). Only a FOUND row builds the card; the query-leg not-found note is a miss too: no card. The build-time card probe flips to the new contract. Pure shell JS: the scd binaries are the 0.2.37 set (no Go change; the panel pkg stays 0.3.4). Inherits 0.2.37: the 8-probe lesson (the semantic-layered index + the digest-reuse stubs + the loop-breaker) + 0.2.36: the sc_drill QUERY leg + 0.2.35: the t-name labels + 0.2.34: the Go waterlines + 0.2.33: the t90 flow + 0.2.32: the P0 t90 trigger + 0.2.31: the digest face fix + 0.2.30: the drill round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.

## 0.2.37 — 2026-12-03 (the 8-probe lesson: the semantic-layered index + the digest-reuse stubs + the loop-breaker; NEW scd binaries)

Owner 2026-12-03 (session-1022a443: 目标行试了 8 次才中 → 「什么原因，有没有优化空间」). Three compounding causes, three fixes:
1. **the index was RECENT-N** (the newest-60 window is blind to old discussions; c#3269 was 78% down a 4194-row store, outside even the 200 hard cap): `scdata.IndexForDrill` is now **semantic-layered** — the structural P0 rows first (all, bounded), then the P0 resident set (the newest 40), then the pre40-digested P1/P2 rows (the newest 80 — the 40% band already judged them worth remembering: that IS the 「之前讨论过的」 set); an undigested P1/P2 is excluded (not a resolve target); the default limit 120 (clamped 1..300).
2. **the landmark was too thin** (head24/tail24 砍中间 — the rc1host floor): the index landmark is now the digest KEY-FACT head (the semantic line, 60 runes) when the row has a durable digest; and the compact-ledger stage **REUSES** a row's existing pre40 digest — the new distill-response field `digest_text` (applied from the digest-ref marker at replay) — as the checkpoint stub body: the semantic key_fact instead of the 砍中间 floor, **zero new LLM spend**; the floor remains for rows without a digest.
3. **the model had no loop-breaker** (it probed c#N one after another): the staged block (two or more stubs) carries the guidance line （别继续盲试 c#N 行号——改用 sc_drill {query: 你的指代}），and a c#N-leg miss renders the switch-to-query hint (the hash/text misses do not — they are not probing).
GO: scdata.IndexForDrill v2 + the distill op's digest_text field + the index tests. Shell: the stage digest reuse + the two loop-breaker texts + the 120 default + 4 tests. The c#N/sha16/text legs and the query leg's mechanics are UNCHANGED; the panel pkg stays 0.3.4. The 4 scd binaries are NEW (rebuilt at af53085). Inherits 0.2.36: the sc_drill QUERY leg + 0.2.35: the t-name labels + 0.2.34: the Go waterlines + 0.2.33: the t90 flow + 0.2.32: the P0 t90 trigger + 0.2.31: the digest face fix + 0.2.30: the drill round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.

## 0.2.36 — 2026-12-03 (the sc_drill QUERY leg: the fuzzy reference resolves to a precise c#N via a bounded LLM semantic-resolve; NEW scd binaries, GO + shell)

Owner 2026-12-03 (方案 C: 模糊指代 → 精准召回). sc_drill gains a
FOURTH, mutually-exclusive locator mode — `query` — for the fuzzy
reference ("the name we discussed before": the model holds NEITHER the
c#N NOR the hash). The leg (the resolve is a TRANSLATOR; the fetch
stays the ordinary O(1)-class point-fetch):
1. **the bounded candidate index** (the new daemon op `drill_index`):
   the session's drillable rows — a resident original body OR a durable
   digest; the digest-ref marker rows excluded; newest-first; the
   default 60 / the hard cap 200 keep the LLM prompt bounded;
2. **the LLM semantic resolve** (`face_plan` / `face_parse`
   `recall_resolve`, the closed recipe): the reference + the serialized
   index; the LLM picks AT MOST ONE candidate — a null pick is a
   legal answer, an INVENTED c#N is rejected at parse time (宁漏勿错:
   a wrong pick serves the WRONG original, worse than the miss);
3. **the hit drills the picked c#N precisely** (ONE drill call, no
   second LLM spend; the resolve note rides the head line:
   "resolved via LLM pick, confidence 0.8 — matched 'name'");
4. **EVERY miss shape floors** (no host LLM / no route / a parse miss
   / a vanished picked row / an empty index) to the text-leg landmark
   match, then to the not-found note — fail-soft, no data loss, no
   hard error.
GO: `scdata.IndexForDrill` (the bounded index: the drillable-row filter,
the marker-row exclusion, the digest-head / original-head landmarks, the
16-hex sha16 form) + the daemon's `drill_index` op + the `recall_resolve`
face (the plan + the strict parse + the floors) + 7 tests. Shell: the
ipc `drillIndex` + the tool's 4th locator + the guidance text (the cost
line now says the c#N/sha16/text legs are LLM-free and the query leg
spends ONE bounded LLM call) + 5 tests. The c#N/sha16/text legs are
UNCHANGED; the card parser is UNCHANGED (the resolve note rides the head
line's parenthesized qualifier the 2026-12-03 owner-screenshot fix
already renders); the panel pkg stays 0.3.4 (the tool parameter surface
is the plugin's own registration). The 4 scd binaries are NEW (rebuilt
at 2040093). Inherits 0.2.35: the band row labels follow the t-names +
0.2.34: the Go waterlines config-driven (the t50/t90 × the host window;
the no-op band pass) + 0.2.33: the t90 flow reorder + 0.2.32: the P0
host-t90 trigger + 0.2.31: the ② digest face fix + 0.2.30: the drill
round-2 + 0.2.29: the drill trio + 0.2.28: the P0-switch retirement.

## 0.2.35 — 2026-12-03 (the band row labels follow the t-names: t90/t70/t50/t40 + t40 pre-digest; label-only, scd binaries reused from 0.2.34)

Owner 2026-12-03 ("这些 90% 70% 应该改为 t90 t70；enable40predisgest 应该
改为 t40"): the card row titles referenced the DEFAULT percentages, but
the thresholds are CONFIGURABLE (the owner's own rows now read t50 = 60,
t40 = 50 — a "50% 带" label firing at 60% is misleading). All the band
row labels + hints now use the t-names:
- **bundle.js**: the 4 × `enableBand*` + 4 × `t*` schema descriptions
  ("90% 水位带开关" → "t90 带开关：宿主用量达到 t90 阈值时…"; "90% 带的
  水位阈值" → "t90 带的水位阈值…") + the `enable40PreDigest`
  description ("40% 水位时…让 50% 装订读现成富页" → "t40 带触发时…让
  t50 装订读现成富页");
- **client.js**: the row label map ("90% 档 · 交接（0-LLM）" → "t90 档 ·
  交接（0-LLM）", the hints' fall-through names "落入 70% 档" → "落入
  t70 档", "40% 预消化（成批 LLM）" → "t40 预消化（成批 LLM）", the
  enableTiering retired note).
LABEL-ONLY: no logic, no trigger, no binary change — the 4 scd binaries
are REUSED from 0.2.34 (byte-identical, the 1d546aa build). The
pre-digest face keeps its internal name (the `pre40` marker is
unchanged); the band TRIGGERS are still the 0.2.34 config-driven ones
(the t-thresholds of the card). Inherits 0.2.34 (the Go waterlines
config-driven + the no-op band pass) + 0.2.33 (the t90 flow reorder) +
0.2.32 (the P0 host-t90 trigger) + 0.2.31 (the ② digest face fix) +
0.2.30 (the drill round-2) + 0.2.29 (the drill trio) + 0.2.28 (the
P0-switch retirement).

## 0.2.34 — 2026-12-03 (the Go waterlines are fully config-driven: the band lines ride the card's t50/t90 × the host window; NEW scd binaries, GO + shell)

Owner 2026-12-03 ("Go 水位全接设置，没有硬编码水位"):
- **the P0 band (tier90)**: the trigger = t90 × host window (the 0.2.32
  host t90 line) + the **TARGET now rides the t90 line too** (was the
  hardcoded 0.9 × cap — the P0 evict-down-to is now the card's t90% of
  the host window, in data-plane tokens).
- **the P1/P2 band (tier50)**: the line (trigger + target) rides
  **t50 × the host window** (the card ruler — the legacy 0.5 × cap sat
  at 25% of the host at the default 0.5 capacityRatio, the orphan
  waterline the owner's 2026-12-02 "50% 先清凉" ruling was always meant
  to express).
- **the R3 escape**: the trigger + the target both ride the t90 line.
- **the no-op continue** (the semantics the host-ruler lines require):
  a band that no-op'd (the usage was already at/under its line — the
  NORMAL case, a t90 × host line far above the data-plane usage) PASSES
  to the next band instead of stopping the chain — a P0 band firing on
  the host trigger but already-cool no longer starves the P1/P2 band of
  its turn.
- **no host signals = the legacy cap-relative waterlines** (the Go
  constants 0.50 / 0.90 × cap are the no-signal fallbacks only —
  fail-open). The push-cap (the P0 resident set ≤ 15% usable) stays its
  own data-plane hygiene constant (not a band waterline).
Shell: both live paths (the engine-core `_p0Gate` + the compaction-engine
variant) pass `host_t50` (the `_resolveBandThresholds` t50 / the
`config.t50`). GO (distill.go + the daemon payload) + shell (ipc.js +
engine-core.js + compaction.js) + 5 Go tests (the t50 host-line scales +
the no-op continue + the cap fallback). The 4 scd binaries are NEW
(rebuilt at 1d546aa). Inherits 0.2.33 (the t90 flow reorder: P0 evict
first, stop when the window drops, handoff only when it did not) + 0.2.32
(the P0 host-t90 trigger) + 0.2.31 (the ② digest face's stale head80
filter fix + the P1/P2 cap-waterline pin) + 0.2.30 (the drill round-2) +
0.2.29 (the drill trio) + 0.2.28 (the P0-switch retirement).

## 0.2.33 — 2026-12-03 (the t90 flow reorder: P0 evict FIRST, stop when the window drops, handoff only when it did not; NEW scd binaries, GO daemon + shell)

Owner 2026-12-03 ("t90 流程不要搞错，流程是先逐P0 ～窗口降就停，不降才
handoff"): the legacy 90% band ran the 0-LLM handoff FIRST (the P0 evict
rode the 50% band's distill by the way). Now the 90% flow:
1. **P0 evict first**: the data-plane P0 gate + distill (the tier90 P0
   band fires on the host t90 trigger — the 0.2.32 semantics:
   HostUsed >= t90 × host window).
2. **the window-drop check**: the distill response now reports the
   data-plane usage before/after the pass (`used_before` / `used_after` —
   the evicted P0 rows cost their digest excerpts, not the original
   bodies, `Window.UsedTokens`' evicted-discount). The shrink means the
   P0 evict relieved the pressure → **STOP** (audit `c-band-90-p0-evict`;
   no handoff, no 70/50/40 escalation this trigger — the host's REACTIVE
   context-overflow backstop stays, red line 5).
3. **handoff only when the window did NOT drop** (the P0 is already cool,
   the bloat is elsewhere) → the 0-LLM 三源 handoff. No `used_*` fields
   (the legacy client) = fail-open to the handoff (the legacy flow).
GO: the distill response gains `used_before` / `used_after` (the daemon
handler only — the distiller is untouched). shell: engine-core.js (the
t90 branch reorder + `_p0Gate` now returns the distill result, undefined
on the fail-open path) + 3 engine tests (dropped → no handoff / not
dropped → handoff / no signal → fail-open handoff, + the 0.2.32
host-pressure arg pin). The P1/P2 t50/t40 bindings + the cap-relative
waterlines are UNCHANGED. The 4 scd binaries are NEW (rebuilt at 8372745).
Inherits 0.2.32 (the P0 host-t90 trigger) + 0.2.31 (the ② digest face's
stale head80 filter fix + the P1/P2 cap-waterline pin) + 0.2.30 (the
drill round-2) + 0.2.29 (the drill trio) + 0.2.28 (the P0-switch
retirement).

## 0.2.32 — 2026-12-03 (the P0 host-t90 trigger: P0 evicts when the HOST context reaches its t90 line, not when the data-plane usage chases 0.9 × the host window; NEW scd binaries, GO + shell)

Owner 2026-12-03 ("P0 应该绑定 t90" + the band-binding check "P1/P2 是绑定
t40 的吧？"):
- **the P0 trigger is the HOST t90 waterline**: the 0.2.31 leg fired the P0
  band when the DATA-PLANE usage reached 0.9 × the host window (the
  ledger's own usage chasing 90% of the host window's size — a mis-trigger:
  a different thing from "the host context is 90% full"). Now the P0 band
  (tier90) + the R3 escape fire when `HostUsed >= HostT90 × HostWindow`
  (the host's used tokens reach the configurable t90 band, default 90% —
  the same totalTokens ruler as the host B-tier, the `_bandPressure`
  source). The eviction **TARGET** stays the data-plane 0.9 × cap
  waterline. No host signals = the legacy cap-relative trigger (fail-open).
- **the P1/P2 binding CONFIRMED (not t40)**: the host-side P1/P2 eviction
  is bound to the **t50** band (`_bandDistillLedger` → `_evictHostP1P2`,
  engine-core 50% band) + the Go tier50 waterline (0.5 × the data-plane
  cap, cap-relative — the owner's 2026-12-02 "50% 先清凉" ruling,
  unchanged by 0.2.32; pinned by TestDistill0231P1P2StaysCapWaterline).
  t40 is the 打扫房间 preclean (tool-result / user long-paste middles) +
  the pre40 pre-digest — NO tier eviction.
- **both live paths pass the host pressure**: engine-core `_p0Gate`
  (`_bandPressure` used/window + `_resolveBandThresholds` t90) + the
  compaction-engine variant (compaction.js `_p0Gate`, the host
  `summarize()` hook — the same ruler + `config.t90`).
4 new Go regression tests (the t90 trigger / below-t90 kept / the legacy
fallback / the R3 host trigger). GO (distill.go + the daemon payload) +
shell (ipc.js + engine-core.js + compaction.js) — the 4 scd binaries are
NEW (rebuilt at 6501c31). Inherits 0.2.31 (the ② digest face's stale
head80 filter fix + the P1/P2 cap-waterline pin) + 0.2.30 (the drill
round-2) + 0.2.29 (the drill trio) + 0.2.28 (the P0-switch retirement).

## 0.2.31 — 2026-12-03 (the P0 host-window waterline: P0 evicts at the host context window ~90%, not the data-plane cap's 45% line; NEW scd binaries, GO + shell)

Owner 2026-12-03 ruling ("我要 P0 在上下文窗口满到接近 90% 的时候才逐出，
不是宿主窗口 45%"): the legacy tier90 P0 band waterline was 0.9 x the
DATA-PLANE CAP, and cap = capacityRatio x host window (default 0.5) — so P0
was evicted at 45% of the host window (the host context still half empty).
Now:
- **the shell's `_p0Gate`** resolves the HOST context window live (the same
  `tokenMeter.contextPressure().contextWindow` source that feeds
  `_resolveCapacityTokens`) and passes it as the 4th distill arg
  (`host_window_tokens`; 0 = no host signal -> the legacy cap-relative
  lines, the fail-open path).
- **the Go Distiller** gains `HostWindow`: the P0 over-pressured band
  (tier90) + the R3 escape line use 0.9 x HostWindow (absolute
  data-plane tokens) when set — P0 is only released at genuine host
  near-full pressure. The P1/P2 50% cool-window band stays CAP-relative
  (the owner's 2026-12-02 "50% 先清凉" ruling, unchanged).
3 new Go regression tests (the host-gate skip / the legacy fallback / the
R3 host line). GO (distill.go + the daemon payload) + shell (ipc.js +
engine-core.js) — the 4 scd binaries are NEW (rebuilt at 4e0083a).
Inherits 0.2.30 (the drill round-2) + 0.2.29 (the drill trio) + 0.2.28
(the P0-switch retirement).

**Owner completion (b5d46fa, republished 0.2.31):**
- **(a) the P0 逐出 flow = the P1/P2 flow**: the ② digest face's filter was
  STALE — it matched only the pre-0.2.10 `ready:head*` head80 marker, but Go
  has stamped `ready:landmark` (the 砍中间 landmark) since 0.2.10: the face
  silently never matched, so evicted P0 AND P1/P2 segments stayed on the
  landmark stub (digest_ref never left "none" — the "P0 digest_ref 永远 none"
  complaint). Now both prefixes match; the P0 eviction rides the SAME ②-face
  LLM digest write-back as P1/P2 (evict → 砍中间 stub into the compact ledger
  → LLM digest write-back → the rich digest rides the next compact).
- **(b) the second live path**: the compaction-engine variant
  (compaction.js `_p0Gate`, the host `summarize()` hook) still called the
  legacy 1-arg distill — it now passes the host context window too (the
  engine-core path was done in the first 0.2.31 leg).
- **(c) the P1/P2 waterline check** (owner: "检查 P1/P2 是不是也按上下文窗口
  水位，不要按宿主窗口"): CONFIRMED — the tier50 cool-window band is
  P0Force=false, its waterline stays 0.5 × the data-plane cap (the 上下文
  窗口水位, ≈ 25% of the host at the default 0.5 capacityRatio), untouched by
  the host-window change. Pinned by TestDistill0231P1P2StaysCapWaterline.
The scd binaries are UNCHANGED by the completion (Go source untouched —
test-only + shell; the 4e0083a binaries carry the P0 host-window waterline).

## 0.2.30 — 2026-12-03 (the drill-stability round 2: the visible empty-body drill note + the sidecar rows in the global index + the seq ambiguity parity; NEW scd binaries, GO-ONLY)

Owner 2026-12-03 (the 1022a443 session's drill audit — c#2167 drilled 4x,
the 186 legacy zero-seq sidecar rows):
- **(1) the empty-body drill miss is now VISIBLE**: an evicted row whose
  body left the durable window WITHOUT a digest (digest_ref none — the P0
  structural rows stay out of the pre40 scope) used to drill back a SILENT
  empty card — the model re-drilled the same row (the c#2167 4x loop). Now
  the deref fallback returns an actionable note ("evicted body, no digest
  — fall back to a plain re-ask / the knowledge-base face"). The deref
  note moved to the LIVE return channel (the old Extra[drill_note]
  channel was dead — the daemon serializes the DrillResolve note string,
  not the row's Extra).
- **(2) the model sidecar rows join the global content index**
  (registerModelGlobal — the idempotent first-writer-wins merge on every
  modelStoreFor access, new appends included). Pre-0.2.30 the sc_drill
  sha16 face resolved main-shard rows ONLY: the sidecar's P0 model rows
  (the persistModelTurns face) were reachable only by the least-precise
  text-landmark fallback.
- **(3) the seq branch gained the hash branch's ambiguity parity**:
  multiple rows at the same seq (the legacy zero-seq sidecar class + the
  pre-seqmax cross-reset collisions) — the main-shard match wins over a
  sidecar match (the main seq counter is authoritative; a sidecar zero is
  a legacy placeholder) + an "ambiguous seq (N rows… prefer sha16)" note
  instead of a silent first-come service.
GO-ONLY (drill.go + shardstore.go + drill tests) — the 4 scd binaries are
NEW (rebuilt at 1854810); the shell JS is UNCHANGED (inherits 0.2.29:
the evicted-sha16 field + the seqmax high-water + the card note fix; and
0.2.28: the P0-switch retirement).

## 0.2.29 — 2026-12-03 (the drill-stability trio: the evict stubs cite sha16 anchors + the c#N counter survives store resets + the card note fix; NEW scd binaries)

Owner 2026-12-03 ("drill 好像出问题" — the sc_drill c#2167 screenshot):
the drill had resolved via a STALE c#N after a store-generation reset
(the seq counter restarted from 0, orphaning every compact-ledger c#N
reference; the text-landmark fallback then matched a different row with
the generic checkpoint boilerplate). The fix trio:
- **B (content-addressed recall):** the distill evicted entries gain
  `sha16` (the first 16 hex of the segment content hash — the sc_drill
  exact/prefix locator). The 50% host evict stub cites the range's
  first/last sha16 anchors ("可钻 sha16=… 共 N 段") + the compact-ledger
  lines carry per-segment (sha16=…) markers. A reset re-ingests identical
  turns with the SAME hash (the F4 backfill's dedup key), so the sha16
  recall survives while the c#N does not.
- **C (the c#N high-water):** the c#N counter now persists across a store
  reset via the `<path>.seqmax` sidecar (atomic tmp+rename at every
  seq allocation; OpenStore reads it after the replay) — a reset
  continues the numbering (gap, never reuse).
- **A (the card):** parseDrill's nested-paren landmark note no longer
  leaves a stray ")" line (greedy outer-paren cut; the note truncation
  80 -> 200).
GO CHANGES (B + C) -> the 4 scd binaries are NEW (rebuilt from the dev
tree; the panel pkgs are unchanged). Inherits 0.2.28: the P0-switch
retirement (the 写前压 P0 gate + the compact ledger are unconditional).
## 0.2.28 — 2026-12-03 (the P0-switch retirement: the 写前压 P0 gate + the sc_drill compact-ledger recall are unconditional; SHELL-ONLY, the 4 scd binaries are REUSED from 0.2.17)

Owner 2026-12-03 switch audit ("还有那些开关基本没必要开关控制的"): the two
safety-invariant switches are PINNED ON — a toggle that could disable either
was a liability, not a knob:
- **enableCompaction (the 写前压 P0 gate)**: the two
  `if (!readBool(config.enableCompaction, true)) return` early-returns
  (the compaction/start gate + the token-pressure gate) are removed — the
  gate now ALWAYS runs (the P0 durable write is the recall-safety root).
  The schema field + the client.js card row / state projection / boolField /
  locale entries are gone. The phone row's `enableCompaction: false` is
  IGNORED by 0.2.28 (the P0 gate flips ON on the phone — the point).
- **enableCompactLedger (the sc_drill compact-ledger recall)**:
  compactLedgerStage's `if (!readBool(config.enableCompactLedger, false))
  return 0` guard + the schema field + locale are gone — the staging now
  ALWAYS runs. This also fixes the schema/read default mismatch (schema
  default true vs read fallback false — the "default ON" test failed on the
  clean tree because of exactly this).
- The dead live-ledger instruction face (enableLedger + ledgerGoal +
  ledgerCheckpointEvery; off the card since 0.2.20, the branch never ran)
  was removed from bundle.js in the same audit round.
- The phone profile's 3 dead values (enableCompaction: false /
  enableCompactLedger: true / enableLedger: false) were removed from
  cordis.patch.yml.
SHELL-ONLY (bundle.js + client.js + compaction-gate.test.js +
card-smoke.test.js) — the Go daemon is UNCHANGED; the 4 scd binaries are
REUSED from 0.2.17. The 9 main tarballs were published on the releases
branch (the panel pkgs + scd binaries are unchanged, already there).
The build-0.2.28.sh step-10 gate gained a switch-retirement check (no live
`readBool(config.enableCompaction|enableCompactLedger|enableLedger)` in the
shipped JS).

## 0.2.27 — 2026-12-02 (FULL session isolation of the 3 dsh-go panels; SHELL-ONLY, the 4 scd binaries are REUSED from 0.2.17)

The ctx panel's 召回 count was the last cross-session item (it counted
sc-drill + 90-handoff recalls GLOBALLY from ledger-audit.jsonl). Now: the
sc_drill audit marker gains the conversation key (ipc.js writeAuditMarker
session param + the bundle.js sc_drill call site passes the ingest-scoped
session) + the ctx panel's readRecallCount counts ONLY this conversation's
recalls (normalizing the optional session- prefix; pre-stamp lines
excluded). The panel pkgs bump: native 0.3.2→0.3.3 (the per-session today +
the per-conversation recall), ledger 0.1.1→0.1.2 (the per-session compact
sidecar). SHELL-ONLY (ipc.js + bundle.js + ctx.js) — the Go daemon is
UNCHANGED.

## 0.2.26 — 2026-12-02 (the cache-keeper's escalating exponential backoff replaces the hard fail-latch; published on the releases branch)

Owner 2026-12-02: investigation of why the session's prefix-cache hit rate
sits at 96-98% (not the ~99.8% the warm calls achieve) found that ~31
"cold" calls (cached=0, the whole ~200k prefix re-sent uncached) account for
53% of all uncached tokens. 26 of them follow a >5min idle gap (the provider
cache TTL'd out while the session was idle) + 1 is the session cold-start.
The remaining 3 (a 14.3/6.9/6.1min stop-gap) are the cache-keeper's **hard
fail-latch**: after `MAX_CONSEC_FAILS` (3) consecutive heartbeat failures the
keeper STOPPED beating the session FOREVER (until a fresh capture or the
idle-free), so a transient endpoint dip (TIMEOUT/ABORTED) killed the
keep-alive, the prefix stopped being refreshed, and the next real request
cold-started.

FIX (shell-only): the keeper now ESCALATES an exponential backoff and RETRIES
instead of latching off. On failure `consecFails` increments; at `>= MAX` the
keeper sets `backoffMs = min(base * 2^(fails-MAX), cap)` + `nextBackoffAt =
now + backoffMs`. `tick()` skips only while `(consecFails >= MAX && now <
nextBackoffAt)`; when the wait elapses it beats again — a success clears the
streak (back to the ordinary 45s cadence), a failure escalates the wait x2.
New options `backoffBaseMs` (default 30000) / `backoffMaxMs` (default 300000,
~the cache-TTL floor so we never retry more often than the TTL re-warms
anyway), wired via `config.ckBackoffBaseMs` / `ckBackoffMaxMs`.
`cache-keeper.test.js`: the hard-latch case is replaced with the
escalating-backoff + retry case (in-backoff no-beat, retry after the wait,
success clears the streak). The Go daemon is UNCHANGED — the 4 scd binaries
are REUSED from 0.2.17, byte-identical. Dev-tree source is `f52c032`.
Everything else inherits 0.2.25.

## 0.2.25 — 2026-12-02 (FIXED the broken sc_drill + optimized the sc_drill/sc_digest guidance prompts; published on the releases branch)

Owner 2026-12-02: the owner asked to actually TRIGGER the sid-recall channel
(`sc_drill`). Doing so exposed a real bug: `sc_drill` threw
`writeAuditMarker is not defined` — `bundle.js` called `writeAuditMarker`
(the sc_drill audit marker, line 811) but its `ipc.js` import never listed it,
so the call was undefined. The bug sat unnoticed because `sc_drill` had **0
real calls** across all sessions (verified by scanning every DSH session log
for `sc_drill` tool_calls → none).

(1) FIX: added `writeAuditMarker` to `bundle.js`'s `ipc.js` import (it is
exported by `ipc.js:318`).
(2) GUIDANCE PROMPT OPTIMIZATION: rewrote the `sc_drill` + `sc_digest` tool
descriptions to be scannable — a concrete USE-WHEN trigger (a truncated
checkpoint row + a need for the complete original), an explicit LOCATOR
PRIORITY (`c_index` most common > `sha16` most precise > `text` last-resort),
a tight DO-NOT, and streamlined [route-d] blocks. The drill/digest LOGIC is
unchanged. The Go daemon is UNCHANGED — the 4 scd binaries are REUSED from
0.2.17, byte-identical. Dev-tree source is `46ccf15`. Everything else
inherits 0.2.24.

## 0.2.24 — 2026-12-02 (the dshgo variant README gains the LLM-live empirical note; published on the releases branch)

Owner 2026-12-02: the dshgo overlay README (the rc.1 phone-host variant doc)
gains a short "LLM faces on this host (verified live, 2026-12-02)" section —
the LLM faces (the 40% pre-digest + the 70% page-compress + the cache-keeper
replay) make REAL `ctx.llm` calls on this rc.1 phone host, verified on the
owner's current phone (with 0.2.22): one active session's data-plane ledger
holds 4383 `provenance:model` rows + 3965 `digest_ref:pre40` LLM digests
(natural-language key-fact summaries from the 40% pre-digest face) + a
cache-keeper heartbeat that actually called the LLM (a `beat` with `ok:true`,
streaming chunks `block-start / reasoning-delta / usage /
finish:max-tokens`). A 1-token real call to the configured provider (e.g.
`agnes` via `api.riway30.com`) returned 200. The deterministic floor is only
the transient-miss fallback, never a generation limit. This note ships in the
DSHGO tarball (the overlay README is copied into the dshgo package by
build-dshgo.mjs).

NO shell/Go change — the 4 scd binaries are UNCHANGED (REUSED from 0.2.17,
byte-identical) + the shell is the 0.2.23 shell. The dev-tree source is
`747d6ac` (the dshgo overlay README commit). Everything else inherits 0.2.23.

## 0.2.23 — 2026-12-02 (the README rc1host empirical footnote + the build now ships the current README; published on the releases branch)

Owner 2026-12-02: added the 2026-12-02 ledger LLM-trace empirical footnote to
the README's rc1host section — the owner verified on the current rc.1 phone
proot (with dsh-supercompress 0.2.22) that one active session's data-plane
ledger holds **4383 `provenance:model` rows** + **3965 `digest_ref:pre40` LLM
digests** (natural-language key-fact summaries from the 40% pre-digest face)
+ a cache-keeper heartbeat that actually called the LLM (a `beat` with
`ok:true`, streaming chunks `block-start / reasoning-delta / usage /
finish:max-tokens`). The LLM faces are decisively live on this host; the
deterministic floor is only the transient-miss fallback.

**Build fix (also this release):** the dist build was copying the README from
the frozen 0.2.9 base (`$B/README.md`), so the "rc.1 ⇒ no LLM is not a hard
rule" correction had never actually shipped in any tarball. The build now
copies the CURRENT dist-repo `README.md` (`$DISTDIR/README.md`), so the
README in the tarball tracks the dist repo.

NO shell/Go change — the 4 scd binaries are UNCHANGED (REUSED from 0.2.17,
byte-identical) + the shell is the 0.2.22 shell (the 7 wrong-claim
corrections). The dev-tree source is `c413773` (the README commit).
Everything else inherits 0.2.22.

## 0.2.22 — 2026-12-02 (corrected the 7 wrong "rc1host/rc.1 = no LLM" generation claims; published on the releases branch)

Owner 2026-12-02: the owner verified that the rc.1 phone host DOES expose a
live LLM (the dsh-llm runtime + a configured provider, e.g. agnes via
`api.riway30.com`; a 1-token real call returned 200 + 80 tokens). So the LLM
faces make REAL calls on this host — they are NOT "floor-only on rc1host".
The floor (the 0-LLM deterministic fallback) is a RUNTIME condition (the host
LLM transiently unavailable / no resolvable route / the llm token not
registered), NOT a generation limit (the rc.1 host ships dsh-llm +
dsh-token-meter, see llm-guard.js).

Corrected the 7 wrong-claim sites (COMMENT + TOOL-DESCRIPTION ONLY — zero
behavior change; the 4 scd binaries are UNCHANGED, REUSED from 0.2.17):

1. `engine-bare.js` (3 sites): "rc.1 floor: no tokenMeter/llm DI tokens" ->
   "token-absent floor (a runtime condition, NOT a generation guarantee)".
2. `bundle.js` (3 comments + the `sc_drill` [route-d] tool description): "the
   rc1host host generation" was listed as a floor cause; reworded to "a
   transient miss / no resolvable route / the host did not register the llm
   token — NOT a generation guarantee; a host may have a live LLM".
3. `compaction.js` (1 site): the bare engine's 0-LLM summarizer is a runtime
   fail-open floor, not a generation limit.

The dev-tree source is `32f70a8`. Everything else inherits 0.2.21.

## 0.2.21 — 2026-12-02 (the 2 dead ledger-face params off the card; published on the releases branch)

Owner 2026-12-02, the `Ledger checkpoint every 有这个功能？` question: the
ledger instruction face is fully RETIRED on this generation (the B-tier
bare engine has no consumption points; the `client.ledger("instruction")`
op is gated behind the retired `enableLedger`, off + already off the card in
0.2.20). So its two remaining parameters are dead knobs too:

1. **`ledgerGoal` (the 台账 goal)** — off the card.
2. **`ledgerCheckpointEvery` (the ledger checkpoint cadence)** — off the
   card.

Their row-config read paths stay in the logic (the retired `enableLedger`
branch's `goal:` / `checkpointEvery:` fields — a set value is a harmless
no-op; the branch never runs). The Go data plane's `NewLedger` /
`CheckpointEvery` cadence STAYS (it is real; only the shell trigger is
retired). Consistent with the 0.2.20 `enableLedger` cleanup.

SHELL-ONLY (the bundle.js schema) — the Go daemon is UNCHANGED, so the 4
scd binaries are REUSED from 0.2.17 (the per-session compact ledger,
byte-identical). The dev-tree source is `e5e164f`. Everything else inherits
0.2.20.

## 0.2.20 — 2026-12-02 (the 起居郎 settings-card round 2; published on the releases branch)

Owner 2026-12-02, second pass on the app-native 起居郎 settings page:

1. **The RETIRED item is off the card.** `enableLedger` (the B-tier
   bare-engine zero-consumption dead knob, retired 2026-11-24) is removed
   from the schema (its row-config read path stays in the logic as a
   harmless no-op). The client.js web card already hid it; the app-native
   card is schema-driven, so it came off by removing the schema field.
2. **`ledgerGoal` (the 台账 goal) gained a 中/EN description** (the pinned
   top-level goal the ledger instruction face books under; it had none).
3. **`ckProviders` (the prefix-cache keepalive provider route keys) gained a
   中/EN description** (EMPTY = the face is inert; it had none).

SHELL-ONLY (the bundle.js schema) — the Go daemon is UNCHANGED, so the 4
scd binaries are REUSED from 0.2.17 (the per-session compact ledger,
byte-identical). The dev-tree source is `036f5bd`. Everything else inherits
0.2.19.

## 0.2.19 — 2026-12-02 (the 压缩台账 actually captures the 50% band's evictions + writes the per-session path; published on the releases branch)

Owner 2026-12-02 follow-up: the 压缩台账 panel showed 无 even after the 50%
band fired. Two gaps:

1. **(A) The 50% band's host-window evictions never fed the compact
   ledger.** The `_evictHostP1P2` seam (the 50% band) backfilled the 砍中间
   stub into the host window + the original went to the data-plane ledger
   (sc_drill recall), but the compact.json host-consumer face only staged
   the data-plane distill's evictions (`dist.evicted`), which had none (the
   data-plane ledger was under capacity). Now `_evictHostP1P2`
   (engine-core.js) stages the evicted span's deterministic 砍中间 stub into
   the per-conversation compact.json via
   `client.compactLedger("append", { text, session })` after the backfill
   (0-LLM, fail-open).
2. **(B) The compact-ledger session key was empty.** The compaction gate's
   `session/event` session has no `.id`, so `compactLedgerStage` wrote the
   legacy GLOBAL `session.jsonl.compact.json` (which the ctx panel does NOT
   read). Now the shell tracks `activeSessionKey` from the `session/created`
   handler (whose session carries the host `.id`) and passes it as the
   `sessionKeyOverride` to `compactLedgerStage`, so it writes
   `sessions/<sid>.jsonl.compact.json` (the per-conversation path the ctx
   panel reads).

SHELL-ONLY (bundle.js + engine-core.js) — the Go daemon is UNCHANGED, so
the 4 scd binaries are REUSED from 0.2.17 (the per-session compact ledger,
byte-identical). The panel pkg versions are unchanged (native 0.3.1, ledger
0.1.1, published on 0.2.17). The dev-tree source is `673aaa6`. Everything
else inherits 0.2.18.

## 0.2.18 — 2026-12-02 (the 起居郎 settings-card cleanup; published on the releases branch)

Owner 2026-12-02, on the app-native 起居郎 settings page (the 4 asks):

1. **Why the waterline (band) toggles looked OFF by default.** The
   `enableBand90/70/50/40` schema fields had NO `.default()`, so the card
   rendered the untouched/undefined field as OFF — misleading, because the
   engine actually runs ALL-ENABLED when a field is untouched. They now gain
   `.default(true)`, so the card shows ON (matching the engine's all-enabled
   module default).
2. **The thresholds are grouped under their band gates.** `t90` now follows
   `enableBand90`, `t70` follows `enableBand70`, etc. (was the four `t*`
   fields up top, then the four `enableBand*` — now each threshold sits
   under its gate).
3. **The 2 deprecated settings are off the card.** `capacityTokens`
   (superseded by `capacityRatio`) + `enableTiering` (superseded by
   `enable40PreDigest`) are removed from the card. Their row-config read
   paths stay in the logic (old rows still load; the engine reads `config`
   directly), so back-compat holds.
4. **中/EN descriptions added** to every `t*` + `enableBand*` field (they
   had none, so the card showed no help text).

SHELL-ONLY (the bundle.js schema) — the Go daemon is UNCHANGED, so the 4
scd binaries are REUSED from 0.2.17 (the per-session compact ledger,
byte-identical). The panel pkg versions are unchanged (native 0.3.1,
ledger 0.1.1, published on 0.2.17). The dev-tree source is `0afc072`.
Everything else inherits 0.2.17.

## 0.2.17 — 2026-12-02 (the 压缩台账 per-conversation + the 账本 P1 marker-exclusion; published on the releases branch)

Owner 2026-12-02 window-cooling follow-up (two panel data bugs, both on the
phone ctx / 账本 panels):

1. **The 压缩台账 is now per-conversation.** The compact.json sidecar was the
   LEGACY GLOBAL `session.jsonl.compact.json` (one per daemon, shared across
   every session — so the ctx panel's per-session read always found nothing
   and showed empty). The Go daemon now keys the compact ledger by session
   (`st.compactLedgers` map + the `CLSession` payload field; the shell
   `compactLedgerStage` passes the session) and writes
   `sessions/<sid>.jsonl.compact.json` (the `ShardStore.
   CompactLedgerPathForSession` splitext single-source, matching the ctx
   panel's per-session read). An empty session keeps the legacy global
   sidecar (backward compat). The 4 scd binaries are REBUILT (this change).
2. **The 账本 panel P1 count is no longer inflated.** `ledger.js` counted
   EVERY row with a tier, including the 3234 `digest-ref` apply-key marker
   rows (so P1 read 3599 instead of the 365 real segments). It now counts
   only `kind === "segment"` rows, aligning with the 0.2.15 ctx panel P1
   count fix.

The panel pkg versions bump: **native 0.3.0 → 0.3.1** (the ctx.js
`sessions/<sid>.jsonl.compact.json` path fix) + **ledger 0.1.0 → 0.1.1**
(the ledger.js P1 marker-exclusion). The dev-tree source is `8a13e1c`.
Everything else inherits 0.2.16.

## 0.2.16 — 2026-12-02 (the 50% band host-side P1/P2 eviction seam; published on the releases branch)

Owner 2026-12-02 "window-cooling alignment": the P5 50% band **NOW evicts P1/P2
from the HOST context window** (the `_evictHostP1P2` seam — a 0-LLM deterministic
landmark-stub fold), cooling the host window at the 50% band instead of deferring
to the 70% LLM band / 90% handoff / host backstop. `selectCompactableRange`
(retain-tail + the `first` p-anchor protection) selects the P1/P2 span; a head +
砍中间 marker + tail stub points to the durable data-plane ledger (the `sc_drill`
point-fetch recall); `backfillCompressedPage` replaces the span in-place (the
system node0 + the retain-tail survive, red lines 1/2/7). The 50% band
(`_bandDistillLedger`) now returns the host `CompactionResult` (`band: 50-evict`),
no longer always-null (supersedes the 2026-11-30 "50% band returns null" ruling).
**SHELL-ONLY** change (`engine-core.js` + the 50% band wiring + the tests, dev-tree
`2403cdf`) — the Go daemon is UNCHANGED, so the 4 scd binaries are REUSED from
0.2.15 (byte-identical, `releases/scd-*` untouched). The live verification:
`ledger-audit.jsonl` `c-band-50-evict` — the 50% band evicted 229 turns from the
host window (0-LLM, 134663 tokens freed). Everything else inherits 0.2.15.

## 0.2.15 — 2026-12-02 (the P1/P2 eviction band 50% + the P0 north-star late eviction; published on the releases branch)

Owner 2026-12-02 ruling (the "cool-window" eviction design): the P1/P2 tier
band moves **75%/65% → 50%** (reusing the Go 4-band system 40/50/70/90, NOT a
new waterline; the 90% P0 overflow band is kept; the 50% band is no_gate =
evict P2/P1 at the 50% waterline). P1/P2 are process state — evict EARLY to
keep the window small (even a prefix-cache READ token is billed), the evicted
segments fold to recallable 砍中间 stubs in the compact ledger.

The **P0 north-star late eviction**: the R3 escape-hatch pressure line
(ForceRatio) was a stale 0.75 orphan waterline (tied to the retired 75% gate
band). P0 is the model's "north star" (the user instructions / goal /
decisions) — evicting P0 EARLY risked the model **losing direction** (the P0
folds to a 砍中间 stub, but the model must actively recall it). So P0 stays
resident until the window is TRULY over-pressured: **ForceRatio 0.75 → 0.90**
(AT the 90% P0 超压 band). The R3 escape-hatch is now a redundant safety net
AT the 90% line (the normal 90% band already evicts P0 there; R3 adds the
resend-storm cooldown). All three waterlines (50% P1/P2, 90% P0, 90% R3) sit
on existing Go 4-band lines — no new waterline.

Also: the **ctx panel P1 count fix** — the `readScLedger` tier counts + the
账本 segment count included the `digest-ref` apply-key marker rows (the Go
Replay `continue`s them, they are NOT live segments): the panel showed P1
2471 but the store only had ~320 live P1 (the 2351-marker bloat). Now the
tier counts + the 账本 segment count are honest.

The **head80 → 砍中间 landmark doc retirement**: the head80 (single-end
80-char prefix) was retired in 0.2.8 (the dual-end 砍中间 landmark
`head24…（中省略）…tail24` via `store.landmarkStub`), but many code comments +
the model-facing tool descriptions still said "head80" as the eviction
placeholder. This sweep updates the eviction-placeholder "head80" references
to "砍中间 landmark" across the Go code + the shell JS (the LEGACY mentions —
"pre-0.2.8 rows may carry the legacy head80 stub" / the "head80-everywhere"
owner-ruling name — are kept). Documentation-only: no functional change.

The 4 scd binaries are REBUILT (the 50% P1/P2 band + the ForceRatio 0.90).
Everything else inherits 0.2.14.

## 0.2.9 — 2026-12-01 (the retrospective cleanup; published on the releases branch)

The 2026-12-01 global retrospective. Two **recall data-plane correctness bugs**
fixed, the **砍中间 unification completed** on the shell, dead code / stale
comments swept, and **security hardening**.

**Correctness (the two real bugs):**
- The ⑥ reuse-drift guard (`reuseDataDrifted`) was a no-op on the **in-process**
  reuse path: it asserted `data["hits"]` as `[]any` only, but the in-process
  reuse state carries `[]map[string]any` — so a P1→P2 demotion or a reopen
  stale-mark between two same-process recalls was NOT re-validated. Now
  dual-shape (mirrors `capRecallHits`).
- The cap **aliasing poisoned the in-memory reuse state**: `st.reuse.Data`
  aliased `r.Data`, and `capRecallHits` mutated the shared hit maps in place —
  a later cap-off reuse replayed the CAPPED text + `truncated`, violating the
  "the cap is a REPLY-VIEW; the reuse state stays uncapped" contract. The reuse
  state is now a deep copy (`cloneReuseData`).

**砍中间 unification completed on the shell** (0.2.8 only covered the Go
daemon's evict stub): the shell `compactLedgerStage` no-LLM / digest-miss floor
now emits the dual-end landmark (`kanChūkan`, replacing `raw.slice(0,80)`
head80); the model-facing `sc_drill`/`sc_digest` tool descriptions, the
`client.js` card hints, the P5 brief §5-A, the `DETAIL` docs, and the
`predigest.test` renderer mirror all reworded head80 → landmark (pre-0.2.8 rows
may still carry legacy head80 stubs on disk).

**Dead code + stale comments cleaned:** the removed-rerank leftovers
(`allStrings`/`isDigits`/`sortedStrings`/`equalSorted`/`equalInts` + the
`sort` import, the duplicated unreachable `return` in `facePlan` tier), the
stale "rerank" / "ready:head80" doc comments (Go + shell + DETAIL), the stale
`rerank.js`/`recall-inject.js` `files`-array entries, the `parseBatchDigest`
negative-`expected_count` clamp (would panic → now the empty floor), and the
`scd-crash.jsonl` marker `0644 → 0600`.

**Security hardening:** the build now **pins the base-tarball hash** (a
constant, not the branch's live SHA256SUMS — breaks the poisoned-base chain)
and the installers add **`tar --no-absolute-names`** containment. GPG signing
is a follow-up (no gpg/gnupg on the build host).

**The scd binaries are NEW** (rebuilt from the 0.2.9 dev tree, go1.22.5
cross-compiled, CGO off, stripped static). The 9 tarballs (full x4 / rc1host
x4 / dshgo linux-arm64) + the SHA256SUMS rows are on the releases branch; the
native dshgo panel half stays at 0.1.0 (untouched).

## 0.2.8 — 2026-12-01 (the stub + rerank cleanup; published on the releases branch)

The **dead LLM rerank face** is removed: `shell/rerank.js` + the daemon's
`face_plan`/`face_parse` rerank case + `parseRerank` + the rerank-only payload
fields (`FaceHit`/`FaceHits`/`ValidIDs`). The shell auto-recall face it served
was retired 2026-11-27 (`sc_drill` pull replaced it), so the rerank LLM face had
no live caller. The **recall data plane** (`recall.go` + the `recall` command +
the `Query`/`K`/`RerankLowScore` knobs + the reuse sidecar) is **kept dormant**
(the owner's clean sweep retired the face but kept the data plane for parity;
shared core types `Window`/`EstTokens`/`Segment` + the daemon test suite depend
on it).

The in-memory **evict stub is unified** from the legacy single-end `head80`
(80-char prefix) to the dual-end 砍中间 landmark (`head24…（中省略）…tail24`,
owner ruling 2026-11-27): `store.go` `head80()` → `landmarkStub()` (delegates to
`render_ladder`'s `landmark`), the marker `ready:head80` → `ready:landmark` (not
a durable on-disk contract), and `distill.go` `fillDigestStub` + `digestExcerpt`
now use the landmark. This matches the model-visible checkpoint rows (the L1/L0
dual-end 路标) and improves the no-LLM / floor path (where the evict stub is the
only content).

The P5 phone-agent brief gained §5-A/§5-B rulings (drift⑤/semantic⑦ are NOT
introduced — they are the push-recall face's precision companions, but Go push
recall is retired so the main consumer is absent; add-back trigger = a Go
recall/search face or long multi-task phone sessions).

**The scd binaries are NEW** (rebuilt from the 0.2.8 dev tree, go1.22.5
cross-compiled, CGO off, stripped static). The 9 tarballs (full x4 / rc1host x4
/ dshgo linux-arm64) + the SHA256SUMS rows are on the releases branch; the
native dshgo panel half stays at 0.1.0 (untouched).

## 0.2.7 — 2026-12-01 (the recipe move, owner 2026-12-01 plan 1; published on the releases branch)

The LLM-face **recipe** (the five instruction templates — digest /
batch_digest / tier / rerank / page_compress — plus the reply parse,
scoring and 宁漏勿错 floor rules) moved from the readable shell JS into
the **closed scd daemon**: two new ops (`face_plan` builds the prompt in
the binary, `face_parse` parses the raw LLM reply in the binary; a parse
miss returns the floor decision *inside* the daemon — it never fails
the call). The shell modules (predigest / tiering / tagger / rerank /
page-llm / the bundle's compactLedgerStage) are now thin transports:
send the raw ingredients → call the host `ctx.llm` with the daemon-built
prompt → hand the raw reply back. A recipe-call miss degrades exactly
like an LLM miss (no data drop, no block). The prompts are verbatim
ports of the 0.2.6 shell strings (byte-stable behavior); the Go test
vectors mirror the JS test corpus (`go/daemon/llmface_test.go`).

**The scd binaries are NEW** (rebuilt from the dev tree at `e639fc1`,
go1.22.5 cross-compiled, CGO off, stripped static) — the first binary
change since 0.2.2. The 9 tarballs (full x4 / rc1host x4 / dshgo
linux-arm64) + the SHA256SUMS rows are on the releases branch; the
recipe-leak check (the instruction templates absent from every shipped
JS file, present in the binary) is part of the build. The native dshgo
panel half stays at 0.1.0 (untouched). Installers on `main` gained the
dsh-go spec install location (the phone host auto-registers into
`$DSH_HOME/dsh-go/plugins/` + the web profile, the 0.2.7 commit on
main).

## 0.2.6-dshgo — 2026-11-28 (the dsh-go app-native variant; published on the releases branch)

**Revision 2026-11-29 (owner post-incident):** the shipped
`docs/P5_PHONE_AGENT_BRIEF.md` was missing the DECISIVE step — the engine
is not a self-contained dist (its `engine.js` bare-imports the 4
`@deepseek-ai/*` host packages that live only in the host tree, so a
profile-tree install misses them at startup → `ERR_MODULE_NOT_FOUND` →
the host crash). The brief v2 now mandates the reversible reverse-symlink
bridge (`<profile>/node_modules/@deepseek-ai` → the host tree) + the
4-package resolution verify gate (any MISS = stop) BEFORE touching the
profile, plus the offline `--dump-config` check, the no-re-fire restart
caveat, the scd-PPid process-tree check, and the bridge-removal rollback.
The tarball was republished (sha256 `2c8f0b39…`, the SHA256SUMS row
updated; the other 8 tarballs are untouched).

**Revision 5, 2026-11-29 (the double-strip cleanup the rev-4 report
flagged):** the main dshgo package now ships **no `dshGo` manifest and no
native subpath row** — the rev-3/4 main package's manifest (panel `sc`,
strip `status`, the `usage.actions` row) could never render on the phone
(the subpath row never associates, rev 4's root cause) yet its
`tappable` strip kept rotating next to the bare package's live one.
The native faces belong to the bare package alone now. The tarball was
re-published (sha256 `903f0509…`): `package.json` loses the `dshGo`
block + the `./dshgo-native` subpath export + the `dshgo-native.js`
file (the `dshgo-view.js` module stays — the card module imports its
`words` set); `cordis.patch.yml` keeps only the curated main row (the
`dsh-supercompress-native` row dropped); the closed `bundle.js` is
**byte-identical to rev 4's** (same base + the same recorded 3-line
tool-card patch, `49582cc1…` — verified by the patch record). The
`usage.actions` trigger now exists ONLY in the bare package. The
releases-branch row was updated in place; the bare native package
(`9473b1d6…`) and every other tarball are untouched.

**Revision 4, 2026-11-29 (owner: the upstream panel fix — the native half
moves to a standalone BARE-NAME package):** the dsh-go bridge's
`NativeCore.locate` associates a module's live panel/strip handlers with
its loader entry's BARE package name — the `limits.js` `PKG` regex
(`^(@scope/)?single-segment$`) rejects multi-segment entry names, so the
official dshgo package's subpath rows
(`@stennyc/dsh-supercompress/dshgo-native`) could never associate: the
manifest's panels silently vanished on the phone ("a panel with nothing
left would vanish", manifest.js). The P5 engine subpath row is a
different path (a Cordis class plugin, not bridge-discovered) and stays
as is. The fix ships a new platform-independent artifact:

- **`dsh-supercompress-dshgo-native-0.1.0.tar.gz`** (releases branch,
  sha256 `9473b1d6…`, the SHA256SUMS rows added) = the standalone npm
  package `@stennyc/dsh-supercompress-dshgo` (bare name → the bridge
  discovers it): its own `dshGo` manifest + `lib/index.js` entry
  (zero deps, node builtins) registering **panel `sc`** (the existing
  per-chat + today stats, 立即压缩 + 复制统计), **panel `ctx`** (NEW:
  the context window water level `surfaceTokens/contextWindow` live from
  the host's `session_projcache` + the P5 auto-compact trigger line
  (`min(0.95·window, window−65536−32768)`, the phone preset-ptc
  values) + this chat's compact count + token breakdown + the scd
  daemon status (`/proc` scan) + a 立即压缩 primary button + 刷新),
  **strip `status`**, and the **`usage.actions` row** (rev 3, kept for
  newer apps). Install alongside the main package:
  `dsh plugin --profile <phone-profile> add <extracted-dir>`; the closed
  main dist tarballs are untouched (their subpath rows stay inert).
  Verified: the official kit `check.mjs --load` on the tarball — every
  placement × locale 能显示, no issue lines (the owner's §5 gate).
  The full dev shell suite is 289/289.

**Revision 3, 2026-11-29 (owner: the 压缩 trigger moves off the
composer capsules into the 用量 modal):** the two static capsules
(「立即压缩」composer row + 「压缩本会话」session 信息行) are REMOVED;
the trigger is one copy-style text row「压缩本对话」in the host's usage
sheet (the 用量 modal, tap the context ring), under the usage sections,
tapping it runs the host's `/compact` in this conversation (the same
static `command` effect — no engine round-trip; with the P5 takeover it
is the 0-LLM ledger path). This needed a new native surface, so the
dsh-go app gained the `usage.actions` contributes surface end-to-end
(the app's usage-sheet row renderer + the 设置 surface switch「用量操作」,
the bridge's surface registry/limits/label cap 24, the plugin-kit
schema + the `NEWER_SURFACES` degradation list, and `DshGoSurfaces.all`
so the app advertises it in its caps). Older apps that don't draw the
surface simply ignore the key — the panel's「立即压缩」button and the
status strip are unchanged. The tarball was republished (sha256
`91486dea…`, the SHA256SUMS rows updated — including a dshgo row added
to `.staging/SHA256SUMS` and the stray `.staging/SHA256SUMS.dshgo-new`
scratch file removed; the other 8 tarballs are untouched).

The **dshgo variant** converts the rc1host phone build into the **dsh-go
app's native plugin format** (per the dsh-go plugin-dev reference: the
`package.json` `dshGo` manifest + the standalone native-half module + the
tool cards, with the web client island as the fallback carrier):

- **Native panel `sc` (压缩状态)**: this chat's compact count + token
  totals + today's tokens, a primary「立即压缩」button (the effect
  whitelist's `command` effect runs the host's `/compact` in the current
  conversation — with the P5 takeover it is the 0-LLM ledger path) and a
  copy-summary button. Placements: 对话详情「插件」页签 / 聊天页弹层 /
  全部功能.
- **Native composer strip `status`**: `压缩 N · <tokens>` one short line
  above the input.
- **Usage-sheet row** (rev 3):「压缩本对话」— one copy-style text row in
  the host's 用量 modal (the `usage.actions` surface; tap runs the
  host's `/compact` in this conversation, a static effect, no engine
  round-trip). The rev-1 static capsules「立即压缩」/「压缩本会话」were
  removed by the owner's request (rev 3).
- **Tool cards**: `sc_drill` / `sc_digest` results draw native cards
  (the row keyValue + the short body + the route-d hint) on every host
  (the card rides the conversation log) via `output.presentationMeta`
  `"dsh-go/view"`.
- **Data source**: the host's own session events only (`assistant/message`
  usage + `compaction/start`) — no daemon coupling, no new file artifact
  on the phone (the in-memory "today" ledger resets on an engine restart,
  by design).
- The native half is a **standalone Cordis module** (`dshgo-native.js`,
  its own patch row → subpath export `./dshgo-native`, the P5 engine-row
  pattern) — the closed dist's `bundle.js` stays byte-identical apart
  from the 3-line tool-card patch recorded in the package's
  `release-dshgo.json`. Without the dsh-go bridge the module is inert.
- P5 engine takeover remains the phone agent's profile-layer step
  (`docs/P5_PHONE_AGENT_BRIEF.md`, shipped in the package).

Built by the packager `build-0.2.6-dshgo.sh` (the dev tree's
`scripts/build-dshgo.mjs`: the rc1host tarball + the `shell/dshgo-overlay`
package + the native modules + the anchor-asserted card patch →
`dsh-supercompress-0.2.6-dshgo-linux-arm64.tar.gz`, staged in `.staging`
+ PUBLISHED on the releases branch). The rev-4 bare native package is
built by `scripts/build-dshgo-native.mjs` →
`dsh-supercompress-dshgo-native-0.1.0.tar.gz` (platform-independent: no
daemon inside). Install: `install.sh 0.2.6 dshgo`
on the phone (the phone-only guard is enforced by the installer), then
`dsh plugin --profile <phone-profile> add <the extracted bare package>`
for the rev-4 native half.
Verification: the shell suite 276/276;
`check.mjs` exit 0 on the built package (manifest + the six panel
placements × locales render); `check.mjs --load` loads the patched
`bundle.js` (sc_drill / sc_digest registered).

**Provenance gap found (pre-existing, the base rc1host tarball)**: its
`release.json` records the commit-pinned daemon sha (`e64c4ffa…`) but the
tarball's `bin/scd` is the dist repo's current `releases/scd-linux-arm64`
(`c76d0225…`, the render-ladder demote-wash hardening build) — the dist
packer re-materializes `bin/scd` at pack time without refreshing the
`binaries` map. Recorded in every dshgo package's `release-dshgo.json`.

## 0.2.6 — 2026-11-28

**The variant branch** (owner 2026-11-28: "你需要分支，手机端和本地宿主版本不一样，
呈现方式不一样"). The 0.2.5 "align the defaults" was a **unified** approach that
wrongly conflated the two host generations:

- The **phone host (rc.1, dsh-go)** renders its settings card as a **GENERATED
  form from the Config schema** (`description`/`i18n`/`hidden`).
- The **local host (rc.5, web)** renders a **HAND-DRAWN card** (`client.js`
  hardcoded fields + its own dictionary) that the shared schema does **not**
  drive ("两者互不驱动").

So a single shared schema default affected the two hosts **differently** (and
the local card-save layer edit broke the local card's mirror). 0.2.6 **branches
by dist variant** instead:

- The **shared schema reverts to NEUTRAL** (the 0.2.5 align-defaults undone:
  `useLedgerSummarizer` / `renderLadder` / `enableLedger` default OFF,
  `enableBand40` no default, `cacheKeeper` default OFF, engine
  `thresholdRatio 0.8` / `headroomTokens 65536` / `retainRatio 0.16`).
- The **RC1HOST variant** ships the curated PC settings as a **NON-EMPTY
  config** (`useLedgerSummarizer` / `renderLadder` / `enableLedger` ON,
  `enableBand40` OFF, `cacheKeeper` ON-inert) — the phone's generated card picks
  them up directly, so a phone installing 0.2.6-rc1host starts aligned with the
  PC.
- The **FULL variant** ships the **EMPTY config** — the local hand-drawn card +
  its card-save layer are untouched.

The **dead-knob cleanup is KEPT** (generation-agnostic): `capacityTokens`
absent-able (the A2 live capacity reachable), `tierLlmCap` removed, the orphan
`k` key dropped. `enableTiering` kept (a live knob, pinned by test G4). The
P5 engine-tuning block (thresholdRatio 0.95 / headroomTokens 32768 /
retainRatio 0.2 on the engine row) is NOT in the dist config — it is the
profile-layer P5 block the phone agent adds per the self-contained agent brief.

The 0.2.4 per-face graceful LLM/meter access + the 55-band-clean base are
inherited unchanged. The Go daemon binary is UNCHANGED (shell-only change).
Shell: 30/30 test files green.

## 0.2.5 — 2026-11-28

**Defaults alignment + dead-knob cleanup** (owner 2026-11-28: make the current
PC settings the defaults, so the phone / a fresh install starts aligned with the
PC; "全部，除了 provider 和文件路径").

The 0.2.5 shell ships the curated PC settings as the **schema DEFAULTS** — the
shipped config is still `config: {}` (the empty-config philosophy is preserved),
but an empty-config install now resolves to the PC's values:

- `useLedgerSummarizer` / `renderLadder` / `enableLedger` default **ON**
  (the ledger-backed 0-LLM summarizer + the form-ladder render + the live-ledger
  face are the default compaction path; the host LLM stays the fail-open floor).
- `enableBand40` default **OFF** (the 40% pre-digest band off; long pastes wait
  for the 50-90% bands).
- `cacheKeeper` default **ON** — an inert no-op while `ckProviders` is empty;
  activates per provider once a deployment sets `ckProviders`.
- engine `thresholdRatio 0.95` / `headroomTokens 32768` / `retainRatio 0.2`.

**Dead-knob cleanup:**
- `capacityTokens` is now **absent-able** (no schema default — schemastery has
  no `.optional()`; omitting `.default()` makes it unset-able). Previously
  `.default(1000)` kept it permanently set, which — sitting highest in the
  `resolveDistillCapacity` priority chain — dead-coded the **A2 live capacity**
  (host `contextWindow × capacityRatio`). Now absent → env → live ratio → 1000
  floor. The legacy 80%-waterline baseline is retired.
- `tierLlmCap` **removed** from the schema (a pure dead knob — no read sites;
  the per-compact tiering O(N) LLM cap was superseded by the 4-band redesign).

**Deliberately NOT defaulted** (deployment-specific — stay neutral for other
installs, owner: "除了 provider 和文件路径"): `ckProviders` stays `[]`
(per-deployment provider routing), `ledgerGoal` stays `""`, and the file-path
fields (`daemonPath` / `storePath` / `ckAuditPath` / `dshRoot`) keep their
defaults. `enableTiering` is **kept** — it is a live knob (gates the
tiering-ingest face, pinned by test G4), not a dead one.

The 0.2.4 per-face graceful LLM/meter access (gate-only static inject +
`ctx.get` per-face resolution) + the 55-band-clean base are inherited
unchanged. The Go daemon binary is UNCHANGED from 0.2.2/0.2.3/0.2.4 (0.2.5 is a
shell-only change). Shell: 30/30 test files green.

**Phone (rc1host) note:** install the `0.2.5-rc1host` variant to get the aligned
defaults on the phone (the P5 engine-replacement block for the phone's profile
layer is the separate self-contained agent brief, `shell/docs/
P5_PHONE_AGENT_BRIEF.md`).

## 0.2.4 — 2026-11-27

**Per-face graceful LLM/meter access** (owner 2026-11-27: "我认为上 0.2.4 比较
妥当"). 0.2.3 works on the phone, but its full-face static `inject` is an
**all-or-nothing activation gate**: a profile that fails to resolve any of
`llm`/`tokenMeter`/`tools` leaves the *whole* plugin — including the tools /
route-d face — inactive. 0.2.4 makes the faces per-face graceful:

- The static `inject` is now the **activation gate ONLY** (`["tools"]` bundle /
  `["sessions"]` engine — always present), so the data-plane / tools / route-d
  face is **never** taken down by a missing optional token.
- `safeLlm` / `safeTokenMeter` resolve the LLM + meter faces **per-face** at the
  call site via the DI container lookup `ctx.get("llm")` / `ctx.get("tokenMeter")`
  (the host-registered service, independent of the static inject — the same
  pattern `dsh-token-meter` itself uses), with a property-read fallback. Both
  floor deterministically to `undefined` when a token is genuinely absent.
- **One shell now serves every host generation** (the host-generation split is
  gone); the variants differ only in the `engines.dsh` gate (rc.5 vs rc.1) + the
  release.json label. The Go binary is the unchanged 0.2.2/0.2.3 55-band-clean
  one (Go `6b0a045`).

## 0.2.3 — 2026-11-27

**The rc1host variant gets the FULL inject face** (owner 2026-11-27: "你查了
deepseek harness rc1 了？没有替代方案？" → correction). The earlier claim that
the rc.1 host lacks the `llm`/`tokenMeter` DI tokens was **unverified / wrong**:
the rc.1 host ships `@deepseek-ai/dsh-llm` (registers `ctx.llm`) +
`@deepseek-ai/dsh-token-meter` (registers `ctx.tokenMeter`), so the phone **can
run the full feature set without a host upgrade**.

- **RC1HOST variant**: now carries the full inject face
  (`inject=['llm','tokenMeter','tools']`, `isLegacyInject=false`) + the rc.1
  gate (`engines.dsh >=0.2.2-rc.1`). The 40% pre-digest LLM face + window
  compression run on rc.1 when the host resolves `ctx.llm` / `ctx.tokenMeter`;
  they floor deterministically only if a token is absent (the `safeLlm` /
  `safeTokenMeter` guards). `route-d` (`sc_drill [route-d]` + `sc_digest`,
  marker `pre40`) remains the LLM-digest floor when `ctx.llm` is unavailable.
- **CAVEAT** (documented in release.json): the static `inject` is an
  all-or-nothing activation gate — if the phone's rc.1 profile does **not**
  resolve all three tokens, the whole plugin (including the tools face) stays
  inactive; verify on-device that the plugin activates + the LLM face works.
- The shell + Go binary are **unchanged from 0.2.2** (the 55-band / llm55
  cleanup; dev `67e28ad` + `61424a4`, Go `6b0a045`). Only the rc1host variant's
  inject face is opened.

## 0.2.2 — 2026-11-27

The retired **55-band / llm55 legacy fully cleaned up** (owner 2026-11-27 全清:
"llm55 不是已经弃用了吗？怎么没有清干净"). The 55-band LLM digest face was
retired at the 4-band redesign step 3 (consolidated into the unified 40%
pre-digest face, marker `pre40`) but the residual stayed; it is now removed
end-to-end, and 0.2.1's flaw (building the route-d back-fill on the deprecated
`llm55` marker) is fixed.

- **shell (dev tree `67e28ad` + `61424a4`)**: the `enable55Band` schema key +
  the `emit55BandDigests` face + the dead `_upgrade55Band` engine method + the
  `DASHSC_55BAND` env key + the `_resolveEnable40PreDigest` legacy fallback leg
  are all removed; the retired 55% waterline 3rd `distill` arg (`enable_band_55`)
  is dropped (the signature is now `distill(cap, degraded, cooldown)` — which
  also fixes a cooldown-alignment slip the 3rd-arg removal had introduced).
- **Go (dev tree `6b0a045`, 4 binaries rebuilt)**: the 55% band block
  (`EnableBand55` + the deterministic 55% eviction waterline + the `DigestEmitCb`
  LLM upgrade + the `ready:llm55` marker) is removed from the data plane; the
  55% eviction now falls to the 50% band. `go test -count=1` all green.
- **route-d (0.2.1's flaw fixed)**: the `sc_drill` `[route-d]` directive + the
  `sc_digest` back-fill tool now stamp the **canonical `pre40` marker** (the
  unified 40% pre-digest face's marker), NOT the deprecated `ready:llm55` —
  so the model back-fill is consistent with the current face across all
  host generations.
- The rc.1-host generation-tolerance + namespace-import + schemastery-probe +
  empty-config fixes + the route-d channel carry over from 0.2.1.

> **Net effect:** the `rc1host` 0.2.2 build loads + activates + no-crash on the
> rc.1 phone host (as 0.2.0/0.2.1); the data-plane faces run; when a host LLM
> is unavailable an evicted P1/P2 row's digest is the compact-time head80
> placeholder and the agent model back-fills it via `sc_digest` (the data plane
> stamps `digest_ref='pre40'`). For the FULL feature set (window compaction +
> LLM digest/tiering) use the `full` variant on an rc.5+ host.

## 0.2.1 — 2026-11-27

The route-d LLM back-fill channel (owner 2026-11-27, ported from the filemem
handoff floor — KB `4e5a93ef` / filemem commit `3c9fd7d`), so an rc.1 host
(no `llm` / `tokenMeter` DI tokens) can still obtain LLM digest quality: the
LLM work is done by the **calling model** (already running on the host's own
provider) and written back through the existing data-plane `digest` face. No
host LLM API, no key management, universal across host generations; the
deterministic head80 floor stands when the model skips. Shipped as both
variants (`full` + `rc1host`, 4 unix targets each).

- **`sc_drill`**: on the floor (`safeLlm(ctx)` undefined — the rc1host host
  generation or a transient miss) an evicted P1/P2 row's response carries a
  trailing `[route-d]` model_directive naming the `sc_digest` channel + the
  canonical `digest_ref` marker. Suppressed with `ctx.llm` present (the 55-band
  face auto-upgrades there) and on P0 rows (kept, no digest placeholder).
- **`sc_digest`** (new agent tool, both variants): the model writes
  `{ sha16, digest }` and the data plane (the Go `digest` cmd: `SetDigest` +
  the durable digest-ref marker) stamps the segment's `digest_ref` to
  `ready:llm55` (the 55-band face respects it; the marker survives a daemon
  restart). Fail-open: an unknown handle is reported, not thrown.
- The Go daemon binary is **UNCHANGED** (the channel reuses the existing
  `digest` IPC; the 0.1.0/0.2.0 stripped `scd` is re-materialized as-is).
- Source: dev tree commit `3ff93c6` (the 0.2.0 generation-tolerance commit
  `03f46f8` + the route-d port). 247 shell tests pass (242 + the 5 route-d
  cases).

> **Net effect for the phone (rc.1):** the `rc1host` 0.2.1 build loads +
> activates + no-crash (as 0.2.0) **and** — via route-d — the agent model can
> author LLM digests on its own provider and persist them (the data plane
> stamps `digest_ref=ready:llm55`). The automatic window compaction still
> requires an rc.5+ host (no `tokenMeter` on rc.1); use the `full` variant
> there.

## 0.2.0 — 2026-11-27

Host-generation tolerance (owner: the phone rc.1 host's 0.1.0 install
failed to load). The 0.1.0 build was cut against the rc.5-generation
`@deepseek-ai/dsh-tools`, whose export table has
`ToolContextUnavailableError`; the rc.1 host generation (the dsh-Go phone
proot) lacks that export, so 0.1.0's static named import threw a load-time
`SyntaxError` and the plugin entry never activated on the phone. 0.2.0
ships **two host-generation variants** (the KB tutorial's 双代际 build,
`isLegacyInject` switched by the esbuild `--define __SC_LEGACY` fold):

- **`full`** (`dsh-supercompress-0.2.0-full-<plat>.tar.gz`,
  `engines.dsh >=0.2.2-rc.5`): the rc.5+ host. Every face active — window
  compaction + LLM digest/tiering/rerank + all data-plane.
- **`rc1host`** (`dsh-supercompress-0.2.0-rc1host-<plat>.tar.gz`,
  `engines.dsh >=0.2.2-rc.1`): the rc.1 phone host. `bundle.js` now
  namespace-imports `dsh-tools` and feature-detects
  `ToolContextUnavailableError` (falls back to
  `ToolExecutorUnavailableError`); the bundle declares `inject=["tools"]`
  and the engine `inject=["sessions"]` (the DI tokens the rc.1 generation
  resolves); every `ctx.llm` / `ctx.tokenMeter` access goes through the
  `llm-guard.js` `safeLlm` / `safeTokenMeter` try/catch accessors. Since
  rc.1 resolves no `llm` / `tokenMeter` tokens, the LLM + meter faces run
  their coded deterministic floor here — the data-plane faces (ledger /
  recall / `sc_drill`) stay active, and no face crashes.
- JS runtime: 22 modules (the 0.1.0 closure + the new `llm-guard.js`) +
  `client/`. The Go daemon binary is **unchanged from 0.1.0** (the fix is
  shell-only) and re-materialized per target as-is.
- The installers (`install.sh`, `install-node.mjs`) auto-detect the host
  generation (`dsh --version` → rc gen < 5 ⇒ `rc1host`, else `full`) and
  fetch the matching variant; pass the variant explicitly to override
  (the phone proot: `rc1host`).

> **If you want the FULL feature set (window compaction + LLM digest) on the
> phone, the rc.1 host cannot provide it** — rc.1 has no `tokenMeter` /
> `llm` DI tokens. Upgrade the phone host to rc.5+ and use the `full`
> variant; the `rc1host` variant is the no-crash data-plane fallback for
> staying on rc.1.

## 0.1.0 — 2026-11-27

Initial closed-source distribution build.

- Four daemon targets: `linux-x64`, `linux-arm64`, `darwin-x64`,
  `darwin-arm64` (Go `CGO_ENABLED=0 -trimpath`, static on linux; built from
  the dev tree at commit `945f2ce` + the in-flight render-ladder
  demote-wash hardening — see `release.json` for the full provenance).
- JS runtime: the import-closure of the built shell (21 modules +
  `client/`), no source, no tests.
- `bundle.js` dist-only modification: the schemastery config-schema import
  fallback probes the running node's global install prefix instead of
  hardcoding the build machine's nvm path (see `release.json`
  `dist_only_modifications`).
- The shipped `cordis.patch.yml` row mounts the bundle with an empty
  config (schema defaults); the owner-deployment overrides live only in
  the private dev tree.
- Windows is unsupported (the daemon's `syscall.Flock` write gate is
  Unix-only) — no `windows-*` target ships.
