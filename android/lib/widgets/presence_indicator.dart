import 'package:flutter/material.dart';

class PresenceIndicator extends StatelessWidget {
  final String status;
  final double size;

  const PresenceIndicator({
    super.key,
    required this.status,
    this.size = 12,
  });

  @override
  Widget build(BuildContext context) {
    final color = _getStatusColor();
    final icon = _getStatusIcon();

    if (icon != null) {
      return Container(
        width: size + 4,
        height: size + 4,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).scaffoldBackgroundColor,
            width: 2,
          ),
        ),
        child: Icon(
          icon,
          size: size - 4,
          color: Colors.white,
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).scaffoldBackgroundColor,
          width: 2,
        ),
      ),
    );
  }

  Color _getStatusColor() {
    switch (status) {
      case 'online':
        return const Color(0xFF4CAF50);
      case 'recording':
        return const Color(0xFF4CAF50);
      case 'offline':
      default:
        return const Color(0xFF9E9E9E);
    }
  }

  IconData? _getStatusIcon() {
    if (status == 'recording') {
      return Icons.mic;
    }
    return null;
  }
}
