import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../blocs/settings_cubit.dart';
import '../core/login_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  String _selectedProvider = 'netease';
  String? _qrKey;
  String? _qrUrl;
  bool _isLoading = false;
  String? _errorMessage;
  Timer? _checkTimer;
  int _checkCount = 0;
  static const int _maxChecks = 120; // 2 minutes

  @override
  void initState() {
    super.initState();
    _generateQrCode();
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    super.dispose();
  }

  Future<void> _generateQrCode() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await LoginService.generateQrKey(_selectedProvider);
      if (result != null) {
        setState(() {
          _qrKey = result['key'];
          _qrUrl = result['qrUrl'];
          _isLoading = false;
        });
        _startQrCheck();
      } else {
        setState(() {
          _errorMessage = 'Failed to generate QR code';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  void _startQrCheck() {
    _checkCount = 0;
    _checkTimer?.cancel();
    _checkTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      _checkCount++;
      if (_checkCount > _maxChecks) {
        timer.cancel();
        setState(() {
          _errorMessage = 'QR code expired. Please refresh.';
        });
        return;
      }

      final status = await LoginService.checkQrStatus(_selectedProvider, _qrKey!);
      if (status != null) {
        final code = status['code'];
        if (code == 803) {
          // Login successful
          timer.cancel();
          final userData = status['data'];
          if (userData != null) {
            context.read<SettingsCubit>().setLoggedIn(
              true,
              userId: userData['userId']?.toString() ?? '',
              userName: userData['nickname'] ?? 'User',
              userAvatar: userData['avatarUrl']?.toString() ?? '',
            );
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Login successful!')),
            );
          }
        } else if (code == 800) {
          // QR code expired
          timer.cancel();
          setState(() {
            _errorMessage = 'QR code expired. Please refresh.';
          });
        }
      }
    });
  }

  void _refreshQrCode() {
    _checkTimer?.cancel();
    _generateQrCode();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Login'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Provider selection
              Text(
                'Select music platform',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ProviderButton(
                    name: 'Netease',
                    icon: Icons.music_note,
                    selected: _selectedProvider == 'netease',
                    onTap: () {
                      setState(() => _selectedProvider = 'netease');
                      _refreshQrCode();
                    },
                  ),
                  const SizedBox(width: 16),
                  _ProviderButton(
                    name: 'Kugou',
                    icon: Icons.library_music,
                    selected: _selectedProvider == 'kugou',
                    onTap: () {
                      setState(() => _selectedProvider = 'kugou');
                      _refreshQrCode();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // QR code display
              if (_isLoading)
                const CircularProgressIndicator()
              else if (_errorMessage != null)
                Column(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _refreshQrCode,
                      child: const Text('Refresh'),
                    ),
                  ],
                )
              else if (_qrUrl != null)
                Column(
                  children: [
                    Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          'QR Code\n\nScan with\n${_selectedProvider == 'netease' ? 'Netease Music' : 'Kugou Music'}\nApp',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Waiting for scan...',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Expires in ${_maxChecks - _checkCount} seconds',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: _refreshQrCode,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh QR Code'),
                    ),
                  ],
                ),

              const SizedBox(height: 32),
              const Divider(),
              const SizedBox(height: 16),
              Text(
                'Note: Login is optional. You can still play local music without logging in.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  final String name;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ProviderButton({
    required this.name,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 100,
        height: 80,
        decoration: BoxDecoration(
          color: selected 
            ? Theme.of(context).colorScheme.primaryContainer
            : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: selected 
            ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2)
            : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: selected 
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              name,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: selected 
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}