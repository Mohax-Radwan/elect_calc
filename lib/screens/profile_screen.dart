import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/electricity_cubit.dart';
import 'auth_screens.dart';
import 'onboarding_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------- تعديل الاسم ----------
  Future<void> _editName(BuildContext context, User user) async {
    final ctrl = TextEditingController(text: user.displayName ?? '');

    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل الاسم'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'الاسم',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final value = ctrl.text.trim();
              if (value.isEmpty) return;
              Navigator.pop(ctx, value);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    if (newName == null || newName == user.displayName) return;

    try {
      await user.updateDisplayName(newName);
      await user.reload();
      if (!context.mounted) return;
      _snack(context, 'تم تحديث الاسم');
    } on FirebaseAuthException catch (e) {
      if (!context.mounted) return;
      _snack(context, authErrorMessage(e));
    }
  }

  // ---------- تغيير كلمة السر (برابط على الإيميل) ----------
  Future<void> _sendResetLink(BuildContext context, User user) async {
    final email = user.email;
    if (email == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تغيير كلمة السر'),
        content: Text('هنرسل رابط لتغيير كلمة السر على:\n$email'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إرسال الرابط'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!context.mounted) return;
      _snack(context, 'تم إرسال الرابط على إيميلك');
    } on FirebaseAuthException catch (e) {
      if (!context.mounted) return;
      _snack(context, authErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حسابي')),
      body: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.userChanges(),
        builder: (context, snapshot) {
          final user = snapshot.data ?? FirebaseAuth.instance.currentUser;
          if (user == null) return const SizedBox.shrink();

          final name = (user.displayName ?? '').trim();
          final email = user.email ?? '';
          final source = name.isNotEmpty ? name : email;
          final initial = source.isNotEmpty
              ? String.fromCharCode(source.runes.first).toUpperCase()
              : '?';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ---------- الهيدر ----------
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 24,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: Colors.teal,
                        child: Text(
                          initial,
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        name.isNotEmpty ? name : 'بدون اسم',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ---------- تعديل الاسم + تغيير كلمة السر ----------
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.person_outline,
                        color: Colors.teal,
                      ),
                      title: const Text('تعديل الاسم'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => _editName(context, user),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.settings_outlined,
                        color: Colors.teal,
                      ),
                      title: const Text('إعدادات الحساب'),
                      subtitle: const Text(
                        'يوم بداية الدورة والتنبيهات والتذكير',
                      ),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const OnboardingScreen(isEditing: true),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.lock_reset,
                        color: Colors.teal,
                      ),
                      title: const Text('تغيير كلمة السر'),
                      subtitle: const Text('هنرسل لك رابط على الإيميل'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => _sendResetLink(context, user),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ---------- تسجيل الخروج ----------
              FilledButton.icon(
                onPressed: () => confirmAndSignOut(context),
                icon: const Icon(Icons.logout),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'تسجيل الخروج',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ---------- حذف الحساب ----------
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                ),
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const _DeleteAccountDialog(),
                ),
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('حذف الحساب', style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================
// نافذة حذف الحساب (بتطلب كلمة السر لأن العملية حساسة)
// ============================================================
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _isLoading = false;
  String? _error;

  Future<void> _delete() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (user == null || email == null) return;

    if (_passwordController.text.isEmpty) {
      setState(() => _error = 'اكتب كلمة السر للتأكيد');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final cubit = context.read<ElectricityCubit>();

      // 1) تأكيد الهوية بكلمة السر
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(
          email: email,
          password: _passwordController.text,
        ),
      );
      // 2) مسح بيانات المستخدم من Firestore
      await cubit.deleteAllUserData();
      // 3) حذف الحساب نفسه (AuthGate هيرجّعك لشاشة الدخول)
      await user.delete();

      if (mounted) Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = authErrorMessage(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'حصل خطأ، جرّب تاني';
      });
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('حذف الحساب'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'تحذير: هيتم حذف حسابك وكل قراءاتك وأجهزتك وميزانيتك نهائيًا، ولا يمكن التراجع.',
              style: TextStyle(color: Colors.red, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _passwordController,
              obscureText: _obscure,
              enabled: !_isLoading,
              decoration: InputDecoration(
                labelText: 'كلمة السر',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.lock_outline),
                errorText: _error,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: _isLoading ? null : _delete,
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حذف نهائيًا'),
        ),
      ],
    );
  }
}