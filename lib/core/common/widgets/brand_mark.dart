import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.text = 'NexusFlow',
    this.direction = Axis.vertical,
    this.iconSize = 76,
    this.spacing = 12,
    this.textStyle,
    this.mainAxisSize = MainAxisSize.min,
  });

  final String text;
  final Axis direction;
  final double iconSize;
  final double spacing;
  final TextStyle? textStyle;
  final MainAxisSize mainAxisSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final effectiveTextStyle =
        textStyle ??
        theme.textTheme.displayLarge?.copyWith(
          color: colorScheme.primary,
          fontWeight: FontWeight.bold,
        );

    final label = direction == Axis.vertical
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, style: effectiveTextStyle),
          )
        : Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: effectiveTextStyle,
          );

    final children = <Widget>[
      Image.asset(
        Constants.nexusFlowIconAsset,
        width: iconSize,
        height: iconSize,
      ),
      SizedBox(
        width: direction == Axis.horizontal ? spacing : 0,
        height: direction == Axis.vertical ? spacing : 0,
      ),
      label,
    ];

    return Flex(
      direction: direction,
      mainAxisSize: mainAxisSize,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: children,
    );
  }
}
