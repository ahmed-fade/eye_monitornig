import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../utils/responsive_layout.dart';

class PageBody extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final bool scrollable;
  final EdgeInsetsGeometry? padding;

  const PageBody({
    super.key,
    required this.child,
    this.maxWidth = AppSizes.maxPageWidth,
    this.scrollable = true,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ?? context.pagePadding,
          child: child,
        ),
      ),
    );

    return SafeArea(
      child: scrollable
          ? SingleChildScrollView(child: content)
          : content,
    );
  }
}
