import 'package:material_ui/material_ui.dart';

class TvFocusScope extends StatefulWidget {
  const TvFocusScope({
    super.key,
    required this.focusNode,
    required this.child,
  });

  final FocusNode focusNode;
  final Widget child;

  @override
  State<TvFocusScope> createState() => _TvFocusScopeState();
}

class _TvFocusScopeState extends State<TvFocusScope> {
  @override
  void initState() {
    super.initState();
    _requestFocus();
  }

  @override
  void didUpdateWidget(covariant TvFocusScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _requestFocus();
    }
  }

  void _requestFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final node = widget.focusNode;
      if (node.canRequestFocus) {
        node.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
