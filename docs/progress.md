# 项目进度与验收记录

更新于 2026-12-31，代码基线为 [50ce46b](https://github.com/zeni18/meeting_flutter/commit/50ce46b017c6ac9f652b400a7235ff537bba56ed)。

**当前可联调前台一对一语音通话和多人语音房。** 服务端支持腾讯云 TRTC 和声网 Agora。真实双机音频、锁屏接听和后台持续通话仍待验证或开发。项目仅做语音，聊天 IM 单独对接。

## 当前交付范围

| 模块 | 已完成 | 仍待处理 |
| --- | --- | --- |
| Flutter 客户端 | 登录演示、陪伴发现、用户详情、房间、广场、消息及「我的」23 个菜单入口 | 正式登录与短信服务，原版未观察到的页面和弹窗 |
| 消息与礼物 | 本地私聊、图片、录音、语音消息、未读角标、16 个礼物动效和连送 | 消息跨设备收发由独立 IM 项目提供，真实礼物分账未接入 |
| 陪伴师与订单 | 可联调入驻申请、技能审核、接单、买家下单、完单确认、申诉与退款 | 实名、声音鉴定和实际资金结算 |
| 钱包 | 套餐、模拟充值、提现审核、兑换、余额及流水 | 正式支付、回调、打款和通话计费 |
| Laravel Go 与 React 管理后台 | App 走 `/api/v1`，管理端走 `/api/admin/v1`。已接通概览、审核、工单及操作记录 | 部分列表和设置仍用示例数据。管理员、角色和 RBAC 暂缓 |
| 数据库 | PostgreSQL 核心联调使用 5 张 `ops_*` 表 | [全量设计](backend/README.md)中的 50 张表、91 个 HTTP 操作包含规划项，尚未全部实现 |
| 实时语音 | 两家 SDK 共用进房、上下麦、静音、免提、接听和挂断流程。声网支持令牌续签 | 有效云凭证下的双机互听、长通话、耳机切换和弱网恢复 |

[业务流程](frontend-business-flow.md) · [核心接口和订单联调](backend/core-api.md) · [语音配置](backend/rtc.md) · [数据库 ER 图](backend/er.png) · [界面对照记录](ui-audit.md)

## 通话界面

下图来自 [Flutter 预览测试](../test/rtc_preview.dart)，使用示例账号、模拟信令和测试音频引擎。

![Flutter 来电与接通后的双头像、心形动效及通话工具栏](previews/rtc-calls.png)

![Flutter 拨出、滑动接听、应用内提醒和结束评价](previews/rtc-states.png)

### 静态布局对照

每组左侧依据参考 APK 的布局约束和图片资源在 Android 离线渲染，右侧为 Flutter。两侧使用相同示例资料，视口为 1080 × 2340、440 dpi、顶部留白 66 px。测量时关闭心形动效。

![来电和通话中的 Android 离线布局与 Flutter 静态对照](previews/rtc-layout.png)

来电、拨出、滑动接听和通话中共测量了 16 个图形控件，可见边界差异为 0 px，测量的文字边缘最大差异为 1 px。尚未取得原版线上通话截图，真实背景、服务提示、滑动接听的触发条件与阈值仍待核对。以上测量只覆盖选定控件。

## 最近一次验证

| 验证项 | 结果与范围 |
| --- | --- |
| Flutter | 静态检查通过，45 项自动化测试通过。语音界面和个人中心预览另行通过 |
| Laravel Go | `go test ./...` 和 `go vet ./...` 通过，覆盖设备访问、频道权限、凭证签发与会话状态 |
| 两种厂商配置 | TRTC 和 Agora 分别通过 3 项本地联调测试。走真实业务接口和测试数据库，使用临时签名凭据与模拟音频引擎 |
| Android | Debug 构建通过。雷电模拟器依次初始化并释放 Agora、TRTC、Agora，未进行真实拨号。安装包未声明相机或读取手机状态权限 |
| Web 与 iOS | Web 预览构建通过。iOS 构建和真机验证待完成 |

服务端通过 `RTC_PROVIDER=trtc` 或 `RTC_PROVIDER=agora` 选择厂商。首次需安装包含两家 SDK 的客户端。切换前先结束通话并退出语音房，重启服务端后重新加入。当前会话保存在单进程内存中，重启会清空会话。

## 后台来电计划

**当前只支持前台接听。** [来电检查](../lib/features/rtc/order_call.dart)每 3 秒在前台查询一次。应用内最小化可恢复通话，切到系统后台时[语音会话](../lib/core/rtc/session.dart)会关闭麦克风。未接听 30 秒超时，任一端 35 秒未续约会释放会话。

以下为建议实施顺序，尚未接入。通话信令和推送由两家语音引擎共用。

| 顺序 | 工作项 | 验收条件 |
| --- | --- | --- |
| 1 | 用 WebSocket 发送在线来电、取消和挂断事件，保留 HTTP 状态查询。用 Redis 管理会话和超时 | 重复事件只响一次，取消或超时后无法接听，多端同时接听只允许一端成功 |
| 2 | 让系统管理已接通的语音通话。Android 接入 [Core-Telecom](https://developer.android.com/develop/connectivity/telecom/voip-app/telecom) 和持续通话通知，iOS 处理音频会话与中断 | 接通后切换应用或锁屏仍能双向通话，静音状态保留，挂断立即释放麦克风 |
| 3 | Android 评估[极光厂商 VoIP 通道](https://docs.jiguang.cn/jpush/client/Android/voip_service_kit_guide)和 [CallStyle](https://developer.android.com/develop/ui/compose/notifications/call-style)。按机型、系统版本及厂商授权选择来电方式 | 支持的设备可直接接听或拒绝，其余设备提供可点击的来电通知。延迟通知打开后先核对会话状态 |
| 4 | 中国大陆 iOS 17.4 及以上评估 PushKit 与 [LiveCommunicationKit](https://developer.apple.com/documentation/livecommunicationkit/initiating-voip-conversations-with-livecommunicationkit)，低版本使用普通 APNs 通知。[大陆接入参考](https://cloud.tencent.com/document/product/269/111743) | 真机验证锁屏、进程被系统回收、取消和超时。按系统要求及时上报来电，接听前由服务端校验会话 |
| 5 | 在 PostgreSQL 记录已接、未接、拒绝及结束原因，另行确认计费规则 | 同一通话只落一条最终记录。重复请求不重复扣费，未接通不计费 |

推送只携带定位来电所需的信息，接听成功后由服务端签发本人短期语音凭证。联调需分别覆盖通知被禁用、用户强制停止、断网和来电已过期等情况，避免把推送发出计作用户已收到。
