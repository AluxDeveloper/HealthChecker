import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/physics.dart';

import '../services/haptics.dart';

/// „Liquid Glass”, ca pe iOS 26: suprafețe translucide, estompate, cu o
/// margine luminoasă, și o „lentilă” care alunecă și se întinde când
/// schimbi selecția (cu atingere sau trăgând cu degetul).

bool _dark(BuildContext context) =>
    CupertinoTheme.brightnessOf(context) == Brightness.dark;

/// Suprafață de sticlă: estompează ce e în spate și adaugă o lumină fină.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 30,
    this.blur = 22,
    this.padding = EdgeInsets.zero,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final dark = _dark(context);
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: const Color(0xFF000000)
                      .withValues(alpha: dark ? 0.45 : 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: shape,
              // destul de opac cât textul din spate să nu se poată citi
              color: dark ? const Color(0xC71C1C1E) : const Color(0xC7F7F7F9),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.10 : 0.55),
                  const Color(0x00FFFFFF),
                ],
                stops: const [0, 0.6],
              ),
              border: Border.all(
                color: const Color(0xFFFFFFFF)
                    .withValues(alpha: dark ? 0.16 : 0.75),
                width: 0.8,
              ),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Lentila: bucata de sticlă mai luminoasă de sub elementul ales.
class _Lens extends StatelessWidget {
  const _Lens({required this.radius});

  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = _dark(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: dark ? const Color(0x33FFFFFF) : const Color(0xFFFFFFFF),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0x40FFFFFF), Color(0x1AFFFFFF)]
              : const [Color(0xFFFFFFFF), Color(0xFFF2F2F4)],
        ),
        border: Border.all(
          color: dark ? const Color(0x40FFFFFF) : const Color(0x14000000),
          width: 0.6,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: dark ? 0.3 : 0.12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
    );
  }
}

/// Mecanismul comun: o lentilă care urmează selecția cu un arc (spring),
/// se întinde cât timp e în mișcare și poate fi trasă cu degetul.
class _LiquidRow extends StatefulWidget {
  const _LiquidRow({
    required this.count,
    required this.index,
    required this.onChanged,
    required this.itemBuilder,
    required this.lensRadius,
    this.grow = 1.0,
  });

  final int count;
  final int index;
  final ValueChanged<int> onChanged;
  final Widget Function(BuildContext context, int i, double nearness)
  itemBuilder;
  final double lensRadius;

  /// Cât de mult crește lentila cât timp e trasă (1 = deloc).
  final double grow;

  @override
  State<_LiquidRow> createState() => _LiquidRowState();
}

