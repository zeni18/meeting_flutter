# 花选 Flutter 客户端

[项目进度与验收记录](docs/progress.md) · [通话界面预览](docs/progress.md#通话界面) · [后台来电计划](docs/progress.md#后台来电计划)

首版使用 Flutter 3.50.3 和 Dart 3.14.3 开发。默认离线 Mock 模式，在应用内由 Dio 拦截请求，业务功能不依赖服务端。

## 启动

```sh
flutter pub get
flutter run -d chrome
```

Android 设备可以用 `flutter devices` 确认设备后执行 `flutter run -d <设备ID>`。在 Windows 上使用插件需要允许创建符号链接。项目不包含原始参考 APK。

选择「手机号验证码登录」，点击手机号框填入示例号码，勾选演示协议后点击「获取验证码」。输入四位演示码 `1234` 或点击底部演示入口，填满四位后自动提交。演示模式只登录本地示例账号，不发送短信、不创建真实账号。陪伴首页支持筛选、搜索、试听、查看资料、滑动相册和文字私聊。「滴个陪伴」支持发起和取消模拟匹配。房间大厅支持按分类浏览。

进入「房间 → 云朵电台」体验本地语音房。点空麦位可模拟上麦，点自己的头像下麦，右下角礼物可选择接收人、数量和全麦。返回时选「最小化」可从大厅小窗恢复，退出后清空本房间的公屏、麦位状态和心意墙，保留账户模拟余额。本地演示不录音、不连接真实房间，也不产生费用。

Android 和 iOS 支持[语音房与一对一订单语音通话](docs/backend/rtc.md)。同时开启本地业务接口和实时语音开关后，由服务端的 `RTC_PROVIDER` 选择腾讯云 TRTC 或声网 Agora。两家共用一套纯语音界面，客户端只接收短期凭证。

「账号密码登录」只供本地体验。点击手机号或密码框填入示例账号，勾选演示协议后点击登录。该页面不接受真实密码，使用现有 Mock 会话。

用户详情支持横滑封面、点开大图、试听、查看动态和聊天。右上角「更多」可以查看相册。广场支持切换推荐、女生、男生和关注，在推荐页选择话题，并在本机发布文字动态。消息页可查看会话、联系人和未读数。演示语音为合成录音，Mock 头像和相册使用生成的虚构照片。

「我的」可编辑本机示例资料、设置隐私和消费限额、体验充值和钻石兑换、申请陪伴师、管理技能、接单及查看订单。模拟账本、个人设置和发布的动态保存在本机，聊天、关注、点赞和消息角标仍使用内存。请仅使用虚构信息。详见[前端业务流程、运营审核与验收范围](docs/frontend-business-flow.md)。

[原版界面实测记录](docs/ui-audit.md) 列出了雷电模拟器中的布局与当前还原范围。assets/ui 内的部分静态界面素材取自用户提供的参考 APK，供本地对照使用。发布前需确认素材授权。项目不包含原版账号数据和实拍截图。

## 礼物动画

- 进入「房间 → 云朵电台」，长按右下角礼物按钮可演示多人送礼队列，依次播放玫瑰连击、皇冠和流星。演示会更新本房间公屏和心意墙，不扣模拟金币。
- 点礼物按钮可以选择单人或全麦。点「连送」会再次按本次数量赠送，全麦按当前收礼人数计费。同一人连续送相同礼物给同一目标时合并计数，其他礼物排队播放。标有「全 特」的房间礼物会在本机跨页面飘屏，可从消息页的「设置通知」关闭「开启全服特效」。
- 首页和搜索页送花、用户详情页动态送礼、私聊和语音房送礼共用钱包，初始 2026 枚模拟金币。私聊在本地消息发送成功后扣减。单次及单日限额在「我的 → 设置 → 消费设置」调整。点送礼面板的余额可模拟充值，不发起真实支付。

16 个原创动效位于 `assets/gifts`。原生端用 `svga_next`，Web 端按同一时间轴绘制这些文件内的位图轨迹。Web 播放器仅支持本项目生成的格式。系统开启减少动态效果时仅显示静态回执。

运行 `npm ci --prefix tool/backend` 后可用 `node tool/export_gifts.mjs` 重新生成特效。执行 `flutter test test/gift_test.dart test/gift_web_test.dart` 检查送礼和资源。Windows 上可运行 `flutter test test/gift_preview.dart` 导出房间连送画面到 `build/gift-check/frames`。

## 服务端联调

- [已实现的核心接口、两台设备下单和 PostgreSQL 联调](docs/backend/core-api.md)
- [Laravel Go 框架、React 管理后台与本地启动说明](server/README.md)
- [服务端设计、接口与数据表映射](docs/backend/README.md)
- [接口与表对照](docs/backend/operations.md) · [数据字典与分区 ER 图](docs/backend/dictionary.md) · [PostgreSQL 建表脚本](docs/backend/schema.sql)
- [50 张表高清 ER 图](docs/backend/er.png) · [矢量图](docs/backend/er.svg) · [旧库升级](docs/backend/upgrade_03.sql)
- [Flutter 联调接口](docs/backend/preview-app-api.md) · [管理后台接口与登录](docs/backend/admin-api.md)
- [服务端实现说明和验收项](docs/server-api.md)
- [OpenAPI 3.0.3 定义和 JSON 示例](docs/openapi.json)

本地核心联调用 `CORE_API=true`，保留其余模块的 Mock，聊天与 IM 暂不接入。以下参数用于将来整套客户端切换到正式接口。API_BASE_URL 填 HTTPS 源站，不加 /api/v1。

```sh
flutter run -d chrome --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://api.example.com
```

## 核心关系

下图展示基础版本。完整 0.3 设计包含 91 个 HTTP 操作和 50 张表，见[全部业务关系](docs/backend/dictionary.md)。

每个方框列出英文表名和中文表注释。读一条记录能关联多少条目标记录时，看连线靠近目标表的一端。双短线表示恰好一条，圆圈加短线表示零或一条，圆圈加三叉表示零到多条。

<!-- er:overview -->

```mermaid
erDiagram
    accounts["accounts<br/>用户账号"]
    auth_sessions["auth_sessions<br/>登录会话"]
    sms_challenges["sms_challenges<br/>短信验证码"]
    profiles["profiles<br/>用户资料"]
    follows["follows<br/>用户关注关系"]
    profile_labels["profile_labels<br/>用户标签与技能"]
    moments["moments<br/>广场动态"]
    rooms["rooms<br/>语音房间"]
    room_presence["room_presence<br/>房间在线成员"]
    room_favorites["room_favorites<br/>房间收藏"]
    conversations["conversations<br/>双人私聊会话"]
    messages["messages<br/>私聊消息"]
    match_requests["match_requests<br/>陪伴匹配任务"]
    match_candidates["match_candidates<br/>匹配候选人"]

    accounts ||--o{ auth_sessions : "建立会话"
    accounts ||--o| profiles : "建立资料"
    profiles ||--o{ profile_labels : "添加标签或技能"
    profiles ||--o{ follows : "发起关注"
    profiles ||--o{ follows : "被关注"
    profiles ||--o{ rooms : "创建房间"
    rooms ||--o{ room_favorites : "被收藏"
    profiles ||--o{ room_favorites : "收藏房间"
    rooms ||--o{ room_presence : "容纳成员"
    profiles ||--o{ room_presence : "进入房间"
    profiles ||--o{ moments : "发布动态"
    profiles ||--o{ conversations : "成员 A"
    profiles ||--o{ conversations : "成员 B"
    conversations ||--o{ messages : "包含消息"
    profiles ||--o{ match_requests : "发起匹配"
    profiles ||--o{ match_candidates : "作为候选人"
    match_requests ||--o{ match_candidates : "列出候选"
```

<!-- /er:overview -->

## 代码和数据

- lib/app 管理主题、登录重定向和五个独立导航分支。lib/features 按业务存放界面。
- lib/shared 管理 Riverpod 状态、Freezed 数据模型、公共组件和 VoiceRepository。lib/core/network 提供 Dio 及本地 Mock。
- flutter_secure_storage 存储登录凭证，SharedPreferencesAsync 保存上次匹配类型，原生端用 Drift 保存按账号隔离的最近八个搜索词。Web 演示用偏好存储保存搜索记录，不需要额外部署 SQLite WASM。
- 演示消息和匹配保存在进程内，重新启动后清空。当前没有接入真实 IM 或支付。RTC 默认关闭。

## 开发与检查

```sh
dart run build_runner build
dart tool/export_api.dart
flutter analyze
flutter test
flutter build web
```

服务端资料的生成与验证步骤见 [工具说明](tool/backend/README.md)。

修改 Freezed 模型或 Drift 表后重跑代码生成。接口改动同步更新 tool/export_api.dart 中的约束和调用样例，再导出 OpenAPI。契约测试会比较样例与仓库中的文档，并校验必填字段和类型。
