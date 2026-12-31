# 腾讯云 TRTC 与声网 Agora 语音联调

默认演示继续离线运行。打开本功能后，Android 和 iOS 客户端通过同一个语音接口进入语音房，或者从「我的订单」发起一对一语音通话。两个场景都只处理音频。Web 保留原来的预览模式。聊天 IM、系统来电推送和录制服务未接入。

## 配置两个联调设备

1. 按[核心接口启动说明](core-api.md)准备本地 PostgreSQL 和 Laravel Go。使用已有联调库时无须迁移。路由只在 local 或 testing 且 `CORE_API_ENABLED=true` 时开放。设备会话由联调服务签发，不能当作正式账号系统对外开放。
2. 使用独立测试项目。腾讯云需要开启[高级权限控制](https://cloud.tencent.com/document/product/647/32240)。声网需要启用 [Token 鉴权并关闭仅凭 App ID 加入](https://doc.shengwang.cn/faq/integration-issues/appid-to-token)，同时启用[连麦鉴权](https://doc.shengwang.cn/faq/integration-issues/token-cohost)，让云端校验发布权限。这些设置也会影响共用该项目的其他客户端。
3. 仅在服务端的进程环境或本机未跟踪的 `server/.env` 中配置 `RTC_PROVIDER` 及所选厂商的两项凭据，然后重启服务端。可同时配置两家的凭据，未选中的厂商不会参与签发。请勿将密钥或证书放入 Dart、构建参数、截图或 Git。联通云服务会产生实际用量。

| 环境变量 | 值 |
| --- | --- |
| `RTC_PROVIDER` | `trtc` 或 `agora`，留空关闭 |
| `TRTC_SDK_APP_ID` | 腾讯云测试应用的数字 SDKAppID |
| `TRTC_SECRET_KEY` | 腾讯云签名密钥，保留原始字符串 |
| `AGORA_APP_ID` | 声网项目的 App ID，32 位十六进制字符串 |
| `AGORA_APP_CERTIFICATE` | 对应的声网 App 证书，32 位十六进制字符串 |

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
- 返回 `sessionId`、`status` 及可选的 `count`、`seats`、`orderId`、`grant`。签发凭证时包含 provider、scene、channel、userId、role、expiresAt 和厂商私有的 credentials。两家凭证均为 300 秒。接听前两端都拿不到通话凭证。
- TRTC 使用字符串房间号，凭证为 `sdkAppId`、`userSig`、`privateMapKey`。改变发布权限时停采集并带新凭证重新进房，声音可能短暂中断。
- 声网使用 `userId` 作为字符串账号，凭证为 `appId` 和 `token`。服务端用 [AccessToken2](https://docs.agora.io/en/realtime-media/rtc/build/authenticate-users/deploy-token-server) 绑定账号和频道。听众只能进房，发言者及通话双方额外获得音频发布权限。上下麦时同步更新客户端角色和令牌。距到期 45 秒内或收到 SDK 续签通知后，下一次心跳传 `grant=true`，在当前频道更新令牌。
- 未认证返回 401，会话过期或资源不可见返回 404，忙线、重复抢麦或订单状态不符返回 409，非法参数返回 422，服务端未配置或不支持该服务商返回 503。无法连接时不会自动降级为假通话。
- 来电每 3 秒查询一次，房间每 4 秒、通话每 2 秒发送心跳。未接听 30 秒超时，任一方 35 秒未续约会释放会话。单次通话上限为订单的 maxMinutes。该上限不累计多次拨打，也不触发扣费。
- 单进程内存维护麦位和通话，重启后失效。离房释放本地租约，已签发的票据到期前不会被远端立即撤销。上线前还需正式鉴权、限流、跨实例会话存储和云端强制退房。当前签名和状态轮询不作为计费依据。

## 更换音频服务商

首次接入须安装包含两个 SDK 的新版客户端。之后先结束通话、退出语音房，把服务端 `RTC_PROVIDER` 改为 `agora` 或 `trtc` 并重启服务。重新进房或拨号后，[原生工厂](../../lib/core/rtc/native.dart) 读取 `grant.provider`，创建 [AgoraEngine](../../lib/core/rtc/agora_engine.dart) 或 [TrtcEngine](../../lib/core/rtc/trtc_engine.dart)。无需修改 Flutter 或重新发包。进程环境变量优先于 `.env`。

语音房和订单共用服务端配置。一次会话只能使用一家服务商，不能在通话中途切换。重启会清空内存会话。当前服务商的配置无效时返回 503，不会自动改用另一家。Android 使用与声网 Flutter 插件版本对应的 `voice-rtc-basic`，排除屏幕共享依赖和插件附带的相机、读取手机状态权限。

## 验证

- 在 `server/` 下运行 `go test ./...` 和 `go vet ./...`。
- 在仓库根目录运行 `flutter test --no-pub`。使用 `flutter test --no-pub --dart-define=RTC_ENABLED=true test/rtc_preview.dart` 测试语音房和前台来电，截图位于 `build/rtc-preview/`。
- 双端联调仅使用独立的 18082 测试服务及测试数据库。为测试进程设置 `RTC_PROVIDER` 和一次性测试凭据。TRTC 使用正整数 SDKAppID 和随机测试密钥，声网使用两个独立生成的 32 位十六进制测试值。运行 `./tool/serve_core.ps1 -Tests`。在另一个终端执行 `flutter test --no-pub --dart-define=RTC_TEST=true --dart-define=RTC_TEST_PROVIDER=agora test/core_link.dart`，测试腾讯云时把最后的 `agora` 改为 `trtc`。该测试运行真实订单接口和凭证签发，用测试适配器代替原生音频。需使用两台实际设备和有效云配置另行验证音质、路由、长通话续签及弱网恢复。
