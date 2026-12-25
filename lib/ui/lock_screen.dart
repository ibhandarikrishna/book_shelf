import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_lock.dart';
import 'bookcase.dart';
import 'shelf_decor.dart';
import 'woodwork.dart';

/// Covers the app while it is locked. The app underneath keeps its place, and
/// a book that is being read aloud keeps playing.
class LockGate extends StatelessWidget {
  const LockGate({super.key, required this.lock, required this.child});

  final AppLock lock;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lock,
    builder: (context, _) => Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: lock.locked,
          child: Offstage(offstage: lock.locked, child: child),
        ),
        if (lock.locked)
          HeroControllerScope.none(
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => LockScreen(lock: lock),
              ),
            ),
          ),
      ],
    ),
  );
}

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.lock});

  final AppLock lock;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _password = TextEditingController();
  bool _checking = false;
  bool _ownerCheck = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    widget.lock.owner.available.then((available) {
      if (mounted) setState(() => _ownerCheck = available);
    });
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _try(Future<bool> Function() unlock, String problem) async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _problem = null;
    });
    final open = await unlock();
    if (!mounted || open) return;
    setState(() {
      _checking = false;
      _problem = problem;
      _password.clear();
    });
  }

  void _submit() {
    if (_password.text.isEmpty) return;
    _try(
      () => widget.lock.unlock(_password.text),
      'That password is not right. Try again.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final wood = Wood.of(context);
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
      borderSide: BorderSide(color: Wood.ink, width: 1.4),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: wood.page,
        body: WoodBackdrop(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DecorView(Decor.gingerCat, scale: 1.3),
                      PaperNote(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Your shelf is locked',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: handFont,
                                fontSize: 28,
                                height: 1.1,
                                color: Wood.ink,
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _password,
                              obscureText: true,
                              enabled: !_checking,
                              autocorrect: false,
                              enableSuggestions: false,
                              style: const TextStyle(color: Wood.ink),
                              cursorColor: Wood.ink,
                              onSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                labelStyle: const TextStyle(
                                  color: Color(0xFF5A4030),
                                ),
                                filled: false,
                                enabledBorder: border,
                                disabledBorder: border,
                                focusedBorder: border.copyWith(
                                  borderSide: const BorderSide(
                                    color: Wood.ink,
                                    width: 2.4,
                                  ),
                                ),
                              ),
                            ),
                            if (_problem case final problem?)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    problem,
                                    style: const TextStyle(
                                      color: Color(0xFF9B1C1C),
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 16),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF7C3B14),
                                foregroundColor: const Color(0xFFFFF6E3),
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: _checking ? null : _submit,
                              child: const Text('Unlock'),
                            ),
                            if (_ownerCheck)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF7C3B14),
                                  minimumSize: const Size(48, 48),
                                ),
                                onPressed: _checking
                                    ? null
                                    : () => _try(
                                        widget.lock.unlockAsOwner,
                                        'Your phone could not confirm it is you.',
                                      ),
                                icon: const Icon(Icons.fingerprint_rounded),
                                label: const Text(
                                  'Forgot it? Use your phone’s lock',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
