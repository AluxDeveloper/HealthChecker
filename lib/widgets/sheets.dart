import 'package:cupertino_ui/cupertino_ui.dart';

/// „2,150”: mii despărțite prin virgulă (aplicația e în engleză).
String thousands(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// „1.2×”, „0.85×”.
String portionLabel(double p) {
  var s = p.toStringAsFixed(2);
  s = s.replaceFirst(RegExp(r'0$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '$s×';
}

/// Foaie de jos cu titlu, buton „Done” și un selector (oră, număr...).
class PickerSheet extends StatelessWidget {
  const PickerSheet({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: CupertinoColors.systemBackground.resolveFrom(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 20),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: CupertinoColors.label.resolveFrom(context),
                    ),
                  ),
                ),
                CupertinoButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Alegerea unui număr dintr-un interval (vârstă, înălțime, greutate).
/// Întoarce valoarea afișată la închidere.
Future<int> showNumberPicker(
  BuildContext context, {
  required String title,
  required int min,
  required int max,
  required int initial,
  required String unit,
}) async {
  var value = initial.clamp(min, max);
  await showCupertinoModalPopup<void>(
    context: context,
    builder: (context) => PickerSheet(
      title: title,
      child: CupertinoPicker(
        itemExtent: 36,
        scrollController: FixedExtentScrollController(initialItem: value - min),
        onSelectedItemChanged: (i) => value = min + i,
        children: [
          for (var v = min; v <= max; v++) Center(child: Text('$v $unit')),
        ],
      ),
    ),
  );
  return value;
}

/// Mâner mic în partea de sus a unei foi.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 5,
    margin: const EdgeInsets.only(top: 8),
    decoration: BoxDecoration(
      color: CupertinoColors.systemFill.resolveFrom(context),
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

/// Mesaj scurt care coboară din partea de sus și dispare singur.
void showToast(BuildContext context, String text) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _Toast(
      text: text,
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({required this.text, required this.onDone});

  final String text;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      left: 20,
      right: 20,
      top: top + 8,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final v = _c.value;
            final inOut = v < 0.15
                ? Curves.easeOutBack.transform((v / 0.15).clamp(0.0, 1.0))
                : v > 0.85
                ? 1 -
                      Curves.easeIn.transform(
                        ((v - 0.85) / 0.15).clamp(0.0, 1.0),
                      )
                : 1.0;
            return Opacity(
              opacity: inOut.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -30 * (1 - inOut)),
                child: child,
              ),
            );
          },
          child: Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xEE1C1C1E),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                widget.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.white,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
