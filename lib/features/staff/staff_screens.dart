import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../l10n/l10n.dart';

final _staffListProvider = FutureProvider.autoDispose<(List<StaffMember>, Json)>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['staff'] ?? 0));
  final api = ref.read(apiClientProvider);
  final results = await Future.wait([api.getPage('/staff', StaffMember.fromJson), api.getJson('/staff/stats')]);
  return ((results[0] as PageResult<StaffMember>).items, results[1] as Json);
});

String _salaryTypeLabel(String type) => switch (type) {
      'daily' => currentL10n.freqDaily,
      'weekly' => currentL10n.freqWeekly,
      'monthly' => currentL10n.freqMonthly,
      'yearly' => currentL10n.freqYearly,
      _ => humanize(type),
    };

String _leaveTypeLabel(String type) => switch (type) {
      'casual' => currentL10n.leaveCasual,
      'sick' => currentL10n.leaveSick,
      'annual' => currentL10n.leaveAnnual,
      'unpaid' => currentL10n.leaveUnpaid,
      'other' => currentL10n.leaveOther,
      _ => humanize(type),
    };

class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_staffListProvider);
    final canCreate = ref.watch(storeProvider)?.can('staff', 'create') ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.staff),
        actions: [IconButton(tooltip: context.l10n.leaves, icon: const Icon(AppIcons.leave), onPressed: () => context.push('/leaves'))],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(heroTag: 'new-staff', onPressed: () => context.push('/staff/new'), icon: const Icon(AppIcons.personAdd), label: Text(context.l10n.addStaff))
          : null,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(_staffListProvider.future),
        child: AsyncValueView<(List<StaffMember>, Json)>(
          value: data,
          onRetry: () => ref.invalidate(_staffListProvider),
          data: (value) {
            final (staff, stats) = value;
            return ListView(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
              children: [
                Wrap(spacing: Insets.sm, runSpacing: Insets.sm, children: [
                  SizedBox(width: 160, child: KpiCard(label: context.l10n.activeStaff, value: Text('${stats.integer('activeStaff')}/${stats.integer('totalStaff')}'))),
                  SizedBox(width: 160, child: KpiCard(label: context.l10n.monthlySalary, value: Text(formatMoneyCompact(stats.integer('monthlySalaryCost'))))),
                  SizedBox(width: 160, child: KpiCard(label: context.l10n.paidThisMonth, tone: Tone.success, value: Text(formatMoneyCompact(stats.integer('paidThisMonth'))))),
                  SizedBox(width: 160, child: KpiCard(label: context.l10n.onLeaveToday, tone: Tone.info, value: Text('${stats.integer('onLeaveToday')}'))),
                  SizedBox(
                    width: 160,
                    child: KpiCard(label: context.l10n.pendingLeaves, tone: Tone.warning, value: Text('${stats.integer('pendingLeaves')}'), onTap: () => context.push('/leaves?status=pending')),
                  ),
                ]),
                const SizedBox(height: Insets.md),
                if (staff.isEmpty)
                  EmptyState(icon: AppIcons.badge, title: context.l10n.noStaffYet, message: context.l10n.noStaffHelp)
                else
                  Card(
                    child: Column(children: [
                      for (final s in staff)
                        ListTile(
                          leading: AppAvatar(imageUrl: s.image, label: s.name, size: 42),
                          title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text([if (s.designation != null) s.designation!, '${formatMoney(s.salaryAmount)} · ${_salaryTypeLabel(s.salaryType)}'].join(' · ')),
                          trailing: StatusChip(s.status, dense: true),
                          onTap: () => context.push('/staff/${s.id}'),
                        ),
                    ]),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

final _staffDetailProvider = FutureProvider.autoDispose.family<StaffMember, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => c['staff'] ?? 0));
  return StaffMember.fromJson(await ref.read(apiClientProvider).getJson('/staff/$id'));
});

class StaffDetailScreen extends ConsumerWidget {
  const StaffDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = ref.watch(_staffDetailProvider(id));
    final store = ref.watch(storeProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(staff.value?.name ?? context.l10n.staff),
        actions: [
          if (staff.hasValue && (store?.can('staff', 'update') ?? false))
            IconButton(icon: const Icon(AppIcons.edit), onPressed: () => context.push('/staff/$id/edit')),
          if (staff.hasValue && (store?.can('staff', 'delete') ?? false))
            IconButton(
              icon: const Icon(AppIcons.delete),
              onPressed: () async {
                final ok = await confirmAction(context, title: context.l10n.removeStaffTitle, message: context.l10n.removeStaffBody, confirmLabel: context.l10n.remove, destructive: true);
                if (!ok || !context.mounted) return;
                if (await runTask(context, () => ref.read(apiClientProvider).delete('/staff/$id'), success: context.l10n.staffRemoved)) {
                  ref.notifyChanged(['staff']);
                  if (context.mounted) context.pop();
                }
              },
            ),
        ],
      ),
      body: AsyncValueView<StaffMember>(
        value: staff,
        onRetry: () => ref.invalidate(_staffDetailProvider(id)),
        data: (s) => ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
          children: [
            SectionCard(
              child: Row(children: [
                AppAvatar(imageUrl: s.image, label: s.name, size: 60),
                const SizedBox(width: Insets.lg),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.name, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    Text(s.designation ?? s.email, style: context.text.bodyMedium),
                    const SizedBox(height: 4),
                    StatusChip(s.status, dense: true),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              child: Column(children: [
                KeyValueRow(context.l10n.salary, '${formatMoney(s.salaryAmount)} · ${_salaryTypeLabel(s.salaryType)}'),
                KeyValueRow(context.l10n.joined, formatDate(s.joinDate)),
                if (s.phone != null) KeyValueRow(context.l10n.phone, s.phone),
                KeyValueRow(context.l10n.email, s.email),
                if (s.address != null) KeyValueRow(context.l10n.address, s.address),
                if (s.notes != null) KeyValueRow(context.l10n.notes, s.notes),
              ]),
            ),
            SectionLabel(
              context.l10n.salaryPayments,
              padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
              trailing: (store?.can('staff', 'create') ?? false)
                  ? TextButton.icon(onPressed: () => _paySalary(context, ref, s), icon: const Icon(AppIcons.add), label: Text(context.l10n.paySalary))
                  : null,
            ),
            if (s.payments.isEmpty)
              Card(child: ListTile(title: Text(context.l10n.noSalaryPaymentsYet)))
            else
              Card(
                child: Column(children: [
                  for (final p in s.payments)
                    ListTile(
                      title: MoneyText(p.amount, style: context.text.bodyLarge),
                      subtitle: Text([if (p.periodLabel != null) p.periodLabel!, formatDate(p.paymentDate), paymentMethodLabel(p.paymentMethod)].join(' · ')),
                      trailing: (store?.can('staff', 'delete') ?? false)
                          ? IconButton(
                              icon: const Icon(AppIcons.delete),
                              onPressed: () async {
                                final ok = await confirmAction(context, title: context.l10n.deletePaymentTitle, message: context.l10n.deleteSalaryPaymentBody, confirmLabel: context.l10n.delete, destructive: true);
                                if (!ok || !context.mounted) return;
                                if (await runTask(context, () => ref.read(apiClientProvider).delete('/staff/payments/${p.id}'))) {
                                  ref.notifyChanged(['staff', 'expenses']);
                                }
                              },
                            )
                          : null,
                    ),
                ]),
              ),
            SectionLabel(
              context.l10n.leaves,
              padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
              trailing: (store?.can('staff', 'create') ?? false)
                  ? TextButton.icon(onPressed: () => showLeaveForm(context, ref, staffId: s.id), icon: const Icon(AppIcons.add), label: Text(context.l10n.addLeave))
                  : null,
            ),
            if (s.leaves.isEmpty)
              Card(child: ListTile(title: Text(context.l10n.noLeavesRecorded)))
            else
              Card(child: Column(children: [for (final leave in s.leaves) LeaveTile(leave: leave, showName: false)])),
          ],
        ),
      ),
    );
  }

  Future<void> _paySalary(BuildContext context, WidgetRef ref, StaffMember s) async {
    final amount = TextEditingController(text: '${s.salaryAmount}');
    final now = DateTime.now();
    final period = TextEditingController(text: DateFormat('MMMM yyyy', Localizations.localeOf(context).languageCode == 'bn' ? 'bn' : null).format(now));
    var method = 'cash';
    final key = IdempotencyKey();
    // Fixed once so a retried save sends the same body (and idempotency key).
    final paidAt = DateTime.now().toUtc().toIso8601String();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(sheetContext.l10n.paySalaryFor(s.name), style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.lg),
            MoneyField(controller: amount, label: sheetContext.l10n.amount, autofocus: true),
            const SizedBox(height: Insets.md),
            AppTextField(controller: period, label: sheetContext.l10n.forPeriod),
            const SizedBox(height: Insets.md),
            ChoiceChips<String>(options: paymentMethods, selected: method, label: paymentMethodLabel, onSelected: (v) => setSheet(() => method = v)),
            const SizedBox(height: Insets.xl),
            FilledButton(
              onPressed: () async {
                final value = parseMoney(amount.text);
                if (value <= 0) return;
                final body = {
                  'amount': value,
                  'periodLabel': period.text.trim(),
                  'paymentDate': paidAt,
                  'paymentMethod': method,
                };
                final ok = await runTask(
                  sheetContext,
                  () => ref.read(apiClientProvider).create('/staff/${s.id}/payments', body, idempotencyKey: key.forBody(body)),
                  success: sheetContext.l10n.salaryPaid,
                );
                if (ok) {
                  ref.notifyChanged(['staff', 'expenses']);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                }
              },
              child: Text(sheetContext.l10n.recordPayment),
            ),
          ]),
        ),
      ),
    );
  }
}

