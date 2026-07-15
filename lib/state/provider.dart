import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';


final normalProvider = Provider<String>((ref) {
  return 'Hello World';
});

final messageProvider = FutureProvider<String>((ref) async {
  await Future.delayed(const Duration(seconds: 5));
  return 'Hello from FutureProvider';
});

final counterProvider = StateNotifierProvider<CounterNotifier, int>((ref) {
  return CounterNotifier();
});

class CounterNotifier extends StateNotifier<int> {
  CounterNotifier() : super(0);

  void add() => state++;
  void minus() => state--;
}