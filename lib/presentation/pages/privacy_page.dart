import 'package:flutter/material.dart';

import '../widgets/section_card.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('隐私说明')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          SectionCard(
            title: '数据来源边界',
            icon: Icons.shield_outlined,
            child: Text(
              'WHERE’S MY MONEY 不登录微信、支付宝或银行，不爬取、不抓包、不模拟登录，也不读取其他 App 的私有目录。',
            ),
          ),
          SizedBox(height: 12),
          SectionCard(
            title: '用户主动导入',
            icon: Icons.upload_file_outlined,
            child: Text(
              'App 只处理用户主动提供的 CSV 内容、导出的账单文件或后续手动录入的数据。',
            ),
          ),
          SizedBox(height: 12),
          SectionCard(
            title: '本地存储',
            icon: Icons.storage_outlined,
            child: Text(
              '所有数据默认保存在本地 SQLite 数据库中，不默认上传云端。',
            ),
          ),
          SizedBox(height: 12),
          SectionCard(
            title: '不会保存的信息',
            icon: Icons.lock_outline,
            child: Text(
              'App 不保存支付密码、Cookie、Token、登录凭证，也不会读取短信或通知。',
            ),
          ),
        ],
      ),
    );
  }
}
