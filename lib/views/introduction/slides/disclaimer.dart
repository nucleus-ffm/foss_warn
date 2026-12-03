import 'package:material_ui/material_ui.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/views/introduction/widgets/base_slide.dart';
import 'package:foss_warn/widgets/dialogs/disclaimer_dialog.dart';
import 'package:foss_warn/widgets/dialogs/privacy_dialog.dart';

class IntroductionDisclaimerSlide extends StatelessWidget {
  const IntroductionDisclaimerSlide({super.key});

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var theme = Theme.of(context);

    void onShowDisclaimerPressed() {
      showDialog(
        context: context,
        builder: (BuildContext context) => const DisclaimerDialog(),
      );
    }

    void onShowPrivacyPressed() {
      showDialog(
        context: context,
        builder: (BuildContext context) => const PrivacyDialog(),
      );
    }

    return IntroductionBaseSlide(
      imagePath: "legal.png",
      title: localizations.welcome_view_important_headline,
      text: localizations.welcome_view_important_text,
      footer: Column(
        children: [
          TextButton(
            onPressed: onShowDisclaimerPressed,
            style: TextButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,
            ),
            child: Text(
              localizations.about_disclaimer,
              style: TextStyle(color: theme.colorScheme.onPrimary),
            ),
          ),
          const SizedBox(height: 5),
          TextButton(
            onPressed: onShowPrivacyPressed,
            style: TextButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,
            ),
            child: Text(
              localizations.about_privacy,
              style: TextStyle(color: theme.colorScheme.onPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
