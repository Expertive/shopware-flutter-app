import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/config/app_config.dart';
import '../core/services/shopware_api.dart';
import '../core/storage.dart';

/// Form to set Shopware instance URL, sales channel id, and app secret.
/// Used on bootstrap failure and from Settings for multi-instance testing.
class ConnectionSetupScreen extends StatefulWidget {
  const ConnectionSetupScreen({
    super.key,
    this.onConnected,
    this.showAsPage = true,
  });

  /// Called after a successful bootstrap (e.g. restart the app gate).
  final VoidCallback? onConnected;

  /// When false, omit Scaffold/AppBar (embedded use).
  final bool showAsPage;

  @override
  State<ConnectionSetupScreen> createState() => _ConnectionSetupScreenState();
}

class _ConnectionSetupScreenState extends State<ConnectionSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _baseUrlController;
  late final TextEditingController _salesChannelIdController;
  late final TextEditingController _secretController;

  bool _saving = false;
  bool _obscureSecret = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _baseUrlController = TextEditingController(text: AppConfig.baseUrl);
    _salesChannelIdController =
        TextEditingController(text: AppConfig.mobileSalesChannelId);
    _secretController = TextEditingController(text: AppConfig.mobileAppSecret);
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _salesChannelIdController.dispose();
    _secretController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final baseUrl = _baseUrlController.text.trim();
    final salesChannelId = _salesChannelIdController.text.trim();
    final secret = _secretController.text;

    AppConfig.update(
      newBaseUrl: baseUrl,
      newSalesChannelId: salesChannelId,
      newMobileAppSecret: secret,
    );
    AppConfig.salesChannelAccessKey = '';
    ApiClient.instance.dio.options.baseUrl = AppConfig.baseUrl;
    ApiClient.instance.dio.options.headers.remove('sw-access-key');

    await TokenStorage.instance.saveConnectionSettings(
      baseUrl: AppConfig.baseUrl,
      salesChannelId: AppConfig.mobileSalesChannelId,
      appSecret: AppConfig.mobileAppSecret,
      buildProfile: AppConfig.buildProfile,
    );
    await TokenStorage.instance.clearFlutterConfig();
    await TokenStorage.instance.clearContextToken();

    var ok = false;
    String? errorMessage;
    try {
      ok = await ShopwareApi().bootstrapAccessKey();
    } on BootstrapException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      ok = false;
    }

    if (!mounted) {
      return;
    }

    if (!ok) {
      setState(() {
        _saving = false;
        _error = errorMessage ??
            'Could not connect. Check URL, sales channel ID, secret, and that Mobile App is active.';
      });
      return;
    }

    setState(() => _saving = false);
    widget.onConnected?.call();
  }

  @override
  Widget build(BuildContext context) {
    final form = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Icon(Icons.cloud_outlined, size: 56, color: Colors.blueGrey),
          const SizedBox(height: 16),
          Text(
            'Shopware connection',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Enter the instance URL, sales channel ID, and mobile app secret. Values are saved on this device for testing other shops.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[700], height: 1.4),
          ),
          const SizedBox(height: 28),
          TextFormField(
            controller: _baseUrlController,
            decoration: const InputDecoration(
              labelText: 'Shopware base URL',
              hintText: 'https://shop.example.com/',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.url,
            autocorrect: false,
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Required';
              }
              final uri = Uri.tryParse(v.trim());
              if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
                return 'Enter a valid URL';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _salesChannelIdController,
            decoration: const InputDecoration(
              labelText: 'Sales channel ID',
              hintText: '32-character hex UUID',
              border: OutlineInputBorder(),
            ),
            autocorrect: false,
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Required';
              }
              if (!RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(v.trim())) {
                return 'Must be a 32-character hex ID';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _secretController,
            obscureText: _obscureSecret,
            decoration: InputDecoration(
              labelText: 'Mobile app secret',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureSecret ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () =>
                    setState(() => _obscureSecret = !_obscureSecret),
              ),
            ),
            autocorrect: false,
            validator: (v) {
              if (v == null || v.isEmpty) {
                return 'Required';
              }
              return null;
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _connect,
            child: _saving
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Connect & save'),
          ),
        ],
      ),
    );

    if (!widget.showAsPage) {
      return form;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Connection')),
      body: SafeArea(child: form),
    );
  }
}
