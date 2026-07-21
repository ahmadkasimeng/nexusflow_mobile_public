import 'package:flutter/material.dart';

class AppPrimaryTextField extends StatelessWidget {
  final bool? obscureText;
  final InputDecoration? decoration;
  final TextStyle? style;
  final TextEditingController? controller;

  const AppPrimaryTextField({
    super.key,
    this.obscureText,
    this.decoration,
    this.style,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText ?? false,
      style: style,
      decoration: decoration,
    );
  }
}
