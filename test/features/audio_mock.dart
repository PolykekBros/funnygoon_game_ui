import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// No-op audioplayers platform so role shells can construct SoundPlayer
/// in widget tests without a real audio backend. Per-player event channels
/// carry a random UUID, so intercept every outgoing audioplayers message
/// instead of registering fixed channel names.
void mockAudioPlatform() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const codec = StandardMethodCodec();
  final previous = messenger.allMessagesHandler;
  messenger.allMessagesHandler = (channel, handler, message) {
    if (channel.startsWith('xyz.luan/audioplayers')) {
      return Future.value(codec.encodeSuccessEnvelope(null));
    }
    if (previous != null) return previous(channel, handler, message);
    if (handler != null) return handler(message);
    return messenger.delegate.send(channel, message);
  };
  addTearDown(() => messenger.allMessagesHandler = previous);
}
