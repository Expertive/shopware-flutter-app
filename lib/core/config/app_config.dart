class AppConfig {
  AppConfig._();

  // Compile-time defaults (override via --dart-define). Runtime values can be
  // changed in the connection form and persisted to SharedPreferences.

  static String baseUrl = _normalizeUrl(const String.fromEnvironment(
    'SHOPWARE_BASE_URL',
    defaultValue: 'https://shop.example.com/',
  ));

  static String mobileSalesChannelId = const String.fromEnvironment(
    'SHOPWARE_SALES_CHANNEL_ID',
    defaultValue: '',
  );

  static String mobileAppSecret = const String.fromEnvironment(
    'MOBILE_APP_SECRET',
    defaultValue: '',
  );

  /// Bump via --dart-define=BUILD_PROFILE=... on each Store QA / prod deploy
  /// so stale SharedPreferences from a previous instance are discarded.
  static const String buildProfile = String.fromEnvironment(
    'BUILD_PROFILE',
    defaultValue: 'default',
  );

  /// Bootstrapped at startup — do not set manually.
  static String salesChannelAccessKey = '';

  static String salesChannelDomain = const String.fromEnvironment(
    'SHOPWARE_SALES_CHANNEL_DOMAIN',
    defaultValue: 'Storefront',
  );

  static String primaryColorHex = '#1976D2';

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);

  static void update({
    String? newBaseUrl,
    String? newSalesChannelId,
    String? newMobileAppSecret,
    String? newSalesChannelDomain,
    String? newPrimaryColorHex,
  }) {
    if (newBaseUrl != null && newBaseUrl.isNotEmpty) {
      baseUrl = _normalizeUrl(newBaseUrl);
    }
    if (newSalesChannelId != null) {
      mobileSalesChannelId = newSalesChannelId.trim();
    }
    if (newMobileAppSecret != null) {
      mobileAppSecret = newMobileAppSecret;
    }
    if (newSalesChannelDomain != null && newSalesChannelDomain.isNotEmpty) {
      salesChannelDomain = newSalesChannelDomain;
    }
    if (newPrimaryColorHex != null && newPrimaryColorHex.isNotEmpty) {
      primaryColorHex = newPrimaryColorHex;
    }
  }

  static String _normalizeUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      return trimmed;
    }
    return trimmed.endsWith('/') ? trimmed : '$trimmed/';
  }

  static bool get hasConnectionSettings =>
      baseUrl.isNotEmpty &&
      mobileSalesChannelId.isNotEmpty &&
      mobileAppSecret.isNotEmpty;

  // API Endpoints
  static const String layoutEndpoint = '/store-api/flutter/layout';
  static const String productsEndpoint = '/store-api/product';
  static const String categoriesEndpoint = '/store-api/category';

  static String appName = 'Shopware Flutter App';
  static String defaultHomePageId = '';
  static String? logoUrl;
  static String? currencyIsoCode;

  static const int cacheExpirationMinutes = 30;
  static const int maxCacheSize = 100;

  static const double defaultPadding = 16.0;
  static const double cardElevation = 2.0;
  static const double borderRadius = 8.0;

  static const Duration shortAnimation = Duration(milliseconds: 200);
  static const Duration mediumAnimation = Duration(milliseconds: 300);
  static const Duration longAnimation = Duration(milliseconds: 500);

  static const primaryColor = 0xFF1976D2;
  static const secondaryColor = 0xFF03DAC6;
  static const errorColor = 0xFFB00020;
  static const surfaceColor = 0xFFFFFFFF;
  static const backgroundColor = 0xFFF5F5F5;

  static const double headingFontSize = 24.0;
  static const double subHeadingFontSize = 18.0;
  static const double bodyFontSize = 14.0;
  static const double captionFontSize = 12.0;
}
