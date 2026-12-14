// screens/auth/login_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/auth_service.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _email    = TextEditingController();
  final _pass     = TextEditingController();
  final _formKey  = GlobalKey<FormState>();
  final _emailFocus = FocusNode();
  final _passFocus  = FocusNode();
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  String? _successMsg;

  late AnimationController _bgController;
  late Animation<double>   _bgAnimation;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
        vsync: this, duration: const Duration(seconds: 6))
      ..repeat(reverse: true);
    _bgAnimation =
        CurvedAnimation(parent: _bgController, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _bgController.dispose();
    _email.dispose();
    _pass.dispose();
    _emailFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  // ── تسجيل دخول بالإيميل ─────────────────────────────────────────────
  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() { _loading = true; _error = null; _successMsg = null; });
    try {
      await AuthService().signIn(_email.text.trim(), _pass.text.trim());
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e.code));
    } catch (e) {
      if (mounted) setState(() => _error = 'Giriş başarısız. Tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Google Sign-In (تحذير SHA-1 يُعرض بشكل واضح الآن) ───────────────
  Future<void> _googleSignIn() async {
    setState(() { _loading = true; _error = null; _successMsg = null; });
    try {
      final result = await AuthService().signInWithGoogle();
      if (result == null && mounted) setState(() => _loading = false);
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e.code));
    } catch (e) {
      if (mounted) {
        final msg = e.toString();
        if (msg.contains('canceled') || msg.contains('12501') ||
            msg.contains('sign_in_canceled')) {
          setState(() => _error = null);
        } else if (msg.contains('SHA') || msg.contains('idToken')) {
          setState(() => _error =
              'Google ile giriş için Firebase Console\'a SHA-1 eklemeniz gerekiyor.\n'
              'Bkz: Project Settings → Android app → Add fingerprint');
        } else {
          setState(() => _error =
              'Google ile giriş yapılamadı. Lütfen tekrar deneyin.');
        }
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── نسيت كلمة المرور — مُصلح ─────────────────────────────────────────
  void _showResetDialog() {
    final ctrl = TextEditingController(text: _email.text);
    bool sending = false;
    showDialog(
      context: context,
      barrierDismissible: !sending,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: const Color(0xFF1C2333),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Şifre Sıfırla',
              style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'E-posta adresinize sıfırlama bağlantısı göndereceğiz.',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                onSubmitted: (_) async {
                  if (ctrl.text.trim().isEmpty || !ctrl.text.contains('@')) return;
                  setDlg(() => sending = true);
                  try {
                    await AuthService().resetPassword(ctrl.text.trim());
                    if (context.mounted) {
                      Navigator.pop(ctx);
                      setState(() => _successMsg =
                          'Sıfırlama bağlantısı gönderildi! E-postanızı kontrol edin.');
                    }
                  } catch (e) {
                    setDlg(() => sending = false);
                    if (context.mounted) {
                      // ignore: use_build_context_synchronously
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(_friendlyError(e.toString())),
                        backgroundColor: Colors.red[700],
                      ));
                    }
                  }
                },
                decoration: InputDecoration(
                  hintText: 'email@example.com',
                  hintStyle: const TextStyle(color: Colors.white30),
                  prefixIcon: const Icon(Icons.email_outlined,
                      color: Colors.white38, size: 20),
                  filled: true,
                  fillColor: const Color(0xFF0D1117),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                          color: Color(0xFF00E5FF), width: 1.5)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal',
                    style: TextStyle(color: Colors.white38))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))),
              onPressed: sending
                  ? null
                  : () async {
                      final email = ctrl.text.trim();
                      if (email.isEmpty || !email.contains('@')) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Lütfen geçerli bir e-posta girin.'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      setDlg(() => sending = true);
                      try {
                        await AuthService().resetPassword(email);
                        if (context.mounted) {
                          Navigator.pop(ctx);
                          setState(() => _successMsg =
                              'Sıfırlama bağlantısı gönderildi! E-postanızı kontrol edin.');
                        }
                      } on FirebaseAuthException catch (e) {
                        setDlg(() => sending = false);
                        if (context.mounted) {
                          // ignore: use_build_context_synchronously
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(_friendlyError(e.code)),
                            backgroundColor: Colors.red[700],
                          ));
                        }
                      } catch (e) {
                        setDlg(() => sending = false);
                        if (context.mounted) {
                          // ignore: use_build_context_synchronously
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Gönderilemedi. İnternet bağlantınızı kontrol edin.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
              child: sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black))
                  : const Text('Gönder'),
            ),
          ],
        ),
      ),
    );
  }

  String _friendlyError(String code) {
    switch (code) {
      case 'user-not-found':        return 'Bu e-posta ile kayıtlı hesap bulunamadı.';
      case 'wrong-password':        return 'Hatalı şifre. Lütfen tekrar deneyin.';
      case 'invalid-credential':    return 'E-posta veya şifre hatalı.';
      case 'invalid-email':         return 'Lütfen geçerli bir e-posta girin.';
      case 'too-many-requests':     return 'Çok fazla deneme. Lütfen daha sonra tekrar deneyin.';
      case 'network-request-failed':return 'Ağ hatası. İnternet bağlantınızı kontrol edin.';
      case 'user-disabled':         return 'Bu hesap devre dışı bırakılmış.';
      default:
        if (code.contains('SHA') || code.contains('idToken'))
          // ignore: curly_braces_in_flow_control_structures
          return 'Google girişi için SHA-1 Firebase Console\'a eklenmelidir.';
        return 'Giriş başarısız: $code';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: Stack(
        children: [
          // Animated blobs
          AnimatedBuilder(
            animation: _bgAnimation,
            // ignore: unnecessary_underscores
            builder: (_, __) => Stack(children: [
              Positioned(
                top: -80 + 40 * _bgAnimation.value,
                left: -60,
                child: _blob(260, const Color(0xFF00E5FF), 0.12),
              ),
              Positioned(
                bottom: -100 + 30 * (1 - _bgAnimation.value),
                right: -80,
                child: _blob(280, const Color(0xFF76FF03), 0.10),
              ),
              Positioned(
                top: 200 + 20 * _bgAnimation.value,
                right: -50,
                child: _blob(180, const Color(0xFF0091EA), 0.09),
              ),
            ]),
          ),
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 60),
                    // Logo
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF00E5FF), Color(0xFF0091EA)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              // ignore: deprecated_member_use
                              color: const Color(0xFF00E5FF).withOpacity(0.3),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            )
                          ],
                        ),
                        child: const Icon(Icons.home_rounded,
                            color: Colors.white, size: 38),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Center(
                      child: Text('Akıllı Oda',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          )),
                    ),
                    const Center(
                      child: Text('İklim Kontrol Sistemi',
                          style: TextStyle(
                            color: Color(0xFF00E5FF),
                            fontSize: 13,
                            letterSpacing: 1.5,
                          )),
                    ),
                    const SizedBox(height: 40),

                    // ── رسالة خطأ ────────────────────────────────────────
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
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline_rounded,
                                color: Colors.redAccent, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(_error!,
                                  style: const TextStyle(
                                      color: Colors.redAccent, fontSize: 13)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // ── رسالة نجاح (إرسال reset link) ────────────────────
                    if (_successMsg != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          // ignore: deprecated_member_use
                          color: const Color(0xFF76FF03).withOpacity(0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              // ignore: deprecated_member_use
                              color: const Color(0xFF76FF03).withOpacity(0.3)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.check_circle_outline_rounded,
                              color: Color(0xFF76FF03), size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(_successMsg!,
                                style: const TextStyle(
                                    color: Color(0xFF76FF03), fontSize: 13)),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // ── Email ─────────────────────────────────────────────
                    _label('E-posta Adresi'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _email,
                      focusNode: _emailFocus,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(color: Colors.white),
                      // Enter → انتقل لحقل كلمة المرور
                      onFieldSubmitted: (_) =>
                          FocusScope.of(context).requestFocus(_passFocus),
                      decoration: _inputDeco(
                          'ornek@email.com', Icons.email_outlined),
                      validator: (v) => v == null || !v.contains('@')
                          ? 'Geçerli bir e-posta girin'
                          : null,
                    ),
                    const SizedBox(height: 20),

                    // ── Password ──────────────────────────────────────────
                    _label('Şifre'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _pass,
                      focusNode: _passFocus,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(color: Colors.white),
                      // Enter → سجّل الدخول مباشرة
                      onFieldSubmitted: (_) => _signIn(),
                      decoration: _inputDeco(
                        '••••••••',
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
                          ? 'En az 6 karakter girin'
                          : null,
                    ),
                    const SizedBox(height: 10),

                    // Forgot password
                    Align(
                      alignment: Alignment.centerRight,
                      child: GestureDetector(
                        onTap: _showResetDialog,
                        child: const Text('Şifremi Unuttum?',
                            style: TextStyle(
                                color: Color(0xFF00E5FF), fontSize: 13)),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // ── Sign In button ─────────────────────────────────────
                    _primaryButton(
                      label: 'Giriş Yap',
                      loading: _loading,
                      onTap: _signIn,
                    ),
                    const SizedBox(height: 16),

                    // Divider
                    Row(children: [
                      Expanded(
                          child: Divider(
                              // ignore: deprecated_member_use
                              color: Colors.white.withOpacity(0.12))),
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 14),
                        child: Text('veya',
                            style: TextStyle(
                                // ignore: deprecated_member_use
                                color: Colors.white.withOpacity(0.35),
                                fontSize: 12)),
                      ),
                      Expanded(
                          child: Divider(
                              // ignore: deprecated_member_use
                              color: Colors.white.withOpacity(0.12))),
                    ]),
                    const SizedBox(height: 16),

                    // Google button
                    _googleButton(),
                    const SizedBox(height: 28),

                    // Register link
                    Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Hesabınız yok mu? ',
                              style: TextStyle(
                                  // ignore: deprecated_member_use
                                  color: Colors.white.withOpacity(0.45),
                                  fontSize: 14)),
                          GestureDetector(
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const RegisterScreen())),
                            child: const Text('Hesap Oluştur',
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
        ],
      ),
    );
  }

  // ── helpers ──────────────────────────────────────────────────────────
  Widget _blob(double size, Color color, double opacity) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          // ignore: deprecated_member_use
          color: color.withOpacity(opacity)),
    );

  Widget _label(String text) => Text(text,
      style: const TextStyle(
          color: Colors.white70,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3));

  InputDecoration _inputDeco(String hint, IconData icon,
          {Widget? suffix}) =>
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

  Widget _primaryButton(
          {required String label,
          required bool loading,
          required VoidCallback onTap}) =>
      GestureDetector(
        onTap: loading ? null : onTap,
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
                    .withOpacity(loading ? 0.1 : 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              )
            ],
          ),
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : Text(label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    )),
          ),
        ),
      );

  Widget _googleButton() => GestureDetector(
        onTap: _loading ? null : _googleSignIn,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: const Color(0xFF1C2333),
            borderRadius: BorderRadius.circular(16),
            border:
                // ignore: deprecated_member_use
                Border.all(color: Colors.white.withOpacity(0.10)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ignore: sized_box_for_whitespace
              Container(
                width: 24,
                height: 24,
                child: const Text('G',
                    style: TextStyle(
                      color: Color(0xFF4285F4),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center),
              ),
              const SizedBox(width: 12),
              const Text('Google ile Devam Et',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
}