import 'dart:io';

import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Links to the About page, the shop and other pages about the app.
class AppLinks extends StatelessWidget {
  const AppLinks({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.about,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        _link(Icons.info_outline, l10n.aboutUs,
            () => Navigator.pushNamed(context, '/aboutUs'),
            isExternal: false),
        _link(Icons.shopping_cart_outlined, l10n.buyBadge,
            () => openUrl('https://badgemagic.fossasia.org/shop/')),
        Builder(
          builder: (context) => _link(
              Icons.share_outlined,
              l10n.shareApp,
              () => SharePlus.instance.share(ShareParams(
                  text: l10n.shareAppText,
                  sharePositionOrigin: _area(context))),
              isExternal: false),
        ),
        _link(
            Icons.star_outline,
            l10n.rateUs,
            () => openUrl(Platform.isIOS
                ? 'https://apps.apple.com/us/app/badge-magic/id6740176888?action=write-review'
                : 'https://play.google.com/store/apps/details?id=org.fossasia.badgemagic')),
        _link(Icons.feedback_outlined, l10n.feedbackBugReports,
            () => openUrl('https://github.com/fossasia/badgemagic-app/issues')),
        _link(Icons.privacy_tip_outlined, l10n.privacyPolicy,
            () => openUrl('https://badgemagic.fossasia.org/privacy/')),
      ],
    );
  }

  /// An iPad shows the share sheet next to this area.
  Rect? _area(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  }

  Widget _link(IconData icon, String title, VoidCallback onTap,
      {bool isExternal = true}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Icon(icon, color: colorOnSurface),
      title: Text(title),
      trailing: isExternal ? const Icon(Icons.open_in_new, size: 18) : null,
      onTap: onTap,
    );
  }
}
