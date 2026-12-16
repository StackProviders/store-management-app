import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/phone_contacts.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart' show SearchField;
import '../../l10n/l10n.dart';
import 'party_directory.dart' show filterParties;

/// A number out of the phone's own contacts (NEXT_TASKS ৩৬), opened on the
/// ones called [name]: "করিম" finds "Karim Bhai" too. Null when nothing was
/// picked or the phone would not show them.
Future<PhoneContact?> pickPhoneContact(BuildContext context, WidgetRef ref, {required String name}) async {
  final List<PhoneContact>? contacts;
  try {
    contacts = await ref.read(phoneContactsProvider).all();
  } on ContactsRefused {
    if (context.mounted) showInfo(context, context.l10n.contactsRefused);
    return null;
  }
  if (!context.mounted) return null;
  return showAppModal<PhoneContact>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FractionallySizedBox(heightFactor: 0.9, child: _ContactPicker(contacts: contacts!, name: name.trim())),
  );
}

class _ContactPicker extends StatefulWidget {
  const _ContactPicker({required this.contacts, required this.name});
  final List<PhoneContact> contacts;
  final String name;

  @override
  State<_ContactPicker> createState() => _ContactPickerState();
}

class _ContactPickerState extends State<_ContactPicker> {
  late String _find = widget.name;

  /// As parties, so a contact is found the way the party list finds a name:
  /// in either script, or by part of the number.
  late final _people = [for (final (i, c) in widget.contacts.indexed) Party(id: '$i', type: 'customer', name: c.name, phone: c.phone)];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    var shown = filterParties(_people, query: _find);
    // Nobody by the party's name: say so, and show everyone to pick from.
    final nobody = shown.isEmpty && _find == widget.name && widget.contacts.isNotEmpty;
    if (nobody) shown = _people;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
        child: Text(l10n.contactsTitle, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
        child: SearchField(voice: true, hint: l10n.searchNameOrPhone, initial: widget.name, onChanged: (v) => setState(() => _find = v)),
      ),
      if (nobody)
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
          child: Text(l10n.contactsNobody(widget.name), style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
        ),
      const SizedBox(height: Insets.sm),
      Expanded(
        child: shown.isEmpty
            ? EmptyState(icon: AppIcons.personSearch, title: widget.contacts.isEmpty ? l10n.contactsEmpty : l10n.noMatch)
            : ListView.builder(
                itemCount: shown.length,
                itemBuilder: (context, i) => ListTile(
                  leading: AppAvatar(label: shown[i].name, size: 40),
                  title: Text(shown[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(shown[i].phone!),
                  onTap: () => Navigator.pop(context, widget.contacts[int.parse(shown[i].id)]),
                ),
              ),
      ),
    ]);
  }
}
