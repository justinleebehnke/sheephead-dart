import 'clock.interface.dart';

class SystemClock implements IClock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now().toUtc();
}
