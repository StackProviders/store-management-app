import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/widgets/common.dart';

/// The shared look of the sign-in pages: the app's mark in the middle, a
/// title and one line under it, the form on a card with its one main button,
/// and the quieter ways on below the card.
///
/// The column is a phone's width on a tablet or desktop, sits a little above
/// the middle, and scrolls when the keyboard leaves it no room.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.body,
    required this.card,
    this.below = const [],
    this.form,
    this.appBar = true,
    this.welcome = false,
    this.autofill = false,
  });

  final String title;

  /// The line under the title.
  final Widget body;

  /// The fields, an error line and the main button.
  final List<Widget> card;

  /// Links under the card.
  final List<Widget> below;
  final GlobalKey<FormState>? form;
  final bool appBar;

  /// The first page: a larger mark, and the title is the app's name.
  final bool welcome;

  /// The fields are one autofill group (a password manager fills and saves them together).
  final bool autofill;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final size = welcome ? 88.0 : 56.0;
    final radius = BorderRadius.circular(size * 0.22);
    Widget content = Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: FadeSlideIn(
              child: DecoratedBox(
                // The mark is a green tile: a soft green shadow lifts it off the canvas.
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [BoxShadow(color: AppColors.brand.withValues(alpha: context.isDark ? 0.3 : 0.22), blurRadius: size * 0.3, offset: Offset(0, size * 0.1))],
                ),
                // The name is the title on the first page, and the mark says nothing on the others.
                child: Image.asset('assets/branding/logo.png', width: size, height: size, excludeFromSemantics: true),
              ),
            ),
          ),
          SizedBox(height: welcome ? Insets.lg : Insets.md),
          Semantics(
            header: true,
            child: Text(title, textAlign: TextAlign.center, style: (welcome ? text.headlineMedium : text.headlineSmall)?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: Insets.xs),
          DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
            child: body,
          ),
          const SizedBox(height: Insets.xl),
          FadeSlideIn(
            index: 1,
            child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: card)),
          ),
          if (below.isNotEmpty) const SizedBox(height: Insets.md),
          ...below,
        ],
      ),
    );
    if (autofill) content = AutofillGroup(child: content);
    final wash = context.isDark ? context.colors.primary.withValues(alpha: 0.14) : context.colors.primaryContainer.withValues(alpha: 0.6);
    return Scaffold(
      // The wash runs behind the back button too.
      extendBodyBehindAppBar: true,
      appBar: appBar ? AppBar(backgroundColor: Colors.transparent) : null,
      body: DecoratedBox(
        // A light wash of the brand green from the top, fading into the canvas.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [wash, wash.withValues(alpha: 0)],
          ),
        ),
        child: SafeArea(
          child: Align(
            alignment: const Alignment(0, -0.25),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Insets.lg),
              child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: content)),
            ),
          ),
        ),
      ),
    );
  }
}
