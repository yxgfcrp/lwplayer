import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class ValueSelectorBuilder<T, S> extends StatefulWidget {
  const ValueSelectorBuilder({
    super.key,
    required this.valueListenable,
    required this.selector,
    required this.builder,
    this.child,
  });

  final ValueListenable<T> valueListenable;
  final S Function(T value) selector;
  final Widget Function(BuildContext context, S selected, Widget? child) builder;
  final Widget? child;

  @override
  State<ValueSelectorBuilder<T, S>> createState() =>
      _ValueSelectorBuilderState<T, S>();
}

class _ValueSelectorBuilderState<T, S>
    extends State<ValueSelectorBuilder<T, S>> {
  late S _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.selector(widget.valueListenable.value);
    widget.valueListenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant ValueSelectorBuilder<T, S> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.valueListenable != widget.valueListenable) {
      oldWidget.valueListenable.removeListener(_onChanged);
      _selected = widget.selector(widget.valueListenable.value);
      widget.valueListenable.addListener(_onChanged);
    }
  }

  void _onChanged() {
    final next = widget.selector(widget.valueListenable.value);
    if (next != _selected) {
      setState(() => _selected = next);
    }
  }

  @override
  void dispose() {
    widget.valueListenable.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _selected, widget.child);
}
