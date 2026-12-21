# 花选 Flutter 客户端

首版使用 Flutter 3.50.3 和 Dart 3.14.3 开发。默认离线 Mock 模式，在应用内由 Dio 拦截请求，业务功能不依赖服务端。

## 启动

```sh
flutter pub get
flutter run -d chrome
```

Android 设备可以用 `flutter devices` 确认设备后执行 `flutter run -d <设备ID>`。在 Windows 上使用插件需要允许创建符号链接。项目不包含原始参考 APK。

点击获取验证码后自动填入演示验证码，点击登录。陪伴首页可以筛选、搜索、试听、查看资料并发消息，点击「滴个陪伴」可以发布或取消匹配。房间大厅支持按分类浏览。广场展示动态列表，消息页显示已建立的文字会话，我的页面可退出登录。语音来自本地合成的示例录音，头像为客户端绘制的示意插画。

[原版界面实测记录](docs/ui-audit.md) 列出了雷电模拟器中的布局与当前还原范围。assets/ui 内的静态界面素材取自用户提供的参考 APK，供本地对照使用。发布前需确认素材授权。项目不包含原版账号数据和实拍截图。

## 服务端联调

- [服务端设计、接口与数据表映射](docs/backend/README.md)
- [核心关系总图](#核心关系) · [字段级 ER 图](docs/backend/README.md#字段级-er-图) · [PostgreSQL 建表脚本](docs/backend/schema.sql)
- [服务端实现说明和验收项](docs/server-api.md)
- [OpenAPI 3.0.3 定义和 JSON 示例](docs/openapi.json)

仅在真实接口就绪时设置以下参数。API_BASE_URL 填 HTTPS 源站，不加 /v1。

```sh
flutter run -d chrome --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://api.example.com
```

## 核心关系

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
- 演示消息和匹配保存在进程内，重新启动后清空。当前没有接入真实 IM、RTC 或支付。

## 开发与检查

```sh
dart run build_runner build
dart tool/export_api.dart
flutter analyze
flutter test
flutter build web
```

修改 Freezed 模型或 Drift 表后重跑代码生成。接口改动同步更新 tool/export_api.dart 中的约束和调用样例，再导出 OpenAPI。契约测试会比较样例与仓库中的文档，并校验必填字段和类型。
