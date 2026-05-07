import 'package:flutter/material.dart';

import '../app_localization.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/followfun_design.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.localization,
    required this.onLanguageSelected,
  });

  final AppLocalization localization;
  final ValueChanged<AppLanguage> onLanguageSelected;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _loading = false;
  late AppLanguage _selectedLanguage;

  @override
  void initState() {
    super.initState();
    _selectedLanguage = widget.localization.language;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final AppLocalization i18n = widget.localization;
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _loading = true);
    try {
      await ApiService.instance.register(
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        phone: _phoneController.text.trim(),
      );
      if (!mounted) return;
      _showMessage('${i18n.tr('register')}成功，请登录');
      Navigator.pop(context);
    } on ApiException catch (error) {
      // 优先展示后端返回的字段级校验信息，避免只看到笼统的“参数验证失败”。
      String message = error.message;
      final Map<String, dynamic>? details = error.details;
      if (details != null && details.isNotEmpty) {
        final dynamic fieldErrors = details['fieldErrors'];
        if (fieldErrors is Map && fieldErrors.isNotEmpty) {
          message = '$message：${fieldErrors.values.first}';
        } else {
          final String firstDetail = details.values.first.toString();
          message = '$message：$firstDetail';
        }
      }
      _showMessage(message);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalization i18n = widget.localization;
    return FollowFunGradientScaffold(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: AppTheme.brandGradient,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: AppTheme.primary.withValues(alpha: 0.24),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.person_add_alt_1_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          i18n.tr('createAccount'),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          i18n.tr('joinSlogan'),
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              GlassCard(
                padding: const EdgeInsets.all(16),
                radius: 26,
                opacity: 0.68,
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: <Widget>[
                      DropdownButtonFormField<AppLanguage>(
                        initialValue: _selectedLanguage,
                        decoration: InputDecoration(
                          labelText: i18n.tr('region'),
                        ),
                        items: widget.localization.supportedLanguages.map((
                          AppLanguage language,
                        ) {
                          return DropdownMenuItem<AppLanguage>(
                            value: language,
                            child: Text(
                              widget.localization.languageDisplay(language),
                            ),
                          );
                        }).toList(),
                        onChanged: (AppLanguage? value) {
                          if (value == null) return;
                          setState(() => _selectedLanguage = value);
                          widget.onLanguageSelected(value);
                          _showMessage(
                            '${i18n.tr('languageSwitched')} '
                            '${widget.localization.languageDisplay(value)}',
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _usernameController,
                        decoration: InputDecoration(
                          labelText: i18n.tr('username'),
                          hintText: '3-50位',
                        ),
                        validator: (String? value) {
                          final String v = (value ?? '').trim();
                          if (v.isEmpty) return '请输入用户名';
                          if (v.length < 3 || v.length > 50) {
                            return '用户名长度需在 3-50 位';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailController,
                        decoration: InputDecoration(
                          labelText: i18n.tr('email'),
                        ),
                        validator: (String? value) {
                          final String v = (value ?? '').trim();
                          if (v.isEmpty) return '请输入邮箱';
                          if (!RegExp(
                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                          ).hasMatch(v)) {
                            return '邮箱格式不正确';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: i18n.tr('phoneNumber'),
                          hintText: '至少11位',
                        ),
                        validator: (String? value) {
                          final String v = (value ?? '').trim();
                          if (v.isEmpty) return '请输入手机号';
                          if (v.length < 11) return '手机号长度不足';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: i18n.tr('password'),
                          hintText: '6-100位',
                        ),
                        validator: (String? value) {
                          final String v = value ?? '';
                          if (v.isEmpty) return '请输入密码';
                          if (v.length < 6) return '密码至少 6 位';
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      GradientButton(
                        onPressed: _loading ? null : _handleRegister,
                        label: _loading
                            ? i18n.tr('registerProcessing')
                            : i18n.tr('submitRegister'),
                        radius: 24,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
