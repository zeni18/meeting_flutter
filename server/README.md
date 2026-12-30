# Laravel Go 与 React 管理后台

基于 [Laravel Go v0.7.0 官方模板](https://github.com/laravel/go/tree/v0.7.0)，采用 Inertia 3、React 19、TypeScript、Tailwind CSS 4 与 Vite Plus。Go 负责页面路由，React 负责展示和本地演示操作。

后台和联调 API 只在 `APP_ENV=local` 或 `testing` 时注册路由。其他环境访问 `/admin` 和联调接口返回 404。后台采用本机口令登录，操作权限为单个演示审核角色。尚未实现生产账号体系、多角色授权和真实支付，请保留本机监听地址。默认预览使用内存会话和进程内审核记录。启用 `CORE_API_ENABLED=true` 后需使用 PostgreSQL，详见[核心业务接口、迁移和分端联调](../docs/backend/core-api.md)。

## 启动默认内存预览

安装 Go 1.27 和符合 [package.json](package.json) 要求的 Node.js（如 24.11 以上的 24.x 版本）。从仓库的 `server/` 目录运行以下 PowerShell 命令，保留已有的 `.env` 和密钥。前端构建会读取仓库内 `assets/ui/` 的两张演示图片。

```powershell
go mod download
if (!(Test-Path .env)) {
    Copy-Item .env.example .env
    go run . key:generate
}
npm ci
npm run build
go run .
```

打开 [管理后台](http://127.0.0.1:8000/admin)。保留了 [健康检查](http://127.0.0.1:8000/up) 和 [框架版本](http://127.0.0.1:8000/api/version)。开发前端时可先停止正在运行的服务，执行 `npm run dev` 同时启动 Go 与 Vite。

## 管理口令和接口分组

- 在本机首次启动时，未指定 `PREVIEW_ADMIN_PASSWORD` 则自动生成随机口令，保存在 `storage/framework/preview-admin.key`。该文件已加入 Git 忽略列表，请勿分享或上传。退出登录会使当前管理会话失效。
- [管理后台](../docs/backend/admin-api.md) 在 `routes/admin.go` 注册 `/admin` 和 `/api/admin/v1`，两组都使用 Web 会话及 CSRF 保护。React 调用集中在 `resources/js/admin-api.ts`。
- [Flutter 演示](../docs/backend/preview-app-api.md) 在 `routes/api.go` 注册 `/api/v1`，本地联调使用设备 Bearer 令牌。两端分别使用 `handlers/api`、`handlers/admin`，在 `preview/desk.go` 共用同一份演示记录。旧共享地址已移除。
- 公共版本端点仍为 `/api/version`。正式业务及支付回调属于契约设计，尚未在此服务启用。

## 连接 Flutter 演示

在仓库根目录运行下列命令，将 Flutter Web 构建到本机服务的静态目录。构建输出已忽略，请勿随生产站点发布。

```powershell
flutter pub get
flutter build web --no-pub --base-href /preview/ --output server/public/preview --no-web-resources-cdn
```

打开 [Flutter 演示](http://127.0.0.1:8000/preview/index.html) 后用模拟账号登录。另开后台的 [陪伴师审核](http://127.0.0.1:8000/admin/companions)、[钱包与提现](http://127.0.0.1:8000/admin/wallet)、[服务订单](http://127.0.0.1:8000/admin/service) 或 [客服与申诉](http://127.0.0.1:8000/admin/tickets)。使用同一台设备、同一个 Flutter 窗口操作。流程、回执和故障恢复见[联调说明](../docs/frontend-business-flow.md)。

## 演示范围

- 数据概览支持切换近 7、14、30 天，查看趋势、收入构成、热门房间和待处理举报。
- 用户、语音房、动态和举报页面支持查看详情、模拟状态变更和审核。礼物支持新增、编辑与上下架，订单只读。
- 顶栏使用 Ctrl+K 或 ⌘K 搜索，列表可筛选、分页、导出 CSV。系统设置可修改显示名称和恢复初始数据。
- 概览和原有样本列表使用独立的示例数据。修改与最近 200 条操作日志保存在当前浏览器的 `localStorage`。只有「App 联调」四个页面使用 Flutter 演示记录。恢复后台样本不会清空 App 账本。

## 检查

```powershell
npm run types:check
npm run check
go test ./...
go vet ./...
```

当前路由测试使用 `tests.NewWeb`，无需数据库。框架自带的缓存和队列迁移保留在 `database/migrations/`，不会随后台启动执行。

## 官方 Markdown 和项目级 skills

查看 [项目指引](AGENTS.md) 和 [官方 skills](.agents/skills)。当前版本的 Markdown 随 Go 模块下载，可直接在本地阅读。

```powershell
$docs = go list -m -f '{{.Dir}}/docs' go.laravel.com
Get-Content "$docs/documentation.md"
```
