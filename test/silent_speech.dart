import 'package:book_shelf/audio/speech.dart';

/// A voice that says nothing, for tests about everything else.
class SilentSpeech implements SpeechEngine {
  @override
  Future<bool> speak(String text, {void Function(int)? onProgress}) async =>
      false;
  @override
  void prepare(List<String> texts) {}
  @override
  Future<void> stop() async {}
  @override
  Future<bool> setSpeed(double speed) async => true;
  @override
  Future<List<Voice>> voices() async => [
    const Voice('Clara', Voice.natural, about: 'Woman, calm'),
    const Voice('Asha', Voice.naturalHindi),
    const Voice('Kabir', Voice.naturalHindi),
    const Voice('en-gb-x-1', 'en-GB'),
  ];
  @override
  Future<void> setVoice(Voice voice) async {}
  @override
  Future<void> rest() async {}
}
