import 'package:flutter/material.dart';
import '../models/user_role.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import 'thriftivy_logo.dart';

/// Sidebar / Navigation Drawer responsif berbasis hak akses role Owner dan Admin.
class AppDrawer extends StatelessWidget {
  final AuthUser currentUser;
  final AppMenuId selectedMenu;
  final ValueChanged<AppMenuItem> onSelectMenu;
  final VoidCallback onLogout;
  final bool isSimulationMode;

  const AppDrawer({
    super.key,
    required this.currentUser,
    required this.selectedMenu,
    required this.onSelectMenu,
    required this.onLogout,
    this.isSimulationMode = true,
  });

  @override
  Widget build(BuildContext context) {
    final permittedMenus = AppMenuConfig.menusForRole(currentUser.role);

    return Drawer(
      backgroundColor: AppColors.offWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            _buildDrawerHeader(),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                itemCount: permittedMenus.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final menu = permittedMenus[index];
                  final isSelected = menu.id == selectedMenu;
                  return _buildMenuTile(menu, isSelected);
                },
              ),
            ),
            const Divider(height: 1),
            _buildLogoutFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerHeader() {
    final isOwner = currentUser.role == UserRole.owner;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.cream, AppColors.peachLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ThriftivyLogo(size: 36),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  AppConstants.appName,
                  style: AppStyles.titleLarge,
                ),
              ),
              if (isSimulationMode)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.offWhite,
                    borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
                    border: Border.all(color: AppColors.peach),
                  ),
                  child: Text(
                    'Simulasi',
                    style: AppStyles.labelBadge.copyWith(
                      fontSize: 10,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: isOwner
                    ? AppColors.coralRed
                    : AppColors.darkBrown,
                child: Text(
                  currentUser.initials,
                  style: AppStyles.titleMedium.copyWith(
                    color: AppColors.pureWhite,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentUser.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyles.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      currentUser.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyles.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isOwner
                            ? AppColors.coralRed
                            : AppColors.offWhite,
                        borderRadius: BorderRadius.circular(
                          AppStyles.badgeRadius,
                        ),
                        border: isOwner
                            ? null
                            : Border.all(color: AppColors.peach),
                      ),
                      child: Text(
                        currentUser.role.displayName,
                        style: AppStyles.labelBadge.copyWith(
                          color: isOwner
                              ? AppColors.pureWhite
                              : AppColors.darkBrown,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTile(AppMenuItem menu, bool isSelected) {
    return Material(
      color: isSelected ? AppColors.peachLight : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('drawer_menu_${menu.id.name}'),
        onTap: () => onSelectMenu(menu),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.coralRed : AppColors.cream,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  menu.icon,
                  size: 20,
                  color: isSelected
                      ? AppColors.pureWhite
                      : AppColors.coralRedDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      menu.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyles.titleMedium.copyWith(
                        fontSize: 14,
                        color: isSelected
                            ? AppColors.coralRedDark
                            : AppColors.darkBrown,
                      ),
                    ),
                    Text(
                      menu.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyles.bodySmall.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (!menu.isImplemented) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
                    border: Border.all(color: AppColors.warmBorder),
                  ),
                  child: Text(
                    'Segera',
                    style: AppStyles.labelBadge.copyWith(
                      fontSize: 9.5,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutFooter() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            currentUser.role.roleDescription,
            style: AppStyles.bodySmall.copyWith(fontSize: 11.5),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('drawer_logout_button'),
            onPressed: onLogout,
            icon: const Icon(
              Icons.logout_rounded,
              size: 18,
              color: AppColors.coralRedDark,
            ),
            label: const Text('Keluar / Logout'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.coralRedDark,
              backgroundColor: AppColors.cream,
              side: const BorderSide(color: AppColors.peach, width: 1.2),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppStyles.buttonRadius),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
