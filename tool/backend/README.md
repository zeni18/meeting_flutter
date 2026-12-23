# 生成并验证服务端材料

在仓库根目录执行，使用已有 Flutter SDK、Node.js 22+ 和支持中文的系统字体。

```sh
dart tool/export_api.dart
npm ci --prefix tool/backend --ignore-scripts
node tool/backend/export.mjs
flutter test --no-pub
```

1. Dart 生成器执行本地 Dio 请求，合并 `tool/contract_extensions.dart` 中的扩展设计。操作标记为 flutter、mock 或 proposed。
2. `database.mjs` 从 `core_02.sql` 和 `upgrade_03.sql` 合并空库脚本，使用两次独立建模验证旧数据升级与空库安装。PGlite 在当前进程中使用内存数据库，不读取业务库配置。运行回滚测试后读取系统目录，将表、列、约束和索引写入被忽略的 build/catalog.json。
3. `export.mjs` 校验 OpenAPI 并生成接口映射、数据字典、Mermaid、SVG 和 PNG。PNG 渲染默认使用 Microsoft YaHei，可设置 ER_FONT 为本机可用的中文字体路径。核心 0.2 图由 `tool/export_er.mjs` 保留，用于对照。字体版本不同可能改变 PNG 文件。
4. 契约测试验证 Mock 与导出文件一致、操作标识唯一、接口映射覆盖所有表、SQL 名称存在。建议接口还需要真实服务端联调与鉴权、并发、支付对账测试。

修改 0.3 增量时维护 upgrade_03.sql，添加表时同时更新 export.mjs 的业务分组和对应接口绑定。schema.sql、dictionary.md、operations.md、er.mmd、er.svg 和 er.png 由命令生成。
