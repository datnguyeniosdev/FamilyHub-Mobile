import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../shared/page.dart';
import '../domain/auth.dart';
import 'auth_controller.dart';

/// Brand mark: heart in a teal disc.
class _Mark extends StatelessWidget {
  const _Mark({this.size = 96});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.primaryLight, AppColors.primaryDeep],
      ),
    ),
    child: Center(
      child: AppIconView(AppIcon.heart, size: size * 0.5, color: Colors.white),
    ),
  );
}

/// A01 Splash. Decides where to go from stored state; never blocks longer than ~1s.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashState();
}

class _SplashState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      final seen =
          ref.read(sharedPreferencesProvider).getBool('fh.onboarded') ?? false;
      context.go(seen ? '/auth/welcome' : '/onboarding/1');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _Mark(),
          const Gap(16),
          Text(
            'Family Hug',
            style: Theme.of(
              context,
            ).textTheme.headlineLarge?.copyWith(color: AppColors.primary),
          ),
          const Gap(6),
          Text(
            'Một chạm, cả nhà yên tâm',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    ),
  );
}

/// A02-A04 onboarding pages. Skippable at any step.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({required this.page, super.key});
  final int page;

  static const pages = [
    (
      AppIcon.users,
      'Cả nhà trong một nhóm',
      'Tạo gia đình, mời bố mẹ, ông bà và con. Mỗi người chọn kiểu giao diện hợp với mình.',
      'A02',
    ),
    (
      AppIcon.heart,
      'Một chạm là xong',
      'Chỉ cần chạm một lần để báo "Tôi vẫn khỏe" hay "Đã uống thuốc". Không cần mở thêm màn nào.',
      'A03',
    ),
    (
      AppIcon.sos,
      'Cần giúp, chạm một lần',
      'Nút Cần giúp gửi ngay tới cả nhà. Không hỏi lại, không chờ xác nhận.',
      'A04',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = (page - 1).clamp(0, pages.length - 1);
    final p = pages[i];
    final last = i == pages.length - 1;
    void finish() {
      ref.read(sharedPreferencesProvider).setBool('fh.onboarded', true);
      context.go('/auth/welcome');
    }

    return Scaffold(
      body: FillScroll(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: AppTextLink('Bỏ qua', onPressed: finish),
            ),
            const Spacer(),
            Container(
              width: 160,
              height: 160,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFD3E7D6),
              ),
              child: Center(
                child: AppIconView(p.$1, size: 72, color: AppColors.primary),
              ),
            ),
            const Gap(28),
            Text(
              p.$2,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const Gap(10),
            Text(
              p.$3,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var d = 0; d < pages.length; d++)
                  Container(
                    margin: const EdgeInsets.all(4),
                    width: d == i ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: d == i ? AppColors.primary : AppColors.mutedTint,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            const Gap(16),
            AppButton(
              label: last ? 'Bắt đầu' : 'Tiếp tục',
              onPressed: last
                  ? finish
                  : () => context.go('/onboarding/${i + 2}'),
            ),
          ],
        ),
      ),
    );
  }
}

/// B01 Welcome.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: FillScroll(
      child: Column(
        children: [
          const Spacer(),
          const _Mark(size: 110),
          const Gap(20),
          Text(
            'Chào mừng đến Family Hug',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const Gap(8),
          Text(
            'Giữ liên lạc với người thân chỉ bằng một chạm.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const Spacer(),
          AppButton(
            label: 'Tạo tài khoản',
            onPressed: () => context.push('/auth/register'),
          ),
          const Gap(),
          AppButton(
            label: 'Tôi đã có tài khoản',
            variant: AppButtonVariant.secondary,
            onPressed: () => context.push('/auth/login'),
          ),
          const Gap(),
          AppButton(
            label: 'Đăng nhập bằng mã',
            variant: AppButtonVariant.secondary,
            onPressed: () => context.push('/auth/code'),
          ),
        ],
      ),
    ),
  );
}

