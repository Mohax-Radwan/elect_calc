import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

/// ============================================================
/// شاشات تسجيل الدخول (واجهة فقط - الربط بفايربيز في الخطوة الجاية)
/// بنفس ستايل التطبيق: teal + Material 3 + Cards + OutlineInputBorder
/// ============================================================

// ---------- ويدجت الهيدر المشترك (الأيقونة + العنوان) ----------
class _AuthHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _AuthHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const CircleAvatar(
          radius: 36,
          backgroundColor: Colors.teal,
          child: Icon(Icons.bolt, color: Colors.white, size: 40),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.teal,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54),
        ),
      ],
    );
  }
}

// ---------- تحويل أي خطأ (فايربيز / نت / وقت) لرسالة عربي مفهومة ----------
/// عامة عشان شاشة الحساب تستخدمها
String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'network-request-failed':
        return 'مفيش اتصال بالإنترنت، اتأكد من النت وجرّب تاني';
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'wrong-password':
      case 'user-not-found':
        return 'الإيميل أو كلمة السر غير صحيحة';
      case 'invalid-email':
        return 'صيغة الإيميل غير صحيحة';
      case 'user-disabled':
        return 'الحساب ده متوقف';
      case 'email-already-in-use':
        return 'الإيميل ده مسجّل بالفعل، جرّب تسجيل الدخول';
      case 'weak-password':
        return 'كلمة السر ضعيفة، اختار كلمة أقوى';
      case 'operation-not-allowed':
        return 'تسجيل الدخول بالإيميل مش مفعّل حاليًا';
      case 'too-many-requests':
        return 'محاولات كتير، استنى شوية وجرّب تاني';
      case 'requires-recent-login':
        return 'سجّل دخول تاني عشان تكمّل العملية دي';
      case 'internal-error':
        return 'حصل خطأ داخلي، جرّب تاني بعد شوية';
      default:
        return 'حصل خطأ غير متوقع (${error.code})، جرّب تاني';
    }
  }
  if (error is SocketException) {
    return 'مفيش اتصال بالإنترنت، اتأكد من النت وجرّب تاني';
  }
  if (error is TimeoutException) {
    return 'الاتصال أخد وقت طويل، اتأكد من النت وجرّب تاني';
  }
  return 'حصل خطأ غير متوقع، جرّب تاني';
}

// ---------- تأكيد ثم تسجيل الخروج (مشترك بين الزرار وشاشة الحساب) ----------
Future<void> confirmAndSignOut(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تسجيل الخروج'),
      content: const Text('متأكد إنك عايز تسجّل خروج؟'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('خروج'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;

  try {
    await FirebaseAuth.instance.signOut();
    // AuthGate هيرجّعك لشاشة الدخول لوحده
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(authErrorMessage(e))),
    );
  }
}

const Duration _authTimeout = Duration(seconds: 15);

// ---------- دوال التحقق من المدخلات (مشتركة) ----------
final RegExp _emailRegex = RegExp(r'^[\w\.\-+]+@([\w\-]+\.)+[\w\-]{2,}$');

String? _validateEmail(String? value) {
  final v = value?.trim() ?? '';
  if (v.isEmpty) return 'اكتب الإيميل';
  if (!v.contains('@')) return 'الإيميل لازم يحتوي على علامة @';
  if (!_emailRegex.hasMatch(v)) {
    return 'صيغة الإيميل غلط، مثال: name@example.com';
  }
  return null;
}

String? _validatePassword(String? value) {
  final v = value ?? '';
  if (v.isEmpty) return 'اكتب كلمة السر';
  if (v.length < 6) return 'كلمة السر لازم تكون 6 حروف أو أرقام على الأقل';
  if (!RegExp(r'[A-Z]').hasMatch(v)) {
    return 'لازم حرف كابيتال واحد على الأقل (A-Z)';
  }
  if (!RegExp(r'[a-z]').hasMatch(v)) {
    return 'لازم حرف سمول واحد على الأقل (a-z)';
  }
  if (!RegExp(r'[0-9]').hasMatch(v)) {
    return 'لازم رقم واحد على الأقل';
  }
  return null;
}

