import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../app_prefs.dart';
import '../utils/spoken_numbers.dart';
import 'app_modal.dart';
import 'feedback.dart';

/// Plan step 6 (answer ড৩): search by voice with the phone's own recognizer
/// (it needs the internet on most phones). Bangla or English; the sheet
/// starts in the app's language and switches with one tap.
final SpeechToText _speech = SpeechToText();
bool? _ready;

/// Set when listening failed (microphone not allowed, no network, nothing
/// heard), so the sheet says so instead of waiting for words forever.
final ValueNotifier<bool> _failed = ValueNotifier(false);

Future<bool> _init() async => _ready ??= await _speech
    .initialize(
      onError: (_) => _failed.value = true,
      onStatus: (status) {
        // Stopped without any words (timed out, or the recognizer gave up).
        if (status == SpeechToText.doneStatus && _speech.lastRecognizedWords.isEmpty) _failed.value = true;
      },
    )
    .catchError((Object _) => false);

/// Puts [spoken] after what [controller] already holds, a space between, and
/// the cursor at the end (NEXT_TASKS ৫৩): saying more never wipes what was
/// typed. A search box shows its mic only while empty, so it can just set.
void appendSpoken(TextEditingController controller, String spoken) {
  final before = controller.text;
  final words = spoken.trim();
  if (words.isEmpty) return;
  final text = before.trim().isEmpty ? words : (RegExp(r'\s$').hasMatch(before) ? '$before$words' : '$before $words');
  controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
}

/// Nothing at all when App settings turn voice off (NEXT_TASKS ২). Numbers
/// said aloud arrive as digits ("পাঁচ ওয়াট" → "5 ওয়াট", NEXT_TASKS ৩).
class VoiceSearchButton extends ConsumerWidget {
  const VoiceSearchButton({super.key, required this.onText});
  final ValueChanged<String> onText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(appPrefsProvider.select((p) => p.voiceInput))) return const SizedBox.shrink();
    return IconButton(
      tooltip: context.l10n.voiceSearch,
      icon: const Icon(AppIcons.mic),
      onPressed: () async {
        if (!await _init()) {
          if (context.mounted) showInfo(context, context.l10n.voiceUnavailable);
          return;
        }
        if (!context.mounted) return;
        final text = await showAppModal<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (_) => const _ListenSheet());
        final typed = spokenNumbersToDigits(text ?? '');
        if (typed.isNotEmpty) onText(typed);
      },
    );
  }
}

class _ListenSheet extends StatefulWidget {
  const _ListenSheet();

  @override
  State<_ListenSheet> createState() => _ListenSheetState();
}

class _ListenSheetState extends State<_ListenSheet> {
  String _words = '';
  late bool _bangla = Localizations.localeOf(context).languageCode == 'bn';
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      unawaited(_listen());
    }
  }

  @override
  void dispose() {
    unawaited(_speech.cancel());
    super.dispose();
  }

  Future<String?> _locale() async {
    final locales = await _speech.locales();
    final want = _bangla ? 'bn' : 'en';
    return locales.where((l) => l.localeId.toLowerCase().startsWith(want)).firstOrNull?.localeId ?? (_bangla ? 'bn_BD' : 'en_US');
  }

  Future<void> _listen() async {
    await _speech.cancel();
    final locale = await _locale();
    if (!mounted) return;
    setState(() => _words = '');
    _failed.value = false;
    try {
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          setState(() => _words = result.recognizedWords);
          if (result.finalResult) Navigator.pop(context, result.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          localeId: locale,
          listenMode: ListenMode.search,
          partialResults: true,
          cancelOnError: true,
          listenFor: const Duration(seconds: 15),
        ),
      );
    } catch (_) {
      _failed.value = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
        child: ValueListenableBuilder<bool>(
          valueListenable: _failed,
          builder: (context, failed, _) {
            final stuck = failed && _words.isEmpty;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(AppIcons.mic, size: 48, color: stuck ? context.colors.error : context.colors.primary),
                const SizedBox(height: Insets.md),
                Text(
                  stuck ? l10n.voiceNotHeard : (_words.isEmpty ? l10n.voiceSpeakNow : _words),
                  textAlign: TextAlign.center,
                  style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (stuck) ...[
                  const SizedBox(height: Insets.sm),
                  Center(
                    child: OutlinedButton(onPressed: () => unawaited(_listen()), child: Text(l10n.voiceTryAgain)),
                  ),
                ],
                const SizedBox(height: Insets.lg),
                Center(
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('বাংলা')),
                      ButtonSegment(value: false, label: Text('English')),
                    ],
                    selected: {_bangla},
                    onSelectionChanged: (s) {
                      setState(() => _bangla = s.first);
                      unawaited(_listen());
                    },
                  ),
                ),
                const SizedBox(height: Insets.md),
                Center(
                  child: TextButton(onPressed: () => Navigator.pop(context, _words), child: Text(l10n.done)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
