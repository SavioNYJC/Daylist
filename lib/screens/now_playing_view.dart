import 'package:daylist/components/customappbar.dart';
import 'package:daylist/utils/themes.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

class NowPlayingView extends StatefulWidget {
  const NowPlayingView({
    super.key,
    required this.eventTitle,
    this.eventLocation,
    required this.eventIcon,
    this.notesText,
  });

  final String eventTitle;
  final String? eventLocation;
  final Icon eventIcon;
  final String? notesText;

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView> {
  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardStyle = isDarkMode ? opaqueCardStyleFor(context) : glassCardStyle;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppbar(title: "Now Playing"),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              LiquidGlassLens(
                style: cardStyle,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.eventTitle,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      SizedBox(height: 12),
                      if (widget.eventLocation != null) ...[
                        Row(
                          children: [
                            Icon(
                              Icons.location_pin,
                              size: 24,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            const SizedBox(width: 10),
                            Text(widget.eventLocation!),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(30),
                              child: widget.eventIcon,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              LiquidGlassLens(
                style: cardStyle,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Notes",
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Text(
                            widget.notesText != null
                                ? widget.notesText!
                                : "Notes not found",
                            softWrap: true,
                          ),
                        ],
                      ),
                    ],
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
