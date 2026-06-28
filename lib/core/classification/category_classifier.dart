class CategoryClassification {
  const CategoryClassification({
    required this.categoryId,
    required this.categoryRule,
  });

  final String categoryId;
  final String categoryRule;
}

class CategoryClassifier {
  const CategoryClassifier._();

  static const CategoryClassification fallback = CategoryClassification(
    categoryId: 'cat_other',
    categoryRule: 'keyword.other',
  );

  static CategoryClassification classify({
    String? merchant,
    String? description,
    String? rawDescription,
    String? platform,
  }) {
    final text = [
      merchant,
      description,
      rawDescription,
      platform,
    ].whereType<String>().join(' ').toLowerCase();

    return classifyText(text);
  }

  static CategoryClassification classifyText(String text) {
    final normalized = text.toLowerCase();

    for (final rule in _rules) {
      if (rule.keywords.any((keyword) => normalized.contains(keyword))) {
        return CategoryClassification(
          categoryId: rule.categoryId,
          categoryRule: rule.ruleName,
        );
      }
    }

    return fallback;
  }

  static String? categoryIdForLabel(String? label) {
    final normalized = label?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }

    const labelMap = {
      '餐饮': 'cat_food',
      'food': 'cat_food',
      '交通': 'cat_transport',
      'transport': 'cat_transport',
      '购物': 'cat_shopping',
      'shopping': 'cat_shopping',
      '学习': 'cat_learning',
      'learning': 'cat_learning',
      '娱乐': 'cat_entertainment',
      'entertainment': 'cat_entertainment',
      '医疗': 'cat_medical',
      'medical': 'cat_medical',
      '住房': 'cat_housing',
      'housing': 'cat_housing',
      '转账': 'cat_transfer',
      'transfer': 'cat_transfer',
      '其他': 'cat_other',
      'other': 'cat_other',
    };

    return labelMap[normalized];
  }
}

class _CategoryRule {
  const _CategoryRule({
    required this.categoryId,
    required this.ruleName,
    required this.keywords,
  });

  final String categoryId;
  final String ruleName;
  final List<String> keywords;
}

const _rules = [
  _CategoryRule(
    categoryId: 'cat_food',
    ruleName: 'keyword.food',
    keywords: ['餐厅', '饭店', '咖啡', '奶茶', '外卖', '美团', '饿了么', '麦当劳', '肯德基'],
  ),
  _CategoryRule(
    categoryId: 'cat_transport',
    ruleName: 'keyword.transport',
    keywords: ['地铁', '公交', '打车', '滴滴', '高铁', '机票', '加油'],
  ),
  _CategoryRule(
    categoryId: 'cat_shopping',
    ruleName: 'keyword.shopping',
    keywords: ['淘宝', '京东', '拼多多', '超市', '便利店', '商场'],
  ),
  _CategoryRule(
    categoryId: 'cat_learning',
    ruleName: 'keyword.learning',
    keywords: ['课程', '书店', '教育', '培训', '考试'],
  ),
  _CategoryRule(
    categoryId: 'cat_entertainment',
    ruleName: 'keyword.entertainment',
    keywords: ['电影', '游戏', '会员', '音乐', '演出', 'steam'],
  ),
  _CategoryRule(
    categoryId: 'cat_medical',
    ruleName: 'keyword.medical',
    keywords: ['医院', '药房', '挂号', '体检', '医保'],
  ),
  _CategoryRule(
    categoryId: 'cat_housing',
    ruleName: 'keyword.housing',
    keywords: ['房租', '物业', '水电', '燃气', '宽带'],
  ),
  _CategoryRule(
    categoryId: 'cat_transfer',
    ruleName: 'keyword.transfer',
    keywords: ['转账', '红包', '收款', '付款给个人'],
  ),
];