Widget _errorBanner(BuildContext context, String? msg) => msg == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppCard(
          tint: const [AppColors.emergencyTint, Color(0xFFF5CBC6)],
          child: Row(
            children: [
              AppIconView(
                AppIcon.alert,
                size: 22,
                color: context.tokens.danger,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  msg,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.tokens.danger,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

/// B02 Register.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _id.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (AuthRules.name(_name.text) != null ||
        AuthRules.identifier(_id.text) != null ||
        AuthRules.password(_pw.text) != null) {
      return;
    }
    await ref
        .read(authControllerProvider.notifier)
        .register(_name.text, _id.text, _pw.text);
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(authControllerProvider);
    return PageScaffold(
      title: 'Tạo tài khoản',
      bottom: AppButton(
        label: 'Tạo tài khoản',
        loading: st.busy,
        onPressed: _submit,
      ),
      children: [
        _errorBanner(context, st.error),
        AppTextField(
          label: 'Tên của bạn',
          controller: _name,
          error: _tried ? AuthRules.name(_name.text) : null,
          textInputAction: TextInputAction.next,
        ),
        const Gap(),
        AppTextField(
          label: 'Email hoặc số điện thoại',
          controller: _id,
          keyboard: TextInputType.emailAddress,
          error: _tried ? AuthRules.identifier(_id.text) : null,
          textInputAction: TextInputAction.next,
        ),
        const Gap(),
        AppTextField(
          label: 'Mật khẩu',
          controller: _pw,
          obscure: true,
          error: _tried ? AuthRules.password(_pw.text) : null,
          onSubmitted: (_) => _submit(),
        ),
        const Gap(),
        AppTextLink(
          'Đăng nhập',
          prefix: 'Đã có tài khoản?',
          onPressed: () => context.go('/auth/login'),
        ),
      ],
    );
  }
}

/// B03 Login (wrong password shows an inline banner, not a dialog).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _id.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (AuthRules.identifier(_id.text) != null || _pw.text.isEmpty) return;
    await ref.read(authControllerProvider.notifier).login(_id.text, _pw.text);
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(authControllerProvider);
    return PageScaffold(
      title: 'Đăng nhập',
      bottom: AppButton(
        label: 'Đăng nhập',
        loading: st.busy,
        onPressed: _submit,
      ),
      children: [
        _errorBanner(context, st.error),
        AppTextField(
          label: 'Email hoặc số điện thoại',
          controller: _id,
          keyboard: TextInputType.emailAddress,
          error: _tried ? AuthRules.identifier(_id.text) : null,
          textInputAction: TextInputAction.next,
        ),
        const Gap(),
        AppTextField(
          label: 'Mật khẩu',
          controller: _pw,
          obscure: true,
          error: _tried && _pw.text.isEmpty ? 'Nhập mật khẩu' : null,
          onSubmitted: (_) => _submit(),
        ),
        const Gap(8),
        Align(
          alignment: Alignment.centerLeft,
          child: AppTextLink(
            'Quên mật khẩu?',
            onPressed: () => context.push('/auth/reset'),
          ),
        ),
        AppTextLink(
          'Tạo mới',
          prefix: 'Chưa có tài khoản?',
          onPressed: () => context.go('/auth/register'),
        ),
      ],
    );
  }
}

/// B04 Reset password. The answer is identical for unknown accounts.
class ResetScreen extends ConsumerStatefulWidget {
  const ResetScreen({super.key});
  @override
  ConsumerState<ResetScreen> createState() => _ResetState();
}

class _ResetState extends ConsumerState<ResetScreen> {
  final _id = TextEditingController();
  bool _tried = false;
  bool _sent = false;

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (AuthRules.identifier(_id.text) != null) return;
    final ok = await ref.read(authControllerProvider.notifier).reset(_id.text);
    if (mounted) setState(() => _sent = ok);
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(authControllerProvider);
    return PageScaffold(
      title: 'Khôi phục mật khẩu',
      bottom: _sent
          ? AppButton(label: 'Về đăng nhập', onPressed: () => context.pop())
          : AppButton(
              label: 'Gửi hướng dẫn',
              loading: st.busy,
              onPressed: _submit,
            ),
      children: [
        Text(
          'Nhập email hoặc số điện thoại đã đăng ký. Chúng tôi sẽ gửi hướng dẫn đặt lại mật khẩu.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const Gap(16),
        if (_sent)
          AppCard(
            tint: const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)],
            child: Row(
              children: [
                const AppIconView(
                  AppIcon.check,
                  size: 22,
                  color: AppColors.success,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Nếu tài khoản tồn tại, hướng dẫn đã được gửi tới ${_id.text.trim()}.',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          )
        else
          AppTextField(
            label: 'Email hoặc số điện thoại',
            controller: _id,
            keyboard: TextInputType.emailAddress,
            error: _tried ? AuthRules.identifier(_id.text) : null,
            onSubmitted: (_) => _submit(),
          ),
        _errorBanner(context, st.error),
      ],
    );
  }
}
