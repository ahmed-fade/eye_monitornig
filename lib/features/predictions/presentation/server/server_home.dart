import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../shared/widgets/loading_indicator.dart';
import '../../../authentication/presentation/auth_provider.dart';
import '../../data/prediction_repository.dart';
import '../../setup/setup_controller.dart';
import '../../setup/setup_store.dart';
import '../prediction_provider.dart';
import 'server_views.dart';

/// The Server tab. First-time users go welcome → tour → three setup steps →
/// celebration; everyone else lands on the everyday page.
class ServerHome extends StatefulWidget {
  const ServerHome({super.key, this.store});

  final SetupStore? store;

  @override
  State<ServerHome> createState() => _ServerHomeState();
}

class _ServerHomeState extends State<ServerHome> {
  SetupController? _controller;
  bool _introSeen = false;
  bool _tour = false;
  bool _managing = false;
  bool _celebrate = false;
  bool? _wasComplete;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthProvider>();
    final uid = auth.user?.uid;
    if (uid == _controller?.uid) return;
    _controller?.dispose();
    _controller = null;
    _introSeen = _tour = _managing = _celebrate = false;
    _wasComplete = null;
    if (uid == null) return;
    _controller = SetupController(
      repository: context.read<PredictionRepository>(),
      store: widget.store ?? FirestoreSetupStore(),
      uid: uid,
      idToken: auth.getIdToken,
    )
      ..addListener(_onChange)
      ..init();
  }

  void _onChange() {
    final c = _controller;
    if (c == null || !mounted || !c.loaded) return;
    // Celebrate only when the last step is finished here, not on every visit.
    if (_wasComplete == false && c.setupComplete) _celebrate = true;
    _wasComplete = c.setupComplete;
    setState(() {});
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (c == null || !c.loaded) {
      return const Scaffold(body: Center(child: LoadingIndicator(message: 'Getting things ready…')));
    }

    final Widget view;
    if (_celebrate) {
      view = SetupDoneView(onContinue: () => setState(() => _celebrate = false));
    } else if (!c.setupComplete && !_introSeen && c.done.isEmpty && c.active == null) {
      view = SetupIntroView(
        onGuide: () => setState(() => _introSeen = _tour = true),
        onSkipTour: () => setState(() => _introSeen = true),
      );
    } else if (!c.setupComplete || _managing) {
      view = SetupStepsView(
        controller: c,
        startWithTour: _tour,
        onClose: c.setupComplete ? () => setState(() => _managing = false) : null,
      );
    } else {
      view = LiveView(
        controller: c,
        provider: context.watch<PredictionProvider>(),
        onManageRecordings: () => setState(() {
          _tour = false;
          _managing = true;
        }),
      );
    }
    return Scaffold(body: view);
  }
}