class LeaveTile extends ConsumerWidget {
  const LeaveTile({super.key, required this.leave, this.showName = true});
  final StaffLeave leave;
  final bool showName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    return ListTile(
      title: Text(showName ? '${leave.staffName ?? context.l10n.staff} · ${_leaveTypeLabel(leave.type)}' : _leaveTypeLabel(leave.type)),
      subtitle: Text('${formatDateShort(leave.startDate)} – ${formatDateShort(leave.endDate)} · ${context.l10n.leaveDays(leave.days)} · ${leave.paid ? context.l10n.paidLower : context.l10n.unpaidLower}${leave.reason == null ? '' : '\n${leave.reason}'}'),
      isThreeLine: leave.reason != null,
      trailing: (store?.can('staff', 'update') ?? false) && leave.status == 'pending'
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: context.l10n.reject, icon: Icon(AppIcons.close, color: context.status.danger), onPressed: () => _setStatus(context, ref, 'rejected')),
              IconButton(tooltip: context.l10n.approve, icon: Icon(AppIcons.check, color: context.status.success), onPressed: () => _setStatus(context, ref, 'approved')),
            ])
          : StatusChip(leave.status, dense: true),
      onLongPress: (store?.can('staff', 'delete') ?? false)
          ? () async {
              final ok = await confirmAction(context, title: context.l10n.deleteLeaveTitle, confirmLabel: context.l10n.delete, destructive: true);
              if (!ok || !context.mounted) return;
              if (await runTask(context, () => ref.read(apiClientProvider).delete('/staff/leaves/${leave.id}'))) {
                ref.notifyChanged(['staff']);
              }
            }
          : null,
    );
  }

  Future<void> _setStatus(BuildContext context, WidgetRef ref, String status) async {
    if (await runTask(context, () => ref.read(apiClientProvider).patch('/staff/leaves/${leave.id}/status', body: {'status': status}), success: status == 'approved' ? context.l10n.leaveApproved : context.l10n.leaveRejected)) {
      ref.notifyChanged(['staff']);
    }
  }
}

