import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../../app.dart';
import '../../core/parsers/parsed_transaction.dart';
import '../../core/services/import_preview.dart';
import '../../core/services/import_result.dart';
import '../../core/utils/bill_file_decoder.dart';
import '../../data/enums/transaction_source.dart';
import '../routes/app_routes.dart';
import '../utils/formatters.dart';
import '../widgets/error_state.dart';
import '../widgets/section_card.dart';

class ImportBillPage extends StatefulWidget {
  const ImportBillPage({
    super.key,
    required this.taskId,
  });

  final String? taskId;

  @override
  State<ImportBillPage> createState() => _ImportBillPageState();
}

class _ImportBillPageState extends State<ImportBillPage> {
  final TextEditingController _fileNameController =
      TextEditingController(text: 'bill.csv');
  final TextEditingController _contentController = TextEditingController();
  TransactionSource _source = TransactionSource.wechat;
  Uint8List? _selectedFileBytes;
  String? _selectedFilePath;
  String? _selectedMimeType;
  ImportPreview? _preview;
  ImportResult? _lastResult;
  String? _errorText;
  bool _isPreviewing = false;
  bool _isImporting = false;

  @override
  void dispose() {
    _fileNameController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _previewImport() async {
    final taskId = widget.taskId;
    final fileContent = _contentController.text.trim();
    if (taskId == null) {
      setState(() => _errorText = '缺少任务信息');
      return;
    }
    if (_selectedFileBytes == null && fileContent.isEmpty) {
      setState(() => _errorText = '请先选择 CSV/XLSX 文件，或粘贴 CSV 内容');
      return;
    }

    setState(() {
      _isPreviewing = true;
      _errorText = null;
      _lastResult = null;
    });

    final importService = AppScope.of(context).importService;
    final preview = _selectedFileBytes == null
        ? await importService.previewImport(
            taskId: taskId,
            source: _source,
            fileName: _safeFileName(),
            fileContent: fileContent,
          )
        : await importService.previewImportFileBytes(
            taskId: taskId,
            source: _source,
            fileName: _safeFileName(),
            fileBytes: _selectedFileBytes!,
            mimeType: _selectedMimeType,
          );

    if (!mounted) {
      return;
    }
    setState(() {
      _preview = preview;
      _isPreviewing = false;
      _errorText = _friendlyError(preview.errorMessage);
    });
  }

  Future<void> _confirmImport() async {
    final taskId = widget.taskId;
    final fileContent = _contentController.text.trim();
    if (taskId == null || (_selectedFileBytes == null && fileContent.isEmpty)) {
      return;
    }

    setState(() {
      _isImporting = true;
      _errorText = null;
    });

    final dependencies = AppScope.of(context);
    final result = _selectedFileBytes == null
        ? await dependencies.importService.importBill(
            taskId: taskId,
            source: _source,
            fileName: _safeFileName(),
            fileContent: fileContent,
            filePath: _selectedFilePath,
            mimeType: _selectedMimeType ?? 'text/csv',
          )
        : await dependencies.importService.importBillFileBytes(
            taskId: taskId,
            source: _source,
            fileName: _safeFileName(),
            fileBytes: _selectedFileBytes!,
            filePath: _selectedFilePath,
            mimeType: _selectedMimeType,
          );
    if (result.success) {
      await dependencies.duplicateDetectionService.detectForTask(taskId);
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _lastResult = result;
      _isImporting = false;
      _errorText = _friendlyError(result.errorMessage);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? '导入完成：写入 ${result.insertedRows} 条交易'
              : '导入失败：${_friendlyError(result.errorMessage) ?? '请检查文件格式'}',
        ),
      ),
    );

