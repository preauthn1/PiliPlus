# PiliPlus Android TV 可用性改造 PLAN

审计对象：`preauthn1/PiliPlus` @ `e5dfc63`（Flutter Bilibili 客户端，v2.1.0+1，Dart 1297 文件 / 42.5 万行）
审计日期：2026-11-28
结论定性：**该 App 目前基本没有 TV 适配**。除了播放器内一套面向"桌面键盘"的快捷键，整条链路（打包声明、焦点、遥控器语义、返回栈、布局密度、触控依赖）都按手机/平板设计。下面是把它做成"遥控器可用"的完整修改计划。

---

## 一、审计证据（现状事实）

### 1. 打包：TV 启动器直接不可见（最高优先）
`android/app/src/main/AndroidManifest.xml` 实测：
- **无** `<uses-feature android:name="android.software.leanback">`
- **无** `android:banner`（Leanback 启动器要求 320×180 横幅）
- **无** `<uses-feature android:name="android.hardware.touchscreen" android:required="false">`
- Launcher intent-filter 只有 `category.LAUNCHER`，**没有** `category.LEANBACK_LAUNCHER`
- `package="com.example.piliplus"`（仍是脚手架占位包名）
- 权限含 `WRITE_SETTINGS`、`READ/WRITE_EXTERNAL_STORAGE`，TV 上多余
- `compileSdk=37 / targetSdk=37`

→ 后果：装到 Android TV 上，Leanback 主界面根本**看不到图标**，且因为声明需要触摸屏，部分 TV 会判定不兼容。

### 2. 焦点系统：几乎为零
- `isTV / AndroidTV / leanback / gameButton / FocusTraversalGroup / requestFocusCallback / RawKeyboardListener` 在 `lib/` 下命中数 = **0**
- 全局 `FocusNode` 96 处、`autofocus:true` 仅 39 处，散落、无统一焦点种子/重建机制
- 无"冷启动 seed 首焦点"、无"路由切换后重建焦点"、无"懒加载列表安全遍历"逻辑

### 3. 遥控器键语义：只有播放器内一套，且是键盘思路
`lib/pages/video/widgets/player_focus.dart`：
- ↑/↓ = 音量；→ 长按=倍速、短按=快进；←（未见对称快退，需确认）
- `Space` = 播放/暂停 —— **遥控器没有 Space 键**
- `Enter` = 发弹幕/跳过片段 —— 不是"确认/播放暂停"，与 TV 直觉冲突
- `keyF/keyD/keyP/keyM/keyS/keyL`、`digit1/2+Shift` 全是桌面键盘快捷键，遥控器打不出
- `gameButtonA`、`dpadCenter`、`select` 等遥控器确认键**完全没映射**
- 该 Focus 在播放器 `autofocus:true`，会与页面其它焦点抢占

### 4. 返回键
- `lib/common/widgets/back_detector.dart` 只处理 `Escape`（键盘）和鼠标侧键 `kBackMouseButton`，**不处理遥控器 Back**（Android `enableOnBackInvokedCallback="false"`，走的是 PopScope）
- 全局 `PopScope` 11 处，需逐一核对"Back 只退一级 / 非当前路由不响应 / 播放器 Back 先收起控件再退"

### 5. 布局与导航（有可复用基础）
- `lib/pages/main/view.dart`：**竖屏用 BottomNavigationBar，横屏自动切 NavigationRail**（88 行 `useBottomNav = isPortrait`）。TV 恒横屏 → 会走 Rail，这是 TV 友好的起点，但 Rail 的焦点样式/遍历未按 TV 调。
- `lib/pages/home/view.dart` 用 `TabBar`（顶部标签），遥控器在 Tab 与内容区之间的上下遍历需验证
- 列表以瀑布流/Grid 为主，**焦点项滚动入屏（ensureVisible）命中 = 0**，TV 上滚动列表焦点会跑出可视区

### 6. 触控强依赖（TV 上全失效的交互）
全库统计：`GestureDetector` 299、`onLongPress` 227、`onDoubleTap` 34、`Dismissible` 13、`onHorizontalDrag` 23、`onVerticalDrag` 19、`RefreshIndicator` 68、`PopupMenuButton` 40、`InkWell` 97、`MouseRegion` 7、`hover` 11。
→ 长按菜单、滑动删除、下拉刷新、双击点赞、拖拽进度等在纯遥控器下**无替代入口**，是改造的主体工作量。