Future<void> showLeaveForm(BuildContext context, WidgetRef ref, {String? staffId}) async {
  var type = 'casual';
  var paid = true;
  DateTime start = DateTime.now();
  DateTime end = DateTime.now();
  final reason = TextEditingController();
  String? selectedStaff = staffId;
  final key = IdempotencyKey();
  List<StaffMember> staff = const [];
  if (staffId == null) {
    try {
      staff = (await ref.read(apiClientProvider).getPage('/staff', StaffMember.fromJson)).items;
    } catch (_) {}
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(sheetContext.l10n.addLeave, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.lg),
            if (staffId == null) ...[
              DropdownButtonFormField<String>(
                icon: const Icon(AppIcons.expandMore, size: 16),
                initialValue: selectedStaff,
                decoration: InputDecoration(labelText: sheetContext.l10n.staffMember),
                items: [for (final s in staff) DropdownMenuItem(value: s.id, child: Text(s.name))],
                onChanged: (v) => setSheet(() => selectedStaff = v),
              ),
              const SizedBox(height: Insets.md),
            ],
            ChoiceChips<String>(options: const ['casual', 'sick', 'annual', 'unpaid', 'other'], selected: type, label: _leaveTypeLabel, onSelected: (v) => setSheet(() {
                  type = v;
                  if (v == 'unpaid') paid = false;
                })),
            const SizedBox(height: Insets.md),
            Row(children: [
              Expanded(child: DateField(label: sheetContext.l10n.from, value: start, onChanged: (d) => setSheet(() {
                    start = d ?? start;
                    if (end.isBefore(start)) end = start;
                  }))),
              const SizedBox(width: Insets.sm),
              Expanded(child: DateField(label: sheetContext.l10n.to, value: end, firstDate: start, onChanged: (d) => setSheet(() => end = d ?? end))),
            ]),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(sheetContext.l10n.paidLeave), value: paid, onChanged: (v) => setSheet(() => paid = v)),
            AppTextField(controller: reason, label: sheetContext.l10n.reasonOptional),
            const SizedBox(height: Insets.xl),
            FilledButton(
              onPressed: () async {
                if (selectedStaff == null) return;
                final body = {
                  'staffId': selectedStaff,
                  'type': type,
                  'startDate': start.toUtc().toIso8601String(),
                  'endDate': end.toUtc().toIso8601String(),
                  'paid': paid,
                  if (reason.text.trim().isNotEmpty) 'reason': reason.text.trim(),
                };
                final ok = await runTask(
                  sheetContext,
                  () => ref.read(apiClientProvider).create('/staff/leaves', body, idempotencyKey: key.forBody(body)),
                  success: sheetContext.l10n.leaveAdded,
                );
                if (ok) {
                  ref.notifyChanged(['staff']);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                }
              },
              child: Text(sheetContext.l10n.saveLeave),
            ),
          ]),
        ),
      ),
    ),
  );
}

