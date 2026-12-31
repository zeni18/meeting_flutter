# 腾讯云 TRTC 语音联调

默认演示继续离线运行。打开本功能后，Android 和 iOS 客户端通过同一个语音接口进入直播语音房，或者从「我的订单」发起一对一语音通话。Web 保留原来的预览模式。当前没有视频采集、聊天 IM、系统来电推送或录制服务。

## 配置两个联调设备

1. 按[核心接口启动说明](core-api.md)准备本地 PostgreSQL 和 Laravel Go。使用已有联调库时无须迁移。路由只在 local 或 testing 且 `CORE_API_ENABLED=true` 时开放。设备会话由联调服务签发，不能当作正式账号系统对外开放。
2. 在独立测试应用中启用腾讯云[高级权限控制](https://cloud.tencent.com/document/product/647/32240)。同一 SDKAppID 下的其他客户端也会受到影响。未开启时，云端无法按本项目签发的 PrivateMapKey 限制进房和发布权限。
3. 仅在运行服务端的进程环境或本机未跟踪的 `server/.env` 中设置下列三个值。重启服务端。请勿将密钥放入 Dart、构建参数、截图或 Git。联通腾讯云会产生实际的云资源用量。

| 环境变量 | 值 |
| --- | --- |
| `RTC_PROVIDER` | `trtc` |
| `TRTC_SDK_APP_ID` | 测试应用的数字 SDKAppID |
| `TRTC_SECRET_KEY` | 同一应用的签名密钥，保留原始字符串 |

4. 从项目根目录运行下列命令。Android 官方模拟器使用 `10.0.2.2`。Android 真机可分别通过 `adb -s <设备序列号> reverse tcp:18083 tcp:18083` 映射本机端口，并把地址改成 `http://127.0.0.1:18083`。iOS 模拟器可使用 Mac 的回环地址。客户端沿用原有本机地址白名单，未开放局域网访问。

```sh
flutter pub get
flutter run --dart-define=CORE_API=true --dart-define=RTC_ENABLED=true --dart-define=PREVIEW_URL=http://10.0.2.2:18083
```

5. 在两台独立安装的客户端登录演示账号，确认使用不同的设备会话。两台同时进入「房间 → 云朵电台」。一端申请空麦位，再点麦克风并授权，另一端确认听见声音。检查下麦、静音、关闭播放、最小化、恢复及关闭小窗。进入系统后台会停止麦克风，回到前台后需手动恢复。房间头像沿用示例素材，公屏仅本机可见，未对真实成员开放送礼。
6. 两端退出语音房。按核心接口文档完成陪伴师申请、技能审核和开启接单。在买家端从「我的订单 → 可接单的陪伴师」选择这台设备下单。接单后，双方均可在订单卡片点「语音通话」。另一端保持应用在前台，检查拒接、接听、静音、免提、挂断和未接超时。示例陪伴师不会接到来电。订单开工、完单、结算仍由原有业务流程控制。

## 来电与通话界面

前台来电默认点按接听。联调时可在被叫端加 `--dart-define=RTC_SLIDE_ANSWER=true` 切到滑动接听。客户端也识别来电响应中的可选字段 `answerMode=slide`，当前服务端没有下发该字段。滑动距离达到轨道可移动长度的 90% 后松手接听。原版切换条件和阈值尚未实测。

来电时返回可收起为「去接听」提醒，点击恢复来电页。接通后点击右下角缩小通话，点击浮窗恢复，右上角挂断。订单未提供对方头像和陪伴值，暂用示例头像和零值。通话内消息、表情、礼物及结束评价仅在本机演示，不向对端发送或扣款。游戏面板只有入口。

截图测试以 1080 × 2340、440 dpi、顶部 66 px 运行。对照来自 APK 中 `fragment_calling` 的布局和图片资源，使用示例资料在 Android 离线渲染。测试中的 `connected-static.png` 关闭动画便于测量，`connected.png` 保留心形动效。线上背景、服务提示和真实来电仍需另行核对。

## 已实现的 App 接口

以下路径相对于 `/api/v1`，使用现有设备 Bearer 凭证。POST 请求体为 JSON。服务端依据设备身份和订单归属决定用户、频道、角色和权限，响应禁止缓存。管理端不签发进房凭证。

| 请求 | 操作 | 规则 |
| --- | --- | --- |
| `POST /rtc/rooms/{id}` | `join`、`seat`、`heartbeat`、`leave` | 白名单 room1 至 room8。首次进房仅收听。指定 1 至 8 号麦位，6、7 锁定，0 表示下麦。房主位预留 |
| `POST /rtc/orders/{id}` | `dial`、`accept`、`decline`、`heartbeat`、`end` | 仅限待服务或服务中订单的买卖双方。只有被叫能接听和拒绝。每次通话生成独立频道 |
| `GET /rtc/incoming` | 前台查询 | 空闲时返回 idle，来电时返回 ringing、orderId 和 sessionId，无媒体凭证 |
| `GET /me/operations` | 订单入口 | 可通话的订单和接单记录带有 `canVoiceCall=true`，实际发起时再次校验 |

- 请求字段为 `action` 和 `sessionId`。首次 join 或 dial 无需会话号。换麦传整数 `seat`，心跳传 `muted`。接听后主叫在心跳传 `grant=true` 取得本人凭证。
- 返回 `sessionId`、`status` 及可选的 `count`、`seats`、`orderId`、`grant`。签发凭证时包含 provider、scene、channel、userId、role、expiresAt 和厂商私有的 credentials。TRTC 使用字符串房间号，签名有效期 300 秒。接听前两端都拿不到通话凭证。上下麦改变发布权限时停采集并带新凭证重新进房，声音可能短暂中断。
- 未认证返回 401，会话过期或资源不可见返回 404，忙线、重复抢麦或订单状态不符返回 409，非法参数返回 422，服务端未配置或不支持该服务商返回 503。无法连接时不会自动降级为假通话。
- 来电每 3 秒查询一次，房间每 4 秒、通话每 2 秒发送心跳。未接听 30 秒超时，任一方 35 秒未续约会释放会话。单次通话上限为订单的 maxMinutes。该上限不累计多次拨打，也不触发扣费。
- 单进程内存维护麦位和通话，重启后失效。离房释放本地租约，已签发的票据到期前不会被远端立即撤销。上线前还需正式鉴权、限流、跨实例会话存储和云端强制退房。当前签名和状态轮询不作为计费依据。

## 更换音频服务商

Flutter 业务只依赖 [RtcEngine](../../lib/core/rtc/engine.dart) 和 [RtcSession](../../lib/core/rtc/session.dart)。新增厂商时实现引擎、事件和权限切换，在[原生工厂](../../lib/core/rtc/native.dart)注册。Go 端实现 [Provider.Issue](../../server/rtc/provider.go) 并添加服务端配置。两端都支持新厂商后再切换配置，已有会话需结束再重连。当前只实现 TRTC，声网尚未注册。

## 验证

- 在 `server/` 下运行 `go test ./...` 和 `go vet ./...`。
- 在仓库根目录运行 `flutter test --no-pub`。使用 `flutter test --no-pub --dart-define=RTC_ENABLED=true test/rtc_preview.dart` 测试语音房和前台来电，截图位于 `build/rtc-preview/`。
- 双端联调测试仅针对独立的 18082 测试服务及测试数据库。给该服务进程配置随机测试密钥和正整数 SDKAppID，再按原有脚本启动 `./tool/serve_core.ps1 -Tests`。另一个终端执行 `flutter test --no-pub --dart-define=RTC_TEST=true test/core_link.dart`。该测试运行真实订单接口和凭证签发，用测试适配器代替原生音频。需要两台实际设备和有效云配置另行验证音质、路由及真实弱网恢复。
