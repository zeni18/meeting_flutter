# React 管理端接口

此处记录正在运行的本机演示接口。Laravel Go 在 [routes/admin.go](../../server/routes/admin.go) 注册后台页面和后台 JSON 路由，两者使用 Web 会话和 CSRF 校验。只有 `local` 和 `testing` 环境注册这些路由。客户端接口见 [Flutter 联调文档](preview-app-api.md)。

## 登录和会话

| 请求 | 行为 |
| --- | --- |
| `GET /admin/login` | 获取登录页、会话 Cookie 和 XSRF-TOKEN |
| `POST /admin/login` | 提交 password，成功后轮换会话 ID 和 CSRF 令牌。浏览器进入 /admin，JSON 请求返回 {"ok":true} |
| `GET /admin`、`GET /admin/{section}` | 未登录时跳转至登录页。登录后显示对应 Inertia 页面 |
| `POST /admin/logout` | 销毁当前会话并返回登录页 |

本机使用 `PREVIEW_ADMIN_PASSWORD`，未配置时首次启动在 `server/storage/framework/preview-admin.key` 生成随机口令。该文件不纳入版本控制。测试使用独立的测试配置。演示只提供一个审核角色 `reviewer`，尚未实现正式管理员账号体系和多角色授权。

管理请求必须携带登录返回的会话 Cookie，禁止附带 App 的 Authorization 头。Inertia 表单自动提交防伪令牌。使用 fetch 时，每次写操作都要重新读取 XSRF-TOKEN 并通过 X-XSRF-TOKEN 发送。React 对应实现见 [admin-api.ts](../../server/resources/js/admin-api.ts)。

## 数据库模式

开启 `CORE_API_ENABLED` 后，概览、操作日志、陪伴师、钱包、服务订单和工单使用[核心业务接口](core-api.md)。业务记录持久化到 PostgreSQL。App 的设备令牌不能访问管理接口。

## 旧版内存审核工作台

| 请求 | 用途 |
| --- | --- |
| `GET /api/admin/v1/preview/records` | 列出所有演示设备的记录，按创建时间倒序。返回 {"rows":[...]} |
| `POST /api/admin/v1/preview/records/{id}/reviews` | 写入一条审核结论，返回更新后的记录。记录 ID 来自路径，审核人和操作时间来自服务端 |

请求体示例

```json
{"status":"已通过","note":"资料齐全"}
```

| 记录类型 | 可审核状态 | 可选结果 |
| --- | --- | --- |
| apply、skill | 待审核 | 已通过、已驳回 |
| withdraw | 待审核 | 已打款、已驳回 |
| order | 申诉中 | 已退款、申诉驳回 |
| support、report、appeal、security、post | 待处理 | 已处理、已驳回 |

处理意见必填，最多 160 个字符。每条记录只能处理一次。401 表示会话缺失，403 表示凭证类型或角色不符，404 表示记录不存在，409 表示已处理或状态冲突，419 表示防伪令牌失效，422 表示输入错误。打款和退款均为演示状态变更。服务重启会清空内存记录。

原有用户、语音房、动态等浏览器样本模块仍然使用 localStorage。它们没有正式数据接口。
