import 'package:flutter/material.dart';

import '../models.dart';
import '../services/data.dart';
import '../services/push.dart';
import '../theme.dart';
import 'classements_screen.dart';
import 'feedback_screen.dart';
import 'polls.dart';
import 'update_notice.dart';
import 'fantasy_screen.dart';
import 'home_screen.dart';
import 'votes_screen.dart';

/// Les 4 onglets et la barre noire du bas.
class Shell extends StatefulWidget {
  final UserProfile me;
  const Shell({super.key, required this.me});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late final UsageTracker _usage = UsageTracker(context, () => widget.me);

  @override
  void initState() {
    super.initState();
    Push.init(widget.me);
    _usage.start();
    Data.syncEmail().catchError((_) {});
    // Sondage en cours : proposé quelques secondes après l'ouverture.
    Future.delayed(const Duration(seconds: 2), () async {
      if (mounted) await maybeShowUpdate(context);
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) await maybeShowPoll(context);
    });
  }

  @override
  void dispose() {
    _usage.stop();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant Shell old) {
    super.didUpdateWidget(old);
    if (old.me.promo != widget.me.promo ||
        old.me.notifRappels != widget.me.notifRappels ||
        old.me.notifPromo != widget.me.notifPromo) {
      Push.syncTopics(widget.me);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Push.tab,
      builder: (context, tab, _) {
        final pages = [
          HomeScreen(me: widget.me),
          const ClassementsScreen(),
          VotesScreen(me: widget.me),
          FantasyScreen(me: widget.me),
        ];
        return Scaffold(
          body: SafeArea(bottom: false, child: IndexedStack(index: tab, children: pages)),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(22)),
              child: Row(children: [
                _item(tab, Tabs.home, Icons.home_outlined, 'Accueil'),
                _item(tab, Tabs.classements, Icons.leaderboard_outlined, 'Classements'),
                _item(tab, Tabs.votes, Icons.star_border, 'Votes'),
                _item(tab, Tabs.fantasy, Icons.sports_soccer_outlined, 'Fantasy'),
              ]),
            ),
          ),
        );
      },
    );
  }

  Widget _item(int current, int index, IconData icon, String label) {
    final on = current == index;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          onTap: () => Push.tab.value = index,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: on ? C.bg : Colors.transparent, borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 22, color: on ? C.ink : C.onInk),
              const SizedBox(height: 3),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: body(11, color: on ? C.ink : C.onInk, weight: on ? FontWeight.w700 : FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }
}
