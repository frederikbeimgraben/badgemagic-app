import 'package:flutter/widgets.dart';

/// Whether the system's text is so large that text and buttons need a line
/// each.
bool usesLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 14;
