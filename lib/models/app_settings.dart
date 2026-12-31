import 'package:cloud_firestore/cloud_firestore.dart';

/// Equivalente a Settings en Kotlin (id fijo "config" en users/{uid}/settings/config).
class AppSettings {
  final String id;
  final String userId;
  final String businessName;
  final String businessTaxId;
  final String businessAddress;
  final String businessPhone;
  final String ticketHeader;
  final String ticketFooter;
  final double taxRate;
  final String currencySymbol;
  final bool lowStockGlobalAlert;
  final String logoBase64;
  final String countryFiscalRegime;
  final String postalCode;
  final bool legalTermsAccepted;
  final String legalTermsAcceptedAt;
  final String posViewMode;
  final int themePrimaryColor;
  final int themeSecondaryColor;
  final Timestamp? updatedAt;

  const AppSettings({
    this.id = 'config',
    this.userId = '',
    this.businessName = 'Mi Comercio',
    this.businessTaxId = 'XAXX010101000',
    this.businessAddress = 'Av. Principal #100',
    this.businessPhone = '555-123-4567',
    this.ticketHeader = '¡Gracias por su compra!',
    this.ticketFooter = 'Conserve este ticket para cualquier cambio o aclaración.',
    this.taxRate = 16.0,
    this.currencySymbol = r'$',
    this.lowStockGlobalAlert = true,
    this.logoBase64 = '',
    this.countryFiscalRegime = 'MEXICO',
    this.postalCode = '06000',
    this.legalTermsAccepted = false,
    this.legalTermsAcceptedAt = '',
    this.posViewMode = 'grid',
    this.themePrimaryColor = 0,
    this.themeSecondaryColor = 0,
    this.updatedAt,
  });