    if (result.success) {
      await Navigator.of(context).pushReplacementNamed(
        AppRoutes.importQueue,
        arguments: taskId,
      );
    }
  }

  String _safeFileName() {
    final name = _fileNameController.text.trim();
    return name.isEmpty ? 'bill.csv' : name;
  }

  Future<void> _pickBillFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) {
      return;
    }

    final file = result.files.single;
    final bytes = file.bytes ??
        (file.path == null ? null : await File(file.path!).readAsBytes());
    if (bytes == null) {
      if (!mounted) {
        return;
      }
      setState(() => _errorText = '文件读取失败，请重新选择。');
      return;
    }

    if (!mounted) {
      return;
    }
    final isCsv = file.name.toLowerCase().endsWith('.csv');
    final csvContent = isCsv ? _decodeCsvBytes(bytes) : null;

    setState(() {
      _selectedFileBytes = isCsv ? null : Uint8List.fromList(bytes);
      _selectedFilePath = file.path;
      _selectedMimeType = _mimeTypeFor(file.name);
      _fileNameController.text = file.name;
      _preview = null;
      _lastResult = null;
      _errorText = null;

      if (isCsv) {
        _contentController.text = csvContent!;
      } else {
        _contentController.clear();
      }
    });
  }

  String? _friendlyError(String? errorMessage) {
    if (errorMessage == null || errorMessage.isEmpty) {
      return null;
    }
    if (errorMessage.contains('表头')) {
      return '表头不匹配，请确认来源选择正确，并检查 CSV/XLSX 是否包含必要字段。';
    }
    if (errorMessage.contains('解析器')) {
      return '文件格式不支持，请选择正确来源后重新导入。当前支持 CSV 和 XLSX。';
    }
    if (errorMessage.contains('未解析到')) {
      return '没有可解析交易，请检查 CSV/XLSX 内容是否完整。';
    }
    return errorMessage;
  }

  String? _mimeTypeFor(String fileName) {
    final lowerName = fileName.toLowerCase();
    if (lowerName.endsWith('.xlsx')) {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (lowerName.endsWith('.csv')) {
      return 'text/csv';
    }
    return null;
  }

  String _decodeCsvBytes(List<int> bytes) {
    return BillFileDecoder.decodeCsvBytes(bytes);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.taskId == null) {
      return const Scaffold(
        body: ErrorState(message: '缺少任务信息'),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('导入账单')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            title: '账单来源',
            icon: Icons.source_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<TransactionSource>(
                  initialValue: _source,
                  items: const [
                    DropdownMenuItem(
                      value: TransactionSource.wechat,
                      child: Text('微信支付'),
                    ),
                    DropdownMenuItem(
                      value: TransactionSource.alipay,
                      child: Text('支付宝'),
                    ),
                    DropdownMenuItem(
                      value: TransactionSource.bank,
                      child: Text('银行卡/通用 CSV'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) {
                      return;
                    }
                    setState(() {
                      _source = value;
                      _preview = null;
                      _lastResult = null;
                      _errorText = null;
                    });
                  },
                ),
                const SizedBox(height: 12),
                Text(_guideFor(_source)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: '账单文件',
            icon: Icons.description_outlined,
            child: Column(
              children: [
                TextField(
                  controller: _fileNameController,
                  decoration: const InputDecoration(labelText: '文件名'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _contentController,
                  minLines: 10,
                  maxLines: 18,
                  onChanged: (_) {
                    if (_selectedFileBytes != null ||
                        _selectedFilePath != null) {
                      setState(() {
                        _selectedFileBytes = null;
                        _selectedFilePath = null;
                        _selectedMimeType = null;
                        _preview = null;
                        _lastResult = null;
                      });
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: '粘贴 CSV 内容，或选择 CSV/XLSX 文件',
                    alignLabelWithHint: true,
                  ),
                ),
                if (_selectedFileBytes != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '已选择：${_safeFileName()}（${_selectedFileBytes!.length} bytes）',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickBillFile,
                        icon: const Icon(Icons.folder_open_outlined),
                        label: const Text('选择 CSV/XLSX 文件'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isPreviewing ? null : _previewImport,
                        icon: _isPreviewing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.visibility_outlined),
                        label: const Text('预览解析'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorText!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (_preview != null) ...[
            const SizedBox(height: 12),
            _PreviewCard(preview: _preview!),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _preview!.parsedRows == 0 || _isImporting
                  ? null
                  : _confirmImport,
              icon: _isImporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: const Text('确认导入'),
            ),
          ],
          if (_lastResult != null) ...[
            const SizedBox(height: 12),
            _ImportResultCard(result: _lastResult!),
          ],
          const SizedBox(height: 16),
          const Text(
            '隐私提示：本 App 只处理你主动提供的 CSV/XLSX 文件或粘贴内容，不登录、不爬取、不读取其他 App 私有目录。',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  String _guideFor(TransactionSource source) {
    switch (source) {
      case TransactionSource.wechat:
        return '请在微信支付中手动导出账单 CSV，或整理为相同表头的 XLSX 后导入。常见字段包括交易时间、交易对方、收/支、金额(元)。';
      case TransactionSource.alipay:
        return '请在支付宝账单中手动导出 CSV，或整理为相同表头的 XLSX 后导入。时间优先使用付款时间，缺失时使用交易创建时间。';
      case TransactionSource.bank:
        return '通用 CSV/XLSX 需要包含 transaction_time、amount、direction 等字段，也兼容交易时间、金额、收支类型等中文字段。';
      case TransactionSource.manual:
      case TransactionSource.other:
        return '请选择微信支付、支付宝或银行卡/通用 CSV。';
    }
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.preview});

  final ImportPreview preview;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: '解析预览',
      icon: Icons.preview_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '总行数 ${preview.totalRows}，可解析 ${preview.parsedRows}，失败 ${preview.failedRows}',
          ),
          if (preview.errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...preview.errors.take(3).map((error) => Text(error)),
          ],
          const SizedBox(height: 8),
          ...preview.previewTransactions.map(_PreviewTransactionTile.new),
        ],
      ),
    );
  }
}

class _PreviewTransactionTile extends StatelessWidget {
  const _PreviewTransactionTile(this.transaction);

  final ParsedTransaction transaction;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(transaction.merchant ?? transaction.description ?? '未知交易'),
      subtitle: Text(
        '${formatDateTime(transaction.transactionTime)} · ${directionLabel(transaction.direction)} · ${sourceLabel(transaction.source)}',
      ),
      trailing: Text(formatMoney(transaction.amountCent)),
    );
  }
}

class _ImportResultCard extends StatelessWidget {
  const _ImportResultCard({required this.result});

  final ImportResult result;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: result.success ? '导入成功' : '导入失败',
      icon: result.success ? Icons.check_circle_outline : Icons.error_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('写入 ${result.insertedRows} 条，失败 ${result.failedRows} 行'),
          if (result.warnings.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...result.warnings.map((warning) => Text(warning)),
          ],
          if (result.errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...result.errors.take(3).map((error) => Text(error)),
          ],
        ],
      ),
    );
  }
}
