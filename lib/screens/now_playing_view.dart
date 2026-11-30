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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: CustomAppbar(title: "Now Playing"),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            children: [
              LiquidGlassLens(
                style: glassCardStyle,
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
                            Icon(Icons.location_pin, size: 24),
                            SizedBox(width: 10),
                            Text(widget.eventLocation!),
                          ],
                        ),
                        SizedBox(height: 12),
                      ],
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Color(0xff6d6d6d)),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Padding(
                              padding: EdgeInsets.all(30),
                              child: widget.eventIcon,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20),
              LiquidGlassLens(
                style: glassCardStyle,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Notes",
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      SizedBox(height: 20),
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