class _LiquidRowState extends State<_LiquidRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pos = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );
  bool _dragging = false;
  double _dragVelocity = 0;
  int _lastTick = 0;

  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 28,
  );

  bool get _reduce => MediaQuery.disableAnimationsOf(context);

  @override
  void didUpdateWidget(_LiquidRow old) {
    super.didUpdateWidget(old);
    if (!_dragging && widget.index != old.index) _moveTo(widget.index);
  }

  void _moveTo(int i, {double velocity = 0}) {
    if (_reduce) {
      _pos.value = i.toDouble();
      return;
    }
    _pos.animateWith(
      SpringSimulation(_spring, _pos.value, i.toDouble(), velocity),
    );
  }

  double _segment() {
    final box = context.findRenderObject() as RenderBox?;
    final w = box?.size.width ?? 0;
    return w == 0 ? 1 : w / widget.count;
  }

  void _dragTo(Offset local) {
    final seg = _segment();
    final v = (local.dx / seg - 0.5).clamp(0.0, widget.count - 1.0);
    _pos.value = v;
    final near = v.round();
    if (near != _lastTick) {
      _lastTick = near;
      Haptics.selection();
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (d) {
        _pos.stop();
        _lastTick = widget.index;
        setState(() => _dragging = true);
        _dragTo(d.localPosition);
      },
      onHorizontalDragUpdate: (d) {
        _dragVelocity = d.delta.dx / _segment() * 60;
        _dragTo(d.localPosition);
      },
      onHorizontalDragEnd: (d) {
        final target = _pos.value.round().clamp(0, widget.count - 1);
        setState(() => _dragging = false);
        _dragVelocity = 0;
        _moveTo(target, velocity: d.velocity.pixelsPerSecond.dx / _segment());
        if (target != widget.index) widget.onChanged(target);
      },
      onHorizontalDragCancel: () {
        setState(() => _dragging = false);
        _moveTo(widget.index);
      },
      child: AnimatedBuilder(
        animation: _pos,
        builder: (context, _) {
          final p = _pos.value;
          final speed = _dragging ? _dragVelocity.abs() : _pos.velocity.abs();
          // întinderea „lichidă”: mai lată și puțin mai joasă în mișcare
          final stretch = 1 + math.min(0.32, speed * 0.045).toDouble();
          final grow = _dragging ? widget.grow : 1.0;
          final align = widget.count == 1
              ? 0.0
              : -1 + 2 * p / (widget.count - 1);
          return Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment(align.clamp(-1.0, 1.0), 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / widget.count,
                    heightFactor: 1,
                    child: AnimatedScale(
                      scale: grow,
                      duration: const Duration(milliseconds: 180),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.diagonal3Values(
                          stretch,
                          1 / math.sqrt(stretch),
                          1,
                        ),
                        child: _Lens(radius: widget.lensRadius),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < widget.count; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i == widget.index) return;
                          Haptics.selection();
                          widget.onChanged(i);
                        },
                        child: widget.itemBuilder(
                          context,
                          i,
                          (1 - (p - i).abs()).clamp(0.0, 1.0).toDouble(),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Comutator de sticlă, cu aceeași formă ca CupertinoSlidingSegmentedControl
/// (groupValue, onValueChanged, children), ca să-l poți folosi în loc.
class GlassSegmentedControl<T extends Object> extends StatelessWidget {
  const GlassSegmentedControl({
    super.key,
    required this.groupValue,
    required this.onValueChanged,
    required this.children,
    this.brightness,
  });

  final T? groupValue;
  final ValueChanged<T?> onValueChanged;
  final Map<T, Widget> children;

  /// Forțează culorile (de ex. întunecat pe un card negru).
  final Brightness? brightness;

  @override
  Widget build(BuildContext context) {
    if (brightness != null) {
      return CupertinoTheme(
        data: CupertinoTheme.of(context).copyWith(brightness: brightness),
        child: Builder(builder: _build),
      );
    }
    return _build(context);
  }

  Widget _build(BuildContext context) {
    final dark = _dark(context);
    final keys = children.keys.toList();
    final index = math.max(0, keys.indexOf(groupValue as T));
    final label = CupertinoColors.label.resolveFrom(context);
    final idle = CupertinoColors.secondaryLabel.resolveFrom(context);
    final control = Container(
      height: 34,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        color: dark ? const Color(0x2EFFFFFF) : const Color(0x1F767680),
      ),
      child: _LiquidRow(
        count: keys.length,
        index: index,
        lensRadius: 15,
        onChanged: (i) => onValueChanged(keys[i]),
        itemBuilder: (context, i, near) => Semantics(
          button: true,
          selected: i == index,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DefaultTextStyle(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                  fontSize: 13.5,
                  letterSpacing: -0.1,
                  fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                  color: Color.lerp(idle, label, near),
                ),
                child: children[keys[i]]!,
              ),
            ),
          ),
        ),
      ),
    );
    // Fără lățime dată (de ex. într-un Row): segmente egale, cât cel mai lat.
    return LayoutBuilder(
      builder: (context, c) =>
          c.hasBoundedWidth ? control : IntrinsicWidth(child: control),
    );
  }
}

/// Bara de taburi plutitoare, de sticlă, ca pe iOS 26.
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<BottomNavigationBarItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const height = 62.0;

  /// Distanța de la marginea de jos a ecranului până la bară.
  static double bottomGap(BuildContext context) =>
      math.max(12, MediaQuery.viewPaddingOf(context).bottom - 10);

  /// Cât spațiu ocupă bara jos; paginile lasă loc atât la final.
  static double inset(BuildContext context) => height + bottomGap(context) + 8;

  @override
  Widget build(BuildContext context) {
    final accent = CupertinoTheme.of(context).primaryColor;
    final idle = CupertinoColors.label.resolveFrom(context);
    return Glass(
      radius: height / 2,
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: height - 8,
        child: _LiquidRow(
          count: items.length,
          index: currentIndex,
          lensRadius: (height - 8) / 2,
          grow: 1.08,
          onChanged: onTap,
          itemBuilder: (context, i, near) {
            final item = items[i];
            final selected = i == currentIndex;
            final color = Color.lerp(idle, accent, selected ? 1 : near * 0.6)!;
            return Semantics(
              button: true,
              selected: selected,
              label: item.label,
              excludeSemantics: true,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconTheme(
                    data: IconThemeData(color: color, size: 24),
                    child: selected ? item.activeIcon : item.icon,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.label ?? '',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Spațiul de la finalul unei pagini, ca ultimul rând să nu stea sub bară.
class TabBarSpace extends StatelessWidget {
  const TabBarSpace({super.key, this.extra = 16});

  final double extra;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: SizedBox(height: MediaQuery.paddingOf(context).bottom + extra),
  );
}
