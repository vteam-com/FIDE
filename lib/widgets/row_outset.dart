import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/content_inset.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A row, or a list of rows, in content that may be inset
/// ([ContentInset]): there it is laid out wider by a row's own inset at
/// each side, reaching into the inset around it, so the row's glyph and
/// text line up with the headings and paragraphs beside it rather than
/// starting further in; elsewhere it is as wide as its place.
class RowOutset extends StatelessWidget {
  /// Lays the row [child] out.
  const RowOutset({super.key, required Widget this.child}) : listBuilder = null;

  /// Lays out the scrolling list [listBuilder] builds, padding its content
  /// by the insets it is given: the list, which clips what it shows,
  /// reaches as far as its rows' fills, and what it holds stays in place.
  const RowOutset.list({
    super.key,
    required Widget Function(EdgeInsets padding) this.listBuilder,
  }) : child = null;

  /// The row; null for [RowOutset.list].
  final Widget? child;

  /// Builds the list, padded by the insets given; null for a row.
  final Widget Function(EdgeInsets padding)? listBuilder;

  /// How far a row reaches at each side: its own inset.
  static const double reach = AppSpacing.medium;
  @override
  Widget build(BuildContext context) {
    final isInset = ContentInset.of(context);
    final content =
        child ??
        listBuilder!(
          isInset
              ? const EdgeInsets.symmetric(horizontal: reach)
              : EdgeInsets.zero,
        );
    return isInset ? _Outset(child: content) : content;
  }
}

/// Lays its child out [RowOutset.reach] wider at each side than itself.
class _Outset extends SingleChildRenderObjectWidget {
  const _Outset({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOutset();
}

class _RenderOutset extends RenderShiftedBox {
  _RenderOutset() : super(null);

  /// The room the child takes beyond this box, both sides together.
  static const double _extra = RowOutset.reach * 2;

  /// [constraints] with the room for the child's reach.
  static BoxConstraints _widened(BoxConstraints constraints) =>
      constraints.copyWith(
        minWidth: constraints.minWidth + _extra,
        maxWidth: constraints.maxWidth + _extra,
      );

  /// This box's size around a child of size [child].
  static Size _sizeAround(Size child, BoxConstraints constraints) =>
      constraints.constrain(Size(child.width - _extra, child.height));

  @override
  void performLayout() {
    final child = this.child!
      ..layout(_widened(constraints), parentUsesSize: true);
    size = _sizeAround(child.size, constraints);
    (child.parentData! as BoxParentData).offset = const Offset(
      -RowOutset.reach,
      0,
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _sizeAround(child!.getDryLayout(_widened(constraints)), constraints);

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => child!.getDryBaseline(_widened(constraints), baseline);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _narrowed(super.computeMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _narrowed(super.computeMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(width + _extra);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(width + _extra);

  /// The child's [width] without its reach, never negative.
  static double _narrowed(double width) => width > _extra ? width - _extra : 0;
}
