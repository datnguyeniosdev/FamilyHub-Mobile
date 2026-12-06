import 'package:design_system/design_system.dart' hide Text;
import 'package:flutter/material.dart';

/// Debug-only review page for the navigation components (`/dev/nav`). Not linked from the app.
class NavShowcaseScreen extends StatefulWidget {
  const NavShowcaseScreen({super.key});
  @override
  State<NavShowcaseScreen> createState() => _NavShowcaseState();
}

class _NavShowcaseState extends State<NavShowcaseScreen> {
  String _last = 'Chưa bấm gì';
  bool _dirty = true;
  bool _loading = false;

  void _hit(String s) => setState(() => _last = s);

  ToolbarAction _a(NavigationButtonRole r, {int? badge}) =>
      ToolbarAction(role: r, badge: badge, onPressed: () => _hit(r.name));

  Widget _section(String title, Widget child) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );

  Widget _geometry(BuildContext context) {
    final c = AdaptiveLayoutContext.of(context);
    final raw = MediaQuery.displayFeaturesOf(context);
    String r(Rect x) =>
        '${x.left.round()},${x.top.round()} ${x.width.round()}x${x.height.round()}';
    return Text(
      'view ${c.snapshot.view.width.round()}x${c.snapshot.view.height.round()}  safe ${c.snapshot.safe}\n'
      'displayFeatures từ hệ điều hành: ${raw.isEmpty ? 'KHÔNG CÓ' : raw.map((f) => '${f.type.name}/${f.state.name} ${r(f.bounds)}').join('; ')}\n'
      'thanh: ${c.axis.name} cạnh ${c.barEdge.name}, đã xác minh phần cứng: ${c.policyVerified}\n'
      'pane: ${c.panes.map(r).join(' | ')}',
      style: const TextStyle(fontSize: 12, fontFamily: 'Menlo'),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CustomScrollView(
      slivers: [
        AppLargeTitleBar(
          title: 'Điều hướng',
          actions: [
            _a(NavigationButtonRole.notifications, badge: 3),
            _a(NavigationButtonRole.settings),
          ],
        ),
        SliverList(
          delegate: SliverChildListDelegate([
            _section('Hình học (đọc từ hệ thống)', _geometry(context)),
            _section('Đã bấm', Text(_last)),
            _section(
              'Vai trò, kiểu mặc định',
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in NavigationButtonRole.values)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppNavigationButton(
                          role: r,
                          onPressed: () => _hit(r.name),
                        ),
                        Text(r.name, style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                ],
              ),
            ),
            _section(
              'Trạng thái: bình thường, tắt, đang tải, huy hiệu',
              Wrap(
                spacing: 8,
                children: [
                  AppNavigationButton(
                    role: NavigationButtonRole.add,
                    onPressed: () => _hit('add'),
                  ),
                  const AppNavigationButton(
                    role: NavigationButtonRole.add,
                    onPressed: null,
                  ),
                  AppNavigationButton(
                    role: NavigationButtonRole.save,
                    loading: _loading,
                    onPressed: () {
                      setState(() => _loading = true);
                      Future<void>.delayed(const Duration(seconds: 2), () {
                        if (mounted) setState(() => _loading = false);
                      });
                    },
                  ),
                  AppNavigationButton(
                    role: NavigationButtonRole.notifications,
                    badge: 120,
                    onPressed: () => _hit('bell'),
                  ),
                ],
              ),
            ),
            _section(
              'Thanh tiêu đề nhỏ (Back, Sửa, nhiều hành động gom vào ...)',
              AppInlineTitleBar(
                title: 'Chi tiết thành viên',
                onBack: () => _hit('back'),
                actions: [
                  _a(NavigationButtonRole.edit),
                  _a(NavigationButtonRole.share),
                  _a(NavigationButtonRole.delete),
                ],
              ),
            ),
            _section(
              'Tiêu đề rất dài',
              AppInlineTitleBar(
                title: 'Lịch uống thuốc buổi sáng của ông ngoại và bà nội',
                onBack: () => _hit('back'),
                actions: [_a(NavigationButtonRole.edit)],
              ),
            ),
            _section(
              'Thanh modal (bật tắt để thử xác nhận bỏ thay đổi)',
              Column(
                children: [
                  SwitchListTile(
                    title: const Text('Có thay đổi chưa lưu'),
                    value: _dirty,
                    onChanged: (v) => setState(() => _dirty = v),
                  ),
                  AppModalHeader(
                    title: 'Tạo lịch',
                    dirty: _dirty,
                    onClose: () => _hit('modal đã đóng'),
                    onConfirm: () => _hit('save'),
                  ),
                  AppModalHeader(
                    title: 'Sửa lịch',
                    useCancelText: true,
                    confirmRole: NavigationButtonRole.done,
                    dirty: _dirty,
                    onClose: () => _hit('modal đã hủy'),
                    onConfirm: () => _hit('done'),
                  ),
                ],
              ),
            ),
            _section(
              'Nhóm viên thuốc',
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppToolbar(
                  grouped: true,
                  actions: [
                    _a(NavigationButtonRole.filter),
                    _a(NavigationButtonRole.more),
                  ],
                ),
              ),
            ),
            _section(
              'Đầu pane (màn mở rộng)',
              AppPaneHeader(
                title: 'Thành viên',
                actions: [
                  _a(NavigationButtonRole.search),
                  _a(NavigationButtonRole.add),
                ],
              ),
            ),
            _section(
              'Đầu màn thành viên (tối giản)',
              AppFocusedHeader(onClose: () => _hit('close')),
            ),
            const SizedBox(height: 80),
          ]),
        ),
      ],
    ),
  );
}
