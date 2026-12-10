import 'package:fide/models/quick_fix.dart';
import 'package:material_ui/material_ui.dart';

/// The glyph of a [QuickFix]'s button.
extension QuickFixIcon on QuickFix {
  /// The glyph of each fix; every fix has one, as a test checks.
  static const Map<QuickFix, IconData> _icons = {
    QuickFix.localizeStrings: Icons.translate,
    QuickFix.passLookup: Icons.input,
    QuickFix.migrateToArb: Icons.drive_file_move_outline,
    QuickFix.makeConstants: Icons.data_object,
    QuickFix.removeUnusedKeys: Icons.delete_sweep_outlined,
    QuickFix.removeDeadCode: Icons.delete_outline,
    QuickFix.sortMembers: Icons.sort,
    QuickFix.sortDependencies: Icons.sort_by_alpha,
    QuickFix.specifyTypes: Icons.text_fields,
    QuickFix.splitClasses: Icons.call_split,
    QuickFix.fixStates: Icons.merge,
    QuickFix.upgradePackages: Icons.arrow_upward,
    QuickFix.raiseSdkConstraint: Icons.vertical_align_top,
    QuickFix.removeCocoaPods: Icons.delete_outline,
    QuickFix.translateKeys: Icons.g_translate,
  };

  /// Glyph of the fix's button.
  IconData get icon => _icons[this]!;
}
