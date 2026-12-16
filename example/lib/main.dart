import 'package:flutter/material.dart';
import 'package:useamsa_flutter/useamsa_flutter.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Amsa amsa;

  @override
  void initState() {
    super.initState();

    amsa = Amsa(
      publicKey: 'pk_1a2euhJmEKS1bod1OBtw8G2L0W4Hmh9l',
    );

    amsa.onCallStarted.listen((event) {
      debugPrint('CALL STARTED: ${event.payload}');
    });

    amsa.onCallEnded.listen((event) {
      debugPrint('CALL ENDED: ${event.payload}');
    });

    amsa.onError.listen((event) {
      debugPrint('CALL ERROR: ${event.payload}');
    });
  }

  @override
  void dispose() {
    amsa.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            try {
              await amsa.openCall(
                context: context,
                params: OpenCallParams(queueId: 2),
                // events
              );
            } catch (e) {
              debugPrint('Amsa error: $e');
            }
          },
          child: const Text('Start Amsa Call'),
        ),
      ),
    );
  }
}