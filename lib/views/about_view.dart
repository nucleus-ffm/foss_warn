import 'package:material_ui/material_ui.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/widgets/dialogs/disclaimer_dialog.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../services/url_launcher.dart';
import '../widgets/dialogs/privacy_dialog.dart';

class AboutView extends StatefulWidget {
  const AboutView({required this.onShowLicensePressed, super.key});

  final VoidCallback onShowLicensePressed;

  @override
  State<AboutView> createState() => _AboutViewState();
}

class _AboutViewState extends State<AboutView> {
  String versioncode = "";
  String buildNumber = "";

  /// read the package information
  Future<void> readPackageDetails() async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    versioncode = packageInfo.version;
    buildNumber = packageInfo.buildNumber;
    if (!mounted) return;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      readPackageDetails();
    });
  }

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(localizations.about_headline)),
      body: ListView(
        padding: EdgeInsets.only(
          top: 10,
          bottom: MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Container(
            decoration: const BoxDecoration(shape: BoxShape.circle),
            child: const Image(
              height: 180,
              image: AssetImage('assets/app_icon/app_icon.png'),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 10, top: 5),
            child: Center(
              child: Text(
                "FOSS Warn",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 10, right: 10),
            child: Center(
              child: Text(
                localizations.about_summery,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 10, right: 10),
            child: Center(
              child: Text(
                localizations.about_funding,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const Divider(),
          Semantics(
            container: true,
            label:
                "${localizations.about_official_sources}: alerts.kde.org/sources/status",
            child: ListTile(
              leading: const Icon(Icons.open_in_browser_outlined),
              title: Text(
                (localizations.about_official_sources),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                "https://alerts.kde.org/sources/status",
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () =>
                  launchUrlInBrowser('https://alerts.kde.org/sources/status'),
            ),
          ),
          Semantics(
            container: true,
            label: "${localizations.about_author}: Nucleus",
            child: ListTile(
              leading: const Icon(Icons.perm_identity_outlined),
              title: Text(
                localizations.about_author,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text("Nucleus", style: theme.textTheme.bodyLarge),
              onTap: () => launchUrlInBrowser('https://github.com/nucleus-ffm'),
            ),
          ),
          Semantics(
            container: true,
            label: "${localizations.about_contact}: foss-warn@posteo.de",
            child: ListTile(
              leading: const Icon(Icons.mail_outline),
              title: Text(
                localizations.about_contact,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                "foss-warn@posteo.de",
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () => launchEmail('mailto:foss-warn@posteo.de'),
            ),
          ),
          Semantics(
            container: true,
            label: "${localizations.about_docs}: docs.fosswarn.org",
            child: ListTile(
              leading: const Icon(Icons.help),
              title: Text(
                localizations.about_docs,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                "https://docs.fosswarn.org/",
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () => launchUrlInBrowser('https://docs.fosswarn.org/'),
            ),
          ),
          Semantics(
            container: true,
            label: "${localizations.about_faq}: docs.fosswarn.org/faq",
            child: ListTile(
              leading: const Icon(Icons.question_mark),
              title: Text(
                localizations.about_faq,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                "https://docs.fosswarn.org/faq/",
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () => launchUrlInBrowser('https://docs.fosswarn.org/faq/'),
            ),
          ),
          Semantics(
            container: true,
            label:
                "${localizations.about_imprint}: ${localizations.about_imprint_subtitle}",
            child: ListTile(
              leading: const Icon(Icons.account_balance_outlined),
              title: Text(
                localizations.about_imprint,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                localizations.about_imprint_subtitle,
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () => launchUrlInBrowser(
                'https://docs.fosswarn.org/legal/imprint/',
              ),
            ),
          ),
          Semantics(
            container: true,
            label:
                "${localizations.about_privacy}: ${localizations.about_privacy_subtitle}",
            child: ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(
                localizations.about_privacy,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                localizations.about_privacy_subtitle,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => const PrivacyDialog(),
                );
              },
            ),
          ),
          Semantics(
            container: true,
            label:
                "${localizations.about_disclaimer}: ${localizations.about_disclaimer_subtitle}",
            child: ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(
                localizations.about_disclaimer,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                localizations.about_disclaimer_subtitle,
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => const DisclaimerDialog(),
                );
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.star_outline),
            title: Text(
              localizations.about_version,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              "$versioncode ($buildNumber)",
              style: theme.textTheme.bodyLarge,
            ),
          ),
          Semantics(
            container: true,
            label:
                "${localizations.about_release_notes}: ${localizations.about_release_notes_subtitle}",
            child: ListTile(
              leading: const Icon(Icons.new_releases_outlined),
              title: Text(
                localizations.about_release_notes,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                localizations.about_release_notes_subtitle,
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () => launchUrlInBrowser(
                'https://docs.fosswarn.org/release_notes/$buildNumber/',
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(
              localizations.about_licence,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            subtitle: Text("GPL v3.0", style: theme.textTheme.bodyLarge),
          ),
          Semantics(
            container: true,
            label:
                "${localizations.about_other_license}: ${localizations.about_other_license_subtitle}",
            child: ListTile(
              leading: const Icon(Icons.business_center_outlined),
              title: Text(
                localizations.about_other_license,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                localizations.about_other_license_subtitle,
                style: theme.textTheme.bodyLarge,
              ),
              onTap: widget.onShowLicensePressed,
            ),
          ),
          Semantics(
            container: true,
            label:
                "${localizations.about_contributors}: ${localizations.about_contributors_subtitle}",
            child: ListTile(
              leading: const Icon(Icons.group_outlined),
              title: Text(
                localizations.about_contributors,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                localizations.about_contributors_subtitle,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              onTap: () => launchUrlInBrowser(
                'https://github.com/nucleus-ffm/foss_warn/blob/main/README.md#contributors',
              ),
            ),
          ),
          Semantics(
            container: true,
            label:
                "${localizations.about_contribute}: ${localizations.about_contribute_subtitle}",
            child: ListTile(
              leading: const Icon(Icons.support),
              title: Text(
                localizations.about_contribute,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                localizations.about_contribute_subtitle,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              onTap: () =>
                  launchUrlInBrowser('https://docs.fosswarn.org/contribute/'),
            ),
          ),
          Semantics(
            container: true,
            label:
                "${localizations.about_sourcecode}: ${localizations.about_sourcecode_subtitle}",
            child: ListTile(
              leading: const Icon(Icons.code_outlined),
              title: Text(
                localizations.about_sourcecode,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                localizations.about_sourcecode_subtitle,
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () => launchUrlInBrowser(
                'https://github.com/nucleus-ffm/foss_warn',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
