import '../../data/dao/import_file_dao.dart';
import '../../data/dao/task_dao.dart';
import '../../data/dao/transaction_dao.dart';
import '../../data/enums/category_source.dart';
import '../../data/enums/import_file_status.dart';
import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_direction.dart';
import '../../data/enums/transaction_source.dart';
import '../../data/models/import_file_model.dart';
import '../../data/models/task_model.dart';
import '../../data/models/transaction_model.dart';
import 'duplicate_detection_service.dart';

class DemoSeedService {
  DemoSeedService({
    required TaskDao taskDao,
    required ImportFileDao importFileDao,
    required TransactionDao transactionDao,
    required DuplicateDetectionService duplicateDetectionService,
  })  : _taskDao = taskDao,
        _importFileDao = importFileDao,
        _transactionDao = transactionDao,
        _duplicateDetectionService = duplicateDetectionService;

  final TaskDao _taskDao;
  final ImportFileDao _importFileDao;
  final TransactionDao _transactionDao;
  final DuplicateDetectionService _duplicateDetectionService;

  // TODO: 正式版本隐藏或移除这个开发演示数据入口。
  Future<String> seedDemoTask() async {
    const taskId = 'demo_task_2026_06';
    final existingTask = await _taskDao.findById(taskId);
    if (existingTask != null) {
      await _duplicateDetectionService.detectForTask(taskId);
      return taskId;
    }

    final now = DateTime.now().toUtc();
    await _taskDao.create(
      TaskModel(
        id: taskId,
        name: '2026 年 6 月消费复盘',
        startDate: DateTime(2026, 6),
        endDate: DateTime(2026, 6, 30),
        note: '开发演示数据',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await _createImportFiles(taskId, now);

    await _transactionDao.createAll([
      _demoTransaction(
        id: 'demo_tx_wechat_milk_tea',
        taskId: taskId,
        importFileId: 'demo_import_wechat',
        source: TransactionSource.wechat,
        categoryId: 'cat_food',
        paymentChannel: PaymentChannel.wechat,
        amountCent: 1800,
        transactionTime: DateTime.utc(2026, 6, 1, 9),
        merchant: '一点点奶茶',
        platform: 'offline',
        description: '奶茶',
      ),
      _demoTransaction(
        id: 'demo_tx_wechat_subway',
        taskId: taskId,
        importFileId: 'demo_import_wechat',
        source: TransactionSource.wechat,
        categoryId: 'cat_transport',
        paymentChannel: PaymentChannel.wechat,
        amountCent: 600,
        transactionTime: DateTime.utc(2026, 6, 1, 9, 30),
        merchant: '城市地铁',
        platform: 'offline',
        description: '地铁出行',
      ),
      _demoTransaction(
        id: 'demo_tx_wechat_transfer',
        taskId: taskId,
        importFileId: 'demo_import_wechat',
        source: TransactionSource.wechat,
        categoryId: 'cat_transfer',
        direction: TransactionDirection.transfer,
        paymentChannel: PaymentChannel.wechat,
        amountCent: 5000,
        transactionTime: DateTime.utc(2026, 6, 6, 11),
        merchant: '朋友B',
        platform: 'other',
        description: '转账',
      ),
      _demoTransaction(
        id: 'demo_tx_alipay_taobao',
        taskId: taskId,
        importFileId: 'demo_import_alipay',
        source: TransactionSource.alipay,
        categoryId: 'cat_shopping',
        paymentChannel: PaymentChannel.alipay,
        amountCent: 12990,
        transactionTime: DateTime.utc(2026, 6, 2, 10),
        merchant: '淘宝官方店',
        platform: 'taobao',
        description: '淘宝购物 夏季衣服',
      ),
      _demoTransaction(
        id: 'demo_tx_alipay_meituan',
        taskId: taskId,
        importFileId: 'demo_import_alipay',
        source: TransactionSource.alipay,
        categoryId: 'cat_food',
        paymentChannel: PaymentChannel.alipay,
        amountCent: 3250,
        transactionTime: DateTime.utc(2026, 6, 3, 12),
        merchant: '美团外卖',
        platform: 'meituan',
        description: '午餐外卖',
      ),
      _demoTransaction(
        id: 'demo_tx_bank_taobao',
        taskId: taskId,
        importFileId: 'demo_import_bank',
        source: TransactionSource.bank,
        categoryId: 'cat_shopping',
        paymentChannel: PaymentChannel.bankCard,
        amountCent: 12990,
        transactionTime: DateTime.utc(2026, 6, 2, 10, 6),
        merchant: '支付宝扣款',
        platform: 'taobao',
        description: '淘宝官方店 淘宝购物扣款',
      ),
      _demoTransaction(
        id: 'demo_tx_bank_large',
        taskId: taskId,
        importFileId: 'demo_import_bank',
        source: TransactionSource.bank,
        categoryId: 'cat_shopping',
        paymentChannel: PaymentChannel.bankCard,
        amountCent: 120000,
        transactionTime: DateTime.utc(2026, 6, 15, 14),
        merchant: '家电商场',
        platform: 'offline',
        description: '洗衣机',
      ),
      _demoTransaction(
        id: 'demo_tx_bank_income',
        taskId: taskId,
        importFileId: 'demo_import_bank',
        source: TransactionSource.bank,
        categoryId: 'cat_other',
        direction: TransactionDirection.income,
        paymentChannel: PaymentChannel.bankCard,
        amountCent: 300000,
        transactionTime: DateTime.utc(2026, 6, 28, 9),
        merchant: '公司',
        platform: 'bank',
        description: '工资',
      ),
    ]);

    await _duplicateDetectionService.detectForTask(taskId);
    return taskId;
  }

  Future<void> _createImportFiles(String taskId, DateTime now) async {
    await _importFileDao.create(
      _importFile(
        id: 'demo_import_wechat',
        taskId: taskId,
        source: TransactionSource.wechat,
        fileName: 'demo_wechat_bill.csv',
        totalRows: 3,
        parsedRows: 3,
        now: now,
      ),
    );
    await _importFileDao.create(
      _importFile(
        id: 'demo_import_alipay',
        taskId: taskId,
        source: TransactionSource.alipay,
        fileName: 'demo_alipay_bill.csv',
        totalRows: 2,
        parsedRows: 2,
        now: now,
      ),
    );
    await _importFileDao.create(
      _importFile(
        id: 'demo_import_bank',
        taskId: taskId,
        source: TransactionSource.bank,
        fileName: 'demo_bank_bill.csv',
        totalRows: 3,
        parsedRows: 3,
        now: now,
      ),
    );
  }

  ImportFileModel _importFile({
    required String id,
    required String taskId,
    required TransactionSource source,
    required String fileName,
    required int totalRows,
    required int parsedRows,
    required DateTime now,
  }) {
    return ImportFileModel(
      id: id,
      taskId: taskId,
      source: source,
      fileName: fileName,
      parserName: '${source.databaseValue}_demo_parser',
      status: ImportFileStatus.parsed,
      totalRows: totalRows,
      parsedRows: parsedRows,
      failedRows: 0,
      parsedAt: now,
      createdAt: now,
      updatedAt: now,
    );
  }

  TransactionModel _demoTransaction({
    required String id,
    required String taskId,
    required String importFileId,
    required TransactionSource source,
    required String categoryId,
    TransactionDirection direction = TransactionDirection.expense,
    required PaymentChannel paymentChannel,
    required int amountCent,
    required DateTime transactionTime,
    required String merchant,
    required String platform,
    required String description,
  }) {
    final now = DateTime.now().toUtc();
    return TransactionModel(
      id: id,
      taskId: taskId,
      importFileId: importFileId,
      categoryId: categoryId,
      source: source,
      paymentChannel: paymentChannel,
      direction: direction,
      amountCent: amountCent,
      currency: 'CNY',
      transactionTime: transactionTime,
      merchant: merchant,
      platform: platform,
      description: description,
      rawDescription: description,
      transactionFingerprint: id,
      categorySource: CategorySource.auto,
      categoryRule: 'demo.seed',
      isDuplicateSuspected: false,
      createdAt: now,
      updatedAt: now,
    );
  }
}
