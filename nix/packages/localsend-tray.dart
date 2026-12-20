part of 'receive_controller.dart';

// One connection per app, shared by all Quickshell screens.
class _ReceiveTray {
  final ReceiveController controller;
  Socket? _socket;
  void Function()? accept;
  String? pending;
  bool get connected => _socket != null;

  _ReceiveTray(this.controller) {
    final dir = Platform.environment['XDG_RUNTIME_DIR'];
    if (dir != null && dir.isNotEmpty) {
      unawaited(
        _connect(
          InternetAddress(
            '$dir/localsend-qs.sock',
            type: InternetAddressType.unix,
          ),
        ),
      );
    }
  }

  Future<void> _connect(InternetAddress address) async {
    while (true) {
      Timer? timer;
      try {
        final socket = await Socket.connect(address, 0);
        _socket = socket;
        String? previous;
        Object? lastState;
        void publish() {
          final state = controller.server.getStateOrNull();
          // Only byte progress changes without a new server state.
          if (previous != null &&
              identical(state, lastState) &&
              state?.session?.status != SessionStatus.sending) {
            return;
          }
          lastState = state;
          final data = jsonEncode(_snapshot());
          if (previous != data) socket.writeln(data);
          previous = data;
        }

        publish();
        timer = Timer.periodic(
          const Duration(milliseconds: 350),
          (_) => publish(),
        );
        await for (final line
            in socket
                .cast<List<int>>()
                .transform(utf8.decoder)
                .transform(const LineSplitter())) {
          final command = jsonDecode(line);
          final session = controller.server.getStateOrNull()?.session;
          if (command['action'] == 'open') {
            await showFromTray();
          } else if (session != null && session.sessionId == command['id']) {
            if (session.status == SessionStatus.waiting &&
                pending == session.sessionId) {
              if (command['action'] == 'accept') accept?.call();
              if (command['action'] == 'decline') {
                controller.declineFileRequest();
                Routerino.context.pop();
              }
            } else if (session.status == SessionStatus.sending &&
                command['action'] == 'cancel') {
              controller.cancelSession();
              Routerino.context.pop();
            }
            publish();
          }
        }
      } on IOException {
        // The panel may be disabled or restarting.
      } on FormatException {
        // Reconnect after an incomplete command.
      } finally {
        timer?.cancel();
        _socket?.destroy();
        _socket = null;
        final session = controller.server.getStateOrNull()?.session;
        if (timer != null &&
            session?.status == SessionStatus.waiting &&
            pending == session?.sessionId) {
          unawaited(showFromTray());
        }
      }
      await Future<void>.delayed(const Duration(seconds: 3));
    }
  }

  Map<String, Object?> _snapshot() {
    final state = controller.server.getStateOrNull();
    final s = state?.session;
    final waiting = s?.status == SessionStatus.waiting;
    if (s == null ||
        s.isMessageRequest ||
        (waiting && s.sessionId != pending)) {
      return {
        'status': state == null ? 'offline' : 'idle',
        'alias': state?.alias,
      };
    }
    final progress = controller.server.ref.read(fileTransferProvider);
    int total = 0, bytes = 0, count = 0;
    String? name;
    for (final item in s.files.values) {
      if (!waiting && item.desiredName == null) continue;
      final file = item.file;
      name ??= file.fileName;
      count++;
      total += file.size;
      if (!waiting) {
        bytes +=
            (progress.getProgress(sessionId: s.sessionId, fileId: file.id) *
                    file.size)
                .round();
      }
    }
    return {
      'status': s.status.name,
      'id': s.sessionId,
      'sender': s.senderAlias,
      'ip': s.sender.ip,
      'name': name,
      'count': count,
      'total': total,
      'bytes': bytes,
      'start': s.startTime,
    };
  }
}
