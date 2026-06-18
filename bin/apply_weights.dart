import 'dart:io';
import 'dart:convert';
import '../lib/models/bot_cnn_raw.dart';

void main() {
  final jsonStr = File('best_cnn_weights.json').readAsStringSync();
  final data = jsonDecode(jsonStr);
  final cnn = BotCNNRaw.fromJson(data);

  final dartFile = File('lib/models/bot_cnn_raw.dart');
  var content = dartFile.readAsStringSync();

  String floatListStr(List<double> list) {
    return 'Float64List.fromList([' + list.map((e) => e.toStringAsFixed(8)).join(', ') + '])';
  }

  content = content.replaceAll(RegExp(r'filters:\s*Float64List\.fromList\(\[.*?\]\)', dotAll: true), 'filters: ' + floatListStr(cnn.filters));
  content = content.replaceAll(RegExp(r'convBiases:\s*Float64List\.fromList\(\[.*?\]\)', dotAll: true), 'convBiases: ' + floatListStr(cnn.convBiases));
  content = content.replaceAll(RegExp(r'denseWeights:\s*Float64List\.fromList\(\[.*?\]\)', dotAll: true), 'denseWeights: ' + floatListStr(cnn.denseWeights));
  content = content.replaceAll(RegExp(r'denseBiases:\s*Float64List\.fromList\(\[.*?\]\)', dotAll: true), 'denseBiases: ' + floatListStr(cnn.denseBiases));
  content = content.replaceAll(RegExp(r'outputWeights:\s*Float64List\.fromList\(\[.*?\]\)', dotAll: true), 'outputWeights: ' + floatListStr(cnn.outputWeights));
  content = content.replaceAll(RegExp(r'outputBias:\s*[-+]?\d*\.?\d+(?:[eE][-+]?\d+)?'), 'outputBias: ' + cnn.outputBias.toString());

  dartFile.writeAsStringSync(content);
  print('Injected successfully!');
}
