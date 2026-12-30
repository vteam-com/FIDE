import 'package:fide/models/menu_items.dart';
import 'package:fide/widget_services/native_menu_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The app's menus, as they build now from [context] and [ref].
List<PlatformMenu> nativeMenus(BuildContext context, WidgetRef ref) =>
    NativeMenuBuilder(context: context, ref: ref).buildMenus();

/// The items of the app's menu labeled [label], such as `Edit`, as they
/// build now from [context] and [ref], in menu order.
Iterable<PlatformMenuItem> menuItems(
  BuildContext context,
  WidgetRef ref,
  String label,
) => MenuItems.leavesOf(
  nativeMenus(context, ref).where((menu) => menu.label == label),
);