// ============================================================
// شاشة تسجيل الدخول
// ============================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          )
          .timeout(_authTimeout);
      // مفيش داعي ننتقل بإيدينا: AuthGate في main.dart بيفتح التطبيق لوحده
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authErrorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showForgotPasswordDialog() {
    final emailCtrl = TextEditingController(text: _emailController.text.trim());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة كلمة السر'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'اكتب إيميلك وهنبعتلك رابط لإعادة تعيين كلمة السر.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'الإيميل',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () async {
              final email = emailCtrl.text.trim();
              if (_validateEmail(email) != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('اكتب إيميل صحيح')),
                );
                return;
              }
              Navigator.pop(ctx);
              try {
                await FirebaseAuth.instance
                    .sendPasswordResetEmail(email: email)
                    .timeout(_authTimeout);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'لو الإيميل ده مسجّل، هيوصله رابط استعادة كلمة السر',
                    ),
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(authErrorMessage(e))),
                );
              }
            },
            child: const Text('إرسال الرابط'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _AuthHeader(
                    title: 'حاسبة الكهرباء',
                    subtitle: 'سجّل دخولك وتابع استهلاكك وميزانيتك',
                  ),
                  const SizedBox(height: 24),
                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Form(
                        key: _formKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'تسجيل الدخول',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              validator: _validateEmail,
                              decoration: const InputDecoration(
                                labelText: 'الإيميل',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              validator: _validatePassword,
                              decoration: InputDecoration(
                                labelText: 'كلمة السر',
                                border: const OutlineInputBorder(),
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'إظهار كلمة السر'
                                      : 'إخفاء كلمة السر',
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: Colors.teal,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                onPressed: _showForgotPasswordDialog,
                                child: const Text('نسيت كلمة السر؟'),
                              ),
                            ),
                            const SizedBox(height: 6),
                            FilledButton(
                              onPressed: _isLoading ? null : _submit,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'تسجيل الدخول',
                                        style: TextStyle(fontSize: 16),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('ليس لديك حساب؟'),
                      TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SignUpScreen(),
                          ),
                        ),
                        child: const Text('إنشاء حساب'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// شاشة إنشاء حساب
// ============================================================
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          )
          .timeout(_authTimeout);
      try {
        await cred.user?.updateDisplayName(_nameController.text.trim());
      } catch (_) {
        // الحساب اتعمل بالفعل، فنتجاهل فشل تحديث الاسم
      }

      if (!mounted) return;
      // نقفل شاشة إنشاء الحساب، و AuthGate هيفتح التطبيق لوحده
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authErrorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إنشاء حساب جديد')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _AuthHeader(
                    title: 'أهلاً بيك',
                    subtitle: 'اعمل حسابك عشان قراءاتك وميزانيتك تتحفظ',
                  ),
                  const SizedBox(height: 24),
                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Form(
                        key: _formKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _nameController,
                              textInputAction: TextInputAction.next,
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'اكتب اسمك'
                                  : null,
                              decoration: const InputDecoration(
                                labelText: 'الاسم',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              validator: _validateEmail,
                              decoration: const InputDecoration(
                                labelText: 'الإيميل',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.next,
                              validator: _validatePassword,
                              decoration: InputDecoration(
                                labelText: 'كلمة السر',
                                border: const OutlineInputBorder(),
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'إظهار كلمة السر'
                                      : 'إخفاء كلمة السر',
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: Colors.teal,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _confirmController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'أكّد كلمة السر';
                                }
                                if (v != _passwordController.text) {
                                  return 'كلمتا السر غير متطابقتين';
                                }
                                return null;
                              },
                              decoration: const InputDecoration(
                                labelText: 'تأكيد كلمة السر',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.lock_outline),
                              ),
                            ),
                            const SizedBox(height: 18),
                            FilledButton(
                              onPressed: _isLoading ? null : _submit,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'إنشاء الحساب',
                                        style: TextStyle(fontSize: 16),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('عندك حساب بالفعل؟'),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('تسجيل الدخول'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// زرار تسجيل الخروج (يتحط في actions بتاعة الـ AppBar)
// ============================================================
class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'تسجيل الخروج',
      icon: const Icon(Icons.logout),
      onPressed: () => confirmAndSignOut(context),
    );
  }
}