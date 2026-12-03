# discourse-uploads-approval

Discourse 独立上传审核插件。

插件只为用户上传的文件建立**独立的审核记录**，并提供独立的审核页面。它：

- **不改变上传接口**：请求、响应字段、上传 URL、文件存储、缩略图都与原生一致；
- **不改变帖子**：不拦截发帖、不修改 cooked、不隐藏媒体、不影响帖子审核队列；
- **不改变原生 `/review`**：上传审核与帖子审核完全分开；
- **默认只记录审核状态**：拒绝时可在弹窗中选择删除文件、通知上传者；不勾选时不删除、不通知；
- 支持按管理员、用户组、用户名、信任等级、文件扩展名忽略审核；
- 支持直接查看和审核历史上传，并可选批量扫描历史上传生成待审核记录。

## 功能

### 独立审核页面

```text
/admin/plugins/discourse-uploads-approval/uploads
```

页面仅管理员可访问，提供：

- 统计：总上传、今日上传、需要审核、待审核、未审核、已通过、已拒绝、免审；
- 筛选：状态、文件类型、用户名（输入即实时搜索，300ms 防抖）、文件名、时间范围；
- 列表：图片缩略图（点击使用 Discourse 灯箱预览，不打开新标签页）、上传 ID（即 `uploads.id`）、附件类型、文件名、大小、上传者、上传时间、状态、审核人；
- 操作：通过、拒绝（可填写原因，可选删除文件/通知上传者）、重新审核；
- 历史上传：直接显示在列表中，未登记的上传显示为“未审核”，可直接审核；
- 历史上传扫描：后台分批把符合条件的历史上传登记为“待审核”，显示进度、新建数、跳过数。

### 审核状态

| 状态 | 含义 |
| --- | --- |
| `unreviewed` | 历史上传，尚无审核记录 |
| `pending` | 新上传，等待审核 |
| `approved` | 审核通过 |
| `rejected` | 审核拒绝 |
| `exempt` | 命中豁免配置，免审 |

审核通过/拒绝默认只写入状态和日志。拒绝弹窗中勾选“同时删除上传文件”才会删除文件，勾选“通知上传者”才会发送系统私信；不会修改帖子内容或帖子审核队列。

### 文件删除

默认关闭。开启 `uploads_approval_allow_file_deletion` 后：

- 在“拒绝”弹窗中可勾选“同时删除上传文件”；
- 已拒绝的上传仍会显示独立的“删除文件”按钮，便于补充处置；
- 删除后引用该文件的帖子/私信可能显示破图；
- 审核记录保留，并写入删除日志；
- 不会删除帖子或修改帖子内容。

拒绝通知默认需要手动勾选，开启 `uploads_approval_allow_notify_uploader` 后才会在拒绝弹窗中显示“通知上传者”选项。通知以 system 用户私信发送，包含文件名、相对文件地址（不含域名）、拒绝原因和文件是否已删除。

## 设置

在 `后台 → 插件 → discourse-uploads-approval → 设置` 中配置。

| 设置 | 默认 | 说明 |
| --- | --- | --- |
| `uploads_approval_enabled` | 关闭 | 总开关 |
| `uploads_approval_exempt_staff` | 开启 | 管理员/版主免审 |
| `uploads_approval_exempt_groups` | 空 | 指定用户组免审 |
| `uploads_approval_exempt_usernames` | 空 | 指定用户名免审，逗号/空格/分号/`|` 分隔 |
| `uploads_approval_exempt_min_trust_level` | `none` | 信任等级 ≥ 此值免审；`none` 表示不按等级豁免 |
| `uploads_approval_exempt_extensions` | 空 | 指定扩展名免审，如 `gif,svg` |
| `uploads_approval_review_scope` | `all` | `all` 全部上传 / `images` 仅图片 / `attachments` 仅附件 |
| `uploads_approval_reject_reason_required` | 开启 | 拒绝时是否必须填写原因 |
| `uploads_approval_allow_file_deletion` | 关闭 | 是否允许在拒绝弹窗/已拒绝记录中显式删除文件 |
| `uploads_approval_allow_notify_uploader` | 开启 | 是否允许拒绝时通知上传者 |
| `uploads_approval_page_size` | 50 | 页面每页数量 |
| `uploads_approval_scan_batch_size` | 500 | 历史扫描每批数量 |

豁免用户的上传仍会生成 `exempt` 记录，页面可通过“免审”筛选查看。

## 历史上传

插件不会在上传表之外复制文件。审核页面直接以 `uploads` 表为主表：

- 插件启用前的上传，没有审核记录时显示为 `unreviewed`；
- 对这些上传直接点击“通过/拒绝”会自动补建审核记录；
- 也可以点击“扫描历史上传”，按当前筛选条件在后台分批创建 `pending` 记录；
- 扫描只插入审核记录，不修改 `uploads`、帖子或文件；
- 重复扫描幂等，不会覆盖已有审核结果。

命令行扫描：

```bash
cd /var/www/discourse
RAILS_ENV=production bundle exec rake uploads_approval:scan_history
```

查看扫描状态和统计：

```bash
RAILS_ENV=production bundle exec rake uploads_approval:scan_status
RAILS_ENV=production bundle exec rake uploads_approval:stats
```

## 安装

把插件放入 Discourse 的 `plugins` 目录：

```bash
cd /var/www/discourse/plugins
git clone https://cnb.cool/xuxiaowei.com.cn/discourse-uploads-approval.git
```

在容器中执行迁移并编译管理页面资源：

```bash
cd /var/www/discourse
RAILS_ENV=production bundle exec rake db:migrate
RAILS_ENV=production bundle exec rake assets:precompile:build_plugins
```

然后重启 Discourse。

使用当前 Docker Compose 部署时，可以在 `web.command` 中其他插件 clone 命令之后加入：

```bash
rm -rf /var/www/discourse/plugins/discourse-uploads-approval
git clone https://cnb.cool/xuxiaowei.com.cn/discourse-uploads-approval.git \
  /var/www/discourse/plugins/discourse-uploads-approval
chown -R discourse:discourse /var/www/discourse/plugins/discourse-uploads-approval
```

重新创建/重启 `web` 容器后，启动脚本会执行迁移并编译管理页面资源。

## 数据表

- `uploads_approval_reviews`：每个上传的当前审核状态；
- `uploads_approval_logs`：通过、拒绝、重新审核、删除文件的操作日志。

不修改核心表结构；迁移会额外为 `uploads.created_at` 和 `uploads.extension` 增加索引，用于历史筛选。

## 兼容性

- 目标版本：Discourse `2026.11.0` 及以上；
- 不依赖 S3、Secure Uploads 或任何外部服务；
- 管理页面仅管理员可访问；
- 插件禁用后不再产生新审核记录；已有记录不影响上传、帖子和文件。

## 开发与测试

```bash
bundle exec rubocop
bundle exec rspec
```

端到端验证建议使用本地 Docker 环境，覆盖：

1. 普通用户上传 → 生成 `pending`；
2. 管理员/版主、豁免用户组/用户名/信任等级/扩展名 → 生成 `exempt`；
3. 审核页面通过/拒绝/重审 → 状态与日志正确；拒绝时可选删除文件、通知上传者；
4. 历史上传显示为 `unreviewed`，可直接审核或批量扫描；
5. 审核操作前后，`Post.cooked`、上传 URL、文件、原生审核队列数量不变；
6. 关闭文件删除设置时，删除接口返回 403。
