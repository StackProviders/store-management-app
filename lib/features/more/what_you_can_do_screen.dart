import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/features.dart';
import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paged_list.dart' show SearchField;
import '../../l10n/l10n.dart';

/// "কী কী করা যায়" (NEXT_TASKS ২১): every feature in one line with a button
/// that opens it, for someone who does not know what the app has. One that is
/// off goes to its switch.
class WhatYouCanDoScreen extends ConsumerStatefulWidget {
  const WhatYouCanDoScreen({super.key});

  @override
  ConsumerState<WhatYouCanDoScreen> createState() => _WhatYouCanDoScreenState();
}

class _WhatYouCanDoScreenState extends ConsumerState<WhatYouCanDoScreen> {
  String _find = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final shown = store == null ? const <AppFeature>[] : [for (final f in appFeatures(l10n, store)) if (f.matches(_find)) f];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.whatYouCanDo)),
      body: store == null
          ? const SkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
              children: [
                SearchField(hint: l10n.findFeature, onChanged: (v) => setState(() => _find = v)),
                for (final group in FeatureGroup.values)
                  if (shown.where((f) => f.group == group).toList() case final features when features.isNotEmpty)
                    SettingsSection(
                      title: group.label(l10n),
                      padding: const EdgeInsets.only(top: Insets.xl),
                      children: [
                        for (final feature in features)
                          SettingsRow(
                            icon: feature.icon,
                            iconColor: feature.off ? context.palette.muted : context.colors.primary,
                            title: feature.title,
                            subtitle: feature.line,
                            trailing: Text(
                              feature.off ? l10n.turnOnFeature : l10n.openFeature,
                              style: context.text.labelLarge?.copyWith(color: context.colors.primary),
                            ),
                            onTap: () => openFeature(context, ref, feature),
                          ),
                      ],
                    ),
                if (shown.isEmpty) EmptyState(icon: AppIcons.searchOff, title: l10n.noFeatureMatches(_find.trim())),
              ],
            ),
    );
  }
}
