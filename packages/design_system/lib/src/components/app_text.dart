import 'package:flutter/widgets.dart' as w;

import '../l10n/translate.dart';

/// Drop-in for the framework `Text` that runs the string through [translate].
/// Every visible string in the app goes through here, so one dictionary covers the whole UI.
class Text extends w.StatelessWidget {
  const Text(
    this.data, {
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.semanticsLabel,
    super.key,
  });
  final String data;
  final w.TextStyle? style;
  final w.TextAlign? textAlign;
  final int? maxLines;
  final w.TextOverflow? overflow;
  final bool? softWrap;
  final String? semanticsLabel;

  @override
  w.Widget build(w.BuildContext context) => w.Text(
    translate(data),
    style: style,
    textAlign: textAlign,
    maxLines: maxLines,
    overflow: overflow,
    softWrap: softWrap,
    semanticsLabel: semanticsLabel == null ? null : translate(semanticsLabel!),
  );
}