  factory AppSettings.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return AppSettings(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      businessName: d['businessName'] as String? ?? 'Mi Comercio',
      businessTaxId: d['businessTaxId'] as String? ?? '',
      businessAddress: d['businessAddress'] as String? ?? '',
      businessPhone: d['businessPhone'] as String? ?? '',
      ticketHeader: d['ticketHeader'] as String? ?? '¡Gracias por su compra!',
      ticketFooter: d['ticketFooter'] as String? ?? 'Conserve su comprobante.',
      taxRate: (d['taxRate'] as num?)?.toDouble() ?? 16.0,
      currencySymbol: d['currencySymbol'] as String? ?? r'$',
      lowStockGlobalAlert: d['lowStockGlobalAlert'] as bool? ?? true,
      logoBase64: d['logoBase64'] as String? ?? '',
      countryFiscalRegime: d['countryFiscalRegime'] as String? ?? 'MEXICO',
      postalCode: d['postalCode'] as String? ?? '',
      legalTermsAccepted: d['legalTermsAccepted'] as bool? ?? false,
      legalTermsAcceptedAt: d['legalTermsAcceptedAt'] as String? ?? '',
      posViewMode: d['posViewMode'] as String? ?? 'grid',
      themePrimaryColor: (d['themePrimaryColor'] as num?)?.toInt() ?? 0,
      themeSecondaryColor: (d['themeSecondaryColor'] as num?)?.toInt() ?? 0,
      updatedAt: d['updatedAt'] as Timestamp?,
    );
  }

  factory AppSettings.fromLocalJson(Map<String, dynamic> d, {String localAccountName = 'Comercio Local'}) =>
      AppSettings(
        userId: 'local_account',
        businessName: d['businessName'] as String? ?? localAccountName,
        businessTaxId: d['businessTaxId'] as String? ?? '',
        businessAddress: d['businessAddress'] as String? ?? '',
        businessPhone: d['businessPhone'] as String? ?? '',
        ticketHeader: d['ticketHeader'] as String? ?? '¡Gracias por su compra!',
        ticketFooter: d['ticketFooter'] as String? ?? 'Conserve su comprobante.',
        taxRate: (d['taxRate'] as num?)?.toDouble() ?? 16.0,
        currencySymbol: d['currencySymbol'] as String? ?? r'$',
        logoBase64: d['logoBase64'] as String? ?? '',
        countryFiscalRegime: d['countryFiscalRegime'] as String? ?? 'MEXICO',
        postalCode: d['postalCode'] as String? ?? '06000',
        legalTermsAccepted: d['legalTermsAccepted'] as bool? ?? false,
        legalTermsAcceptedAt: d['legalTermsAcceptedAt'] as String? ?? '',
        posViewMode: d['posViewMode'] as String? ?? 'grid',
        themePrimaryColor: (d['themePrimaryColor'] as num?)?.toInt() ?? 0,
        themeSecondaryColor: (d['themeSecondaryColor'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      'userId': userId,
      'businessName': businessName,
      'taxRate': taxRate,
      'currencySymbol': currencySymbol,
      'lowStockGlobalAlert': lowStockGlobalAlert,
      'countryFiscalRegime': countryFiscalRegime,
      'legalTermsAccepted': legalTermsAccepted,
    };
    if (businessTaxId.isNotEmpty) m['businessTaxId'] = businessTaxId;
    if (businessAddress.isNotEmpty) m['businessAddress'] = businessAddress;
    if (businessPhone.isNotEmpty) m['businessPhone'] = businessPhone;
    if (ticketHeader.isNotEmpty) m['ticketHeader'] = ticketHeader;
    if (ticketFooter.isNotEmpty) m['ticketFooter'] = ticketFooter;
    if (logoBase64.isNotEmpty) m['logoBase64'] = logoBase64;
    if (postalCode.isNotEmpty) m['postalCode'] = postalCode;
    if (legalTermsAcceptedAt.isNotEmpty) m['legalTermsAcceptedAt'] = legalTermsAcceptedAt;
    m['posViewMode'] = posViewMode;
    if (themePrimaryColor != 0) m['themePrimaryColor'] = themePrimaryColor;
    if (themeSecondaryColor != 0) m['themeSecondaryColor'] = themeSecondaryColor;
    return m;
  }

  Map<String, dynamic> toLocalJson() => {
        'businessName': businessName,
        'businessTaxId': businessTaxId,
        'businessAddress': businessAddress,
        'businessPhone': businessPhone,
        'ticketHeader': ticketHeader,
        'ticketFooter': ticketFooter,
        'taxRate': taxRate,
        'currencySymbol': currencySymbol,
        'logoBase64': logoBase64,
        'countryFiscalRegime': countryFiscalRegime,
        'postalCode': postalCode,
        'legalTermsAccepted': legalTermsAccepted,
        'legalTermsAcceptedAt': legalTermsAcceptedAt,
        'posViewMode': posViewMode,
        'themePrimaryColor': themePrimaryColor,
        'themeSecondaryColor': themeSecondaryColor,
      };

  AppSettings copyWith({
    String? userId,
    String? businessName,
    String? businessTaxId,
    String? businessAddress,
    String? businessPhone,
    String? ticketHeader,
    String? ticketFooter,
    double? taxRate,
    String? currencySymbol,
    bool? lowStockGlobalAlert,
    String? logoBase64,
    String? countryFiscalRegime,
    String? postalCode,
    bool? legalTermsAccepted,
    String? legalTermsAcceptedAt,
    String? posViewMode,
    int? themePrimaryColor,
    int? themeSecondaryColor,
    Timestamp? updatedAt,
  }) =>
      AppSettings(
        id: id,
        userId: userId ?? this.userId,
        businessName: businessName ?? this.businessName,
        businessTaxId: businessTaxId ?? this.businessTaxId,
        businessAddress: businessAddress ?? this.businessAddress,
        businessPhone: businessPhone ?? this.businessPhone,
        ticketHeader: ticketHeader ?? this.ticketHeader,
        ticketFooter: ticketFooter ?? this.ticketFooter,
        taxRate: taxRate ?? this.taxRate,
        currencySymbol: currencySymbol ?? this.currencySymbol,
        lowStockGlobalAlert: lowStockGlobalAlert ?? this.lowStockGlobalAlert,
        logoBase64: logoBase64 ?? this.logoBase64,
        countryFiscalRegime: countryFiscalRegime ?? this.countryFiscalRegime,
        postalCode: postalCode ?? this.postalCode,
        legalTermsAccepted: legalTermsAccepted ?? this.legalTermsAccepted,
        legalTermsAcceptedAt: legalTermsAcceptedAt ?? this.legalTermsAcceptedAt,
        posViewMode: posViewMode ?? this.posViewMode,
        themePrimaryColor: themePrimaryColor ?? this.themePrimaryColor,
        themeSecondaryColor:
            themeSecondaryColor ?? this.themeSecondaryColor,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
