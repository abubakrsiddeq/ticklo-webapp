import 'package:flutter/material.dart';

/// SCN-09: a loud red bar when the last call could not reach the server.
/// The scanner is online only (D-104), so nobody can be let in until it is gone.
class ScannerOfflineBar extends StatelessWidget {
  const ScannerOfflineBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: const Color(0xFFDC2626),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: const Row(
          children: [
            Icon(Icons.wifi_off, color: Colors.white),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Offline: scan nahi ho rahe. Nobody can be let in until the internet is back.',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
