class SubscriptionBillingOption {
  const SubscriptionBillingOption({
    required this.duration,
    required this.label,
    required this.months,
    required this.price,
    required this.monthlyEquivalent,
    required this.discountPercent,
  });

  final String duration;
  final String label;
  final int months;
  final double price;
  final double monthlyEquivalent;
  final int discountPercent;

  factory SubscriptionBillingOption.fromJson(Map<String, dynamic> json) {
    return SubscriptionBillingOption(
      duration: json['duration']?.toString() ?? 'month',
      label: json['label']?.toString() ?? '1 mois',
      months: int.tryParse(json['months']?.toString() ?? '1') ?? 1,
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0,
      monthlyEquivalent:
          double.tryParse(json['monthly_equivalent']?.toString() ?? '0') ?? 0,
      discountPercent:
          int.tryParse(json['discount_percent']?.toString() ?? '0') ?? 0,
    );
  }
}

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.name,
    this.description,
    required this.priceMonth,
    required this.price3Months,
    required this.priceYear,
    required this.features,
    required this.isActive,
    required this.billingOptions,
  });

  final int id;
  final String name;
  final String? description;
  final double priceMonth;
  final double price3Months;
  final double priceYear;
  final List<String> features;
  final bool isActive;
  final List<SubscriptionBillingOption> billingOptions;

  double priceForDuration(String duration) {
    return switch (duration) {
      '3_months' => price3Months,
      'year' => priceYear,
      _ => priceMonth,
    };
  }

  int discountForDuration(String duration) {
    final opt = billingOptions
        .where((o) => o.duration == duration)
        .firstOrNull;
    if (opt != null) return opt.discountPercent;
    if (priceMonth <= 0) return 0;
    final months = switch (duration) {
      '3_months' => 3,
      'year' => 12,
      _ => 1,
    };
    final total = priceForDuration(duration);
    if (months == 1 || total >= priceMonth * months) return 0;
    return ((1 - (total / (priceMonth * months))) * 100).round();
  }

  double monthlyEquivalentFor(String duration) {
    final total = priceForDuration(duration);
    return switch (duration) {
      '3_months' => total / 3,
      'year' => total / 12,
      _ => total,
    };
  }

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'];
    final features = rawFeatures is List
        ? rawFeatures.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    final rawOptions = json['billing_options'];
    final options = rawOptions is List
        ? rawOptions
            .whereType<Map<String, dynamic>>()
            .map(SubscriptionBillingOption.fromJson)
            .toList()
        : <SubscriptionBillingOption>[];

    return SubscriptionPlan(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      priceMonth: double.tryParse(json['price_month']?.toString() ?? '0') ?? 0,
      price3Months:
          double.tryParse(json['price_3_months']?.toString() ?? '0') ?? 0,
      priceYear: double.tryParse(json['price_year']?.toString() ?? '0') ?? 0,
      features: features,
      isActive: json['is_active'] != false,
      billingOptions: options,
    );
  }
}
