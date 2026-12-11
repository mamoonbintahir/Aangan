import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';

class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: _TextTabBar(
        key: const Key('bottom_tabs'),
        current: navigationShell.currentIndex,
        labels: [
          context.tr('nav_home'),
          context.tr('nav_market'),
          context.tr('nav_animals'),
          context.tr('nav_community'),
          context.tr('nav_profile'),
        ],
        onTap: (i) => navigationShell.goBranch(
          i,
          // Tapping the active tab returns it to its first screen.
          initialLocation: i == navigationShell.currentIndex,
        ),
      ),
    );
  }
}

/// Bottom tabs as plain words: the active tab is bold, green and underlined.
class _TextTabBar extends StatelessWidget {
  const _TextTabBar({super.key, required this.current, required this.labels, required this.onTap});
  final int current;
  final List<String> labels;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == current,
                    button: true,
                    child: InkWell(
                      onTap: () => onTap(i),
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: i == current ? AppColors.forest : Colors.transparent, width: 3),
                          ),
                        ),
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: i == current ? FontWeight.w800 : FontWeight.w500,
                            color: i == current ? AppColors.forest : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
