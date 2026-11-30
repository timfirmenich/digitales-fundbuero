import 'dart:io';
import 'package:fundbuero_server/api.dart';
import 'package:fundbuero_server/item_store.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main() async {
  final port = int.parse(Platform.environment['PORT'] ?? '8082');
  final path = Platform.environment['DATABASE_PATH'] ?? 'data/fundbuero.sqlite';
  if (path != ':memory:') {
    await File(path).parent.create(recursive: true);
  }
  final store = ItemStore(path);
  final server = await shelf_io.serve(
    createHandler(store),
    InternetAddress.loopbackIPv4,
    port,
  );
  stdout.writeln('Fundbüro API: http://127.0.0.1:${server.port}');
  stdout.writeln('Datenbank: $path');
  Future<void> stop(ProcessSignal signal) async {
    await server.close(force: true);
    store.close();
    exit(0);
  }

  ProcessSignal.sigint.watch().listen(stop);
  ProcessSignal.sigterm.watch().listen(stop);
}
