import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../audio/narrator.dart';
import '../audio/speech.dart';
import '../audio/voice_store.dart';
import 'bookcase.dart';
import 'dialogs.dart';
import 'voice_downloads.dart';

String speedLabel(double speed) =>
    '${speed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}×';

/// Chooses how fast the voice reads. Every change is heard at once.
class SpeedSheet extends StatefulWidget {
  const SpeedSheet({super.key, required this.speed, required this.onChanged});

  final double speed;
  final ValueChanged<double> onChanged;

  @override
  State<SpeedSheet> createState() => _SpeedSheetState();
}

class _SpeedSheetState extends State<SpeedSheet> {
  late double _speed = widget.speed;

  static const _presets = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0, 4.0];

  /// Twice as fast is always the same distance on the slider, which puts the
  /// natural pace in the middle.
  static double _place(double speed) => math.log(speed) / math.ln2;
  static double _speedAt(double place) => _round(math.pow(2, place).toDouble());

  static double _round(double speed) =>
      ((speed * 20).round() / 20).clamp(slowestSpeed, fastestSpeed);

  void _set(double speed, {bool done = true}) {
    if (speed != _speed) setState(() => _speed = speed);
    if (done) widget.onChanged(speed);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHeading('Reading speed'),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.outlined(
                tooltip: 'Slower',
                icon: const Icon(Icons.remove_rounded),
                onPressed: _speed <= slowestSpeed
                    ? null
                    : () => _set(_round(_speed - 0.05)),
              ),
              SizedBox(
                width: 150,
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    speedLabel(_speed),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontSize: 46, height: 1.2),
                  ),
                ),
              ),
              IconButton.outlined(
                tooltip: 'Faster',
                icon: const Icon(Icons.add_rounded),
                onPressed: _speed >= fastestSpeed
                    ? null
                    : () => _set(_round(_speed + 0.05)),
              ),
            ],
          ),
          Slider(
            min: _place(slowestSpeed),
            max: _place(fastestSpeed),
            value: _place(_speed),
            semanticFormatterCallback: (place) => speedLabel(_speedAt(place)),
            onChanged: (place) => _set(_speedAt(place), done: false),
            onChangeEnd: (place) => _set(_speedAt(place)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Text('0.25×'), Text('Natural'), Text('4×')],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final speed in _presets)
                ChoiceChip(
                  label: Text(speedLabel(speed)),
                  selected: speed == _speed,
                  showCheckmark: false,
                  onSelected: (_) => _set(speed),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Chooses who reads. Tapping a voice lets it introduce itself.
class VoiceSheet extends StatefulWidget {
  const VoiceSheet({
    super.key,
    required this.narrator,
    required this.store,
    required this.voices,
    required this.chosen,
    required this.onChosen,
  });

  final Narrator narrator;
  final VoiceStore store;

  /// What can read now. More may arrive while this is open.
  final List<Voice> voices;

  /// One voice for each language.
  final List<Voice> chosen;
  final ValueChanged<Voice> onChosen;

  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<VoiceSheet> {
  late List<Voice> _chosen = widget.chosen;
  late List<Voice> _voices = widget.voices;
  late int _here = _count();

  int _count() => VoicePack.values.where(widget.store.has).length;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    final here = _count();
    if (here == _here) return;
    _here = here;
    final voices = await widget.narrator.speech.voices();
    if (mounted) setState(() => _voices = voices);
  }

  Widget _offer(VoicePack pack) => widget.store.has(pack)
      ? const SizedBox.shrink()
      : VoicePackTile(voices: widget.store, pack: pack);

  static const _covers = [
    Color(0xFF8C3F34),
    Color(0xFF2F6460),
    Color(0xFF594685),
    Color(0xFF7A4A2F),
    Color(0xFF3E4A7D),
  ];

  void _choose(Voice voice) {
    setState(
      () => _chosen = [
        for (final other in _chosen)
          if (other.isHindi != voice.isHindi) other,
        voice,
      ],
    );
    widget.onChosen(voice);
    widget.narrator.sample(voice);
  }

  Widget _tile(Voice voice, int index) {
    final chosen = _chosen.contains(voice);
    final color = _covers[index % _covers.length];
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      child: ListTile(
        selected: chosen,
        leading: voice.isNatural
            ? Container(
                width: 38,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: Wood.ink, width: 1.3),
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(2),
                    right: Radius.circular(5),
                  ),
                ),
                child: ExcludeSemantics(
                  child: Text(
                    voice.name[0],
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontFamily: handFont,
                      fontSize: 24,
                      color: Wood.cream,
                    ),
                  ),
                ),
              )
            : const Icon(Icons.phone_android_rounded),
        title: Text(voice.isNatural ? voice.name : 'Phone voice ${index + 1}'),
        subtitle: Text(voice.isNatural ? voice.about : voice.locale),
        trailing: Icon(
          chosen ? Icons.check_circle_rounded : Icons.volume_up_outlined,
          semanticLabel: chosen ? null : 'Listen',
        ),
        onTap: () => _choose(voice),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final natural = _voices.where((v) => v.isNatural && !v.isHindi).toList();
    final hindi = _voices.where((v) => v.isHindi).toList();
    final phone = _voices.where((v) => !v.isNatural).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.92,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const SheetHeading('Who should read to you?'),
          const _LanguageLabel('हिन्दी · Hindi'),
          for (final (i, voice) in hindi.indexed) _tile(voice, i + 2),
          _offer(VoicePack.hindi),
          const _LanguageLabel('English'),
          _offer(VoicePack.english),
          for (final (i, voice) in natural.indexed) _tile(voice, i),
          if (phone.isNotEmpty)
            ExpansionTile(
              shape: const Border(),
              initiallyExpanded:
                  natural.isEmpty || _chosen.any((voice) => !voice.isNatural),
              title: const Text('Voices of your phone'),
              subtitle: const Text('These sound more like a machine'),
              children: [
                for (final (i, voice) in phone.indexed) _tile(voice, i),
              ],
            ),
        ],
      ),
    );
  }
}

class _LanguageLabel extends StatelessWidget {
  const _LanguageLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ),
  );
}
