import 'dart:convert';

import '../models/models.dart';

/// The memo pad (server lib/invoice-templates/builtin/memo_pad.json, kept
/// equal by test/pdf_test.dart): what a sheet memo prints with when the
/// store's own design can't be had (first sign-in offline, a server from
/// before templates, a file this app can't draw). There is no classic any
/// more (NEXT_TASKS §৬, the owner, 2026-12-15).
final MemoTemplate fallbackMemoTemplate = MemoTemplate.tryParse(jsonDecode(_memoPad))!;

const _memoPad = r'''
{
  "format": 1,
  "key": "memo_pad",
  "name": {
    "bn": "মেমো প্যাড",
    "en": "Memo pad"
  },
  "description": {
    "bn": "হাতের মেমো প্যাডের মতো: দুই দাগের ফ্রেম, টাকা-পয়সার ঘর",
    "en": "Like a printed memo pad: double frame, taka and paisa columns"
  },
  "ink": "#1D4F91",
  "frame": "double",
  "blocks": [
    {
      "type": "header",
      "style": "pad"
    },
    {
      "type": "memo_line"
    },
    {
      "type": "customer",
      "style": "dotted"
    },
    {
      "type": "items",
      "style": "grid",
      "paisa": true
    },
    {
      "type": "summary"
    },
    {
      "type": "signatures"
    },
    {
      "type": "notes"
    }
  ]
}
''';
