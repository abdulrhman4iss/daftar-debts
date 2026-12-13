import 'package:flutter/material.dart';
import '../app/theme.dart';

class GlassNavItem {
  const GlassNavItem(this.icon, this.activeIcon, this.label);
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// شريط سفلي زجاجي شفاف بلا Blur، الأيقونة المختارة تكبر وتتلون.
class GlassNav extends StatelessWidget {
  const GlassNav({
    super.key,
    required this.index,
    required this.items,
    required this.onTap,
  });

  final int index;
  final List<GlassNavItem> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
        child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: dark
                      ? [
                          const Color(0xFF33251B).withValues(alpha: 0.78),
                          const Color(0xFF241A12).withValues(alpha: 0.72),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.80),
                          const Color(0xFFFFF3E0).withValues(alpha: 0.74),
                        ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: dark ? Colors.white.withValues(alpha: 0.26) : const Color(0xFFFFCC80).withValues(alpha: 0.9),
                ),
                boxShadow: [
                  BoxShadow(
                    color: daftarDeepOrange.withValues(alpha: 0.10),
                    blurRadius: 8,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(child: _item(context, i)),
                ],
              ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int i) {
    final selected = i == index;
    final item = items[i];
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => onTap(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [daftarOrange, daftarDeepOrange],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                )
              : null,
          color: selected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: daftarDeepOrange.withValues(alpha: 0.16),
                    blurRadius: 6,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: selected ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              child: Icon(
                selected ? item.activeIcon : item.icon,
                color: selected ? Colors.white : muted,
                size: 25,
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: selected ? Colors.white : muted,
              ),
              child: Text(item.label),
            ),
          ],
        ),
      ),
    );
  }
}
