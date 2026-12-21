import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/open_url.dart';
import 'package:material_ui/material_ui.dart';

/// The button opening a row's page on a web site, such as a package's on
/// pub.dev or a commit's on GitHub, in the system browser.
class OpenOnSiteButton extends StatelessWidget {
  /// Creates the button opening [url], on the site named [site].
  const OpenOnSiteButton({super.key, required this.site, required this.url});

  /// The site's name, as the tooltip says it: `Open on pub.dev`.
  final String site;

  /// The page opened.
  final String url;

  @override
  Widget build(BuildContext context) => CompactIconButton(
    icon: AppIcon.openOnSite,
    tooltip: AppStrings.openOnSite(site),
    onPressed: () => openUrl(context, url),
  );
}