### 7. 其它
- 无 TV 检测工具（需新增 `isTV` 启发式：UiModeManager + Leanback feature + 无触摸屏，且"真实 D-Pad 事件"可反向开启 TV 模式）
- 播放器方向锁 `SystemChrome.setPreferredOrientations` 存在，TV 需固定横屏、禁旋转
- 无手机扫码配置入口（TV 文本输入痛，登录/设置需要 QR+手机 console，当前完全没有）

---

## 二、改造 PLAN（按优先级分阶段）

### P0 — 不做就上不了 TV（阻断级）

**P0-1 Leanback 打包**
- Manifest 增 `<uses-feature android:name="android.software.leanback" android:required="false"/>` 和 `<uses-feature android:name="android.hardware.touchscreen" android:required="false"/>`
- MainActivity 的 launcher intent-filter 增 `<category android:name="android.intent.category.LEANBACK_LAUNCHER"/>`（保留原 LAUNCHER，使其手机/TV 双可见）
- 增 `android:banner="@drawable/tv_banner"`（320×180，从现有 app icon 生成，不盗用上游素材）
- 改占位包名 `com.example.piliplus` → 正式 applicationId（注意：改包名影响签名升级，需确认是否全新安装）
- 精简 TV 无关权限（`WRITE_SETTINGS`、外部存储可按 TV 构建裁剪）
- 验证：`aapt dump badging` 确认 leanback-launcher category、banner、touchscreen=false

**P0-2 TV 检测 + 恒横屏**
- 新增 `PlatformUtils.isTV`：组合 `UiModeManager.currentModeType==UI_MODE_TYPE_TELEVISION` + `packageManager.hasSystemFeature(leanback)` + `!hasSystemFeature(touchscreen)`；任一为真判 TV
- 保留"被动 D-Pad 探针"：即使检测为非 TV，收到真实方向/确认键也切 TV 模式（启发式会漏判盒子）
- TV 下锁定横屏、禁止跟随重力旋转

**P0-3 全局焦点基座**
- 冷启动后 seed 首个安全可聚焦控件（NavigationRail 首项），布局未完成时按帧重试，上限 N 帧
- 路由 push/pop 后重建焦点，避免焦点落在 `FocusScopeNode` 空壳
- 焦点遍历前校验 `mounted` + 已 attach 的 `RenderBox` + `hasSize`，懒加载列表用自定义 `requestFocusCallback` 防崩
- 焦点项 `Scrollable.ensureVisible` 滚动入屏（当前 0 处）

### P1 — 遥控器基本可用

**P1-1 重做遥控器键映射（与现播放器键盘快捷键分层）**
- 新增 TV 专用 activation 映射：`select / enter / dpadCenter / gameButtonA` → 当前焦点控件 Activate；播放器内 = 播放/暂停（替代现在 Enter=发弹幕的反直觉行为）
- D-Pad ↑↓←→：列表/网格/Rail 间走焦点（保留 Flutter 默认方向遍历），**仅在播放器全屏态**才把←→接管为快退/快进、↑↓为音量
- 长按 OK：倍速（对齐 B 站手机端 2x 长按习惯）
- 按键去抖/限频：seek、滚动不被 key-repeat 冲爆
- 桌面键盘快捷键（keyF/D/P/M/S/L、Space、数字）保留给桌面/键盘用户，TV 分支不依赖它们

**P1-2 返回键语义**
- `BackDetector` 增加遥控器 Back（`enableOnBackInvokedCallback` + PopScope 统一）
- Back 严格退一级：先关 overlay → 再关 dialog → 再退页面
- 仅 home 根显示"再按一次退出"
- 非当前路由的 Back 监听不响应
- 播放器：Back 先收起控件，再次 Back 才退出；离开播放器后焦点回落到详情页

**P1-3 焦点可见性**
- 全局高对比度焦点描边（TV 观看距离下必须强可见）
- 用 decoration-only 包裹现有可聚焦控件，不新增重复焦点停靠点
- NavigationRail / TabBar / Grid 项统一焦点样式

### P2 — 触控交互的遥控器替代（工作量主体）

**P2-1 长按菜单（227 处 onLongPress）**
- TV 下把长按上下文菜单改为 OK 聚焦后 → Menu 键或"更多"按钮弹根导航器 dialog，autofocus 当前项