final _leavesProvider = FutureProvider.autoDispose.family<List<StaffLeave>, String>((ref, status) async {
  ref.watch(changesProvider.select((c) => c['staff'] ?? 0));
  final page = await ref.read(apiClientProvider).getPage('/staff/leaves', StaffLeave.fromJson, query: {'status': status.isEmpty ? null : status});
  return page.items;
});

class LeavesScreen extends ConsumerStatefulWidget {
  const LeavesScreen({super.key, this.initialStatus});
  final String? initialStatus;

  @override
  ConsumerState<LeavesScreen> createState() => _LeavesScreenState();
}

class _LeavesScreenState extends ConsumerState<LeavesScreen> {
  late String _status = widget.initialStatus ?? '';

  @override
  Widget build(BuildContext context) {
    final leaves = ref.watch(_leavesProvider(_status));
    final canCreate = ref.watch(storeProvider)?.can('staff', 'create') ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.leaves)),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(heroTag: 'new-leave', onPressed: () => showLeaveForm(context, ref), icon: const Icon(AppIcons.add), label: Text(context.l10n.addLeave))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: ChoiceChips<String>(
            options: const ['', 'pending', 'approved', 'rejected'],
            selected: _status,
            label: (s) => s.isEmpty ? context.l10n.all : statusLabel(s),
            onSelected: (v) => setState(() => _status = v),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(_leavesProvider(_status).future),
            child: AsyncValueView<List<StaffLeave>>(
              value: leaves,
              onRetry: () => ref.invalidate(_leavesProvider(_status)),
              data: (list) => list.isEmpty
                  ? ListView(children: [const SizedBox(height: 80), EmptyState(icon: AppIcons.eventAvailable, title: context.l10n.noLeaves)])
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) => LeaveTile(leave: list[i]),
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Add a staff record for an existing member, or edit HR details.
class StaffFormScreen extends ConsumerStatefulWidget {
  const StaffFormScreen({super.key, this.editId});
  final String? editId;

  @override
  ConsumerState<StaffFormScreen> createState() => _StaffFormScreenState();
}

class _StaffFormScreenState extends ConsumerState<StaffFormScreen> with UnsavedChangesGuard {
  final _designation = TextEditingController();
  final _phone = TextEditingController();
  final _salary = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  String _salaryType = 'monthly';
  String _status = 'active';
  DateTime _joinDate = DateTime.now();
  String? _userId;
  List<Json> _members = [];
  String? _name;
  bool _loading = true;
  final _key = IdempotencyKey();

  bool get _isEdit => widget.editId != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = ref.read(apiClientProvider);
    try {
      if (_isEdit) {
        final s = StaffMember.fromJson(await api.getJson('/staff/${widget.editId}'));
        _designation.text = s.designation ?? '';
        _phone.text = s.phone ?? '';
        _salary.text = '${s.salaryAmount}';
        _address.text = s.address ?? '';
        _notes.text = s.notes ?? '';
        _salaryType = s.salaryType;
        _status = s.status;
        _joinDate = s.joinDate ?? DateTime.now();
        _name = s.name;
      } else {
        _members = await api.getList('/staff/assignable-members');
      }
      rememberPristine();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Object? formFingerprint() => _body();

  Map<String, dynamic> _body() {
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    return {
      if (!_isEdit) 'userId': _userId,
      'designation': text(_designation),
      'phone': text(_phone),
      'salaryAmount': parseMoney(_salary.text),
      'salaryType': _salaryType,
      'joinDate': _joinDate.toUtc().toIso8601String(),
      'status': _status,
      'address': text(_address),
      'notes': text(_notes),
    };
  }

  Future<void> _save() async {
    if (!_isEdit && _userId == null) {
      showInfo(context, context.l10n.chooseStoreMember);
      return;
    }
    final body = _body();
    final api = ref.read(apiClientProvider);
    final ok = await runTask(context, () async {
      if (_isEdit) {
        await api.patch('/staff/${widget.editId}', body: body);
      } else {
        await api.create('/staff', body, idempotencyKey: _key.forBody(body));
      }
    }, success: context.l10n.saved);
    if (!ok || !mounted) return;
    markSaved();
    ref.notifyChanged(['staff']);
    context.pop();
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? context.l10n.editName(_name ?? '') : context.l10n.addStaff)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          if (!_isEdit) ...[
            if (_members.isEmpty)
              Card(child: ListTile(leading: const Icon(AppIcons.info), title: Text(context.l10n.everyMemberHasStaff)))
            else
              DropdownButtonFormField<String>(
                icon: const Icon(AppIcons.expandMore, size: 16),
                initialValue: _userId,
                decoration: InputDecoration(labelText: context.l10n.storeMember),
                items: [for (final m in _members) DropdownMenuItem(value: m.str('userId'), child: Text('${m.str('name')} · ${humanize(m.str('role'))}'))],
                onChanged: (v) => setState(() => _userId = v),
              ),
            const SizedBox(height: Insets.md),
          ],
          AppTextField(controller: _designation, label: context.l10n.designation, hint: context.l10n.designationHint),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _phone, label: context.l10n.phone, keyboardType: TextInputType.phone),
          const SizedBox(height: Insets.md),
          Row(children: [
            Expanded(child: MoneyField(controller: _salary, label: context.l10n.salary)),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: DropdownButtonFormField<String>(
                icon: const Icon(AppIcons.expandMore, size: 16),
                initialValue: _salaryType,
                decoration: InputDecoration(labelText: context.l10n.per),
                items: [for (final t in const ['daily', 'weekly', 'monthly', 'yearly']) DropdownMenuItem(value: t, child: Text(_salaryTypeLabel(t)))],
                onChanged: (v) => setState(() => _salaryType = v ?? _salaryType),
              ),
            ),
          ]),
          const SizedBox(height: Insets.md),
          DateField(label: context.l10n.joinDate, value: _joinDate, onChanged: (d) => setState(() => _joinDate = d ?? _joinDate)),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _address, label: context.l10n.address),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _notes, label: context.l10n.notes, maxLines: 2),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(context.l10n.statusActive), value: _status == 'active', onChanged: (v) => setState(() => _status = v ? 'active' : 'inactive')),
        ],
      ),
      bottomNavigationBar: BottomActionBar(child: FilledButton(onPressed: _save, child: Text(context.l10n.save))),
    );
  }
}
