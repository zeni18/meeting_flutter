# Flutter 内存预览接口

开启 `CORE_API` 的 Flutter 客户端只用此处的会话入口获取本机凭证，随后通过[核心业务接口](core-api.md)提交操作并拉取状态。下方的整批记录同步只供旧版预览使用。

仅在 `local` 和 `testing` 环境启用。入口在 [routes/api.go](../../server/routes/api.go)，客户端见 [preview_client.dart](../../lib/core/network/preview_client.dart)。[正式接口设计](../server-api.md)与[管理后台接口](admin-api.md)分别维护。

| 请求 | 凭证 | 用途 |
| --- | --- | --- |
| `POST /api/v1/preview/sessions` | 无 | 请求体为 JSON 空对象，返回 {"accessToken":"…"}。每次创建独立的演示设备身份 |
| `GET /api/v1/preview/records` | 设备 Bearer | 返回本设备的 {"rows":[...]}，含后台已写入的处理结果 |
| `POST /api/v1/preview/records` | 设备 Bearer | 提交本设备 1 至 500 条业务记录，成功返回 {"ok":true} |

客户端用独立存储键保存联调令牌。该令牌只能用于本机演示，不代表正式用户登录。后台会话无法代替设备令牌。写入使用 application/json，请求示例如下。

```json
{
  "rows": [
    {
      "id": "demo-001",
      "kind": "apply",
      "title": "陪伴师入驻",
      "detail": "模拟申请",
      "amount": 0,
      "unit": "",
      "status": "待审核",
      "created": 1710000000000,
      "updated": 1710000000000
    }
  ]
}
```

- id 由 1 至 64 个英文字母、数字、下划线或连字符组成，created 和 updated 为 Unix 毫秒。类型、金额、计量单位和创建时间在首次提交后不可修改。
- 记录归属取自令牌。客户端不得提交审核人、处理意见或已通过、已打款、已退款等后台决定。审核后再次上传旧快照不会覆盖结论。
- 返回 401 表示缺少有效设备凭证，403 表示禁止跨站操作，409 表示记录冲突，415 表示内容类型错误，422 表示批次或状态不合法。批次先整体校验，再一次写入。
- 进程内记录上限为 5,000 条。重启服务后，Flutter 可重新提交仍可由客户端创建的记录，已审核的回执仅保留在原设备，不回传为后台决定。联调请使用虚构信息。
