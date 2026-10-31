import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';

/// The input of the field labelled [label].
///
/// Field labels sit above their input ([LabeledField]) rather than inside the
/// decoration, so `find.widgetWithText(TextField, label)` does not reach them.
Finder fieldWithLabel(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(LabeledField)),
      matching: find.byType(EditableText),
    );
