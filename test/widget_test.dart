import 'package:chative_app/services/sap_chat_service.dart';
import 'package:chative_app/services/voice_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Voice command parser recognizes local control phrases', () {
    expect(
      VoiceService.parseVoiceCommand('Start new chat').type,
      VoiceCommandType.newChat,
    );
    expect(
      VoiceService.parseVoiceCommand('Read aloud slowly').type,
      VoiceCommandType.readSlowly,
    );
    expect(
      VoiceService.parseVoiceCommand('Stop reading').type,
      VoiceCommandType.stopSpeaking,
    );
    expect(
      VoiceService.parseVoiceCommand('Show top 5 customers').type,
      VoiceCommandType.askQuery,
    );
  });

  test('Excel follow-up detection matches pure export commands', () {
    expect(SapChatService.isFollowupExport('export excel'), isTrue);
    expect(SapChatService.isFollowupExport('show top 5 customers in excel'), isFalse);
    expect(SapChatService.wantsExcel('show top 5 customers in excel'), isTrue);
  });
}
