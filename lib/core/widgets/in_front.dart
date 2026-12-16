import 'package:flutter/material.dart';

/// Whether [context] is on the page the user is looking at.
///
/// Being the top page of its own stack is not enough: each tab keeps a stack,
/// and so a tab hidden behind another one, or under New sale, still has a top
/// page. Every page around it has to be in front as well.
bool isInFront(BuildContext context) {
  if (!TickerMode.valuesOf(context).enabled) return false;
  for (var route = ModalRoute.of(context); route != null;) {
    if (!route.isCurrent) return false;
    final around = route.navigator?.context;
    route = around == null ? null : ModalRoute.of(around);
  }
  return true;
}
