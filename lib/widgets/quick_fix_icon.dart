import 'package:fide/constants/constants.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:material_ui/material_ui.dart';

/// The glyph of a [QuickFix]'s button.
extension QuickFixIcon on QuickFix {
  /// The glyph of each fix; every fix has one, as a test checks.
  static const Map<QuickFix, IconData> _icons = {
    QuickFix.fixCompileErrors: AppIcon.fix,
    QuickFix.localizeStrings: Icons.translate,
    QuickFix.passLookup: Icons.input,
    QuickFix.migrateToArb: Icons.drive_file_move_outline,
    QuickFix.makeConstants: Icons.data_object,
    QuickFix.makeNumberConstants: Icons.data_object,
    QuickFix.removeUnusedKeys: AppIcon.delete,
    QuickFix.removeDeadCode: AppIcon.delete,
    QuickFix.removeDeadParameters: AppIcon.delete,
    QuickFix.sortMembers: AppIcon.sort,
    QuickFix.sortDependencies: AppIcon.sort,
    QuickFix.specifyTypes: Icons.type_specimen_outlined,
    QuickFix.removeUnusedImports: AppIcon.delete,
    QuickFix.applyDartFixes: AppIcon.fix,
    QuickFix.fixContrast: Icons.contrast,
    QuickFix.splitClasses: Icons.call_split,
    QuickFix.fixStates: Icons.merge,
    QuickFix.upgradePackages: Icons.upgrade,
    QuickFix.raiseSdkConstraint: Icons.vertical_align_top,
    QuickFix.addLintRules: Icons.rule,
    QuickFix.removeDeadPackages: AppIcon.delete,
    QuickFix.removeCocoaPods: AppIcon.delete,
    QuickFix.translateKeys: AppIcon.ai,
  };

  /// Glyph of the fix's button.
  IconData get icon => _icons[this]!;
}
