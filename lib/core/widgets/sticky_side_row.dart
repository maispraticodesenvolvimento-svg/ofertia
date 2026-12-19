import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Duas colunas em que a da esquerda acompanha a rolagem da página, parando no
/// fim da linha. Quanto mais alta a coluna da direita, maior o percurso.
class StickySideRow extends MultiChildRenderObjectWidget {
  StickySideRow({
    super.key,
    required this.sideWidth,
    required this.gap,
    this.topInset = 0,
    required Widget side,
    required Widget content,
  }) : super(children: [side, content]);

  final double sideWidth;
  final double gap;

  /// Distância até o topo da área visível enquanto a coluna está fixa.
  final double topInset;

  @override
  RenderStickySideRow createRenderObject(BuildContext context) =>
      RenderStickySideRow(sideWidth, gap, topInset, Scrollable.maybeOf(context)?.position);

  @override
  void updateRenderObject(BuildContext context, RenderStickySideRow renderObject) =>
      renderObject.update(sideWidth, gap, topInset, Scrollable.maybeOf(context)?.position);
}

class _StickyParentData extends ContainerBoxParentData<RenderBox> {}

class RenderStickySideRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _StickyParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _StickyParentData> {
  RenderStickySideRow(this._sideWidth, this._gap, this._topInset, this._position);

  double _sideWidth;
  double _gap;
  double _topInset;
  ScrollPosition? _position;

  void update(double sideWidth, double gap, double topInset, ScrollPosition? position) {
    if (position != _position) {
      if (attached) {
        _position?.removeListener(_scrolled);
        position?.addListener(_scrolled);
      }
      _position = position;
      markNeedsPaint();
    }
    if (sideWidth == _sideWidth && gap == _gap && topInset == _topInset) return;
    _sideWidth = sideWidth;
    _gap = gap;
    _topInset = topInset;
    markNeedsLayout();
  }

  void _scrolled() {
    if (!hasSize || _sideOffset() == _sideData.offset.dy) return;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  _StickyParentData get _sideData => firstChild!.parentData! as _StickyParentData;

  /// Quanto a coluna precisa descer para continuar visível.
  double _sideOffset() {
    final position = _position;
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (position == null || viewport == null || !position.hasPixels) return 0;
    final top = viewport.getOffsetToReveal(this, 0).offset;
    final room = math.max(0.0, size.height - firstChild!.size.height);
    return (position.pixels + _topInset - top).clamp(0.0, room);
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _StickyParentData) child.parentData = _StickyParentData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(_scrolled);
  }

  @override
  void detach() {
    _position?.removeListener(_scrolled);
    super.detach();
  }

  @override
  void performLayout() {
    final side = firstChild!;
    final content = lastChild!;
    final contentLeft = _sideWidth + _gap;
    side.layout(BoxConstraints.tightFor(width: _sideWidth), parentUsesSize: true);
    content.layout(
      BoxConstraints.tightFor(width: math.max(0, constraints.maxWidth - contentLeft)),
      parentUsesSize: true,
    );
    (content.parentData! as _StickyParentData).offset = Offset(contentLeft, 0);
    size = constraints.constrain(Size(constraints.maxWidth, math.max(side.size.height, content.size.height)));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // A posição só é conhecida depois do layout da página inteira.
    _sideData.offset = Offset(0, _sideOffset());
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
