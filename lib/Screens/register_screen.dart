// screens/auth/register_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/auth_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name     = TextEditingController();
  final _email    = TextEditingController();
  final _pass     = TextEditingController();
  final _confirm  = TextEditingController();
  final _formKey  = GlobalKey<FormState>();

  // FocusNodes for Enter-key navigation
  final _nameFocus    = FocusNode();
  final _emailFocus   = FocusNode();
  final _passFocus    = FocusNode();
  final _confirmFocus = FocusNode();

  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose(); _email.dispose();
    _pass.dispose(); _confirm.dispose();
    _nameFocus.dispose(); _emailFocus.dispose();
    _passFocus.dispose(); _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() { _loading = true; _error = null; });
    try {
      await AuthService().signUp(
          _email.text.trim(), _pass.text.trim(), _name.text.trim());
      if (mounted) Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e.code));
    } catch (e) {
      if (mounted) setState(() => _error = 'Kayıt başarısız. Tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendlyError(String code) {
    switch (code) {
      case 'email-already-in-use': return 'Bu e-posta zaten kayıtlı.';
      case 'weak-password':        return 'Şifre çok zayıf. En az 6 karakter kullanın.';
      case 'invalid-email':        return 'Lütfen geçerli bir e-posta girin.';
      default:                     return 'Kayıt başarısız: $code';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                // Back button
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      // ignore: deprecated_member_use
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white70, size: 20),
                  ),
                ),
                const SizedBox(height: 28),
                const Text('Hesap Oluştur',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    )),
                const SizedBox(height: 6),
                const Text('Akıllı Oda sistemine katılın',
                    style: TextStyle(color: Colors.white38, fontSize: 14)),
                const SizedBox(height: 32),

                // Error
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      // ignore: deprecated_member_use
                      color: Colors.red.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          // ignore: deprecated_member_use
                          Border.all(color: Colors.red.withOpacity(0.3)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.error_outline_rounded,
                          color: Colors.redAccent, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(_error!,
                              style: const TextStyle(
                                  color: Colors.redAccent, fontSize: 13))),
                    ]),
                  ),
                  const SizedBox(height: 20),
                ],

                // ── Ad Soyad ─────────────────────────────────────────────
                _label('Ad Soyad'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _name,
                  focusNode: _nameFocus,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(color: Colors.white),
                  onFieldSubmitted: (_) =>
                      FocusScope.of(context).requestFocus(_emailFocus),
                  decoration: _deco('Adınız Soyadınız', Icons.person_outlined),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Adınızı girin'
                      : null,
                ),
                const SizedBox(height: 18),

                // ── E-posta ───────────────────────────────────────────────
                _label('E-posta Adresi'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _email,
                  focusNode: _emailFocus,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  style: const TextStyle(color: Colors.white),
                  onFieldSubmitted: (_) =>
                      FocusScope.of(context).requestFocus(_passFocus),
                  decoration:
                      _deco('ornek@email.com', Icons.email_outlined),
                  validator: (v) => v == null || !v.contains('@')
                      ? 'Geçerli bir e-posta girin'
                      : null,
                ),
                const SizedBox(height: 18),

                // ── Şifre ─────────────────────────────────────────────────
                _label('Şifre'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _pass,
                  focusNode: _passFocus,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.next,
                  style: const TextStyle(color: Colors.white),
                  onFieldSubmitted: (_) =>
                      FocusScope.of(context).requestFocus(_confirmFocus),
                  decoration: _deco(
                    'En az 6 karakter',
                    Icons.lock_outlined,
                    suffix: IconButton(
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: Colors.white38,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) => v == null || v.length < 6
                      ? 'En az 6 karakter'
                      : null,
                ),
                const SizedBox(height: 18),

                // ── Şifre Tekrar ──────────────────────────────────────────
                _label('Şifre Tekrar'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _confirm,
                  focusNode: _confirmFocus,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(color: Colors.white),
                  // Enter → kayıt ol
                  onFieldSubmitted: (_) => _register(),
                  decoration:
                      _deco('Şifreyi tekrar girin', Icons.lock_outlined),
                  validator: (v) => v != _pass.text
                      ? 'Şifreler eşleşmiyor'
                      : null,
                ),
                const SizedBox(height: 32),

                // ── Kayıt ol butonu ───────────────────────────────────────
                GestureDetector(
                  onTap: _loading ? null : _register,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFF00E5FF), Color(0xFF0091EA)]),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00E5FF)
                              // ignore: deprecated_member_use
                              .withOpacity(_loading ? 0.1 : 0.3),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        )
                      ],
                    ),
                    child: Center(
                      child: _loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Text('Kayıt Ol',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              )),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('Zaten hesabınız var mı? ',
                      style: TextStyle(
                          // ignore: deprecated_member_use
                          color: Colors.white.withOpacity(0.45),
                          fontSize: 14)),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Text('Giriş Yap',
                        style: TextStyle(
                          color: Color(0xFF00E5FF),
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        )),
                  ),
                ]),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String t) => Text(t,
      style: const TextStyle(
          color: Colors.white70,
          fontSize: 13,
          fontWeight: FontWeight.w600));

  InputDecoration _deco(String hint, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: Colors.white38, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFF1C2333),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide:
                const BorderSide(color: Color(0xFF00E5FF), width: 1.5)),
      );
}