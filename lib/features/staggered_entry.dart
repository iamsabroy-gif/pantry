import 'package:flutter/widgets.dart';

/// Marks a list whose items fade and slide in, one after the other, the first
/// time the list is shown.
///
/// The gate is open only for the first frame in which the list is shown
/// (see [_isShown]). Items built in that frame animate; items built later
/// (after a data change, a search, or scrolling) appear at once.
///
/// The Today and Pantry tabs sit in an IndexedStack, which builds every tab at
/// start and keeps hidden tabs alive. Waiting until the list is shown makes
/// the Pantry rows animate when the user first opens that tab, not while it
/// is hidden.
/// Whether the widget at [context] is on screen: not in a hidden
/// IndexedStack child ([Visibility.of]) and not in a muted [TickerMode].
/// Both register a dependency, so a change calls didChangeDependencies.
bool _isShown(BuildContext context) =>
    TickerMode.valuesOf(context).enabled && Visibility.of(context);

class EntryGate extends StatefulWidget {
  const EntryGate({super.key, required this.child});

  final Widget child;

  static _EntryGateState? _of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_EntryGateScope>()?.state;

  @override
  State<EntryGate> createState() => _EntryGateState();
}

class _EntryGateState extends State<EntryGate> {
  bool _open = true;
  bool _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_closing || !_isShown(context)) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _open = false);
  }

  @override
  Widget build(BuildContext context) =>
      _EntryGateScope(state: this, child: widget.child);
}

class _EntryGateScope extends InheritedWidget {
  const _EntryGateScope({required this.state, required super.child});

  final _EntryGateState state;

  @override
  bool updateShouldNotify(_EntryGateScope oldWidget) => false;
}

/// Fades [child] in and moves it up 16 px, after a delay of 40 ms per
/// [index] (at most 120 ms). Each item takes 250 ms, so the longest entry is
/// 370 ms. Plays once, only inside an open [EntryGate], and never when the
/// platform asks for reduced motion.
class StaggeredEntry extends StatefulWidget {
  const StaggeredEntry({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  static const step = Duration(milliseconds: 40);
  static const maxDelay = Duration(milliseconds: 120);
  static const length = Duration(milliseconds: 250);

  @override
  State<StaggeredEntry> createState() => _StaggeredEntryState();
}

class _StaggeredEntryState extends State<StaggeredEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _progress;
  bool _decided = false;

  @override
  void initState() {
    super.initState();
    final delay = StaggeredEntry.step * widget.index;
    final start = delay > StaggeredEntry.maxDelay
        ? StaggeredEntry.maxDelay
        : delay;
    final total = start + StaggeredEntry.length;
    _controller = AnimationController(vsync: this, duration: total);
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        start.inMicroseconds / total.inMicroseconds,
        1,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    final gate = EntryGate._of(context);
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (gate == null || !gate._open || reduced) {
      _decided = true;
      _controller.value = 1;
    } else if (_isShown(context)) {
      _decided = true;
      _controller.forward(from: 0);
    }
    // Otherwise the list is hidden: wait (invisible) until it is shown.
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _progress,
      child: widget.child,
      // Keep the same widget structure at the end of the animation, so the
      // child's state (ink, heroes) is not rebuilt when it finishes.
      builder: (context, child) {
        final v = _progress.value;
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, (1 - v) * 16),
            child: child,
          ),
        );
      },
    );
  }
}
