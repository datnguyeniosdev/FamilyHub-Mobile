import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/page.dart';
import '../domain/entitlements.dart';

/// Kept alive on purpose (the profile row reads it too); the upgrade screen refreshes it each time it opens.
final entitlementsProvider = FutureProvider<Entitlements>((ref) async {
  final r = await ref.watch(entitlementsRepositoryProvider).current();
  return r.fold((f) => throw f, (v) => v);
});

String _n(int v, String unit) => v == 0 ? 'Không giới hạn $unit' : '$v $unit';

/// "Gói của bạn": what the plan allows, what is used, and how to upgrade. Safety features are free on every plan.
class UpgradeScreen extends ConsumerStatefulWidget {
  const UpgradeScreen({super.key});
  @override
  ConsumerState<UpgradeScreen> createState() => _UpgradeState();
}

class _UpgradeState extends ConsumerState<UpgradeScreen> {
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.invalidate(entitlementsProvider)); // always show the current plan and usage
  }

  Future<void> _buy() async {
    final gw = ref.read(purchaseGatewayProvider);
    if (_busy || !gw.available) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final r = await gw.purchase();
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.isOk) {
      ref.invalidate(entitlementsProvider);
    } else {
      setState(() => _message = 'Chưa hoàn tất được thanh toán. Thử lại sau.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final gw = ref.watch(purchaseGatewayProvider);
    final ent = ref.watch(entitlementsProvider);
    return PageScaffold(
      title: 'Gói của bạn',
      children: [
        ent.when(
          loading: () => const EmptyState(title: 'Đang tải…'),
          error: (_, _) => const EmptyState(title: 'Chưa tải được', message: 'Kiểm tra mạng rồi thử lại.'),
          data: (e) {
            final free = e.plans['free'];
            final plus = e.plans['family_plus'];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusChip(label: e.title, tone: e.isPlus ? StatusTone.ok : StatusTone.info, icon: AppIcon.shield),
                      const Gap(8),
                      Text('Gia đình: ${e.familiesUsed}/${e.limits.maxFamilies}'),
                      Text(e.limits.maxMembers == 0 ? 'Thành viên: ${e.membersUsed} (không giới hạn)' : 'Thành viên trong gia đình đông nhất: ${e.membersUsed}/${e.limits.maxMembers}'),
                      Text('Lịch sử: ${e.limits.historyDays == 0 ? 'đầy đủ' : '${e.limits.historyDays} ngày'}'),
                    ],
                  ),
                ),
                if (free != null && plus != null) ...[
                  const SectionTitle('So sánh gói'),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Miễn phí', style: Theme.of(context).textTheme.titleMedium),
                        Text('${_n(free.maxFamilies, 'gia đình')} · ${_n(free.maxMembers, 'thành viên mỗi gia đình')} · lịch sử ${free.historyDays == 0 ? 'đầy đủ' : '${free.historyDays} ngày'}'),
                        const Gap(10),
                        Text('Family Plus', style: Theme.of(context).textTheme.titleMedium),
                        Text('Đến ${_n(plus.maxFamilies, 'gia đình')} · ${_n(plus.maxMembers, 'thành viên mỗi gia đình')} · lịch sử ${plus.historyDays == 0 ? 'đầy đủ' : '${plus.historyDays} ngày'}'),
                      ],
                    ),
                  ),
                ],
                const Gap(8),
                Text(
                  'Xác nhận, nút Cần giúp và nhận cảnh báo luôn miễn phí, kể cả khi gói hết hạn. Hết hạn chỉ chặn việc thêm mới, không xóa người đã có.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const Gap(),
                if (!e.isPlus)
                  AppButton(
                    label: gw.available ? 'Nâng cấp Family Plus' : 'Chưa mở thanh toán',
                    loading: _busy,
                    onPressed: gw.available ? _buy : null,
                  ),
                if (!e.isPlus && !gw.available) ...[
                  const Gap(8),
                  Text('Thanh toán qua cửa hàng ứng dụng chưa được bật trên bản này.', style: Theme.of(context).textTheme.bodyMedium),
                ],
                if (e.isPlus && e.expiresAt != null) Text('Gói đang dùng đến ${e.expiresAt!.day}/${e.expiresAt!.month}/${e.expiresAt!.year}.'),
              ],
            );
          },
        ),
        if (_message != null) ...[const Gap(), Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.error))],
      ],
    );
  }
}
