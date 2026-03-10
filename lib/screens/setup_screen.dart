import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/theme.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import 'qr_scanner_screen.dart';

class SetupScreen extends StatefulWidget {
  final bool isEditing;
  const SetupScreen({super.key, this.isEditing = false});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _urlController;
  late final TextEditingController _tokenController;
  bool _tokenObscured = true;
  bool _isTesting = false;
  bool _isSaving = false;
  bool _manualExpanded = false;
  String? _testResult;
  bool _testSuccess = false;

  @override
  void initState() {
    super.initState();
    final provider = context.read<AppProvider>();
    _urlController = TextEditingController(text: provider.apiUrl ?? '');
    _tokenController = TextEditingController(text: provider.stationToken ?? '');
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isTesting = true;
      _testResult = null;
    });

    try {
      final provider = context.read<AppProvider>();
      final branch = await provider.testConnection(
        _urlController.text.trim(),
        _tokenController.text.trim(),
      );
      setState(() {
        _testSuccess = true;
        _testResult = 'Connected to $branch';
      });
    } on UnauthorizedException {
      setState(() {
        _testSuccess = false;
        _testResult = 'Invalid token — check your station token.';
      });
    } on ApiException catch (e) {
      setState(() {
        _testSuccess = false;
        _testResult = 'Connection failed: ${e.message}';
      });
    } catch (e) {
      setState(() {
        _testSuccess = false;
        _testResult = 'Error: $e';
      });
    } finally {
      setState(() => _isTesting = false);
    }
  }

  Future<void> _saveAndContinue() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final provider = context.read<AppProvider>();
      await provider.saveConfig(
        url: _urlController.text.trim(),
        token: _tokenController.text.trim(),
      );

      if (!mounted) return;
      if (widget.isEditing) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushNamed('/printer-discovery');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wendo Printer Setup'),
        automaticallyImplyLeading: widget.isEditing,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                // Logo / branding area
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.print_rounded, size: 48, color: Colors.white),
                      SizedBox(height: 8),
                      Text(
                        'Wendo Printer',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Print Station Configuration',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // ── Primary action: Scan QR ──────────────────────────────
                ElevatedButton.icon(
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 22),
                  label: const Text(
                    'Scan QR Code',
                    style: TextStyle(fontSize: 16),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: AppTheme.primary,
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const QrScannerScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Scan the QR code from Wendo RMS to configure automatically.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 24),

                // ── Manual entry expander ────────────────────────────────
                InkWell(
                  onTap: () => setState(() => _manualExpanded = !_manualExpanded),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Enter manually',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _manualExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: AppTheme.primary,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),

                if (_manualExpanded) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _urlController,
                    decoration: const InputDecoration(
                      labelText: 'Server URL',
                      hintText: 'https://api.wendo-rms.co.ke/api/v1',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    validator: (v) {
                      if (!_manualExpanded) return null;
                      if (v == null || v.trim().isEmpty) return 'Required';
                      if (!v.trim().startsWith('http')) {
                        return 'Must start with http:// or https://';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _tokenController,
                    obscureText: _tokenObscured,
                    decoration: InputDecoration(
                      labelText: 'Station Token',
                      hintText: 'pst_...',
                      prefixIcon: const Icon(Icons.vpn_key_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _tokenObscured
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                        ),
                        onPressed: () =>
                            setState(() => _tokenObscured = !_tokenObscured),
                      ),
                    ),
                    autocorrect: false,
                    validator: (v) {
                      if (!_manualExpanded) return null;
                      if (v == null || v.trim().isEmpty) return 'Required';
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Test result banner
                  if (_testResult != null)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _testSuccess
                            ? AppTheme.success.withAlpha(25)
                            : AppTheme.error.withAlpha(25),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _testSuccess ? AppTheme.success : AppTheme.error,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _testSuccess
                                ? Icons.check_circle_outline
                                : Icons.error_outline,
                            color: _testSuccess ? AppTheme.success : AppTheme.error,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _testResult!,
                              style: TextStyle(
                                color: _testSuccess
                                    ? AppTheme.success
                                    : AppTheme.error,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_testResult != null) const SizedBox(height: 16),

                  OutlinedButton.icon(
                    icon: _isTesting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_tethering_rounded),
                    label: Text(_isTesting ? 'Testing...' : 'Test Connection'),
                    onPressed: _isTesting ? null : _testConnection,
                  ),
                  const SizedBox(height: 12),

                  ElevatedButton.icon(
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(_isSaving
                        ? 'Saving...'
                        : widget.isEditing
                            ? 'Save Changes'
                            : 'Save & Continue'),
                    onPressed: _isSaving ? null : _saveAndContinue,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
