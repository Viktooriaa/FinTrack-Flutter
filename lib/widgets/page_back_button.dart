import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// A visible back control that also has a safe destination for directly opened routes.
class PageBackButton extends StatelessWidget {
  const PageBackButton({
    super.key,
    this.fallbackRoute = '/home',
    this.tooltip = 'Назад',
    this.color,
    this.iconSize = 22,
  });

  final String fallbackRoute;
  final String tooltip;
  final Color? color;
  final double iconSize;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    onPressed: () {
      goBackOrRoute(context, fallbackRoute: fallbackRoute);
    },
    icon: Icon(Icons.arrow_back_rounded, size: iconSize, color: color),
  );
}

void goBackOrRoute(BuildContext context, {String fallbackRoute = '/home'}) {
  final router = GoRouter.of(context);
  if (router.canPop()) {
    router.pop();
  } else {
    router.go(fallbackRoute);
  }
}