**P2-2 滑动类（Dismissible 13 / 水平垂直 drag 42）**
- 滑动删除/操作改为聚焦项上的显式按钮或 Menu 弹窗

**P2-3 下拉刷新（RefreshIndicator 68）**
- TV 下提供显式"刷新"焦点入口（列表顶部可聚焦刷新项 / Menu 刷新），不依赖下拉手势

**P2-4 双击（onDoubleTap 34，如双击点赞）**
- 映射到 OK 双击或长按，播放器双击改用 OK

**P2-5 PopupMenuButton 40 / InkWell 97**
- 确认都能被焦点命中并 OK 触发；PopupMenu 在根导航器打开并 autofocus

### P3 — 布局贴合 TV

- 三档分辨率验证：960×540@2.0、1280×720@1.0（720p 盒子）、4K
- overscan 安全边距；正文 ≥ ~14dp；标题 ellipsis
- Home 的 TabBar 顶栏 ↔ 内容区上下遍历打通，无焦点陷阱/不可达项
- 弱盒子（1–2GB RAM / Mali）：图片 decode 尺寸限制、列表虚拟化、禁 shell 层每秒 setState、缓存有界、controller/timer/stream dispose

### P4 — 手机扫码 console（TV 文本输入痛点）

- 登录（B 站扫码本就是 QR，复用）、服务端/设置项中的 URL/凭据，提供"TV 显 QR → 手机填"路径
- console 走 LAN-only 绑定单个私网 IPv4、单次配对码、会话 token、空闲超时回收；日志里 token 脱敏
- TV 端文本框作为 fallback，兼容 Android TV IME 且不陷焦点

### P5 — 播放器 TV 细节

- 直连/直推/转码选择 + 续播到上次位置
- 音轨/字幕/弹幕用遥控器可选；长按 OK 倍速
- seek 步进随 key-repeat 加速；控件自动隐藏
- 保持 wakelock；错误信息可读可滚动
- 退出播放器后焦点恢复到详情页

---

## 三、验证口径（交付前必须跑）

**静态/构建**（本地，禁 pytest）：
- `flutter analyze`、`flutter test`（仅 TV 相关 widget 测试，bounded）、`aapt dump badging` 核对 leanback/banner/touchscreen
- APK 由 GitHub Actions 出（本地 analyze/test 不等于设备可装），核对签名证书、applicationId、ABI

**TV 回归测试（必写，且 stash 掉 fix 必须失败）**：
1. 无焦点冷启动 → seed 到真实控件
2. 方向键在控件间移动焦点
3. Select/Enter/dpadCenter/gameButtonA 激活
4. 路由/焦点丢失后恢复
5. detached/未布局节点被跳过不抛异常
6. 原生检测 false + 真实 D-Pad 键 → 启用 TV 模式
7. 每条 Rail 路由切换后 primaryFocus 是真实控件而非 FocusScopeNode
8. key-down 打开的 picker 能扛住对应 key-up（不闪退）；home 上压入的页面 Back 能 pop 且不触发退出提示
9. TV 视口渲染无 RenderFlex overflow / 焦点不可见 / 控件被裁剪

**真机待验项**（无法纯静态确认，需实际 TV/盒子）：
- 各品牌遥控器 keymap 差异（部分盒子 OK=gameButtonA）
- Leanback 启动器实际显示图标/横幅
- 弱盒子性能与播放解码

---

## 四、建议执行方式

- 在 `e5dfc63` 开独立 worktree 分支 `tv/usability`，不动主线
- P0→P5 分批提交，每批自带回归测试
- 可将 P2（触控替代，机械量大）委派 Codex 在隔离 worktree 跑，主 Agent 复核 diff + 自跑 gates + 核对 manifest 后再合并
- 全程禁 pytest、禁改签名、禁自动 push；APK 走 Actions 出，核签名后交付

## 五、未决问题（需你拍板）

1. 包名 `com.example.piliplus` 是否改正式？改了签名链会变 → 现有用户需卸载重装，还是保持占位只加 Leanback？
2. TV 构建是独立 flavor（裁权限/裁手机专属功能）还是同一 APK 自适应？
3. 手机 console（P4）是否要做？B 站登录本身是扫码，若只缺"设置项远程填"可缩小范围
4. 目标设备档位：要兼容到 1–2GB 的低端盒子，还是只保主流 4K TV？性能预算差别大
