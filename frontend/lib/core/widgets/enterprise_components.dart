import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// AVR GREEN Enterprise Design Component Library
// Reusable, accessible, responsive Material 3 components across all modules.
// ─────────────────────────────────────────────────────────────────────────────

class AppNavDestination {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;
  final String? section;

  const AppNavDestination({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.route,
    this.section,
  });
}

// ── 1. AppSidebar ─────────────────────────────────────────────────────────────
class AppSidebar extends StatelessWidget {
  final List<AppNavDestination> items;
  final String currentLocation;
  final bool collapsed;
  final VoidCallback onToggleCollapse;
  final ValueChanged<String> onSelectRoute;
  final String? subtitle;

  const AppSidebar({
    super.key,
    required this.items,
    required this.currentLocation,
    required this.collapsed,
    required this.onToggleCollapse,
    required this.onSelectRoute,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final sidebarWidth = collapsed ? 76.0 : 252.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: sidebarWidth,
      decoration: const BoxDecoration(
        color: AVRColors.deepEmerald,
      ),
      child: Column(
        children: [
          // Brand Header
          SizedBox(
            height: 68,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: collapsed ? 14 : 18),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AVRColors.primaryGreen,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: AVRColors.accentSage.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(Icons.eco_rounded, color: Colors.white, size: 20),
                  ),
                  if (!collapsed) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AVR GREEN',
                            style: AVRTextStyles.titleSmall.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            subtitle ?? 'Enterprise Nursery ERP',
                            style: AVRTextStyles.labelSmall.copyWith(
                              color: AVRColors.accentSage,
                              fontSize: 10.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (!collapsed)
                    IconButton(
                      icon: const Icon(Icons.menu_open_rounded, color: Colors.white70, size: 20),
                      tooltip: 'Collapse Sidebar',
                      onPressed: onToggleCollapse,
                    ),
                ],
              ),
            ),
          ),
          if (collapsed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: IconButton(
                icon: const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 20),
                tooltip: 'Expand Sidebar',
                onPressed: onToggleCollapse,
              ),
            ),
          Divider(color: Colors.white.withValues(alpha: 0.1), height: 1),
          const SizedBox(height: 8),

          // Navigation Items
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: collapsed ? 10 : 12, vertical: 4),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final prevSection = index > 0 ? items[index - 1].section : null;
                final showSectionHeader =
                    !collapsed && item.section != null && item.section != prevSection;

                final isSelected = currentLocation == item.route ||
                    (item.route != '/dashboard' && currentLocation.startsWith('${item.route}/'));

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showSectionHeader)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
                        child: Text(
                          item.section!.toUpperCase(),
                          style: AVRTextStyles.labelSmall.copyWith(
                            color: AVRColors.accentSage.withValues(alpha: 0.72),
                            fontSize: 10,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                    Tooltip(
                      message: collapsed ? item.label : '',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Material(
                          color: isSelected
                              ? AVRColors.primaryGreen.withValues(alpha: 0.92)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => onSelectRoute(item.route),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: collapsed ? 0 : 12,
                                vertical: 10,
                              ),
                              alignment: collapsed ? Alignment.center : Alignment.centerLeft,
                              child: Row(
                                mainAxisAlignment: collapsed
                                    ? MainAxisAlignment.center
                                    : MainAxisAlignment.start,
                                children: [
                                  Icon(
                                    isSelected ? item.activeIcon : item.icon,
                                    color: isSelected ? Colors.white : Colors.white70,
                                    size: 19,
                                  ),
                                  if (!collapsed) ...[
                                    const SizedBox(width: 11),
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AVRTextStyles.bodyMedium.copyWith(
                                          color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.8),
                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── 2. AppTopBar ──────────────────────────────────────────────────────────────
class AppTopBar extends StatelessWidget {
  final List<String> breadcrumbs;
  final String userName;
  final String userRole;
  final int unreadNotifications;
  final bool isDark;
  final VoidCallback? onMenuTap;
  final VoidCallback onGlobalSearchTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onToggleTheme;
  final VoidCallback? onLanguageTap;
  final VoidCallback? onProfileTap;
  final VoidCallback? onSettingsTap;
  final VoidCallback onLogoutTap;

  const AppTopBar({
    super.key,
    required this.breadcrumbs,
    required this.userName,
    required this.userRole,
    required this.unreadNotifications,
    required this.isDark,
    this.onMenuTap,
    required this.onGlobalSearchTap,
    required this.onNotificationsTap,
    required this.onToggleTheme,
    this.onLanguageTap,
    this.onProfileTap,
    this.onSettingsTap,
    required this.onLogoutTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isCompact = width < 768;
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface;
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;

    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 12 : 24),
      decoration: BoxDecoration(
        color: surface,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          if (onMenuTap != null) ...[
            IconButton(
              icon: const Icon(Icons.menu_rounded),
              tooltip: 'Open Navigation',
              onPressed: onMenuTap,
            ),
            const SizedBox(width: 4),
          ],

          // Breadcrumbs
          Expanded(
            child: Row(
              children: [
                if (isCompact)
                  Container(
                    width: 30,
                    height: 30,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: AVRColors.deepEmerald,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.eco_rounded, color: Colors.white, size: 17),
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 0; i < breadcrumbs.length; i++) ...[
                          if (i > 0)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: AVRColors.enterpriseTextSecondary,
                              ),
                            ),
                          Text(
                            breadcrumbs[i],
                            style: (i == breadcrumbs.length - 1
                                    ? AVRTextStyles.titleSmall
                                    : AVRTextStyles.bodySmall)
                                .copyWith(
                              color: i == breadcrumbs.length - 1
                                  ? theme.colorScheme.onSurface
                                  : AVRColors.enterpriseTextSecondary,
                              fontWeight:
                                  i == breadcrumbs.length - 1 ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Global Search Button / Pill
          if (!isCompact)
            InkWell(
              onTap: onGlobalSearchTap,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 230,
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: isDark ? AVRColors.backgroundDark : AVRColors.warmIvory,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, size: 17, color: AVRColors.enterpriseTextSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Search plants, orders...',
                        style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.search_rounded, size: 21),
              tooltip: 'Global Search',
              onPressed: onGlobalSearchTap,
            ),

          if (onLanguageTap != null)
            IconButton(
              icon: const Icon(Icons.translate_rounded, size: 20),
              tooltip: 'Language',
              onPressed: onLanguageTap,
            ),

          IconButton(
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 20),
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            onPressed: onToggleTheme,
          ),

          // Notifications Bell
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded, size: 22),
                tooltip: 'Notifications',
                onPressed: onNotificationsTap,
              ),
              if (unreadNotifications > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: AVRColors.terracotta,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      unreadNotifications > 9 ? '9+' : '$unreadNotifications',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(width: 6),

          // User Account Menu
          PopupMenuButton<String>(
            tooltip: 'Account Menu',
            offset: const Offset(0, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (value) {
              if (value == 'profile') onProfileTap?.call();
              if (value == 'settings') onSettingsTap?.call();
              if (value == 'logout') onLogoutTap();
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(userName, style: AVRTextStyles.titleSmall),
                    Text(
                      userRole.replaceAll('_', ' ').toUpperCase(),
                      style: AVRTextStyles.labelSmall.copyWith(color: AVRColors.primaryGreen),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              if (onProfileTap != null)
                const PopupMenuItem<String>(
                  value: 'profile',
                  child: Row(
                    children: [
                      Icon(Icons.person_outline_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Account Profile'),
                    ],
                  ),
                ),
              if (onSettingsTap != null)
                const PopupMenuItem<String>(
                  value: 'settings',
                  child: Row(
                    children: [
                      Icon(Icons.settings_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Settings'),
                    ],
                  ),
                ),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 18, color: AVRColors.error),
                    SizedBox(width: 10),
                    Text('Sign Out', style: TextStyle(color: AVRColors.error, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: AVRColors.enterpriseGreenSurface,
                    child: Text(
                      userName.isNotEmpty ? userName[0].toUpperCase() : 'A',
                      style: const TextStyle(
                        color: AVRColors.deepEmerald,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (!isCompact) ...[
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AVRTextStyles.labelLarge.copyWith(fontSize: 12.5),
                          ),
                          Text(
                            userRole.replaceAll('_', ' ').toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AVRTextStyles.labelSmall.copyWith(
                              color: AVRColors.enterpriseTextSecondary,
                              fontSize: 9.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── 3. DashboardStatCard ──────────────────────────────────────────────────────
class DashboardStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color? accentColor;
  final String? deltaLabel;
  final bool deltaPositive;
  final VoidCallback? onTap;

  const DashboardStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.subtitle,
    this.accentColor,
    this.deltaLabel,
    this.deltaPositive = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = accentColor ?? AVRColors.primaryGreen;
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;

    final isDark = theme.brightness == Brightness.dark;
    final glassFill = isDark
        ? theme.cardTheme.color ?? AVRColors.deepForest
        : Colors.white.withValues(alpha: 0.88);
    final glassBorder = isDark ? border : AVRColors.glassBorder;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: glassFill,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: glassBorder),
            boxShadow: [
              BoxShadow(
                color: AVRColors.deepForest.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AVRTextStyles.bodySmall.copyWith(
                        color: AVRColors.secondaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent == AVRColors.primaryEmerald
                          ? AVRColors.mintGlass
                          : accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: AVRTextStyles.kpiValue.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontSize: 23,
                  ),
                ),
              ),
              if (subtitle != null || deltaLabel != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (deltaLabel != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: (deltaPositive ? AVRColors.success : AVRColors.error)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          deltaLabel!,
                          style: AVRTextStyles.labelSmall.copyWith(
                            color: deltaPositive ? AVRColors.success : AVRColors.error,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                    if (subtitle != null)
                      Expanded(
                        child: Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AVRTextStyles.bodySmall.copyWith(
                            color: AVRColors.enterpriseTextSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── 4. SectionHeader ──────────────────────────────────────────────────────────
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AVRTextStyles.titleMedium),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
        if (actionLabel != null && onAction != null)
          TextButton.icon(
            onPressed: onAction,
            icon: Icon(actionIcon ?? Icons.arrow_forward_rounded, size: 16),
            label: Text(actionLabel!),
          ),
      ],
    );
  }
}

// ── 5. SearchField ────────────────────────────────────────────────────────────
class SearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;

  const SearchField({
    super.key,
    this.controller,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hasText = controller != null && controller!.text.isNotEmpty;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AVRColors.enterpriseTextSecondary),
        suffixIcon: hasText
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  controller?.clear();
                  onClear?.call();
                  onChanged?.call('');
                },
              )
            : null,
      ),
    );
  }
}

// ── 6. FilterBar ──────────────────────────────────────────────────────────────
class FilterOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const FilterOption({required this.value, required this.label, this.icon});
}

class FilterBar<T> extends StatelessWidget {
  final List<FilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget? trailing;

  const FilterBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final opt in options) ...[
                  ChoiceChip(
                    avatar: opt.icon != null
                        ? Icon(
                            opt.icon,
                            size: 15,
                            color: opt.value == selected
                                ? AVRColors.primaryGreen
                                : AVRColors.enterpriseTextSecondary,
                          )
                        : null,
                    label: Text(opt.label),
                    selected: opt.value == selected,
                    onSelected: (_) => onSelected(opt.value),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

// ── 7. DataTableWidget (Responsive Table on Desktop / Cards on Mobile) ────────
class EnterpriseColumn<T> {
  final String label;
  final Widget Function(T item) cellBuilder;
  final bool numeric;

  const EnterpriseColumn({
    required this.label,
    required this.cellBuilder,
    this.numeric = false,
  });
}

class DataTableWidget<T> extends StatelessWidget {
  final List<T> items;
  final List<EnterpriseColumn<T>> columns;
  final Widget Function(BuildContext context, T item) mobileCardBuilder;
  final void Function(T item)? onRowTap;
  final String emptyTitle;
  final String emptySubtitle;
  final IconData emptyIcon;

  const DataTableWidget({
    super.key,
    required this.items,
    required this.columns,
    required this.mobileCardBuilder,
    this.onRowTap,
    this.emptyTitle = 'No records found',
    this.emptySubtitle = 'Adjust filters or add a new record to get started.',
    this.emptyIcon = Icons.inbox_outlined,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return EmptyStateWidget(
        icon: emptyIcon,
        title: emptyTitle,
        subtitle: emptySubtitle,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 720) {
          return Column(
            children: items
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: mobileCardBuilder(context, item),
                  ),
                )
                .toList(),
          );
        }

        final theme = Theme.of(context);
        final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: theme.cardTheme.color ?? AVRColors.whiteSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth - 2),
              child: DataTable(
                showCheckboxColumn: false,
                headingRowHeight: 46,
                dataRowMinHeight: 54,
                dataRowMaxHeight: 72,
                headingRowColor: WidgetStatePropertyAll(
                  theme.brightness == Brightness.dark
                      ? AVRColors.backgroundDark
                      : AVRColors.warmIvory,
                ),
                columns: columns
                    .map(
                      (c) => DataColumn(
                        numeric: c.numeric,
                        label: Text(
                          c.label,
                          style: AVRTextStyles.labelSmall.copyWith(
                            color: AVRColors.enterpriseTextSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                rows: items
                    .map(
                      (item) => DataRow(
                        onSelectChanged: onRowTap != null ? (_) => onRowTap!(item) : null,
                        cells: columns.map((c) => DataCell(c.cellBuilder(item))).toList(),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── 8. EmptyStateWidget ───────────────────────────────────────────────────────
class EmptyStateWidget extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: theme.cardTheme.color ?? AVRColors.whiteSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AVRColors.enterpriseGreenSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: AVRColors.primaryGreen, size: 28),
            ),
            const SizedBox(height: 16),
            Text(title, style: AVRTextStyles.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              PrimaryButton(
                label: actionLabel!,
                icon: Icons.add_rounded,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── 9. LoadingStateWidget ─────────────────────────────────────────────────────
class LoadingStateWidget extends StatelessWidget {
  final String? message;

  const LoadingStateWidget({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              color: AVRColors.primaryGreen,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

// ── 10. ErrorStateWidget ──────────────────────────────────────────────────────
class ErrorStateWidget extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback? onRetry;

  const ErrorStateWidget({
    super.key,
    this.title = 'Unable to load data',
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = theme.dividerTheme.color ?? AVRColors.enterpriseBorder;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.cardTheme.color ?? AVRColors.whiteSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AVRColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.error_outline_rounded, color: AVRColors.error, size: 26),
            ),
            const SizedBox(height: 14),
            Text(title, style: AVRTextStyles.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              message,
              style: AVRTextStyles.bodySmall.copyWith(color: AVRColors.enterpriseTextSecondary),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── 11. StatusBadge ───────────────────────────────────────────────────────────
class StatusBadge extends StatelessWidget {
  final String? status;
  final String? label;
  final Color? color;

  const StatusBadge({
    super.key,
    this.status,
    this.label,
    this.color,
  }) : assert(status != null || label != null);

  @override
  Widget build(BuildContext context) {
    final raw = (status ?? label ?? '').toString();
    final normalized = raw.toLowerCase();
    final Color resolvedColor;
    final String displayLabel = label ?? raw.toUpperCase().replaceAll('_', ' ');

    if (color != null) {
      resolvedColor = color!;
    } else if ([
      'active',
      'delivered',
      'paid',
      'success',
      'present',
      'goods_received',
      'received',
      'ready_now',
    ].contains(normalized)) {
      resolvedColor = AVRColors.success;
    } else if ([
      'pending',
      'pending_payment',
      'scheduled',
      'low_stock',
      'low_stock_alert',
      'half_day',
      'requested',
      'limited_stock',
    ].contains(normalized)) {
      resolvedColor = AVRColors.warning;
    } else if ([
      'cancelled',
      'failed',
      'suspended',
      'absent',
      'discontinued',
      'out_of_stock',
      'sold_out',
    ].contains(normalized)) {
      resolvedColor = AVRColors.error;
    } else if ([
      'dispatched',
      'in_transit',
      'picked_up',
      'prebook_available',
    ].contains(normalized)) {
      resolvedColor = AVRColors.terracotta;
    } else {
      resolvedColor = AVRColors.info;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: resolvedColor.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: resolvedColor.withValues(alpha: 0.28)),
      ),
      child: Text(
        displayLabel,
        style: AVRTextStyles.labelSmall.copyWith(
          color: resolvedColor,
          fontWeight: FontWeight.w700,
          fontSize: 10.5,
        ),
      ),
    );
  }
}

// ── 12. PrimaryButton ─────────────────────────────────────────────────────────
class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool fullWidth;
  final Color? backgroundColor;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.isLoading = false,
    this.fullWidth = false,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final btn = ElevatedButton(
      style: backgroundColor != null
          ? ElevatedButton.styleFrom(backgroundColor: backgroundColor, foregroundColor: Colors.white)
          : null,
      onPressed: isLoading ? null : onPressed,
      child: Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isLoading) ...[
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            const SizedBox(width: 8),
          ] else if (icon != null) ...[
            Icon(icon, size: 18),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    if (fullWidth) {
      return SizedBox(width: double.infinity, height: 46, child: btn);
    }
    return btn;
  }
}

// ── 13. CustomTextField ───────────────────────────────────────────────────────
class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? maxLength;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final String? prefixText;

  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
    this.validator,
    this.onChanged,
    this.enabled = true,
    this.prefixText,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      maxLines: obscureText ? 1 : maxLines,
      maxLength: maxLength,
      enabled: enabled,
      validator: validator,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixText: prefixText,
        counterText: maxLength != null ? '' : null,
        prefixIcon: prefixIcon != null
            ? Icon(prefixIcon, size: 19, color: AVRColors.primaryGreen)
            : null,
        suffixIcon: suffixIcon,
      ),
    );
  }
}

// ── 14. ConfirmationDialog ────────────────────────────────────────────────────
class ConfirmationDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;

  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.destructive = false,
  });

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => ConfirmationDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        destructive: destructive,
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(
            destructive ? Icons.warning_amber_rounded : Icons.help_outline_rounded,
            color: destructive ? AVRColors.error : AVRColors.primaryGreen,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: AVRTextStyles.titleMedium)),
        ],
      ),
      content: Text(message, style: AVRTextStyles.bodyMedium),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelLabel),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: destructive ? AVRColors.error : AVRColors.primaryGreen,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

// ── Page Header Helper for Consistent Enterprise Content Spacing ──────────────
class EnterprisePageContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  const EnterprisePageContainer({
    super.key,
    required this.child,
    this.maxWidth = 1280,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.of(context).size.width < 600;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: isNarrow ? const EdgeInsets.all(14) : padding,
          child: child,
        ),
      ),
    );
  }
}
