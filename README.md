# WHERE’S MY MONEY

我的钱去哪了？

WHERE’S MY MONEY 是一个本地优先的多平台账单导入与个人资金流动分析 App。用户可以创建统计任务，设置时间范围，导入微信支付、支付宝、银行卡/通用 CSV/XLSX 账单，App 会在本地完成解析、标准化、自动分类、疑似重复检测和 Dashboard 统计分析。

> 项目边界：不登录第三方平台，不爬取，不抓包，不读取其他 App 私有目录。MVP 只处理用户主动提供的 CSV/XLSX 文件、粘贴内容和本地数据。

## 解决的问题

个人消费往往分散在微信、支付宝、银行卡、现金和不同消费平台中。单个平台只能看到自己的账单统计，用户很难回答这些问题：

- 这个月总共花了多少钱？
- 支出主要集中在哪些分类？
- 微信、支付宝、银行卡分别花了多少？
- 淘宝、美团、线下等平台占比如何？
- 同一笔消费是否被支付平台和银行卡流水重复统计？

WHERE’S MY MONEY 的目标是提供一个统一入口，把多来源账单转换成标准交易模型，并在本地生成可复盘的资金流动结果。

## 核心功能

- 统计任务：创建任务、设置日期范围、查看任务详情。
- 账单导入：支持微信支付、支付宝、银行卡/通用 CSV/XLSX 的文件选择和粘贴导入。
- 导入预览：正式写入前预览前 10 条解析结果。
- 导入队列：查看文件来源、文件名、解析状态、成功/失败行数和错误原因。
- 交易列表：按分类、来源、支付渠道、收支方向筛选，支持改分类和软删除。
- 自动分类：基于关键词识别餐饮、交通、购物、学习、娱乐、医疗、住房、转账、其他。
- 疑似重复检测：重点检测购物平台订单与支付渠道扣款之间的跨来源疑似重复，要求 10 分钟内、金额相近、资金流向方相似。
- 重复处理：保留全部、取消标记、删除选中交易。
- Dashboard：按统计任务时间范围展示总支出、总收入、净流出、分类 Top 5、渠道汇总、平台 Top 5、趋势和大额支出。
- Demo 数据：一键生成 2026 年 6 月消费复盘示例，方便录屏和作品集展示。

## MVP 截图占位

后续可在此处补充截图：

- 任务列表页
- 创建统计任务页
- Dashboard 统计总览页
- 导入账单页
- 导入队列页
- 交易列表页
- 疑似重复处理页
- 隐私说明页

## 技术栈

- Flutter / Material Design
- SQLite
- sqflite
- Dart 数据模型、DAO、Service 分层
- 本地 CSV/XLSX Parser
- 规则式自动分类
- 规则式疑似重复检测
- Flutter widget test
- sqflite_common_ffi 内存数据库测试

## 项目架构

```text
database/
  schema.sql
docs/
  PRD.md
  DATABASE.md
lib/
  app.dart
  main.dart
  core/
    classification/
    parsers/
    services/
    utils/
  data/
    dao/
    enums/
    local/
    models/
  presentation/
    pages/
    routes/
    theme/
    utils/
    widgets/
test/
  e2e/
  parsers/
  presentation/
  services/
```

## 数据隐私边界

WHERE’S MY MONEY 默认采用本地优先设计：

- 不登录微信、支付宝或银行。
- 不爬取 App 内部账单。
- 不抓包。
- 不绕过系统权限。
- 不读取其他 App 私有目录。
- 不保存支付密码、Cookie、Token 或登录凭证。
- 用户导入和解析后的数据默认保存在本地 SQLite 数据库中。

## 如何运行

```bash
flutter pub get
flutter run
```

启动后可以点击任务列表右上角的演示数据按钮，快速生成一组可展示的 Demo 数据。

## 如何运行测试

```bash
flutter test
```

也可以按模块运行：

```bash
flutter test test/parsers
flutter test test/services
flutter test test/e2e/full_import_analytics_flow_test.dart
flutter test test/presentation/app_ui_test.dart
```

## 当前限制

- MVP 已接入 CSV/XLSX 文件选择；`.xls` 需要先另存为 `.xlsx`。
- 暂未实现手动录入交易页。
- 暂未接入图表库，Dashboard 使用卡片、列表和进度条展示统计结果。
- 暂未实现 `.xls`、加密压缩包、OCR、短信/通知解析。
- 暂未实现多设备云同步。

## Roadmap

- 支持更复杂的 Excel 多工作表导入配置。
- 支持更多银行账单模板。
- 支持手动录入交易页面。
- 支持 CSV 备份导出。
- 支持预算提醒和异常消费提醒。
- 支持月度消费报告。
- 支持账单截图 OCR。
- 支持 AI 自动分类。
- 支持加密云同步。

## 作品集亮点

- 多平台账单统一导入：微信、支付宝、银行卡/通用 CSV/XLSX 统一映射到标准交易模型。
- 本地 SQLite 存储：完整 schema、DAO、数据模型和软删除机制。
- 清晰隐私边界：不登录、不爬取、不抓包，只处理用户主动导入的数据。
- 自动分类：用关键词规则完成可解释的初步分类。
- 疑似重复检测：跨文件、跨平台识别可能重复统计的交易，不自动删除，交给用户确认。
- Dashboard 消费分析：总览、分类、渠道、平台、趋势、大额支出和 warning 聚合。
- 完整工程链路：PRD、数据库设计、解析器、服务层、Flutter UI、E2E 测试和 widget test。

## License

待定。

